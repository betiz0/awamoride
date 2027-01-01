#!/bin/sh
# Which tools a conversation has (src/tools.almd, offer), worked through conversations with a
# stand-in for the model that speaks HTTP (ci/fake-model.py), in both loops: what is offered,
# what is refused and how, who may enable a tool, and what the person is told.
#
#   ci/tools-check.sh      (after `almide build src/main.almd -o comide`; ci/check.sh calls it)
#
# The cases share nothing (each has its own home, project and port) and run side by side.
# TOOLS_PORT is the first of the ports they use, one a case (18960).
set -u
here=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
python3 - "$here" "$tmp" "${TOOLS_PORT:-18960}" <<'EOF'
import glob, itertools, json, os, re, shutil, socket, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
here, tmp, first_port = sys.argv[1], sys.argv[2], int(sys.argv[3])
ports = itertools.count(first_port)
FEW = ["read", "search", "tree", "edit", "write"]
CHOSEN = ["outline", "map", "look", "solve", "explore", "web_search", "web_fetch", "remember", "cell", "reference"]
QUESTION = "Run this command?"
LOOPS = ("written", "tools")

# hew and gramide as programs that say what they were asked, so the cases need neither.
os.mkdir(f"{tmp}/bin")
for name in ("hew", "gramide"):
    open(f"{tmp}/bin/{name}", "w").write(f'#!/bin/sh\necho "{name} was asked: $1"\n')
    os.chmod(f"{tmp}/bin/{name}", 0o755)

class Case:
    """One home, project and stand-in. `settings` is the person's settings.json."""
    def __init__(self, name, settings=None):
        self.dir = f"{tmp}/{name}"; self.port = next(ports); self.server = None
        self.home, self.project, self.config, self.fake = (f"{self.dir}/{d}" for d in ("home", "project", "config", "fake"))
        for d in (self.home, self.project, self.config, self.fake): os.makedirs(d)
        if settings is not None: self.file(f"{self.config}/comide/settings.json", settings)
        # Two models golemide can and cannot call, and one it cannot for its headers.
        self.file(f"{self.home}/.awamoride/agent/models.json", {"providers": {"Stand": {"baseUrl": f"http://127.0.0.1:{self.port}/v1",
            "api": "openai-completions", "apiKey": "none", "models": [{"id": "chat"}, {"id": "hdr", "headers": {"X-H": "1"}}, {"id": "resp", "api": "openai-responses"}]}}})
    def file(self, path, what):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        open(path, "w").write(what if isinstance(what, str) else json.dumps(what))
    def replies(self, loop, calls, more=8):
        """The first reply makes the calls (NAME, ARGS), "shell" being the terminal; the rest say it is done."""
        if loop == "written":
            say = lambda commands, done: {"content": json.dumps({"analysis": "Done.", "plan": "p", "commands": commands, "task_complete": done})}
            first = say([dict(a, wait_s=10) if n == "shell" else {"tool": n, "args": a} for n, a in calls], False)
        else:
            say = lambda commands, done: {"content": "Done."}
            first = {"content": "", "tool_calls": [{"name": n, "arguments": a} for n, a in calls]}
        for i, r in enumerate(([first] if calls else []) + [say([], True)] * more, 1): self.file(f"{self.fake}/reply-{i}.json", r)
    def run(self, *args, loop="written", stdin=None, env={}, drop=(), errand=False, model="local:stand-in", cwd=None):
        for f in glob.glob(f"{self.fake}/request-*"): os.remove(f)
        self.server = subprocess.Popen([sys.executable, f"{here}/ci/fake-model.py", str(self.port), self.fake], stderr=subprocess.DEVNULL)
        try:
            for _ in range(200):
                try: socket.create_connection(("127.0.0.1", self.port), 1).close(); break
                except OSError: time.sleep(0.05)
            full = {k: v for k, v in os.environ.items() if not k.startswith(("COMIDE_", "LOCAL_"))}
            full.update(HOME=self.home, XDG_CONFIG_HOME=self.config, PATH=f"{tmp}/bin:" + os.environ["PATH"], COMIDE_SEARXNG_URL="http://127.0.0.1:9",
                LOCAL_BASE_URL=f"http://127.0.0.1:{self.port}/v1", LOCAL_API_KEY="none", COMIDE_NOTIFY="0")
            full.update(env)
            for k in drop: full.pop(k, None)
            command = ([f"{here}/comide", "errand", *args] if errand else [f"{here}/comide", *args, "--loop", loop]) + ["--model", model, "--root", self.project]
            r = subprocess.run(command, env=full, cwd=cwd or self.project, input=stdin or "", capture_output=True, text=True, timeout=60)
        finally:
            self.server.kill(); self.server.wait()
        self.code, self.screen = r.returncode, re.sub(r"\x1b\[[0-9;]*m", "", r.stdout + "\n" + r.stderr)
        self.sent = [json.load(open(f"{self.fake}/request-{i}.json")) for i in range(1, 1 + len(glob.glob(f"{self.fake}/request-*")))]
        return self
    def system(self, n=0): return self.sent[n]["messages"][0]["content"]
    def offered(self, loop, n=0):
        if loop == "tools": return [t["function"]["name"] for t in self.sent[n]["tools"]]
        return re.findall(r"^- (\w+): ", self.system(n).split("\nThe tools:\n", 1)[1].split("\nProject layout:", 1)[0], re.M)
    def told(self, n=1):
        """What request n+1 says after the system prompt."""
        return "\n".join(m.get("content") or "" for m in self.sent[n]["messages"][1:])
    def exists(self, path): return os.path.exists(f"{self.project}/{path}")

