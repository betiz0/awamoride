"""Replay the prompt's PTY stream, including cursor movement and scrollback."""
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unicodedata

# A body of 30 short lines, for cases that need more lines than the box shows.
THIRTY_LINES = "\n".join(f"line{i:02}" for i in range(30))


class Screen:
    def __init__(self, width, height):
        self.width = width
        self.height = height
        self.rows = [""] * height
        self.history = []
        self.x = self.y = 0
        self.wrap = True

    def resize(self, width, height):
        if height < self.height:
            # Discard rows below the cursor before scrolling the top off.
            scroll = max(0, self.y + 1 - height)
            self.history.extend(self.rows[:scroll])
            self.rows = self.rows[scroll:scroll + height]
            self.y -= scroll
        elif height > self.height:
            restore = min(height - self.height, len(self.history))
            if restore:
                self.rows[:0] = self.history[-restore:]
                del self.history[-restore:]
                self.y += restore
            self.rows.extend([""] * (height - len(self.rows)))
        self.rows = [row[:width] for row in self.rows]
        self.x = min(self.x, width - 1)
        self.width, self.height = width, height

    def newline(self):
        self.y += 1
        if self.y == self.height:
            self.history.append(self.rows.pop(0))
            self.rows.append("")
            self.y -= 1

    def feed(self, data):
        for token in re.findall(r"\x1b[78]|\x1b\[[0-?]*[ -/]*[@-~]|.", data, re.S):
            if token == "\0337":
                self.saved = self.x, self.y
            elif token == "\0338":
                self.x, self.y = self.saved
            elif token.startswith("\033"):
                arg, op = token[2:-1], token[-1]
                if op == "A":
                    self.y = max(0, self.y - int(arg or 1))
                elif op == "B":
                    self.y = min(self.height - 1, self.y + int(arg or 1))
                elif op == "K":
                    self.rows[self.y] = self.rows[self.y][:self.x]
                elif op == "C":
                    self.x = min(self.width - 1, self.x + int(arg or 1))
                elif op == "J" and not arg:
                    assert self.x == 0
                    if self.y == 0:  # tmux scrolls a full-screen erase into history
                        self.history.extend(self.rows)
                    self.rows[self.y:] = [""] * (self.height - self.y)
                elif arg == "?7":
                    self.wrap = op == "h"
                else:
                    assert op == "m" or arg == "?25", token
            elif token == "\r":
                self.x = 0
            elif token == "\n":
                self.newline()
            else:
                n = 2 if unicodedata.east_asian_width(token) in "WF" else 1
                if self.x + n > self.width:
                    assert self.wrap, "frame exceeded terminal width"
                    self.x = 0
                    self.newline()
                row = self.rows[self.y].ljust(self.x)
                self.rows[self.y] = row[:self.x] + token + " " * (n - 1) + row[self.x+n:]
                self.x += n


def capture(size, entry, keys):
    with tempfile.TemporaryDirectory() as tmp:
        home = Path(tmp) / ".comide"
        home.mkdir()
        (home / "history").write_text("".join(json.dumps(item) + "\n" for item in entry))
        env = dict(os.environ, HOME=tmp, PTY_SIZE=size, LOCAL_API_KEY="none",
                   LOCAL_BASE_URL="http://127.0.0.1:9/v1", COMIDE_SEARXNG_URL="http://127.0.0.1:9")
        raw = subprocess.check_output([
            sys.executable, Path(__file__).with_name("pty-drive.py").resolve(), "7", keys,
            "--", sys.argv[1], "--yes", "--model", "local:stand-in"
        ], cwd=tmp, env=env).decode()
        return raw.split("\033[>1u", 1)[1].split("\033[<u", 1)[0]


def replay(size, entry, keys, log=()):
    screen = Screen(*map(int, size.split("x")))
    if log:
        screen.feed("\r\n".join(log) + "\r\n")
    snapshots = []
    data = capture(size, entry, keys)
    for frame in data.split("\033[?7h")[:-1]:
        screen.feed(frame + "\033[?7h")
        snapshots.append(screen.history + screen.rows)
    return data, snapshots


def slash_rows(rows):
    return [row for row in rows if row.startswith(("  /", "❯ /"))]


def input_value(rows):
    for row in rows:
        if "│ ❯ " in row:
            return row.split("│ ❯ ", 1)[1].split("│", 1)[0].rstrip()
    return None


def slash_navigation():
    log = [f"conversation {i}" for i in range(8)]
    keys = "/\033[A" + "\033[B" * 10 + "@0.5,\x03@1.5,\x03@2,\x03@2.5"
    _, snapshots = replay("80x24", [], keys, log)
    assert any(len(slash_rows(rows)) == 8 and slash_rows(rows)[-1].startswith("❯ /exit") for rows in snapshots)
    assert any(len(slash_rows(rows)) == 8 and any(row.startswith("❯ /yes") for row in slash_rows(rows)) for rows in snapshots)
    for rows in snapshots:
        assert rows[:len(log)] == log, rows
        boxes = sum(row.startswith("╭") for row in rows)
        assert boxes <= 1, rows


