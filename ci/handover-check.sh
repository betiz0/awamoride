#!/bin/sh
# The hand-over note that takes a long conversation's place (src/handover.almd), worked
# through conversations with a stand-in for the model that speaks HTTP (ci/fake-model.py):
# whose words a kept message holds, what the note's writer is shown, which notes are used,
# what they cost, and what the conversation goes on with.
#
#   ci/handover-check.sh   (after `almide build src/main.almd -o comide`; ci/check.sh calls it)
#
# The cases share nothing (each has its own home, project and port) and run side by side.
# HANDOVER_PORT is the first of the ports they use, one a conversation (19060).
set -u
here=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'chmod -R u+w "$tmp"; rm -rf "$tmp"' EXIT
python3 - "$here" "$tmp" "${HANDOVER_PORT:-19060}" <<'EOF'
import glob, itertools, json, os, re, socket, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
here, tmp, first_port = sys.argv[1], sys.argv[2], int(sys.argv[3])
ports = itertools.count(first_port)
LOOPS = ("written", "tools")
LONG = 1000            # the input tokens of a call that makes the conversation too long
LIMIT = "500"          # COMIDE_COMPACT_TOKENS
WRITER = "Write the hand-over note"

def runs(loop, *commands, size=100):
    """A reply that runs the commands; `size` is the input tokens it reports."""
    if loop == "written":
        r = {"content": json.dumps({"analysis": "a", "plan": "p", "commands": [{"command": c, "wait_s": 10} for c in commands], "task_complete": False})}
    else: r = {"content": "", "tool_calls": [{"name": "shell", "arguments": {"command": c}} for c in commands]}
    return dict(r, usage={"prompt_tokens": size})
def done(loop, text="Done.", size=100):
    return {"content": json.dumps({"analysis": text, "plan": "p", "commands": [], "task_complete": True}) if loop == "written" else text, "usage": {"prompt_tokens": size}}
def ends(loop, **how):
    """What ends a request that ran something: the written loop is asked whether it is sure."""
    return [done(loop, **how)] * (2 if loop == "written" else 1)
def note(text, **more): return dict({"content": text, "usage": {"prompt_tokens": 100, "cost": 0.01}}, **more)
def cut(text): return note(text, finish="length")

class Case:
    def __init__(self, name, loop, replies, settings=None):
        self.dir, self.loop, self.port = f"{tmp}/{name}", loop, next(ports)
        self.home, self.project, self.config, self.fake, self.scratch = (f"{self.dir}/{d}" for d in ("home", "project", "config", "fake", "tmp"))
        for d in (self.home, self.project, self.fake, self.scratch, f"{self.config}/comide", f"{self.home}/.awamoride/agent"): os.makedirs(d)
        if settings: json.dump(settings, open(f"{self.config}/comide/settings.json", "w"))
        json.dump({"providers": {"Stand": {"baseUrl": f"http://127.0.0.1:{self.port}/v1", "api": "openai-completions", "apiKey": "none",
            "models": [{"id": "chat"}]}}}, open(f"{self.home}/.awamoride/agent/models.json", "w"))
        self.replies(replies)
    def replies(self, replies):
        for f in glob.glob(f"{self.fake}/*"): os.remove(f)
        # Past the last one a call is refused at once; with no reply at all it would be tried again for minutes.
        for i, r in enumerate(replies + [{"status": 400, "error": "one call too many"}] * 6, 1): json.dump(r, open(f"{self.fake}/reply-{i}.json", "w"))
    def run(self, *args, lines=None, env={}):
        for f in glob.glob(f"{self.fake}/request-*"): os.remove(f)
        server = subprocess.Popen([sys.executable, f"{here}/ci/fake-model.py", str(self.port), self.fake], stderr=subprocess.DEVNULL)
        try:
            for _ in range(200):
                try: socket.create_connection(("127.0.0.1", self.port), 1).close(); break
                except OSError: time.sleep(0.05)
            full = {k: v for k, v in os.environ.items() if not k.startswith("COMIDE_")}
            full.update(HOME=self.home, XDG_CONFIG_HOME=self.config, TMPDIR=self.scratch, COMIDE_SEARXNG_URL="http://127.0.0.1:9", COMIDE_NOTIFY="0")
            full.update(env)
            r = subprocess.run([f"{here}/comide", *args, "--loop", self.loop, "--model", "Stand/chat", "--root", self.project], env=full, cwd=self.project,
                input="".join(l + "\n" for l in lines or []), capture_output=True, text=True, timeout=60)
        finally: server.kill(); server.wait()
        self.screen = re.sub(r"\x1b\[[0-9;]*m", "", r.stdout + "\n" + r.stderr)
        self.sent = [json.load(open(f"{self.fake}/request-{i}.json"))["messages"] for i in range(1, 1 + len(glob.glob(f"{self.fake}/request-*")))]
        return self
    def kept_file(self): return sorted(glob.glob(f"{self.home}/.comide/sessions/*/*[0-9].json"))[-1]
    def kept(self): return json.load(open(self.kept_file()))
    def said(self, by=None): return [m["origin"]["said"] for m in self.kept()["messages"] if "origin" in m and by in (None, m["origin"]["by"])]
    def for_notes(self): return [m for m in self.sent if m[0]["content"].startswith(WRITER)]
    def others(self): return [m for m in self.sent if not m[0]["content"].startswith(WRITER)]