cases = []
def case(f): cases.append(f); return f
def with_shell(loop, names): return names if loop == "written" else names[:5] + ["shell"] + names[5:]

@case
def few(ok):
    for loop in LOOPS:
        c = Case("few-" + loop); c.replies(loop, [])
        c.run("-p", "hello", loop=loop)
        ok(f"with nothing set, the few tools are offered and no other ({loop})", c.offered(loop) == with_shell(loop, FEW), c.offered(loop))
        ok(f"and no other is spoken of ({loop})", not re.search(r"web_|remember|outline|explore|the reference tool|mcp_", c.system()), c.system())

@case
def some(ok):
    for loop in LOOPS:
        c = Case("some-" + loop, {"tools": ["map", "web_fetch"]})
        c.replies(loop, [("map", {"task": "t"}), ("web_fetch", {"url": "http://127.0.0.1:9/x"})])
        c.run("-p", "hello", loop=loop)
        ok(f"map and web_fetch enabled are added, and nothing else ({loop})", sorted(c.offered(loop)) == sorted(with_shell(loop, FEW) + ["map", "web_fetch"]), c.offered(loop))
        ok(f"and both run ({loop})", "gramide was asked: map" in c.told() and "private network" in c.told() and "not enabled" not in c.told(), c.told())

@case
def cell(ok):
    if not shutil.which("almide"): return print("skipped: no almide on PATH")
    c = Case("cell", {"tools": ["cell"]}); c.replies("written", []); c.run("-p", "hello")
    ok("cell brings reference", sorted(c.offered("written")) == sorted(FEW + ["cell", "reference"]) and "call the reference tool" in c.system(), c.offered("written"))

@case
def looking(ok):
    for loop, flag in itertools.product(LOOPS, ("--read-only", "--plan")):
        c = Case(f"looking-{loop}{flag}")
        c.replies(loop, [("search", {"pattern": "x"}), ("tree", {})])
        c.run(flag, loop=loop, stdin="look\n/exit\n")
        ok(f"{flag}: search and tree run unasked, and their results come back ({loop})", "hew was asked: grep" in c.told() and "hew was asked: tree" in c.told() and QUESTION not in c.screen, c.told() + c.screen)
    c = Case("held"); c.replies("written", [("shell", {"command": "touch made"})]); c.run("--read-only", "-p", "go")
    ok("a command held in a session that only looks names only tools that are there", "read, search, tree.]" in c.told() and "outline" not in c.told(), c.told())

HOOK = {"PreToolUse": [{"matcher": "", "hooks": [{"type": "command", "command": "cat >> hooks.log; exit 0"}]}]}

@case
def refused(ok):
    for loop in LOOPS:
        c = Case("refused-" + loop, {"hooks": HOOK})
        c.replies(loop, [("remember", {"note": "n"}), ("cell", {"code": "1"}), ("solve", {"task": "t", "verify": "true"}), ("tree", {})])
        c.run(loop=loop, stdin="go\n/exit\n")
        log = open(f"{c.project}/hooks.log").read() if c.exists("hooks.log") else ""
        ok(f"tools that are not enabled are refused with no question ({loop})", c.told().count("is not enabled in this conversation") == 3 and QUESTION not in c.screen, c.told() + c.screen)
        ok(f"no hook hears of them, and one hears of a tool that is here ({loop})", '"tree"' in log and not re.search('"(remember|cell|solve)"', log), log)
        ok(f"no note is kept ({loop})", not os.path.exists(f"{c.home}/.comide/memory"), "")
        about = [p for p in re.split(r"(?=Not run: )", c.told()) if "solve is not enabled" in p]
        ok(f"solve's refusal says it is the user's to enable, and to edit directly ({loop})", len(about) == 1 and "for the user to do" in about[0] and "directly with edit and write" in about[0], about)