def slash_close_and_history():
    keys = "/m@0.5,\x1b@0.9,\x1b[A@1.3,\x1b[B@1.7,\x03@2.2,\x03@2.7,\x03@3.2"
    _, snapshots = replay("80x24", ["fix it"], keys)
    assert any(input_value(rows) == "/m" and not slash_rows(rows) for rows in snapshots)
    assert any(input_value(rows) == "fix it" and not slash_rows(rows) for rows in snapshots)


def slash_history_walk():
    keys = "\033[A" * 3 + "\033[B" * 3 + "@0.5,\x04@1.5"
    _, snapshots = replay("80x24", ["first", "/help", "/model"], keys)
    assert snapshots and all(not slash_rows(rows) for rows in snapshots)


def slash_short_terminal():
    keys = "/m@0.5,\x1b[A@0.8,\x01@1.1,\x0b@1.3,/mo@1.5,\t@1.8,\x03@2.2,\x03@2.7,\x03@3.2"
    _, snapshots = replay("80x4", ["fix it"], keys)
    assert any(input_value(rows) == "/model" for rows in snapshots)
    assert all(not slash_rows(rows) for rows in snapshots)


def narrow():
    entry = "!echo " + "x" * 76
    keys = ("\033[A\033[B" * 5) + "\033[A\033[A\r@2,\x04@4"
    data = capture("35x20", [entry, "short"], keys)
    screen = Screen(35, 20)
    screen.feed("\r\n" * 19)
    frames = data.split("\033[?7h")
    assert len(frames) == 14, repr(data[-300:])
    status = None
    for i, frame in enumerate(frames[:-1]):
        screen.feed(frame + "\033[?7h")
        rows = [r for r in screen.history + screen.rows if r.strip()]
        assert len(rows) == (6 if i == 12 else 4), rows
        assert rows[0].startswith("╭") and rows[-2].startswith("╰")
        assert ("short" in rows[1]) == bool(i % 2)
        assert ("!echo" in rows[1]) == (i == 12)
        status = status or rows[-1]
        assert rows[-1] == status and not any(screen.history)
    screen.feed(frames[-1])
    assert [r for r in screen.history + screen.rows if r.strip()] == ["❯ !echo " + "x"*27, "x"*35, "x"*14]


def resized(immediate):
    entry = THIRTY_LINES
    up, down = "\033[A", "\033[B"
    keys = "RESIZE=35x20@2,\x04@2.4" if immediate else (
        "d@1.5,RESIZE=35x20@2," + (up * 4 + down * 4) * 2 + "\x15\x04@2.4")
    before, after = capture("80x24", [entry], keys).split("\x00RESIZE\x00")
    screen = Screen(80, 24)
    log = [f"conversation {i}" for i in range(30)]
    screen.feed("\r\n".join(log) + "\r\n" + before)
    # Model a terminal that clips on resize. Keep any pre-existing fragment
    # above the cursor as the baseline, including it when it scrolls off.
    screen.resize(35, 20)
    baseline = screen.history + screen.rows[:screen.y]
    assert baseline[:-1] == log and baseline[-1].startswith("╭")
    frames = after.split("\033[?7h")
    expected = [] if immediate else [29, 28, 27, 26, 27, 28, 29, None] * 2 + [None]
    assert len(frames) == len(expected) + 1
    for i, line in enumerate(expected):
        screen.feed(frames[i] + "\033[?7h")
        rows = screen.history + screen.rows
        assert rows[:len(baseline)] == baseline
        box = [r for r in rows[len(baseline):] if r.strip()]
        assert len(box) == (4 if line is None else 20), box
        assert box[0] == "╭" + "─"*33 + "╮"
        if line is None:
            assert ("❯ d" in box[1]) == (i != len(expected)-1)
        else:
            assert f"line{line:02}" in screen.rows[screen.y]
    screen.feed(frames[-1])
    assert [r for r in screen.history + screen.rows if r.strip()] == baseline


def centered():
    # A body longer than the box: the window centers the cursor, so the lines below it
    # stay visible instead of pinning the cursor to the bottom edge.
    entry = THIRTY_LINES
    keys = "\033[A" * 11 + "@1.5"
    data = capture("80x20", [entry], keys)
    screen = Screen(80, 20)
    frames = data.split("\x1b[?7h")
    assert len(frames) == 13, repr(data[-200:])
    for frame in frames[:-1]:
        screen.feed(frame + "\x1b[?7h")
    rows = [r.rstrip() for r in screen.rows]
    box = [r for r in rows if r.strip().startswith("│")]
    assert len(box) == 18, rows
    assert rows[0].startswith("╭") and rows[19].startswith("╰"), rows
    assert "line11" in box[0] and "line28" in box[17], box
    assert "line19" in rows[screen.y], rows[screen.y]
    assert "line20" in rows[screen.y + 1] and "line28" in rows[screen.y + 9], rows