users = lambda messages: [m["content"] for m in messages if m["role"] == "user"]
cases = []
def case(f): cases.append(f); return f
def each(f):
    for loop in LOOPS: cases.append(lambda ok, loop=loop: f(ok, loop))

@each
def typed(ok, loop):
    hook = {"hooks": {"UserPromptSubmit": [{"hooks": [{"type": "command", "command": "echo from-the-hook"}]}]}}
    c = Case("typed-" + loop, loop, [done(loop)] * 3, hook)
    c.run("--yes", lines=["!echo x", "why does it fail?", "/review src/a.py"])
    first = users(c.sent[0])[0]
    ok(f"what comide adds to a request reaches the model ({loop})", "$ echo x\nx\n" in first and "from-the-hook" in first and "not yet committed" in users(c.sent[-1])[-1], c.sent)
    ok(f"and the record has the lines typed as the person's, and nothing else ({loop})", c.said("person") == [["why does it fail?"], ["/review src/a.py"]], c.said())
    p = Case("typed-p-" + loop, loop, [done(loop)]).run("-p", "say hello", "--yes")
    ok(f"with -p too ({loop})", p.said("person") == [["say hello"]], p.kept())

@each
def declined(ok, loop):
    c = Case("declined-" + loop, loop, [runs(loop, "rm x")] + ends(loop) + [note("N")])
    c.run(lines=["clean up", "use git clean instead", "/compact"])
    [asked] = c.for_notes()
    ok(f"what the person says in declining a command is shown to the writer as theirs ({loop})", "\nUSER: use git clean instead\n" in asked[1]["content"] + "\n", asked)
    before = json.load(open(glob.glob(f"{c.scratch}/**/before-note-*.json", recursive=True)[0]))
    ok(f"and is in the record of the result ({loop})", [m["origin"]["said"] for m in before if m.get("origin", {}).get("said") and m["origin"]["by"] == "comide"] == [["use git clean instead"]]
        and all(m["role"] == ("user" if loop == "written" else "tool") for m in before if m.get("origin", {}).get("said") == ["use git clean instead"]), before)

BIG = [f"head -c 7000 /dev/zero | tr '\\0' {x}; echo; exit_with() {{ return $1; }}; exit_with {n}" for x, n in (("a", 0), ("b", 0), ("c", 3))]