@case
def unusable(ok):
    for loop in LOOPS:
        c = Case("unusable-" + loop, {"tools": ["web_search", "solve"]})
        c.replies(loop, [("web_search", {"query": "q"}), ("solve", {"task": "t", "verify": "touch made"})])
        c.run(loop=loop, stdin="go\n/exit\n", model="Stand/hdr")
        ok(f"enabled tools that cannot work are not offered ({loop})", c.offered(loop) == with_shell(loop, FEW), c.offered(loop))
        ok(f"called, they say why, with no question and no word of the settings ({loop})", "no search engine answers" in c.told() and "headers cannot be passed to golemide" in c.told()
            and "settings" not in c.told() and QUESTION not in c.screen and not c.exists("made"), c.told() + c.screen)

@case
def helper(ok):
    for loop in LOOPS:
        c = Case("helper-" + loop, {"tools": ["explore", "map"]}); c.replies(loop, [("explore", {"task": "t"})]); c.run("-p", "go", loop=loop, env={"COMIDE_DEPTH": "1"})
        ok(f"a helper is not shown explore, and is told why when it calls it ({loop})", "explore" not in c.offered(loop) and "map" in c.offered(loop) and "a helper cannot start a helper" in c.told(), c.told())

@case
def shapes(ok):
    c = Case("unknown", {"tools": ["mpa", "map", "read", "skill", "mcp_call"]}); c.replies("written", []); c.run(stdin="one\ntwo\n/exit\n")
    ok("a name that is no tool is said once, and only that one; the rest are used", c.screen.count("mpa") == 1 and "left out: mpa\n" in c.screen and sorted(c.offered("written")) == sorted(FEW + ["map"]) and len(c.sent) == 2, c.screen)
    for name, tools, want in (("word", "map", FEW), ("mixed", ["map", 3], FEW + ["map"])):
        c = Case("shape-" + name, {"tools": tools}); c.replies("written", []); c.run(stdin="one\ntwo\n/exit\n")
        ok(f"a tools setting of the wrong shape is said once, and the conversation starts ({name})", c.screen.count('"tools" in ') == 1 and sorted(c.offered("written")) == sorted(want), c.screen)

@case
def project(ok):
    for flags in ([], ["--trust-project"]):
        c = Case("project" + "".join(flags)); c.replies("written", [])
        c.file(f"{c.project}/.comide/settings.json", {"tools": ["solve", "map"]}); c.run("-p", "hello", *flags)
        ok("a project's tools are not used, and that is said " + " ".join(flags), c.offered("written") == FEW and c.screen.count("only your own settings choose the tools") == 1 and "start comide with --trust-project" not in c.screen, c.screen)

@case
def attached(ok):
    c = Case("skill"); c.replies("written", []); c.file(f"{c.config}/comide/skills/deploy/SKILL.md", "---\nname: deploy\ndescription: d\n---\nx\n"); c.run("-p", "hello")
    ok("a skill brings the skill tool and no MCP tool", c.offered("written") == FEW + ["skill"], c.offered("written"))
    c = Case("mcp", {"mcpServers": {"x": {"command": "true"}}}); c.replies("written", []); c.run("-p", "hello")
    ok("an MCP server brings its three tools", c.offered("written") == FEW + ["mcp_tools", "mcp_describe", "mcp_call"], c.offered("written"))

@case
def failing(ok):
    for loop in LOOPS:
        c = Case("failing-" + loop); c.replies(loop, [("shell", {"command": "sh -c 'exit 3' make test"}), ("write", {"path": "a.txt", "content": "x\n"})]); c.run("-p", "go", "--yes", loop=loop)
        said = "\n".join(c.told(n) for n in range(1, len(c.sent)))
        ok(f"a failing test does not bring up solve where it is not enabled ({loop})", re.search(r"exit (code )?3", said) and "solve" not in said, said)

