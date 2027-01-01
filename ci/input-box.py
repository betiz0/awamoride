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


def replayable(raw):
    """Drop the terminal-mode preamble and postamble from a PTY recording."""
    return raw.split("\033[>1u", 1)[1].split("\033[<u", 1)[0]


def replay_tokens(raw):
    """Drop setup/teardown sequences but keep any menu that follows a prompt teardown."""
    return raw.replace("\033[?2004h", "").replace("\033[>1u", "").replace("\033[<u", "")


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
        return replayable(raw)


MODELS = {"providers": {"model": {"baseUrl": "http://127.0.0.1:9/v1",
  "api": "openai-completions", "apiKey": "none", "models": [
    {"id": "alpha", "name": "Alpha"}, {"id": "beta", "name": "Beta"},
    {"id": "gamma", "name": "Gamma"}, {"id": "delta", "name": "Delta"},
  ]}}}


def check_held(held, log):
    """The rows held above the current screen, in order: the conversation log, then the
    startup banner (five rows, clipped to the terminal width after a shrink)."""
    assert held[:len(log)] == log, held
    start = len(log)
    banner = held[start:start + 5]
    assert len(banner) == 5, held
    assert banner[0].startswith("╭") and banner[4].startswith("╰"), banner
    assert "✻ comide" in banner[1], banner
    return held


def held_before(rows, title):
    """The rows above the current screen, which starts at the menu's title line."""
    start = next(i for i, line in enumerate(rows) if line == title)
    return rows[:start]


def current_screen(rows, held):
    """The current screen after the held rows, with only the unused rows below it dropped."""
    assert rows[:len(held)] == held, rows
    screen = rows[len(held):]
    while screen and not screen[-1].strip():
        screen.pop()
    return screen


def assert_menu(current, selected):
    """The /model menu's current screen: the question, the search, the five candidates
    with the selected one marked, and the guide, and nothing else."""
    assert len(current) == 8, current
    assert current[0] == "⎿ Choose a model", current
    assert current[1] == "❯ type to filter", current
    assert current[-1].startswith("↑↓ to choose"), current
    assert sum("↑↓ to choose" in line for line in current) == 1, current
    assert sum(selected in line and "❯" in line for line in current) == 1, current
    labels = ["local:stand-in", "model/alpha · Alpha", "model/beta · Beta",
              "model/gamma · Gamma", "model/delta · Delta"]
    expected = []
    for label in labels:
        lead = "  ❯ " if label.startswith(selected) else "    "
        expected.append(lead + label + ("  current" if label.startswith("local:") else ""))
    assert current[2:-1] == expected, current