def resized_center():
    # The window keeps the cursor centered across a height change: after each redraw the
    # box is drawn once, the cursor is still on its line, the lines below it show, and the
    # conversation log above keeps its order.
    entry = THIRTY_LINES
    up, left = "\033[A", "\033[D"
    keys = ",".join([up * 11 + "@1.5", "RESIZE=80x20@2", left + "@2.4",
                     "RESIZE=80x24@3", left + "@3.4"])
    screen = Screen(80, 24)
    log = [f"conversation {i}" for i in range(10)]
    screen.feed("\r\n".join(log) + "\r\n")
    data = capture("80x24", [entry], keys)
    chunks = data.split("\x00RESIZE\x00")
    assert len(chunks) == 3, repr(data[-200:])
    # Each chunk is the output before the next resize. The first holds the initial
    # draw and the eleven cursor moves. Each later chunk holds the one redraw that the
    # left key asked for. The frame count catches a redraw that never came; the history
    # check catches an old frame that stayed above the box.
    for i, chunk in enumerate(chunks):
        if i == 1:
            screen.resize(80, 20)
        elif i == 2:
            screen.resize(80, 24)
        frames = chunk.split("\x1b[?7h")
        assert len(frames) == (13 if i == 0 else 2), repr(chunk)
        for frame in frames[:-1]:
            screen.feed(frame + "\x1b[?7h")
        assert not any(r.startswith(("╭", "│", "╰")) for r in screen.history), screen.history
        rows = screen.history + screen.rows
        assert rows[:len(log)] == log, rows
        assert sum(r.startswith("╭") for r in screen.rows) == 1, rows
        assert sum(r.startswith("╰") for r in screen.rows) == 1, rows
        assert "line19" in screen.rows[screen.y], screen.rows[screen.y]
        assert "line20" in screen.rows[screen.y + 1], screen.rows[screen.y + 1]


def resize_case(lines, initial, steps):
    entry = "\n".join(f"!: # line{i}" for i in range(lines))
    keys = ["\033[A@1.5"]
    for i, (width, height, redraw) in enumerate(steps):
        keys.append(f"RESIZE={width}x{height}@{2+i}")
        if redraw:
            keys.append(f"\033[D@{2.4+i}")
    sizes = [initial] + [(w, h) for w, h, _ in steps]
    keys.append(f"\r@{len(sizes)+1},\x04@{len(sizes)+2}")
    screen = Screen(*sizes[0])
    log = [f"conversation {i}" for i in range(30)]
    screen.feed("\r\n".join(log) + "\r\n")
    data = capture(f"{screen.width}x{screen.height}", [entry], ",".join(keys))
    chunks = data.split("\x00RESIZE\x00")
    assert len(chunks) == len(sizes)
    for i, (size, chunk) in enumerate(zip(sizes, chunks)):
        screen.resize(*size)
        frames = chunk.split("\033[?7h")
        expected = 2 if i == 0 else int(steps[i-1][2])
        assert len(frames) == expected + 1, repr(chunk)
        for frame in frames[:-1]:
            screen.feed(frame + "\033[?7h")
            rows = screen.history + screen.rows
            assert rows[:len(log)] == log, rows
            assert sum(r.startswith("╭") for r in screen.rows) == 1, rows
            assert sum(r.startswith("╰") for r in screen.rows) == 1, rows
        screen.feed(frames[-1])
        rows = screen.history + screen.rows
        assert rows[:len(log)] == log, rows
    assert any(row.startswith("❯ !: # line0") for row in screen.rows), rows


def wide_text():
    screen = Screen(35, 20)
    screen.feed("\r\n" * 19)
    data = capture("35x20", ["界"*20], "\033[A\033[B"*3 + "\x04@2")
    frames = data.split("\033[?7h")
    assert len(frames) == 8
    for i, frame in enumerate(frames[:-1]):
        screen.feed(frame + "\033[?7h")
        rows = [r for r in screen.rows if r.strip()]
        assert not any(screen.history)
        assert len(rows) == 4 + i % 2 and rows[0].startswith("╭") and rows[-2].startswith("╰"), rows
        assert "".join(rows).count("界") == 20 * (i % 2), rows


def capped():
    screen = Screen(200, 24)
    screen.feed(capture("200x24", [], "\x04@2").split("\033[?7h")[0])
    assert screen.rows[0] == "╭" + "─"*158 + "╮", screen.rows[0]


if __name__ == "__main__":
    narrow()
    resized(False)
    resized(True)
    centered()
    resized_center()
    for redraw in (True, False):
        resize_case(12, (80, 24), [(35, 20, False), (80, 24, redraw)])
    for lines in (1, 5):
        resize_case(lines, (80, 24), [(80, 30, True), (80, 24, True)])
        resize_case(lines, (60, 24), [(90, 24, True)])
    wide_text()
    capped()
    slash_navigation()
    slash_close_and_history()
    slash_history_walk()
    slash_short_terminal()