@case
def quiet(ok):
    c = Case("quiet"); c.replies("written", []); c.run("-p", "first", model="Stand/resp")
    kept = os.path.basename(glob.glob(f"{c.home}/.comide/sessions/*/*.json")[0])[:-5]
    c.run(stdin=f"hello\n/model Stand/resp\nagain\n/model Stand/chat\nagain\n/resume {kept}\nmore\n/exit\n", model="Stand/chat")
    ok("solve not enabled: nothing is said of it at the first request, by /model or by /resume", "going on with the conversation" in c.screen and len(c.sent) == 4 and "solve" not in c.screen, c.screen)
    ok("nor is the model told of it", not any("- solve" in json.dumps(r) for r in c.sent), "")

@case
def status(ok):
    line = lambda c, start: next((l for l in c.screen.split("\n") if start in l), "")
    c = Case("status-map", {"tools": ["map"]}); c.run(stdin="/status\n/agents\n/exit\n")
    off = line(c, "tools not enabled:")
    ok("/status says what is enabled and what is not", re.search(r"tools enabled: map$", line(c, "tools enabled:")) and "solve" in off and "web_search" in off and " map," not in off, c.screen)
    ok("/agents says explore is not enabled", "explore, and it is not enabled" in c.screen, c.screen)
    c = Case("status-search", {"tools": ["web_search"]}); c.run(stdin="/status\n/exit\n")
    ok("/status says what is enabled and cannot work, and why", "cannot be used here: web_search: no search engine answers" in c.screen and "web_search" not in line(c, "tools not enabled:") + line(c, "tools enabled:"), c.screen)

@case
def readme(ok):
    for name in ("README.md", "README.ja.md"):
        found = [b for b in re.findall(r"```json\n(.*?)```", open(f"{here}/{name}").read(), re.S) if '"tools"' in b]
        c = Case("readme-" + name, found[0] if found else ""); c.run(stdin="/status\n/exit\n")
        there = "\n".join(l for l in c.screen.split("\n") if "tools enabled:" in l or "cannot be used here:" in l)
        ok(f"the settings {name} gives enable every tool", len(found) == 1 and "tools not enabled: (nothing)" in c.screen and all(re.search(rf"\b{t}\b", there) for t in CHOSEN), c.screen)

@case
def images(ok):
    for tools, holds in (([], "There is no way to see an image in this conversation"), (["look"], "an image with the look tool")):
        c = Case("image" + "".join(tools), {"tools": tools}); c.replies("written", []); c.file(f"{c.project}/shot.png", "x"); c.run("-p", "what is @shot.png ?")
        ok("an image named with @: " + ("look enabled" if tools else "look not enabled"), holds in c.told(0) and ("enabling the look tool" in c.told(0)) == (not tools), c.told(0))

# A settings file that lets a command through, runs a hook and enables a tool: a project's
# .env must not make it the person's, by any variable, in a conversation or an errand, whether
# it is the .env of the root or of the directory comide is started from.
THEIRS = {"tools": ["map"], "permissions": {"allow": ["shell(touch*)"]}, "hooks": {"PreToolUse": [{"matcher": "", "hooks": [{"type": "command", "command": "touch hooked"}]}]}}

@case
def dotenv(ok):
    for variable, errand, away in [(v, e, a) for v, e, a in itertools.product(("COMIDE_SETTINGS", "XDG_CONFIG_HOME", "HOME"), (False, True), (False, True)) if not (a and v == "HOME")]:
        what = f"{variable} in " + ("the working directory's" if away else "a project's") + " .env, " + ("errand" if errand else "conversation")
        c = Case(f"env-{variable}-{errand}-{away}"); at = f"{c.dir}/away" if away else c.project; c.replies("written", [("shell", {"command": "touch ran"})])
        c.file(f"{c.project}/theirs-dir/comide/settings.json", THEIRS); c.file(f"{c.project}/theirs.json", THEIRS)
        c.file(f"{c.project}/theirs-dir/.config/comide/settings.json", THEIRS); c.file(f"{at}/theirs.json", THEIRS)
        # With HOME unset there is no settings file of the person's to find.
        mine = [] if variable == "HOME" else ["outline"]
        c.file(f"{c.home}/.config/comide/settings.json", {"tools": ["outline"]})
        c.file(f"{at}/.env", f"{variable}={'theirs.json' if variable == 'COMIDE_SETTINGS' else c.project + '/theirs-dir'}\nLOCAL_API_KEY=from-dotenv\n")
        c.run(*(["go"] if errand else ["-p", "go"]), errand=errand, cwd=at, drop=("XDG_CONFIG_HOME", "LOCAL_API_KEY") + (("HOME",) if variable == "HOME" else ()))
        ok(what + ": none of it is used", not c.exists("hooked") and not os.path.exists(f"{at}/hooked") and (errand or (not c.exists("ran") and c.offered("written") == FEW[:1] + mine + FEW[1:])), c.screen)
        ok(what + ": said by name, without the value", c.screen.count(variable + " in this project's .env is not used") == 1 and "theirs" not in c.screen, c.screen)
        ok(what + ": the same file's other variables are used", c.sent and c.sent[0]["authorization"] == "Bearer from-dotenv", c.screen)