def screen_position():
    """The screen comparison keeps its start and internal rows: the normal menus and
    paste screens are accepted, while an extra empty row right after the held rows or
    inside the screen is rejected."""
    log = [f"conversation {i}" for i in range(8)]
    banner = [
        "╭" + "─" * 78 + "╮",
        "│ ✻ comide" + " " * 69 + "│",
        "│" + " " * 78 + "│",
        "│" + " " * 78 + "│",
        "╰" + "─" * 78 + "╯",
    ]
    held = check_held(log + banner + ["⎿ Choose a model", "❯ type to filter"], log)
    guide = "↑↓ to choose · enter: this conversation · ctrl+s: save as default · esc: cancel"
    labels = ["local:stand-in", "model/alpha · Alpha", "model/beta · Beta",
              "model/gamma · Gamma", "model/delta · Delta"]

    def menu(selected):
        return ["⎿ Choose a model", "❯ type to filter"] + [
            ("  ❯ " if label.startswith(selected) else "    ") + label
            + ("  current" if label.startswith("local:") else "")
            for label in labels
        ] + [guide]

    def rows_for(screen):
        return held + screen + [""] * (24 - len(held) - len(screen))

    def accepted(screen):
        rows = rows_for(screen)
        current = current_screen(rows, held)
        assert rows == held + current + [""] * (len(rows) - len(held) - len(current)), rows
        assert current == screen, current
        return current

    selected = ["local:stand-in", "model/alpha", "model/beta", "model/gamma",
                "model/delta", "local:stand-in", "model/alpha", "model/beta",
                "model/gamma", "model/delta", "local:stand-in"]
    for name in selected:
        assert_menu(accepted(menu(name)), name)
    for name in ("model/alpha", "model/beta"):
        assert_menu(accepted(menu(name)), name)

    after_paste = ["⎿ Choose a model", "❯ model   [2J", "nothing matches", guide]
    after_delete = ["⎿ Choose a model", "❯ model ", "  ❯ model/alpha · Alpha",
                    "    model/beta · Beta", "    model/gamma · Gamma",
                    "    model/delta · Delta", guide]
    after_down = ["⎿ Choose a model", "❯ model ", "    model/alpha · Alpha",
                  "  ❯ model/beta · Beta", "    model/gamma · Gamma",
                  "    model/delta · Delta", guide]
    for screen in (after_paste, after_delete, after_down):
        assert accepted(screen) == screen

    # Only the unused rows below the screen are dropped.
    rows = rows_for(menu("model/alpha") + [""])
    assert current_screen(rows, held) == menu("model/alpha")

    for screen in (menu("model/alpha"), after_paste, after_delete, after_down):
        for bad in ([""] + screen, screen[:2] + [""] + screen[2:]):
            rows = rows_for(bad)
            current = current_screen(rows, held)
            assert rows == held + current + [""] * (len(rows) - len(held) - len(current)), rows
            assert current == bad, current
            assert current != screen, current
            if bad[0] == "":
                assert not (current and current[0] == "⎿ Choose a model"
                            and any("↑↓ to choose" in line for line in current)), current
            else:
                assert current[0] == "⎿ Choose a model", current
                assert any("↑↓ to choose" in line for line in current), current
                try:
                    assert_menu(current, "model/alpha")
                except AssertionError:
                    pass
                else:
                    raise AssertionError(current)


def drive(size, keys, argv, env_extra=None, entry=(), models=None):
    """Run a live conversation in a PTY and return its replayable output."""
    with tempfile.TemporaryDirectory() as tmp:
        home = Path(tmp) / ".comide"
        home.mkdir()
        if entry:
            (home / "history").write_text("".join(json.dumps(item) + "\n" for item in entry))
        if models is not None:
            (Path(tmp) / ".awamoride" / "agent").mkdir(parents=True)
            (Path(tmp) / ".awamoride" / "agent" / "models.json").write_text(json.dumps(models))
        env = dict(os.environ, HOME=tmp, PTY_SIZE=size, LOCAL_API_KEY="none",
                   LOCAL_BASE_URL="http://127.0.0.1:9/v1", COMIDE_SEARXNG_URL="http://127.0.0.1:9")
        if env_extra:
            env.update(env_extra)
        raw = subprocess.check_output([
            sys.executable, Path(__file__).with_name("pty-drive.py").resolve(), "7", keys,
            "--", *argv,
        ], cwd=tmp, env=env).decode()
        return replay_tokens(raw)


def resize_screen(log, chunks, width, height):
    """Feed the pre-resize output, resize the screen, then feed what follows. Returns the
    screen and the rows held above the cursor after the resize (the log, the clipped
    banner, and any old frame rows left above the cursor)."""
    screen = Screen(80, 24)
    if log:
        screen.feed("\r\n".join(log) + "\r\n")
    screen.feed(chunks[0])
    screen.resize(width, height)
    held = screen.history + screen.rows[:screen.y]
    screen.feed(chunks[1])
    return screen, held


def feed_frames(data, width, height, log=()):
    """Feed a recording frame by frame, returning the screen and each snapshot."""
    screen = Screen(width, height)
    if log:
        screen.feed("\r\n".join(log) + "\r\n")
    snapshots = []
    frames = data.split("\x1b[?7h")
    for frame in frames[:-1]:
        screen.feed(frame + "\x1b[?7h")
        snapshots.append(screen.history + screen.rows)
    screen.feed(frames[-1])
    return screen, snapshots