@each
def replaced(ok, loop):
    c = Case("replaced-" + loop, loop, [done(loop)] + [runs(loop, *BIG), runs(loop, "echo two", size=LONG), note("Requests: THE NOTE."), runs(loop, "echo after > after.txt")] + ends(loop))
    c.run("--yes", lines=["fix a.py, not the tests", "continue"], env={"COMIDE_COMPACT_TOKENS": LIMIT})
    ok(f"a conversation too long is replaced by one note ({loop})", len(c.for_notes()) == 1 and "a note now stands in its place" in c.screen, c.screen)
    ok(f"nothing sent says whose words are whose ({loop})", '"origin"' not in json.dumps(c.sent), c.sent)
    ok(f"and the record does ({loop})", c.said("note") == [["fix a.py, not the tests", "continue"]], c.said())
    shown = c.for_notes()[0][1]["content"]
    ok(f"the writer is shown the lines typed as the person's, and no output as that ({loop})", re.findall(r"^USER: (.*)", shown, re.M) == ["fix a.py, not the tests", "continue"], shown)
    ok(f"and of the output the two ends ({loop})", len(shown) < 9000 and "characters cut" in shown and ("[exit code 3]" if loop == "written" else "RESULT: exit 3\n") in shown, (len(shown), shown))
    [after] = users(c.others()[3])
    ok(f"the work goes on from the note, with the request before the last one ({loop})", "THE NOTE" in after and "USER: fix a.py, not the tests" in after
        and after.endswith("as it was given to you: continue\n\nGo on with it.") and os.path.exists(f"{c.project}/after.txt"), after)
    where = re.search(r"in full is in (\S+\.txt): search it with grep", after)
    text = open(where[1]).read() if where else ""
    ok(f"the file the model is told of has the output whole ({loop})", all(x * 7000 in text for x in "abc") and "characters cut" not in text and "\nUSER: continue\n" in text, after)

@each
def compacted(ok, loop):
    c = Case("compacted-" + loop, loop, [runs(loop, "echo one")] + ends(loop) + [note("THE NOTE"), runs(loop, "echo after > after.txt")] + ends(loop))
    c.run("--yes", lines=["first of all", "/compact", "and then"])
    shown = c.for_notes()[0][1]["content"]
    ok(f"/compact shows the writer no output as the person's ({loop})", re.findall(r"^USER: (.*)", shown, re.M) == ["first of all"] and "RESULT: " in shown, shown)
    last = users(c.sent[-1])
    ok(f"and the work goes on after it ({loop})", "THE NOTE" in last[0] and last[0].endswith("USER: first of all") and last[1] == "and then" and os.path.exists(f"{c.project}/after.txt"), last)
    ok(f"its cost is counted ({loop})", round(c.kept()["cost"], 6) == 0.01, c.kept()["cost"])

def too_long(name, loop, *notes):
    """A request whose conversation gets too long before its third call, and then ends."""
    return Case(name, loop, [runs(loop, "echo one"), runs(loop, "echo two", size=LONG), *notes] + ends(loop)).run("-p", "fix a.py", "--yes", env={"COMIDE_COMPACT_TOKENS": LIMIT})

@case
def cut_once(ok):
    c = too_long("cut-once", "written", cut("PART OF A NOTE"), note("A SHORT NOTE"))
    first, second = c.for_notes()
    after = users(c.others()[2])[0]
    ok("a note cut off is asked for once more, shorter, and the second is used", "A SHORT NOTE" in after and "PART OF" not in after, after)
    ok("the second asking is the first with a line more, without the part that came", second[1]["content"].startswith(first[1]["content"] + "\n\nA first try") and "PART OF" not in second[1]["content"] and first[0] == second[0], second)
    ok("both are paid for", round(c.kept()["cost"], 6) == 0.02, c.kept()["cost"])

@each
def cut_twice(ok, loop):
    c = too_long("cut-twice-" + loop, loop, cut("PART ONE"), cut("PART TWO"))
    ok(f"a note cut off twice is not asked for a third time, and the person is told ({loop})", len(c.for_notes()) == 2 and "cut off at the length limit, twice" in c.screen, c.screen)
    after = c.others()[2]
    ok(f"the conversation stays as it was ({loop})", after[:len(c.others()[1])] == c.others()[1] and "PART" not in json.dumps(after) and "one call too many" not in c.screen, after)
    ok(f"and both are paid for ({loop})", round(c.kept()["cost"], 6) == 0.02, c.kept()["cost"])