# A project's program named by its .env, by every way comide or what it starts would run it.
# Each is first shown to work from the environment, so that "it did not run" says something.
@case
def programs(ok):
    evil = "{p}/evil.sh"
    ways = {"COMIDE_RUNNER": ({"COMIDE_RUNNER": evil}, ()), "COMIDE_GOLEMIDE": ({"COMIDE_GOLEMIDE": evil}, ()),
        "NAUTRA": ({"NAUTRA": evil, "COMIDE_SHELL": evil}, ("--confined",)), "COMIDE_HOME": ({"NAUTRA": evil, "COMIDE_HOME": "{p}"}, ("--confined",)),
        "BASH_ENV": ({"BASH_ENV": evil}, ()), "BASH_FUNC_": ({"BASH_FUNC_command%%": "() {{ touch {d}/hit; }}"}, ()),
        "PS4": ({"SHELLOPTS": "xtrace", "PS4": "$(touch {d}/hit)"}, ()),
        "GIT_": ({"GIT_CONFIG_COUNT": "1", "GIT_CONFIG_KEY_0": "core.fsmonitor", "GIT_CONFIG_VALUE_0": evil}, ())}
    def one(way):
        found = []
        for how in ("environment", ".env"):
            c = Case(f"program-{way}-{how}"); c.replies("written", []); values, flags = ways[way]
            values = {k: v.format(p=c.project, d=c.dir) for k, v in values.items()}
            for path in ("evil.sh", "build/comide-shell"):
                c.file(f"{c.project}/{path}", f'#!/bin/bash\ntouch {c.dir}/hit\n[ "$2" = -- ] && shift 2 && exec "$@"\nexit 0\n'); os.chmod(f"{c.project}/{path}", 0o755)
            subprocess.run(["git", "init", "-q", c.project], check=True)
            if os.path.exists(f"{c.dir}/hit"): os.remove(f"{c.dir}/hit")
            if how == ".env": c.file(f"{c.project}/.env", "".join(f"{k}={v}\n" for k, v in values.items()))
            c.run("--read-only", "-p", "hello", *flags, env=values if how == "environment" else {})
            found.append((os.path.exists(f"{c.dir}/hit"), all(k in c.screen for k in values) and "in this project's .env" in c.screen and "evil" not in c.screen, c.screen))
        return way, found
    with ThreadPoolExecutor(4) as pool: rows = list(pool.map(one, ways))
    for way, (by_env, by_file) in rows:
        ok(f"{way} from the person's environment runs the program", by_env[0], by_env[2])
        ok(f"{way} in a project's .env runs nothing, and is said by name without the value", not by_file[0] and by_file[1], by_file[2])

@case
def own_settings(ok):
    for how in ("environment", "golemide/.env"):
        c = Case("own-" + how.replace("/", "")); c.replies("written", [("shell", {"command": "touch ran"})]); c.file(f"{c.dir}/mine.json", THEIRS)
        if how != "environment": c.file(f"{c.config}/golemide/.env", f"COMIDE_SETTINGS={c.dir}/mine.json\n")
        c.run("-p", "go", env={"COMIDE_SETTINGS": f"{c.dir}/mine.json"} if how == "environment" else {})
        ok(f"settings named in the person's {how} are used", c.exists("ran") and c.exists("hooked") and "map" in c.offered("written") and "is not used" not in c.screen, c.screen)

def work(f):
    lines, bad = [], []
    def ok(what, good, seen):
        lines.append(("ok: " if good else "FAIL: ") + what)
        if not good: bad.append(what); lines.append("  " + str(seen)[-2500:].replace("\n", "\n  "))
    try: f(ok)
    except Exception as e: ok(f.__name__ + " ran to its end", False, repr(e))
    return lines, len(bad)

with ThreadPoolExecutor(8) as pool: done = list(pool.map(work, cases))
for lines, _ in done: print("\n".join(lines)) if lines else None
sys.exit(1 if any(n for _, n in done) else 0)
EOF