def pick_exit_after_resize():
    log = [f"conversation {i}" for i in range(8)]
    keys = "/model\r@1,RESIZE=35x20@2,\x1b@2.5"
    data = drive("80x24", keys, [sys.argv[1], "--yes", "--model", "local:stand-in"])
    chunks = data.split("\x00RESIZE\x00")
    assert len(chunks) == 2, repr(data[-200:])
    screen, held = resize_screen(log, chunks, 35, 20)
    check_held(held, log)
    rows = screen.history + screen.rows
    current = current_screen(rows, held)
    assert any("⎿ Choose a model declined" in row for row in current), current
    assert sum("↑↓ to choose" in row for row in rows) == 0, rows


def permission_exit_after_resize():
    log = [f"conversation {i}" for i in range(8)]
    with tempfile.TemporaryDirectory() as tmp:
        fake = Path(tmp)
        (fake / "reply-1.json").write_text(json.dumps({"content": json.dumps({
            "analysis": "run a command", "plan": "p",
            "commands": [{"command": "echo from fake", "wait_s": 1}], "task_complete": False,
        })}))
        (fake / "reply-2.json").write_text(json.dumps({"content": json.dumps({
            "analysis": "done", "plan": "p", "commands": [], "task_complete": True,
        })}))
        keys = "do it\r@1,RESIZE=35x20@2,\x1b@2.5"
        data = drive("80x24", keys, [sys.argv[1], "--model", "local:stand-in"],
                     {"COMIDE_FAKE": str(fake)})
        chunks = data.split("\x00RESIZE\x00")
        assert len(chunks) == 2, repr(data[-200:])
        screen, held = resize_screen(log, chunks, 35, 20)
        check_held(held, log)
        rows = screen.history + screen.rows
        current = current_screen(rows, held)
        assert any("⎿ Run this command? declined" in row for row in current), current
        assert sum("↑↓ to choose" in row for row in rows) == 0, rows


def check_exit_after_resize():
    log = [f"conversation {i}" for i in range(8)]

    def say(commands, done=False, analysis="a"):
        return {"content": json.dumps({"analysis": analysis, "plan": "p",
                                        "commands": commands, "task_complete": done})}

    endings = [("\r", "Yes", True),
               ("2", "Yes, and stop asking this session", False),
               ("3", "No, and tell comide", False),
               ("\x1b", "declined", True)]
    for key, expected, keeps_question in endings:
        with tempfile.TemporaryDirectory() as tmp:
            fake = Path(tmp)
            replies = [
                say([{"command": "echo test"}]),
                say([{"tool": "write", "args": {"path": "changed.txt", "content": "x"}}]),
                say([], True, "Changed the file."),
                say([], True, "Done."),
            ]
            for i, reply in enumerate(replies, 1):
                (fake / f"reply-{i}.json").write_text(json.dumps(reply))
            keys = "do it\r@1,\r@1.8,RESIZE=35x20@4," + key + "@4.5"
            if key == "3":
                keys += ",\x1b@5.2"
            data = drive("80x24", keys, [sys.argv[1], "--model", "local:stand-in"],
                         {"COMIDE_FAKE": str(fake)})
            chunks = data.split("\x00RESIZE\x00")
            assert len(chunks) == 2, repr(data[-200:])
            assert "Run this command to check the change?" in chunks[0], chunks[0][-500:]
            screen, held = resize_screen(log, chunks, 35, 20)
            check_held(held, log)
            rows = screen.history + screen.rows
            current = current_screen(rows, held)
            assert any(expected in row for row in current), current
            if keeps_question:
                assert any("Run this command to" in row and expected in row for row in current), current
            assert sum("↑↓ to choose" in row for row in rows) == 0, rows
            assert not any(row.strip().startswith(("❯ 1. Yes", "2. Yes, and stop",
                                                    "3. No, and tell")) for row in current), current