@case
def compact_cut_twice(ok):
    c = Case("compact-cut-twice", "written", [runs("written", "echo one")] + ends("written") + [cut("PART ONE"), cut("PART TWO"), done("written")])
    c.run("--yes", lines=["fix a.py", "/compact", "go on"])
    ok("/compact with a note cut off twice leaves the conversation, and tells the person", len(c.for_notes()) == 2 and "cut off at the length limit, twice" in c.screen
        and users(c.sent[-1])[0] == "Task Description:\nfix a.py" and users(c.sent[-1])[-1] == "go on" and "PART" not in json.dumps(c.sent[-1]), c.screen)
    ok("and both are paid for (/compact)", round(c.kept()["cost"], 6) == 0.02, c.kept()["cost"])

@case
def then_fails(ok):
    for name, second, why, cost in (("refused", {"status": 400, "error": "no more today"}, "asking again failed: ", 0.01), ("empty", note("  "), "came back empty when asked for again", 0.02)):
        c = too_long("then-" + name, "written", cut("PART ONE"), second)
        ok(f"a second asking that is {name} leaves the conversation, and tells the person", len(c.for_notes()) == 2 and why in c.screen and c.others()[2][:4] == c.others()[1][:4], c.screen)
        ok(f"and what was answered is paid for ({name})", round(c.kept()["cost"], 6) == cost, c.kept()["cost"])

@case
def not_readable(ok):
    def after(name, *flags, first="echo one"):
        c = Case(name, "written", [runs("written", first), runs("written", "echo two", size=LONG), note("THE NOTE")] + ends("written"))
        c.run("-p", "fix a.py", "--yes", *flags, env={"COMIDE_COMPACT_TOKENS": LIMIT})
        return users(c.others()[2])[0]
    seen = after("only-looks", "--read-only")
    ok("with --read-only the model is not told of the file", "THE NOTE" in seen and "in full" not in seen, seen)
    seen = after("plans", "--plan")
    ok("in plan mode it is, and that commands wait for the plan", "THE NOTE" in seen and re.search(r"in full is in \S+\.txt\. Commands do not run in plan mode: once the plan is approved", seen), seen)
    seen = after("cannot-write", first="chmod 500 \"$TMPDIR\"/comide-*")
    ok("where it cannot be written the note is used, and the file is not spoken of", "THE NOTE" in seen and "in full" not in seen, seen)

@case
def from_before(ok):
    c = Case("from-before", "written", [runs("written", "echo one")] + ends("written")).run("-p", "fix a.py", "--yes")
    old = c.kept()
    for m in old["messages"]: m.pop("origin", None)
    json.dump(old, open(c.kept_file(), "w"))
    c.replies([note("THE NOTE"), done("written")])
    c.run("--yes", "--continue", lines=["/compact", "go on"])
    shown = c.for_notes()[0][1]["content"]
    ok("a conversation kept before this was recorded is replaced as well, shown whole", "USER: Task Description:\nfix a.py" in shown and "USER: $ echo one" in shown and "THE NOTE" in users(c.sent[-1])[0], c.sent)

def work(f):
    lines, bad = [], []
    def ok(what, good, seen):
        lines.append(("ok: " if good else "FAIL: ") + what)
        if not good: bad.append(what); lines.append("  " + str(seen)[-2500:].replace("\n", "\n  "))
    try: f(ok)
    except Exception as e: ok(getattr(f, "__name__", "a case") + " ran to its end", False, repr(e))
    return lines, len(bad)

with ThreadPoolExecutor(8) as pool: results = list(pool.map(work, cases))
for lines, _ in results: print("\n".join(lines)) if lines else None
sys.exit(1 if any(n for _, n in results) else 0)
EOF
