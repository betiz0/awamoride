#!/bin/sh
# The cell tool (src/cell.almd) worked through a conversation with a stand-in for the model:
# each reply holds one cell, and what comide answered it is in the next request.
#
#   ci/cells-check.sh      (after `almide build src/main.almd -o comide`; ci/check.sh calls it)
set -u
here=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/fake" "$tmp/p" "$tmp/home"
# A project whose own source does not compile: a cell is not a part of it.
printf '[package]\nname = "p"\nversion = "0.1.0"\nedition = "2026"\n' > "$tmp/p/almide.toml"
# The person has enabled the tool.
printf '{ "tools": ["cell"] }' > "$tmp/settings.json"
mkdir "$tmp/p/src"; echo 'fn broken( = ' > "$tmp/p/src/main.almd"
python3 - "$here" "$tmp" <<'EOF'
import json, os, subprocess, sys
here, tmp = sys.argv[1:]
RUN = 'process.exec("sh", ["-c", "%s"])!'
# (what is checked, the cell, what its answer holds, what it does not)
cells = [
  ("a program is run and its answer kept", 'import process\nlet r: String = string.trim(' + RUN % "echo x >> ran; wc -l < ran" + ')\nlet own = 1', ["[kept: r: String]", "own"], []),
  ("a kept value is read twice and its program not run again", '"${r}-${r}"', ["1-1"], []),
  ("types, functions and lists are kept", 'type P: Codec = {\n  name: String,\n  at: Option[Int],\n}\nfn older(p: P) -> P = { ...p, at: option.map(p.at, (n) => n + 1) }\nlet ps: List[P] = [P { name: "a\\"$", at: some(1) }, P { name: "あ", at: none }]\nvar n: Int = 1', ["kept: ps: List[P], n: Int"], []),
  ("and used later, a var written again", 'n = n + list.len(ps)\nlist.map(ps, older)', ['Some(2)|some(2)', "あ", "kept: n: Int"], ["not kept"]),
  ("with the value it was given", 'n', ["3"], []),
  ("an error is told by the cell's line, and nothing before it runs", 'let _a = ' + RUN % "echo x >> ran" + '\n\nlet b: Int = "s"', ["line 3:", "E001", "refused"], []),
  ("a cell that fails while it runs keeps nothing", 'let lost: Int = 5\nprintln("before")\nlist.get([1], 9)!', ["before", "nothing of it is kept"], ["[kept"]),
  ("so its name is not known", 'lost', ["E003"], []),
  ("a type that cannot be written down is said, and the cell runs", 'let m: Map[String, Int] = map.from_list([("a", 1)])\nmap.len(m)', ["1", "not kept: m"], ["refused"]),
  ("a last expression with no text is run once", 'println(string.trim(' + RUN % "echo x >> ran; wc -l < ran" + '))', ["2"], ["E089"]),
  ("a function is replaced by its name", 'fn older(p: P) -> P = p\nlist.map(ps, older)', ["ome(1)"], ["ome(2)"]),
  ("a text over several lines is one statement", 'let t: String = """\nfn no() -> Int = 1\n"""\nstring.contains(t, "fn no")', ["true"], []),
  ("with no code, what is kept is listed", '', ["let r: String", "var n: Int", "fn older"], ["lost"]),
]
def say(commands, done=False):
    return {"content": json.dumps({"analysis": "a", "plan": "p", "commands": commands, "task_complete": done})}
replies = [say([{"tool": "cell", "args": {"code": c[1]}}]) for c in cells]
replies += [say([{"tool": "cell", "args": {"code": "r", "reset": True}}]), say([], True), say([], True)]
for i, r in enumerate(replies, 1):
    json.dump(r, open(f"{tmp}/fake/reply-{i}.json", "w"))
def run(*more, fake=f"{tmp}/fake"):
    env = dict(os.environ, HOME=f"{tmp}/home", XDG_CONFIG_HOME=f"{tmp}/config", COMIDE_FAKE=fake, COMIDE_SETTINGS=f"{tmp}/settings.json", LOCAL_BASE_URL="http://127.0.0.1:9/v1", LOCAL_API_KEY="none", COMIDE_SEARXNG_URL="http://127.0.0.1:9")
    return subprocess.run([f"{here}/comide", "-p", "go", "--root", f"{tmp}/p", "--model", "local:stand-in", *more], env=env, capture_output=True, text=True)
def answer(n, fake=f"{tmp}/fake"):
    return json.load(open(f"{fake}/request-{n + 1}.json"))["messages"][-1]["content"].split("\n", 1)[-1]
bad = 0
def told(what, ok, text):
    global bad
    print(("ok: " if ok else "FAIL: ") + what)
    if not ok: bad += 1; print("  " + text[:1500].replace("\n", "\n  "))
r = run("--yes")
told("the conversation ends well", r.returncode == 0, r.stdout + r.stderr)
for i, (what, code, holds, lacks) in enumerate(cells, 1):
    # What the model is shown starts with its own order; the answer is under it.
    try: a = answer(i)
    except Exception as e: a = repr(e)
    told(what, all(any(x in a for x in h.split("|")) for h in holds) and not any(x in a for x in lacks), a)
told("reset forgets what was kept", "E003" in answer(len(cells) + 1), answer(len(cells) + 1))
ran = open(f"{tmp}/p/ran").read().count("x")
told("each program was started once", ran == 2, f"{ran} times")
# Without leave to run commands, and in a session that only looks, a cell does not run.
for flags, says in ((), "--yes"), (("--read-only", "--yes"), "only looks"):
    fake = f"{tmp}/fake{len(flags)}"; os.mkdir(fake)
    for i, x in enumerate([say([{"tool": "cell", "args": {"code": 'import process\n' + RUN % "echo x >> no"}}]), say([], True), say([], True)], 1):
        json.dump(x, open(f"{fake}/reply-{i}.json", "w"))
    run(*flags, fake=fake)
    told("a cell is held as a command is: " + (" ".join(flags) or "no --yes"), says in answer(1, fake) and not os.path.exists(f"{tmp}/p/no"), answer(1, fake))
sys.exit(1 if bad else 0)
EOF