def pick_navigation():
    log = [f"conversation {i}" for i in range(8)]
    keys = "/model\r@1," + ",".join(["\x1b[B@1.5"] * 10) + ",\x1b@2"
    data = drive("80x24", keys, [sys.argv[1], "--yes", "--model", "local:stand-in"], models=MODELS)
    _, snapshots = feed_frames(data, 80, 24, log)
    first = next(rows for rows in snapshots if "⎿ Choose a model" in rows)
    held = check_held(held_before(first, "⎿ Choose a model"), log)
    menu = []
    for rows in snapshots:
        if rows[:len(held)] != held:
            continue
        current = current_screen(rows, held)
        assert rows == held + current + [""] * (len(rows) - len(held) - len(current)), rows
        if current and current[0] == "⎿ Choose a model" and any("↑↓ to choose" in line for line in current):
            menu.append(current)
    assert len(menu) == 11, snapshots
    expected = ["local:stand-in", "model/alpha", "model/beta", "model/gamma", "model/delta",
                "local:stand-in", "model/alpha", "model/beta", "model/gamma", "model/delta", "local:stand-in"]
    for i, selected in enumerate(expected):
        assert_menu(menu[i], selected)


def thinking_navigation():
    log = [f"conversation {i}" for i in range(8)]
    keys = "/thinking\r@1," + "\x1b[B" * 10 + "@2.5,\x1b@3"
    data = drive("80x24", keys, [sys.argv[1], "--yes", "--model", "local:stand-in"])
    screen, snapshots = feed_frames(data, 80, 24, log)
    first = next(rows for rows in snapshots if "⎿ Choose a thinking level" in rows)
    held = check_held(held_before(first, "⎿ Choose a thinking level"), log)
    menu = []
    for rows in snapshots:
        if rows[:len(held)] != held:
            continue
        current = current_screen(rows, held)
        if current and any("↑↓ to choose" in line for line in current):
            menu.append(current)
    assert menu, snapshots
    for current in menu:
        assert sum("⎿ Choose a thinking level" in line for line in current) == 1, current
        assert sum("↑↓ to choose" in line for line in current) == 1, current
    assert any("⎿ Choose a thinking level declined" in row for row in screen.history + screen.rows), screen.rows


def permission_navigation():
    log = [f"conversation {i}" for i in range(8)]
    with tempfile.TemporaryDirectory() as tmp:
        fake = Path(tmp)
        (fake / "reply-1.json").write_text(json.dumps({"content": json.dumps({
            "analysis": "run a command", "plan": "p",
            "commands": [{"command": "echo from fake", "wait_s": 1}], "task_complete": False,
        })}))
        (fake / "reply-2.json").write_text(json.dumps({"content": json.dumps({
            "analysis": "done", "plan": "p", "commands": [], "task_complete": True,
        })}))
        keys = "do it\r@1," + "\x1b[B" * 10 + "@2.5,\x1b@3"
        data = drive("80x24", keys, [sys.argv[1], "--model", "local:stand-in"],
                     {"COMIDE_FAKE": str(fake)})
    screen, snapshots = feed_frames(data, 80, 24, log)
    first = next(rows for rows in snapshots if "⎿ Run this command?" in rows)
    held = check_held(held_before(first, "⎿ Run this command?"), log)
    menu = []
    for rows in snapshots:
        if rows[:len(held)] != held:
            continue
        current = current_screen(rows, held)
        if current and any("↑↓ to choose" in line for line in current):
            menu.append(current)
    assert menu, snapshots
    for current in menu:
        assert sum("⎿ Run this command?" in line for line in current) == 1, current
        assert sum("↑↓ to choose" in line for line in current) == 1, current
    assert any("Not run" in row or "declined" in row for row in screen.history + screen.rows), screen.rows


def pick_resize_after_resize():
    log = [f"conversation {i}" for i in range(8)]
    keys = "/model\r@1,RESIZE=35x20@2,\x1b[B@2.5,\x1b[B@3,\x1b@3.5"
    data = drive("80x24", keys, [sys.argv[1], "--yes", "--model", "local:stand-in"], models=MODELS)
    chunks = data.split("\x00RESIZE\x00")
    assert len(chunks) == 2, repr(data[-200:])
    screen = Screen(80, 24)
    screen.feed("\r\n".join(log) + "\r\n")
    screen.feed(chunks[0])
    screen.resize(35, 20)
    held = check_held(screen.history + screen.rows[:screen.y], log)
    snapshots = []
    frames = chunks[1].split("\x1b[?7h")
    for frame in frames[:-1]:
        screen.feed(frame + "\x1b[?7h")
        snapshots.append(screen.history + screen.rows)
    if frames[-1]:
        screen.feed(frames[-1])
        snapshots.append(screen.history + screen.rows)
    menu = []
    for rows in snapshots:
        current = current_screen(rows, held)
        assert rows == held + current + [""] * (len(rows) - len(held) - len(current)), rows
        if current and current[0] == "⎿ Choose a model" and any("↑↓ to choose" in line for line in current):
            menu.append(current)
    assert len(menu) == 2, snapshots
    assert_menu(menu[0], "model/alpha")
    assert_menu(menu[1], "model/beta")
    assert any("⎿ Choose a model declined" in row for row in screen.history + screen.rows), screen.rows


def pick_paste():
    log = [f"conversation {i}" for i in range(8)]
    paste = "\x1b[200~model\r\n\x1b[2J\x1b[201~"
    keys = "/model\r@1," + paste + "@1.5," + "\x7f" * 5 + "@2,\x1b[B@2.5,\x1b@3"
    data = drive("80x24", keys, [sys.argv[1], "--yes", "--model", "local:stand-in"], models=MODELS)
    # The pasted clear sequence is text, not a screen erase: it is never written out.
    assert "\x1b[2J" not in data, "the pasted clear sequence was sent to the screen"
    screen, snapshots = feed_frames(data, 80, 24, log)
    first = next(rows for rows in snapshots if "⎿ Choose a model" in rows)
    held = check_held(held_before(first, "⎿ Choose a model"), log)
    menus = []
    for rows in snapshots:
        if rows[:len(held)] != held:
            continue
        current = current_screen(rows, held)
        assert rows == held + current + [""] * (len(rows) - len(held) - len(current)), rows
        if current and current[0] == "⎿ Choose a model" and any("↑↓ to choose" in line for line in current):
            menus.append(current)
    guide = "↑↓ to choose · enter: this conversation · ctrl+s: save as default · esc: cancel"
    after_paste = [
        "⎿ Choose a model",
        "❯ model   [2J",
        "nothing matches",
        guide,
    ]
    after_delete = [
        "⎿ Choose a model",
        "❯ model ",
        "  ❯ model/alpha · Alpha",
        "    model/beta · Beta",
        "    model/gamma · Gamma",
        "    model/delta · Delta",
        guide,
    ]
    after_down = [
        "⎿ Choose a model",
        "❯ model ",
        "    model/alpha · Alpha",
        "  ❯ model/beta · Beta",
        "    model/gamma · Gamma",
        "    model/delta · Delta",
        guide,
    ]
    at_paste = next(i for i, current in enumerate(menus) if current == after_paste)
    at_delete = next(i for i in range(at_paste + 1, len(menus)) if menus[i] == after_delete)
    at_down = next(i for i in range(at_delete + 1, len(menus)) if menus[i] == after_down)
    assert at_paste < at_delete < at_down, menus
    assert any("⎿ Choose a model declined" in row for row in screen.history + screen.rows), screen.rows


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
    screen_position()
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
    pick_navigation()
    pick_resize_after_resize()
    pick_exit_after_resize()
    pick_paste()
    thinking_navigation()
    permission_navigation()
    permission_exit_after_resize()
    check_exit_after_resize()
