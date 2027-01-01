#!/bin/sh
# comide's errand (`comide errand`) checked end to end. No model is called: the model is stood
# in for by replies written by hand (talk.almd, COMIDE_FAKE), and under nautra by
# ci/fake-model.py. The part under nautra is skipped where there is no nautra.
#
#   ci/check.sh
set -u

here=$(cd "$(dirname "$0")/.." && pwd)
cd "$here" || exit 1
fails=0
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
# The person's own settings and keys are not part of what is checked.
export XDG_CONFIG_HOME="$tmp/config"
# No OpenSpec CLI for the cases below: a project with no openspec/ would otherwise be asked
# about initialising it, and the keys the terminal cases type would go to that menu. The
# OpenSpec cases put a fake of their own first on PATH.
mkdir -p "$tmp/no-openspec"
printf '#!/bin/sh\nexit 127\n' > "$tmp/no-openspec/openspec"
chmod +x "$tmp/no-openspec/openspec"
PATH="$tmp/no-openspec:$PATH"
export PATH

say()  { printf '%s\n' "$*"; }
bad()  { say "FAIL: $*"; fails=$((fails + 1)); }
good() { say "ok: $*"; }
same() { # same WHAT EXPECTED ACTUAL
  if [ "$2" = "$3" ]; then say "ok: $1"; else bad "$1"; say "  expected: $2"; say "  actual:   $3"; fi
}
has()  { # has WHAT NEEDLE FILE
  if grep -q -- "$2" "$3" 2>/dev/null; then say "ok: $1"; else bad "$1"; say "  no '$2' in $3"; fi
}
# Why the last request of a conversation ended, as its record says (sessions.almd). NAME is
# the project's directory; the records are in $tmp/home.
ended() { # ended NAME
  python3 - "$tmp/home" "$1" <<'EOF'
import glob, json, sys
files = sorted(glob.glob(f"{sys.argv[1]}/.comide/sessions/*%2F{sys.argv[2]}/*.json"))
print(json.load(open(files[-1])).get("ended", "(not kept)") if files else "(no record)")
EOF
}
# The same through a conversation of several requests: each new value of "ended" as it is
# written, a line each, until the file OUT.stop is there (or for a minute).
ended_all() { # ended_all NAME OUT
  python3 - "$tmp/home" "$1" "$2" <<'EOF'
import glob, json, os, sys, time
home, name, out = sys.argv[1:]
seen, t0 = [], time.time()
while time.time() - t0 < 60:
    last = os.path.exists(out + ".stop")
    for f in glob.glob(f"{home}/.comide/sessions/*%2F{name}/*.json"):
        try:
            now = json.load(open(f)).get("ended", "(not kept)")
        except (OSError, ValueError):
            continue
        if not seen or seen[-1] != now:
            seen.append(now)
            open(out, "a").write(now + "\n")
    if last:
        break
    time.sleep(0.05)
EOF
}

# The person's settings for the cases that use a tool a conversation does not have unless it
# is enabled (tools.almd): all of them.
printf '%s\n' '{ "tools": ["outline", "map", "look", "solve", "explore", "web_search", "web_fetch", "remember", "cell", "reference"] }' > "$tmp/all-tools.json"

almide=${ALMIDE:-almide}
say "== almide test"
"$almide" test > "$tmp/test.out" 2>&1 || { bad "almide test"; tail -20 "$tmp/test.out"; }
say "== almide build"
"$almide" build src/main.almd -o comide > "$tmp/build.out" 2>&1 || { bad "almide build"; tail -20 "$tmp/build.out"; say "$fails failed"; exit 1; }
[ -x ./comide ] || { bad "no ./comide after the build"; say "$fails failed"; exit 1; }

say "== a task worked end to end, against a stand-in for the model"
# Six replies written by hand (talk.almd, COMIDE_FAKE): a command that changes directory
# and exports a variable; one that reads both back; one that outlasts its wait; a wait for
# that job; then "done" twice, the second after comide has asked.
mkdir -p "$tmp/fake" "$tmp/root/sub" "$tmp/log"
python3 - "$tmp/fake" <<'EOF'
import json, sys
def call(**a):
    return {"calls": [{"id": "", "name": "shell", "arguments": json.dumps(dict(analysis="a", plan="p", **a))}], "reasoning": "thought"}
replies = [call(command="cd sub && export FOO=bar && echo one"),
           call(command="pwd; echo $FOO"),
           call(command="echo early; sleep 3; echo late", wait_s=1),
           call(job=3, wait_s=20),
           {"content": "All done."},
           {"content": "Yes, done."}]
for i, r in enumerate(replies, 1):
    json.dump(r, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
COMIDE_FAKE="$tmp/fake" COMIDE_LOG_DIR="$tmp/log" ./comide errand "do the thing" --ask tool --root "$tmp/root" > "$tmp/run.out" 2> "$tmp/run.err"
same "exit 0" "0" "$?"
same "the last answer is what it prints" "Yes, done." "$(cat "$tmp/run.out")"
python3 - "$tmp/fake" > "$tmp/sent.out" <<'EOF'
import json, sys
r = json.load(open(sys.argv[1] + "/request-6.json"))
tools = [m["content"] for m in r["messages"] if m["role"] == "tool"]
users = [m["content"] for m in r["messages"] if m["role"] == "user"]
acts = [m for m in r["messages"] if m["role"] == "assistant" and m.get("tool_calls")]
print("effort", repr(r["effort"]))
print("max_tokens", r["max_tokens"])
print("tools", [t["function"]["name"] for t in r["tools"]])
print("cwd kept", tools[1].splitlines()[0].endswith("/root/sub"))
print("variable kept", tools[1].splitlines()[1])
print("outlasted", tools[2].splitlines()[0], "|", "still running after 1 s, as job 3" in tools[2])
print("waited for", " ".join(tools[3].splitlines()))
print("reasoning back", all(m.get("reasoning_content") == "thought" for m in acts))
print("asked once", sum(1 for u in users if u.startswith("Are you sure")))
EOF
has "no reasoning effort is sent" "^effort ''$" "$tmp/sent.out"
has "the output limit is large" "^max_tokens 65536$" "$tmp/sent.out"
has "one tool" "^tools \['shell'\]$" "$tmp/sent.out"
has "the directory a command changed to is the next command's" "^cwd kept True$" "$tmp/sent.out"
has "and so is the variable it exported" "^variable kept bar$" "$tmp/sent.out"
has "a command that outlasts its wait gives what it has printed and keeps running" "^outlasted early | True$" "$tmp/sent.out"
has "and can be waited for, to the end" "^waited for early late \[exit code 0\]$" "$tmp/sent.out"
has "what the model reasoned goes back with each reply" "^reasoning back True$" "$tmp/sent.out"
has "it is asked once whether the task is complete" "^asked once 1$" "$tmp/sent.out"
same "the cost is written as the run goes" "\$0.060000" "$(cat "$tmp/log/cost.txt")"

say "== a reply cut off is not an answer, and a command left running is ended"
rm -rf "$tmp/fake" "$tmp/log"; mkdir -p "$tmp/fake" "$tmp/log"
python3 - "$tmp/fake" "$tmp/alive" <<'EOF'
import json, sys
d, alive = sys.argv[1], sys.argv[2]
replies = [{"content": "I was thinking and", "finish": "length"},
           {"calls": [{"id": "c1", "name": "shell", "arguments": json.dumps({"analysis": "a", "plan": "p", "command": f"while :; do date > {alive}; sleep 1; done", "wait_s": 1})}]},
           {"content": "Done."}, {"content": "Done."}]
for i, r in enumerate(replies, 1):
    json.dump(r, open(f"{d}/reply-{i}.json", "w"))
EOF
COMIDE_FAKE="$tmp/fake" ./comide errand "loop" --ask tool --root "$tmp/root" > "$tmp/run2.out" 2> "$tmp/run2.err"
same "exit 0" "0" "$?"
has "the model is told its reply was cut off, and goes on" "reached the output limit" "$tmp/run2.err"
before=$(cat "$tmp/alive" 2>/dev/null); sleep 3; after=$(cat "$tmp/alive" 2>/dev/null)
same "nothing it started is still running after the run" "$before" "$after"

say "== the same, with the model asked in writing (the default)"
# Seven replies: two commands in one reply, the second reading back what the first left;
# one that outlasts its wait, and a wait for it; a reply that is not JSON; "complete",
# which is asked about; and "complete" again.
rm -rf "$tmp/fake" "$tmp/log"; mkdir -p "$tmp/fake" "$tmp/log"
python3 - "$tmp/fake" <<'EOF'
import json, sys
def say(commands, done=False, **more):
    return {"content": json.dumps({"analysis": "what I see", "plan": "what I will do", "commands": commands, "task_complete": done}), "reasoning": "thought", **more}
replies = [say([{"command": "cd sub && export FOO=bar && echo one", "wait_s": 5}, {"command": "pwd; echo $FOO"}]),
           say([{"command": "echo early; sleep 3; echo late", "wait_s": 1}]),
           say([{"job": 3, "wait_s": 20}]),
           {"content": "I think the next step is to look around."},
           say([], done=True),
           say([{"command": "echo last look"}], done=True)]
for i, r in enumerate(replies, 1):
    json.dump(r, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
COMIDE_FAKE="$tmp/fake" COMIDE_LOG_DIR="$tmp/log" ./comide errand "do the thing" --root "$tmp/root" > "$tmp/run3.out" 2> "$tmp/run3.err"
same "exit 0" "0" "$?"
python3 - "$tmp/fake" "$tmp/log" > "$tmp/sent3.out" <<'EOF'
import json, sys
r = json.load(open(sys.argv[1] + "/request-6.json"))
users = [m["content"] for m in r["messages"] if m["role"] == "user"]
print("tools", len(r["tools"]))
print("effort", repr(r["effort"]))
print("task first", users[0].startswith("Task Description:"))
print("both ran", "$ cd sub && export FOO=bar && echo one" in users[1] and "$ pwd; echo $FOO" in users[1])
print("state kept", "/root/sub\nbar\n[exit code 0]" in users[1])
print("outlasted", "still running after 1 s, as job 3" in users[2])
print("waited for", users[3].replace("\n", " "))
print("unread said back", users[4].startswith("Previous response had parsing errors") and "None of its commands were run" in users[4])
print("asked once", sum(1 for u in users if "Are you sure you want to mark the task as complete" in u))
print("reasoning back", all(m.get("reasoning_content") == "thought" for m in r["messages"] if m["role"] == "assistant" and m["content"].startswith("{")))
t = json.load(open(sys.argv[2] + "/trajectory.json"))
print("record", len(t["steps"]), t["steps"][0]["reasoning_chars"], t["steps"][0]["content_chars"] > 50)
print("transcript", len(json.load(open(sys.argv[2] + "/transcript.json"))) >= 12)
EOF
has "no tool is sent" "^tools 0$" "$tmp/sent3.out"
has "no reasoning effort is sent" "^effort ''$" "$tmp/sent3.out"
has "the task is the first thing said" "^task first True$" "$tmp/sent3.out"
has "the commands of one reply run in order and are shown with their output" "^both ran True$" "$tmp/sent3.out"
has "the terminal's state carries from one command to the next" "^state kept True$" "$tmp/sent3.out"
has "a command that outlasts its wait keeps running" "^outlasted True$" "$tmp/sent3.out"
has "and can be waited for" "^waited for (job 3) early late \[exit code 0\]$" "$tmp/sent3.out"
has "a reply that is not JSON runs nothing and is said back" "^unread said back True$" "$tmp/sent3.out"
has "complete is asked about once, and complete again ends it" "^asked once 1$" "$tmp/sent3.out"
has "what the model reasoned goes back with each reply" "^reasoning back True$" "$tmp/sent3.out"
has "every step records how much was reasoned and written" "^record 6 7 True$" "$tmp/sent3.out"
has "the conversation is on disk after every step" "^transcript True$" "$tmp/sent3.out"
has "the commands of the last reply are run before it ends" "last look" "$tmp/run3.err"

say "== the survey and the task shown again, when asked for"
rm -rf "$tmp/fake" "$tmp/log"; mkdir -p "$tmp/fake" "$tmp/log"
python3 - "$tmp/fake" <<'EOF'
import json, sys
def say(commands, done=False):
    return {"content": json.dumps({"analysis": "a", "plan": "p", "commands": commands, "task_complete": done})}
for i, r in enumerate([say([{"command": "echo hi"}]), say([], done=True), say([], done=True)], 1):
    json.dump(r, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
COMIDE_SURVEY=1 COMIDE_RECALL=1 COMIDE_FAKE="$tmp/fake" ./comide errand "write the unusual thing to /app/out.txt" --root "$tmp/root" > "$tmp/run4.out" 2> "$tmp/run4.err"
same "exit 0" "0" "$?"
python3 - "$tmp/fake" "$tmp/root" > "$tmp/sent4.out" <<'EOF'
import json, sys
first = json.load(open(sys.argv[1] + "/request-1.json"))["messages"][1]["content"]
last = [m["content"] for m in json.load(open(sys.argv[1] + "/request-3.json"))["messages"] if m["role"] == "user"][-1]
print("survey", "[Environment Snapshot" in first and ("working directory: " + sys.argv[2]) in first and "sub" in first)
print("no trailer", "[exit code" not in first)
print("task first", first.startswith("Task Description:\nwrite the unusual thing"))
print("recall", "original task again:\n\nwrite the unusual thing to /app/out.txt" in last and "task_complete" in last)
EOF
has "what the terminal is like is shown with the task, before the first reply" "^survey True$" "$tmp/sent4.out"
has "without the terminal's own last line" "^no trailer True$" "$tmp/sent4.out"
has "the task still comes first" "^task first True$" "$tmp/sent4.out"
has "asked whether it is done, the model is shown the task again" "^recall True$" "$tmp/sent4.out"
rm -rf "$tmp/fake"; mkdir -p "$tmp/fake"
python3 -c "
import json
json.dump({'content': json.dumps({'analysis':'a','plan':'p','commands':[],'task_complete':True})}, open('$tmp/fake/reply-1.json','w'))"
COMIDE_FAKE="$tmp/fake" ./comide errand "plain" --root "$tmp/root" > /dev/null 2>&1
if grep -q "Environment Snapshot" "$tmp/fake/request-1.json"; then bad "neither is on unless asked for"; else say "ok: neither is on unless asked for"; fi

say "== what the model reasoned is not sent back, when asked not to"
rm -rf "$tmp/fake"; mkdir -p "$tmp/fake"
python3 - "$tmp/fake" <<'EOF'
import json, sys
def say(commands, done=False):
    return {"content": json.dumps({"analysis": "a", "plan": "p", "commands": commands, "task_complete": done}), "reasoning": "a long thought"}
for i, r in enumerate([say([{"command": "echo hi"}]), say([], done=True), say([], done=True)], 1):
    json.dump(r, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
COMIDE_REASONING_BACK=0 COMIDE_FAKE="$tmp/fake" COMIDE_LOG_DIR="$tmp/log" ./comide errand "plain" --root "$tmp/root" > /dev/null 2>&1
if grep -q "a long thought" "$tmp/fake/request-3.json"; then bad "the reasoning went back"; else say "ok: no earlier reasoning is in what is sent"; fi
same "how much it reasoned is still recorded" "14" "$(python3 -c "import json; print(json.load(open('$tmp/log/trajectory.json'))['steps'][0]['reasoning_chars'])")"

say "== said complete, the work is checked in a new conversation, when asked for"
rm -rf "$tmp/fake" "$tmp/log"; mkdir -p "$tmp/fake" "$tmp/log"
python3 - "$tmp/fake" <<'EOF'
import json, sys
def say(commands, done=False):
    return {"content": json.dumps({"analysis": "a", "plan": "p", "commands": commands, "task_complete": done})}
replies = [say([{"command": "echo first work"}]), say([], done=True), say([], done=True),
           say([{"command": "echo looked again"}]), say([], done=True), say([], done=True)]
for i, r in enumerate(replies, 1):
    json.dump(r, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
COMIDE_CHECK=1 COMIDE_FAKE="$tmp/fake" COMIDE_LOG_DIR="$tmp/log" ./comide errand "write the unusual thing to /app/out.txt" --root "$tmp/root" > /dev/null 2> "$tmp/run5.err"
same "exit 0" "0" "$?"

# A reply that cannot be read is asked for again; the very same reply a second time ends
# it, without a third, fourth and fifth asking.
mkdir -p "$tmp/fake-same" "$tmp/log-same"
for i in 1 2 3 4 5; do printf '%s' '{"content": "I will look around first."}' > "$tmp/fake-same/reply-$i.json"; done
COMIDE_FAKE="$tmp/fake-same" COMIDE_LOG_DIR="$tmp/log-same" ./comide errand "do the thing" --root "$tmp/root" > /dev/null 2> "$tmp/run-same.err"
same "the same unreadable reply twice ends the run" "4" "$?"
same "and it was asked for twice, not five times" "2" "$(ls "$tmp/fake-same" | grep -c '^request-')"
same "and why is said" "1" "$(grep -c 'the same reply came back, word for word' "$tmp/run-same.err")"
python3 - "$tmp/fake" "$tmp/log" > "$tmp/sent5.out" <<'EOF'
import json, sys
m = json.load(open(sys.argv[1] + "/request-4.json"))["messages"]
print("fresh", len(m) == 2 and "first work" not in json.dumps(m))
print("task", m[1]["content"].startswith("Task Description:\nwrite the unusual thing to /app/out.txt\n\n[Review]"))
last = json.load(open(sys.argv[1] + "/request-6.json"))["messages"]
print("asked again", "Are you sure" in last[-1]["content"])
print("steps", len(json.load(open(sys.argv[2] + "/trajectory.json"))["steps"]))
print("kept", "first work" in open(sys.argv[2] + "/transcript-work.json").read())
print("mark", open(sys.argv[2] + "/check.txt").read().strip())
EOF
has "the one who checks starts with the task alone" "^fresh True$" "$tmp/sent5.out"
has "and the note that the report is not evidence" "^task True$" "$tmp/sent5.out"
has "its complete is asked about once, as the first one's was" "^asked again True$" "$tmp/sent5.out"
has "every step of both is in the record" "^steps 6$" "$tmp/sent5.out"
has "the first conversation is kept" "^kept True$" "$tmp/sent5.out"
has "where the check began is written down" "^mark the check began after step 3$" "$tmp/sent5.out"
has "its commands are run" "looked again" "$tmp/run5.err"
[ ! -f "$tmp/fake/request-7.json" ] && say "ok: it is checked once, not again and again" || bad "a seventh call was made"

say "== the settings are heard before and after every command of an errand"
# A deny rule, an ask rule, a hook that stops one command and a hook that objects to what
# another printed. Three replies: the five commands, then "complete" twice.
rm -rf "$tmp/fake" "$tmp/gate"; mkdir -p "$tmp/fake" "$tmp/gate"
cat > "$tmp/settings.json" <<EOF
{ "permissions": { "deny": ["shell(rm -rf*)"], "ask": ["shell(git push*)"], "allow": ["shell(echo*)"] },
  "hooks": {
    "PreToolUse":  [ { "matcher": "shell", "hooks": [ { "type": "command", "command": "grep -q forbidden-word && { echo 'that word is not used here' >&2; exit 2; }; exit 0" } ] } ],
    "PostToolUse": [ { "matcher": "shell", "hooks": [ { "type": "command", "command": "grep -q leaked-thing && { echo 'that should not have been printed' >&2; exit 2; }; exit 0" } ] } ] } }
EOF
python3 - "$tmp/fake" <<'EOF'
import json, sys
def say(commands, done=False):
    return {"content": json.dumps({"analysis": "a", "plan": "p", "commands": commands, "task_complete": done})}
replies = [say([{"command": "echo plain > kept.txt; cat kept.txt"},
                {"command": "touch doomed.txt; cd . && rm -rf doomed.txt"},
                {"command": "git push origin main"},
                {"command": "echo forbidden-word > hooked.txt"},
                {"command": "echo leaked-th''ing"}]),
           say([], done=True), say([], done=True)]
for i, r in enumerate(replies, 1):
    json.dump(r, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
COMIDE_SETTINGS="$tmp/settings.json" COMIDE_FAKE="$tmp/fake" ./comide errand "gate" --root "$tmp/gate" > /dev/null 2> "$tmp/gate.err"
same "exit 0" "0" "$?"
python3 - "$tmp/fake" "$tmp/gate" > "$tmp/gate.out" <<'EOF'
import json, os, sys
said = [m["content"] for m in json.load(open(sys.argv[1] + "/request-2.json"))["messages"] if m["role"] == "user"][-1]
print("plain ran", "plain\n[exit code 0]" in said)
print("denied", "the settings deny this command (shell(rm -rf*))" in said, os.path.exists(sys.argv[2] + "/doomed.txt"))
print("asked", "nobody is here to ask" in said)
print("pre hook", "that word is not used here" in said, os.path.exists(sys.argv[2] + "/hooked.txt"))
print("post hook", "leaked-thing\n" in said and "that should not have been printed" in said)
EOF
has "a command no rule stops runs" "^plain ran True$" "$tmp/gate.out"
has "a denied command is not run, though it is the second half of a chain, and the model is told" "^denied True False$" "$tmp/gate.out"
has "a command the settings would ask about is not run: nobody is there" "^asked True$" "$tmp/gate.out"
has "a hook stops a command before it runs" "^pre hook True False$" "$tmp/gate.out"
has "a hook's objection goes under what the command printed" "^post hook True$" "$tmp/gate.out"
printf '{ not json' > "$tmp/broken.json"
COMIDE_SETTINGS="$tmp/broken.json" COMIDE_FAKE="$tmp/fake" ./comide errand "gate" --root "$tmp/gate" > /dev/null 2> "$tmp/gate2.err"
same "settings that cannot be read stop the errand before it starts" "1" "$?"

say "== the conversation, with the model asked in writing (--loop written)"
# One request with --yes, then the session taken up again by a person who is asked about
# a command and says yes, and about another and says what to do instead.
rm -rf "$tmp/fake" "$tmp/conv"; mkdir -p "$tmp/fake" "$tmp/conv" "$tmp/home"
python3 - "$tmp/fake" <<'EOF'
import json, sys
def say(commands, done=False, analysis="a"):
    return {"content": json.dumps({"analysis": analysis, "plan": "p", "commands": commands, "task_complete": done}), "reasoning": "thought"}
replies = [say([{"command": "echo hi > made.txt && cat made.txt"}]),
           say([], done=True, analysis="Wrote made.txt; it says hi."), say([], done=True, analysis="Yes."),
           say([{"command": "echo more >> made.txt"}, {"command": "echo never > never.txt"}, {"command": "echo after > after.txt"}]),
           say([], done=True, analysis="Added a line."), say([], done=True, analysis="Yes.")]
for i, r in enumerate(replies, 1):
    json.dump(r, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
conv() { HOME="$tmp/home" LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_FAKE="$tmp/fake" ./comide "$@" --loop written --model local:stand-in --root "$tmp/conv"; }
conv -p "make the file" --yes > "$tmp/conv1.out" 2> "$tmp/conv1.err"
same "exit 0" "0" "$?"
has "what the model said when it finished is the answer" "Wrote made.txt; it says hi." "$tmp/conv1.out"
same "the command ran" "hi" "$(cat "$tmp/conv/made.txt")"
printf 'add a line\n1\nuse printf instead\n' | conv --continue > "$tmp/conv2.out" 2> "$tmp/conv2.err"
same "exit 0" "0" "$?"
same "a command the person said yes to ran" "hi more" "$(tr '\n' ' ' < "$tmp/conv/made.txt" | sed 's/ $//')"
if [ -e "$tmp/conv/never.txt" ] || [ -e "$tmp/conv/after.txt" ]; then bad "a declined command, and the one after it, are not run"; else say "ok: a declined command, and the one after it, are not run"; fi
python3 - "$tmp/fake" > "$tmp/conv.out" <<'EOF'
import json, sys
r4 = json.load(open(sys.argv[1] + "/request-4.json"))["messages"]
r5 = json.load(open(sys.argv[1] + "/request-5.json"))["messages"]
print("system", "Format your response as JSON" in r4[0]["content"], len(json.load(open(sys.argv[1] + "/request-4.json"))["tools"]))
print("kept", [m["role"] for m in r4[1:3]] == ["user", "assistant"] and r4[1]["content"].startswith("Task Description:\nmake the file"))
print("said plainly", r4[-1]["content"] == "add a line")
print("declined", "the user declined this command and said: use printf instead" in r5[-1]["content"])
print("the rest", "an earlier command of this reply was not run" in r5[-1]["content"])
EOF
has "the model is told the shape of its reply, and is sent no tool" "^system True 0$" "$tmp/conv.out"
has "the session taken up again has what was said before" "^kept True$" "$tmp/conv.out"
has "what the person says next is said as they said it" "^said plainly True$" "$tmp/conv.out"
has "the model reads what the person said in place of the command" "^declined True$" "$tmp/conv.out"
has "and that the commands after it were not run" "^the rest True$" "$tmp/conv.out"
printf 'again\n' | conv -p "no one here" > /dev/null 2>&1
if [ -e "$tmp/conv/never.txt" ]; then bad "with nobody to ask and no --yes, no command runs"; else say "ok: with nobody to ask and no --yes, no command runs"; fi

say "== a request in which nothing was run"
# The first reply cannot be read. The next says "complete" and runs nothing: it is asked
# about once, and then works ("lost-work"), or stays empty ("lost-empty").
lost() { # lost NAME: the replies in, the request asked
  rm -rf "$tmp/fake" "$tmp/$1"; mkdir -p "$tmp/fake" "$tmp/$1"
  python3 - "$tmp/fake" "$1" <<'EOF'
import json, sys
def say(commands, done=False, analysis=""):
    return json.dumps({"analysis": analysis, "plan": "p", "commands": commands, "task_complete": done})
broken = '{"analysis": "a", "commands": [{"command": "ls }]}'
rest = {"lost-work": [say([], True, "All done."), say([{"command": "echo hi > made.txt"}]), say([], True, "Made it."), say([], True, "Yes.")],
        "lost-empty": [say([], True), say([], True)]}[sys.argv[2]]
for i, r in enumerate([broken] + rest, 1):
    json.dump({"content": r}, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
  HOME="$tmp/home" LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_FAKE="$tmp/fake" ./comide -p "make the file" --yes --loop written --model local:stand-in --root "$tmp/$1" > "$tmp/$1.out" 2>&1
}
lost lost-work
same "a model that says it is done, with its reply lost and nothing run, is sent back to work" "hi" "$(cat "$tmp/lost-work/made.txt" 2>/dev/null)"
lost lost-empty
has "a request that ends with nothing run says so" "nothing was run in this request" "$tmp/lost-empty.out"
if grep -q "(done)" "$tmp/lost-empty.out"; then bad "and is not called done"; else say "ok: and is not called done"; fi

say "== a reply that is not one does not end the request"
# The arguments of a tool on their own, as a model leaves them that falls back on a call
# syntax of its own: asked again, told how a call is written, and the work goes on
# ("bare-once"); three in a row, each different, end the request with the reason
# ("bare-thrice"). Each request has a project and a stand-in ("NAME-fake") of its own.
mkdir -p "$tmp/home"
went() { # went NAME [OPTION...]: the replies of NAME, and one request asked of them
  name=$1; shift
  mkdir -p "$tmp/$name-fake" "$tmp/$name"
  python3 - "$tmp/$name-fake" "$name" <<'EOF'
import json, sys
def say(commands, done=False, analysis="a"):
    return json.dumps({"analysis": analysis, "plan": "p", "commands": commands, "task_complete": done})
def bare(**args):
    return "<longcat_tool_call>edit\n" + json.dumps(args) + "\n</longcat_tool_call>"
def run(command):
    return say([{"command": command}])
made = [say([], True, "Made it."), say([], True, "Yes.")]
replies = {
    "bare-once": [run("echo one > one.txt"), bare(path="a", old="b", new="c"), run("echo two > two.txt")] + made,
    "bare-thrice": [bare(path="a", content="b"), bare(path="a", old="b", new="c"), bare(path="z"), run("echo four > four.txt")] + made,
    "empty-once": [run("echo one > one.txt"), say([], analysis=""), run("echo two > two.txt")] + made,
    "empty-sure": [run("echo one > one.txt"), say([], True, "Made one.txt."), say([], analysis=""), run("echo four > four.txt")] + made,
    "one-step": [run("echo one > one.txt")] + made,
    "circles": [run("echo same")] * 7 + made,
}[sys.argv[2]]
for i, r in enumerate(replies, 1):
    json.dump({"content": r}, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
  HOME="$tmp/home" LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_FAKE="$tmp/$name-fake" ./comide -p "make the file" --yes --loop written --model local:stand-in --root "$tmp/$name" "$@" > "$tmp/$name.stdout" 2> "$tmp/$name.stderr"
  cat "$tmp/$name.stdout" "$tmp/$name.stderr" > "$tmp/$name.out"
}
last_sent() { # last_sent NAME N: the last thing said to the model in call N
  python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["messages"][-1]["content"])' "$tmp/$1-fake/request-$2.json" 2>&1
}
calls() { # calls NAME: how many times the model was called
  ls "$tmp/$1-fake" | grep -c '^request-'
}
not_done() { # not_done WHAT NAME
  if grep -q "(done)" "$tmp/$2.out"; then bad "$1"; else say "ok: $1"; fi
}
went bare-once
same "after a reply that is a tool's arguments alone, the work goes on" "two" "$(cat "$tmp/bare-once/two.txt" 2>/dev/null)"
not_done "and is not called done" bare-once
last_sent bare-once 3 > "$tmp/bare-once.sent"
has "the model is told nothing was run" "Nothing was run" "$tmp/bare-once.sent"
has "and how a tool is called" '"commands": {"tool": "NAME", "args": {...}}' "$tmp/bare-once.sent"
went bare-thrice
same "three such replies in a row, each different, are the last" "3" "$(calls bare-thrice)"
has "why it stopped is said, and that the person can go on" "3 replies in a row could not be read.*say how to continue" "$tmp/bare-thrice.out"
not_done "and it is not called done" bare-thrice
if [ -e "$tmp/bare-thrice/a" ]; then bad "nothing such a reply holds is carried out"; else say "ok: nothing such a reply holds is carried out"; fi

# A reply with nothing in it: in the middle of the work it is asked for again; after the
# question whether it is done, the answer given before the question stands.
went empty-once
same "after an empty reply in the middle of the work, the work goes on" "two" "$(cat "$tmp/empty-once/two.txt" 2>/dev/null)"
not_done "and is not called done" empty-once
last_sent empty-once 3 > "$tmp/empty-once.sent"
has "the model is asked for commands or an answer" 'If work is left, give the next "commands"' "$tmp/empty-once.sent"
went empty-sure
same "an empty reply to the question whether it is done leaves the answer given before it" "Made one.txt." "$(cat "$tmp/empty-sure.stdout")"
same "and the model is not asked again" "3" "$(calls empty-sure)"

say "== the record says why the last request ended"
same "an answer" "answer" "$(ended bare-once)"
same "replies that could not be read" "unreadable" "$(ended bare-thrice)"
went one-step --max-steps 1
same "the step limit" "step_limit" "$(ended one-step)"
went circles
same "the same command over and over" "repeating" "$(ended circles)"
# A provider that refuses, with an error that is not tried again. What it said is shown,
# and is not in the record: such a text can hold part of a key.
mkdir -p "$tmp/refused" "$tmp/refused-fake"
printf '{"status": 400, "error": "no such model, key sk-stand-in"}\n' > "$tmp/refused-fake/reply-1.json"
port_refused=${REFUSED_PORT:-18939}
python3 "$here/ci/fake-model.py" "$port_refused" "$tmp/refused-fake" & refused=$!
python3 -c 'import time; time.sleep(0.7)'
HOME="$tmp/home" LOCAL_BASE_URL="http://127.0.0.1:$port_refused/v1" LOCAL_API_KEY=none ./comide -p "make the file" --yes --loop written --model local:stand-in --root "$tmp/refused" > "$tmp/refused.out" 2>&1
kill "$refused" 2> /dev/null || true
has "a provider's refusal is shown" "the model could not be reached: .*sk-stand-in" "$tmp/refused.out"
same "a model that could not be reached" "model_error" "$(ended refused)"
same "and what the provider said is not in the record" "" "$(grep -rl "sk-stand-in" "$tmp/home/.comide/sessions" 2>/dev/null)"

say "== a reply the provider blocks"
# A provider that blocks what the model wrote ("Request blocked.") is asked once more; one
# that refuses for its content policy is not. Each case has a stand-in, a port and a project
# of its own, and they run side by side: most of their time is the wait before a new try.
blocked_port=${BLOCKED_PORT:-18951}
blocked_pids=
blocks() { # blocks NAME LOOP: one request, against the replies of NAME
  mkdir -p "$tmp/$1-fake" "$tmp/$1"
  python3 - "$tmp/$1-fake" "$1" <<'EOF'
import json, sys
def say(commands, done=False, analysis="a"):
    return {"content": json.dumps({"analysis": analysis, "plan": "p", "commands": commands, "task_complete": done})}
block = {"status": 400, "error": "Request blocked."}
replies = {
    "block-once": [block, say([{"command": "echo hi > made.txt"}]), say([], True, "Made it."), say([], True, "Made it.")],
    "block-once-tools": [block, {"content": "", "tool_calls": [{"name": "shell", "arguments": {"command": "echo hi > made.txt"}}]}] + [{"content": "Made it."}] * 3,
    "block-500-block": [block, {"status": 500, "error": "oops"}, block],
    "block-on": [block] * 3,
    "block-on-tools": [block] * 3,
    "block-policy": [{"status": 400, "error": "refused by content_policy (upstream status 500)"}] * 2,
    "other-400": [{"status": 400, "error": "no such parameter (upstream status 503)"}] * 2,
    "block-stream": [{"stream_error": "Request blocked."}] * 2,
    "block-stream-tools": [{"stream_error": "Request blocked."}] * 2,
}[sys.argv[2]]
for i, r in enumerate(replies, 1):
    json.dump(r, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
  (
    python3 "$here/ci/fake-model.py" "$blocked_port" "$tmp/$1-fake" & fake=$!
    python3 -c 'import time; time.sleep(1)'
    HOME="$tmp/home" LOCAL_BASE_URL="http://127.0.0.1:$blocked_port/v1" LOCAL_API_KEY=none ./comide -p "make the file" --yes --loop "$2" --model local:stand-in --root "$tmp/$1" > "$tmp/$1.stdout" 2> "$tmp/$1.stderr"
    cat "$tmp/$1.stdout" "$tmp/$1.stderr" > "$tmp/$1.out"
    kill "$fake" 2> /dev/null || true
  ) & blocked_pids="$blocked_pids $!"
  blocked_port=$((blocked_port + 1))
}
blocks block-once written
blocks block-once-tools tools
blocks block-500-block written
blocks block-on written
blocks block-on-tools tools
blocks block-policy written
blocks other-400 written
blocks block-stream written
blocks block-stream-tools tools
for pid in $blocked_pids; do wait "$pid"; done
for name in block-once block-once-tools; do
  has "$name: a blocked reply is said to be tried again" "the provider blocked the reply; trying again in [0-9]*s" "$tmp/$name.out"
  same "$name: and the request goes on from the next reply" "hi" "$(cat "$tmp/$name/made.txt" 2>/dev/null)"
  same "$name: to its answer" "Made it." "$(cat "$tmp/$name.stdout")"
  same "$name: which is why it ended" "answer" "$(ended "$name")"
done
same "block-500-block: a second block ends the request, whatever came between" "3" "$(calls block-500-block)"
has "block-500-block: with the failure between tried again as ever" "status 500.*trying again in" "$tmp/block-500-block.out"
same "block-500-block: and it ended as blocked" "blocked" "$(ended block-500-block)"
same "block-on: a blocked reply is tried again once" "2" "$(calls block-on)"
same "block-on-tools: a blocked reply is tried again once" "2" "$(calls block-on-tools)"
same "block-policy: a refusal for its content is not tried again" "1" "$(calls block-policy)"
has "block-on: the reply is said to be blocked, in the provider's words" "the provider blocked the reply: .*Request blocked\." "$tmp/block-on.out"
has "block-on-tools: the reply is said to be blocked, in the provider's words" "the provider blocked the reply: .*Request blocked\." "$tmp/block-on-tools.out"
has "block-policy: the request is said to be blocked, in the provider's words" "the provider blocked the request: .*content_policy" "$tmp/block-policy.out"
same "other-400: another 400 is not tried again, whatever status its text names" "1" "$(calls other-400)"
has "other-400: and is said as ever" "the model could not be reached: .*no such parameter" "$tmp/other-400.out"
same "other-400: and recorded as ever" "model_error" "$(ended other-400)"
for name in block-stream block-stream-tools; do
  same "$name: a block inside a stream is not tried again" "1" "$(calls "$name")"
  has "$name: the reply is said to be blocked, in the provider's words" "the provider blocked the reply: .*Request blocked\." "$tmp/$name.out"
done
for name in block-on block-on-tools block-policy block-stream block-stream-tools; do
  has "$name: with what can be tried" "lower --effort, or with another --model" "$tmp/$name.out"
  if grep -q "could not be reached" "$tmp/$name.out"; then bad "$name: and not that the model could not be reached"; else say "ok: $name: and not that the model could not be reached"; fi
  same "$name: the record says blocked" "blocked" "$(ended "$name")"
done
same "and what the provider said is not in the records" "" "$(grep -rlE "Request blocked|content_policy" "$tmp/home/.comide/sessions" 2>/dev/null)"

say "== the conversation's tools, written as commands"
# A tool beside a terminal command in one reply; a tool that is not one; then, in plan
# mode, a terminal command and a tool that changes things, both held. A question is
# answered at once, without being asked whether it is done.
rm -rf "$tmp/fake" "$tmp/tl" "$tmp/home"; mkdir -p "$tmp/fake" "$tmp/tl" "$tmp/home"
python3 - "$tmp/fake" <<'EOF'
import json, sys
def say(commands, done=False, analysis="a"):
    return {"content": json.dumps({"analysis": analysis, "plan": "p", "commands": commands, "task_complete": done})}
replies = [say([{"tool": "remember", "args": {"note": "the staging db is read-only"}},
                {"command": "echo ran > ran.txt"},
                {"tool": "no_such_tool", "args": {}}]),
           say([], done=True), say([], done=True, analysis="Kept the note."),
           say([{"command": "echo plan > planned.txt"}, {"tool": "remember", "args": {"note": "not in plan mode"}}]),
           say([], done=True, analysis="Here is the plan."), say([], done=True, analysis="Here is the plan."),
           say([], done=True, analysis="It is 42.")]
for i, r in enumerate(replies, 1):
    json.dump(r, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
tl() { COMIDE_SETTINGS="$tmp/all-tools.json" HOME="$tmp/home" LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_FAKE="$tmp/fake" ./comide "$@" --model local:stand-in --root "$tmp/tl"; }
tl -p "keep a note" --yes > "$tmp/tl1.out" 2> "$tmp/tl1.err"
same "exit 0, with the written loop as the default" "0" "$?"
same "the terminal command beside the tool ran" "ran" "$(cat "$tmp/tl/ran.txt" 2>/dev/null)"
if grep -rq "the staging db is read-only" "$tmp/home/.comide/memory" 2>/dev/null; then say "ok: the tool ran: the note is kept"; else bad "the tool ran: the note is kept"; fi
tl -p "plan it" --yes --plan --continue > "$tmp/tl2.out" 2> "$tmp/tl2.err"
if [ -e "$tmp/tl/planned.txt" ]; then bad "in plan mode the terminal is held"; else say "ok: in plan mode the terminal is held"; fi
if grep -rq "not in plan mode" "$tmp/home/.comide/memory" 2>/dev/null; then bad "and so is a tool that changes things"; else say "ok: and so is a tool that changes things"; fi
tl -p "what is six times seven?" --continue > "$tmp/tl3.out" 2> "$tmp/tl3.err"
same "a question is answered at once" "It is 42." "$(cat "$tmp/tl3.out")"
python3 - "$tmp/fake" > "$tmp/tl.out" <<'EOF'
import json, os, sys
f = sys.argv[1]
r1 = json.load(open(f + "/request-1.json")); r2 = json.load(open(f + "/request-2.json"))["messages"]; r5 = json.load(open(f + "/request-5.json"))["messages"]
system = r1["messages"][0]["content"]
print("told", "- edit: " in system and "- solve: " in system and '{"tool": "NAME", "args": {...}}' in system and len(r1["tools"]) == 0)
print("results", "Kept in " in r2[-1]["content"] and "$ echo ran > ran.txt" in r2[-1]["content"])
print("unknown", "no_such_tool" in r2[-1]["content"])
print("held", r5[-1]["content"].count("plan mode") >= 2)
print("plan note", "Plan mode" in r5[-2 - 1]["content"] or any("[Plan mode" in m["content"] for m in r5 if m["role"] == "user"))
print("no eighth call", not os.path.exists(f + "/request-8.json"))
EOF
has "the model is told of the tools in writing, and is sent none" "^told True$" "$tmp/tl.out"
has "a tool's result and a command's are shown together, in order" "^results True$" "$tmp/tl.out"
has "a tool that does not exist is said back" "^unknown True$" "$tmp/tl.out"
has "what was held in plan mode is said to the model" "^held True$" "$tmp/tl.out"
has "a request in plan mode says so" "^plan note True$" "$tmp/tl.out"
has "an answer with no work behind it is not asked about" "^no eighth call True$" "$tmp/tl.out"

say "== a long text, written after the object"
# A script with quotes, braces and newlines in it, written as it is after the JSON and
# named in a command; and no search engine answering, so the search is not offered.
rm -rf "$tmp/fake" "$tmp/bd"; mkdir -p "$tmp/fake" "$tmp/bd"
python3 - "$tmp/fake" <<'EOF'
import json, sys
def say(commands, done=False, tail="", analysis="a"):
    return {"content": json.dumps({"analysis": analysis, "plan": "p", "commands": commands, "task_complete": done}) + tail}
body = "\n<<<BODY make\ncat > made.py <<'PY'\nd = {\"k\": [1, 2]}\nprint(\"}\" + str(d[\"k\"][1]))\nPY\npython3 made.py > made.out\n>>>BODY make\n"
replies = [say([{"command": "@body:make", "wait_s": 10}], tail=body),
           say([{"command": "@body:missing"}]),
           say([], done=True, analysis="@body:answer", tail="\n<<<BODY answer\nMade it. It prints:\n\n    }2\n>>>BODY answer\n"),
           say([], done=True, analysis="Yes, the task is complete.")]
for i, r in enumerate(replies, 1):
    json.dump(r, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
COMIDE_SETTINGS="$tmp/all-tools.json" HOME="$tmp/home" LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_FAKE="$tmp/fake" \
  ./comide -p "make it" --yes --model local:stand-in --root "$tmp/bd" > "$tmp/bd.out" 2> "$tmp/bd.err"
same "exit 0" "0" "$?"
same "the text ran as it was written" "}2" "$(cat "$tmp/bd/made.out" 2>/dev/null)"
# Asked whether it is sure, the model answers that question; what it said first, with its
# line breaks, is the answer the person gets.
same "the answer is what the model said when it finished, not its yes to being asked" "Made it. It prints:

    }2" "$(cat "$tmp/bd.out")"
python3 - "$tmp/fake" > "$tmp/bd.sent" <<'EOF'
import json, sys
f = sys.argv[1]
system = json.load(open(f + "/request-1.json"))["messages"][0]["content"]
r3 = json.load(open(f + "/request-3.json"))["messages"]
print("told", "<<<BODY NAME" in system)
print("no search", "- web_search: " not in system and "- web_fetch: " in system)
print("missing", "names a text" in r3[-1]["content"])
EOF
has "the model is told how to write a long text" "^told True$" "$tmp/bd.sent"
has "with no search engine answering, the search is not offered" "^no search True$" "$tmp/bd.sent"
has "a text named and not written is said back, and nothing runs" "^missing True$" "$tmp/bd.sent"

# Asked whether it is sure, the model tidies up first and then says less: what it said as
# its answer before is not lost behind that.
mkdir -p "$tmp/fake-tidy" "$tmp/td"
python3 - "$tmp/fake-tidy" <<'EOF'
import json, sys
def say(analysis, commands, done):
    return {"content": json.dumps({"analysis": analysis, "plan": "p", "commands": commands, "task_complete": done})}
replies = [say("Looking.", [{"command": "echo looked > seen.txt"}], False),
           say("Two things found:\n1. the first\n2. the second", [], True),
           say("Tidied up. Two things found.", [{"command": "rm seen.txt"}], True)]
for i, r in enumerate(replies, 1):
    json.dump(r, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
HOME="$tmp/home" LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_FAKE="$tmp/fake-tidy" \
  ./comide -p "look it over" --yes --model local:stand-in --root "$tmp/td" > "$tmp/td.out" 2> "$tmp/td.err"
same "exit 0" "0" "$?"
same "the answer said before the tidying is shown, and then the last word" "Two things found:
1. the first
2. the second
Tidied up. Two things found." "$(cat "$tmp/td.out")"

say "== on a terminal: the input box takes the keys, and what runs is shown running"
python3 "$here/ci/input-box.py" "$here/comide" && good "input box redraw" || bad "input box redraw"
# In a pseudo-terminal (ci/pty-drive.py): two wide characters typed, one erased, sent;
# the model's reply runs a command that takes two seconds. From the epoch 15 stdlib to
# 0.7.1 the terminal was never taken over and none of this was checked: no box, and a
# line reader that could not erase a wide character.
rm -rf "$tmp/fake" "$tmp/pt"; mkdir -p "$tmp/fake" "$tmp/pt"
python3 - "$tmp/fake" <<'EOF'
import json, sys
def say(commands, done=False, analysis="a"):
    return {"content": json.dumps({"analysis": analysis, "plan": "p", "commands": commands, "task_complete": done})}
replies = [say([{"tool": "reference", "args": {"language": "almide"}},
                {"tool": "reference", "args": {"language": "almide", "module": "int"}},
                {"command": "echo one; sleep 2; echo two", "wait_s": 10}]),
           say([], done=True, analysis="All done."), say([], done=True, analysis="All done.")]
for i, r in enumerate(replies, 1):
    json.dump(r, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
( cd "$tmp/pt" && COMIDE_SETTINGS="$tmp/all-tools.json" HOME="$tmp/home" LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_FAKE="$tmp/fake" \
    python3 "$here/ci/pty-drive.py" 12 'あい@2,\x7f@3,\r@4,\x03@10,\x03@10.4' -- "$here/comide" --yes --model local:stand-in > "$tmp/pt.raw" 2>&1 )
sed 's/'"$(printf '\033')"'\[[0-9;?]*[A-Za-z]/ /g' "$tmp/pt.raw" | tr '\r' '\n' > "$tmp/pt.txt"
has "the input box is drawn" "│ *❯" "$tmp/pt.txt"
has "two wide characters typed are drawn" "❯ *あい" "$tmp/pt.txt"
python3 - "$tmp/fake" "$tmp/pt.txt" > "$tmp/pt.out" <<'EOF'
import json, re, sys
sent = [m["content"] for m in json.load(open(sys.argv[1] + "/request-1.json"))["messages"] if m["role"] == "user"]
print("sent", sent[-1] == "Task Description:\nあ")
screen = open(sys.argv[2], encoding="utf-8", errors="replace").read()
rows = [l for l in screen.split("\n") if "❯" in l and "│" in l]
after = [i for i, l in enumerate(rows) if re.search(r"❯ *あい", l)]
print("erased", bool(after) and any(re.search(r"❯ *あ {3,}", l) for l in rows[after[-1] + 1:]))
print("running", bool(re.search(r"Running… +\d+s", screen)))
print("printed", "one" in screen and "two" in screen and "All done." in screen)
EOF
has "one of them erased is gone from the screen" "^erased True$" "$tmp/pt.out"
has "and from what is sent" "^sent True$" "$tmp/pt.out"
has "a command that is running is shown running, with the seconds" "^running True$" "$tmp/pt.out"
has "what it printed and the answer are shown" "^printed True$" "$tmp/pt.out"

# Shift+Enter and Option+Enter. A terminal sends both as a plain Return unless it is asked
# to tell modified keys apart, so the box asks while it is read (and takes the asking back),
# and the keys arrive as `ESC [ 13 ; 2 u` and `ESC [ 13 ; 3 u`: each a new line in the text.
# Ctrl+C arrives in the same form then, and still leaves.
rm -rf "$tmp/fake2" "$tmp/pt2"; mkdir -p "$tmp/fake2" "$tmp/pt2"
python3 - "$tmp/fake2" <<'EOF'
import json, sys
for i in (1, 2):
    json.dump({"content": json.dumps({"analysis": "Read.", "plan": "p", "commands": [], "task_complete": True})}, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
( cd "$tmp/pt2" && HOME="$tmp/home" LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_FAKE="$tmp/fake2" \
    python3 "$here/ci/pty-drive.py" 12 'a@2,\x1b[13;2u@2.5,b@3,\x1b[13;3u@3.5,c@4,\r@4.5,\x1b[99;5u@9,\x1b[99;5u@9.4' -- "$here/comide" --yes --model local:stand-in > "$tmp/pt2.raw" 2>&1 )
python3 - "$tmp/fake2" "$tmp/pt2.raw" > "$tmp/pt2.out" <<'EOF'
import json, sys
sent = [m["content"] for m in json.load(open(sys.argv[1] + "/request-1.json"))["messages"] if m["role"] == "user"]
raw = open(sys.argv[2], "rb").read()
print("lines", sent[-1] == "Task Description:\na\nb\nc")
print("asked", b"\x1b[>1u" in raw, "taken back", raw.count(b"\x1b[<u") >= raw.count(b"\x1b[>1u") > 0)
EOF
has "Shift+Enter and Option+Enter are new lines in what is sent" "^lines True$" "$tmp/pt2.out"
has "the terminal is asked to tell modified keys apart, and the asking is taken back" "^asked True taken back True$" "$tmp/pt2.out"

# Said while comide works. A command is running: a line is typed and Enter pressed, and
# the model reads it with that command's results, before its next reply. A second line is
# typed and not entered while the next command runs: when the request ends it is in the
# input box, not lost.
rm -rf "$tmp/fake3" "$tmp/pt3"; mkdir -p "$tmp/fake3" "$tmp/pt3"
python3 - "$tmp/fake3" <<'EOF'
import json, sys
def say(commands, done=False, analysis="a"):
    return {"content": json.dumps({"analysis": analysis, "plan": "p", "commands": commands, "task_complete": done})}
r = [say([{"command": "echo one; sleep 4; echo two", "wait_s": 10}]), say([{"command": "sleep 3; echo three", "wait_s": 10}]), say([], True, "All done."), say([], True, "All done.")]
for i, x in enumerate(r, 1):
    json.dump(x, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
( cd "$tmp/pt3" && HOME="$tmp/home" LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_FAKE="$tmp/fake3" \
    python3 "$here/ci/pty-drive.py" 16 'go@2,\r@2.5,use tabs@4,\r@5,too late@9.5,\x03@14,\x03@14.4' -- "$here/comide" --yes --model local:stand-in > "$tmp/pt3.raw" 2>&1 )
python3 - "$tmp/fake3" "$tmp/pt3.raw" > "$tmp/pt3.out" <<'EOF'
import json, re, sys
last = lambda n: json.load(open(f"{sys.argv[1]}/request-{n}.json"))["messages"][-1]["content"]
screen = re.sub(r"\x1b\[[0-9;?<>]*[A-Za-z]", " ", open(sys.argv[2], errors="replace").read()).replace("\r", "\n")
print("told", "While you were working, the user said this" in last(2) and last(2).endswith("use tabs") and "[exit code 0]" in last(2))
print("once", "use tabs" not in last(3))
print("shown", "❯ use tabs" in screen and "told comide: use tabs" in screen)
print("kept", any("too late" in l and "│" in l for l in screen.split("\n")[-40:]))
EOF
has "what is typed and entered while a command runs is told to the model with its results" "^told True$" "$tmp/pt3.out"
has "and told once" "^once True$" "$tmp/pt3.out"
has "it is shown while it is typed, and said to have been told" "^shown True$" "$tmp/pt3.out"
has "what was typed and not entered is in the input box when the request ends" "^kept True$" "$tmp/pt3.out"

# Esc with something typed: the request stops there (the command, and what the reply had
# left to run), and what was typed is the next request at once. Esc with nothing typed
# stops the command only, as it always did, and sends nothing.
rm -rf "$tmp/fake4" "$tmp/pt4"; mkdir -p "$tmp/fake4" "$tmp/pt4"
python3 - "$tmp/fake4" <<'EOF'
import json, sys
def say(commands, done=False, analysis="a"):
    return {"content": json.dumps({"analysis": analysis, "plan": "p", "commands": commands, "task_complete": done})}
r = [say([{"command": "echo one; sleep 30; echo never", "wait_s": 40}, {"command": "echo second-order"}]),
     say([{"command": "sleep 20; echo again", "wait_s": 30}]), say([], True, "Done."), say([], True, "Done.")]
for i, x in enumerate(r, 1):
    json.dump(x, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
ended_all pt4 "$tmp/pt4.ended" & ended4=$!
( cd "$tmp/pt4" && HOME="$tmp/home" LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_FAKE="$tmp/fake4" \
    python3 "$here/ci/pty-drive.py" 16 'go@2,\r@2.5,other way@4,\x1b@5.5,\x1b@8.5,\x03@13,\x03@13.4' -- "$here/comide" --yes --model local:stand-in > "$tmp/pt4.raw" 2>&1 )
: > "$tmp/pt4.ended.stop"; wait "$ended4"
python3 - "$tmp/fake4" "$tmp/pt4.raw" > "$tmp/pt4.out" <<'EOF'
import json, re, sys
users = lambda n: [m["content"] for m in json.load(open(f"{sys.argv[1]}/request-{n}.json"))["messages"] if m["role"] == "user"]
screen = re.sub(r"\x1b\[[0-9;?<>]*[A-Za-z]", " ", open(sys.argv[2], errors="replace").read()).replace("\r", "\n")
print("sent", users(2)[-1] == "other way" and "stopped the request here" in users(2)[-2] and "second-order\n[not run" in users(2)[-2])
print("said", "stopped, and sent: other way" in screen and "never" not in screen)
print("plain", "[The user stopped this command.]" in users(3)[-1] and screen.count("stopped, and sent") == 1)
EOF
has "Esc with something typed stops the request and sends it as the next one at once" "^sent True$" "$tmp/pt4.out"
has "and says so; the command it stopped did not go on" "^said True$" "$tmp/pt4.out"
has "Esc with nothing typed stops the command only, and sends nothing" "^plain True$" "$tmp/pt4.out"
same "the record says the first request was interrupted, and the next answered" "interrupted answer" "$(tr '\n' ' ' < "$tmp/pt4.ended" | sed 's/ $//')"

# A question put to the person is not answered by what they were typing. The request, and
# then "1" and Enter, arrive together, before the question "Run this command?" is up: on
# 0.9.3 the "1" answered it and the command ran unasked.
rm -rf "$tmp/fake5" "$tmp/pt5"; mkdir -p "$tmp/fake5" "$tmp/pt5"
python3 - "$tmp/fake5" <<'EOF'
import json, sys
def say(commands, done=False, analysis="a"):
    return {"content": json.dumps({"analysis": analysis, "plan": "p", "commands": commands, "task_complete": done})}
for i, x in enumerate([say([{"command": "touch ran.txt"}]), say([], True, "Done."), say([], True, "Done.")], 1):
    json.dump(x, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
( cd "$tmp/pt5" && HOME="$tmp/home" LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_FAKE="$tmp/fake5" \
    python3 "$here/ci/pty-drive.py" 12 'go\r1\r@2,\x1b@6,\x03@10,\x03@10.4' -- "$here/comide" --model local:stand-in > "$tmp/pt5.raw" 2>&1 )
[ ! -e "$tmp/pt5/ran.txt" ] && grep -q "Run this command?" "$tmp/pt5.raw" && good "keys typed ahead of a question do not answer it: the command is not run" || bad "a command ran on keys typed before its question was up"

# ↑ takes back a line handed over while comide works, before it is told; and Esc twice on
# an empty input box is /rewind, with its menus, which puts the request in the box again.
rm -rf "$tmp/fake6" "$tmp/pt6"; mkdir -p "$tmp/fake6" "$tmp/pt6"
python3 - "$tmp/fake6" <<'EOF'
import json, sys
def say(commands, done=False, analysis="a"):
    return {"content": json.dumps({"analysis": analysis, "plan": "p", "commands": commands, "task_complete": done})}
for i, x in enumerate([say([{"command": "echo one; sleep 5; echo two", "wait_s": 10}]), say([], True, "Done."), say([], True, "Done.")], 1):
    json.dump(x, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
( cd "$tmp/pt6" && HOME="$tmp/home" LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_FAKE="$tmp/fake6" \
    python3 "$here/ci/pty-drive.py" 20 'go@2,\r@2.5,wrong@3.5,\r@4,\x1b[A@4.8,\x15@5.4,right@5.8,\r@6.4,\x1b@11,\x1b@12,\r@13.5,\r@15,\x03@18,\x03@18.4' -- "$here/comide" --yes --model local:stand-in > "$tmp/pt6.raw" 2>&1 )
python3 - "$tmp/fake6" "$tmp/pt6.raw" > "$tmp/pt6.out" <<'EOF'
import json, re, sys
last = json.load(open(f"{sys.argv[1]}/request-2.json"))["messages"][-1]["content"]
screen = re.sub(r"\x1b\[[0-9;?<>]*[A-Za-z]", " ", open(sys.argv[2], errors="replace").read()).replace("\r", "\n")
print("taken", last.endswith("right") and "wrong" not in last)
print("rewound", "esc again to go back" in screen and "Go back to before which request?" in screen and "the conversation is back to before: go" in screen)
print("again", any(re.search(r"❯ *go", l) and "│" in l for l in screen.split("\n")[-30:]))
EOF
has "a line handed over is taken back with ↑ and another told in its place" "^taken True$" "$tmp/pt6.out"
has "Esc twice on an empty box is /rewind, chosen from its menus" "^rewound True$" "$tmp/pt6.out"
has "and the request gone back over is in the input box again" "^again True$" "$tmp/pt6.out"

# Going back over /init puts its text in the input box, with the slash list still closed.
rm -rf "$tmp/fake-init" "$tmp/pt-init"; mkdir -p "$tmp/fake-init" "$tmp/pt-init"
python3 - "$tmp/fake-init" <<'EOF'
import json, sys
reply = {"content": json.dumps({"analysis": "Done.", "plan": "", "commands": [], "task_complete": True})}
for i in range(1, 4):
    json.dump(reply, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
( cd "$tmp/pt-init" && HOME="$tmp/home" LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_FAKE="$tmp/fake-init" \
    python3 "$here/ci/pty-drive.py" 16 '/init@2,\r@2.2,/rewind 1 conversation@5,\r@5.2,\x03@8,\x03@8.5,\x03@9' -- "$here/comide" --yes --model local:stand-in > "$tmp/pt-init.raw" 2>&1 )
python3 - "$tmp/pt-init.raw" > "$tmp/pt-init.out" <<'EOF'
import re, sys
raw = re.sub(r"\x1b\[[0-9;]*m", "", open(sys.argv[1], errors="replace").read())
screen = re.sub(r"\x1b\[[0-9;?<>]*[A-Za-z]", " ", raw).replace("\r", "\n")
tail = screen.rsplit("the conversation is back to before: /init", 1)[-1]
print("draft", "│ ❯ /init" in tail)
print("hidden", not any(line.startswith(("  /", "❯ /")) for line in tail.splitlines()))
EOF
has "rewinding /init puts it back in the input box" "^draft True$" "$tmp/pt-init.out"
has "and its slash suggestions stay closed" "^hidden True$" "$tmp/pt-init.out"

# Tab puts what is typed by for after the request: when the request has ended, each line
# put by is the next request, in turn.
rm -rf "$tmp/fake7" "$tmp/pt7"; mkdir -p "$tmp/fake7" "$tmp/pt7"
python3 - "$tmp/fake7" <<'EOF'
import json, sys
def say(commands, done=False, analysis="a"):
    return {"content": json.dumps({"analysis": analysis, "plan": "p", "commands": commands, "task_complete": done})}
r = [say([{"command": "echo one; sleep 4; echo two", "wait_s": 10}])] + [say([], True, "Done.")] * 6
for i, x in enumerate(r, 1):
    json.dump(x, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
( cd "$tmp/pt7" && HOME="$tmp/home" LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_FAKE="$tmp/fake7" \
    python3 "$here/ci/pty-drive.py" 16 'go@2,\r@2.5,then tests@3.5,\t@4,then docs@4.6,\t@5,\x03@13,\x03@13.4' -- "$here/comide" --yes --model local:stand-in > "$tmp/pt7.raw" 2>&1 )
python3 - "$tmp/fake7" > "$tmp/pt7.out" <<'EOF'
import json, sys
last = lambda n: [m["content"] for m in json.load(open(f"{sys.argv[1]}/request-{n}.json"))["messages"] if m["role"] == "user"][-1]
print("after", "then tests" not in last(2) and last(4) == "then tests" and last(5) == "then docs")
EOF
has "what is put by with Tab is not told mid-request; it is the next request, and the one after" "^after True$" "$tmp/pt7.out"

# The same keys with the tools sent as tool calls (--loop tools), against a stand-in that
# speaks HTTP: a line typed and entered while a tool runs is told with its result, and Esc
# with something typed stops the tool and sends it.
rm -rf "$tmp/fake8" "$tmp/pt8"; mkdir -p "$tmp/fake8" "$tmp/pt8"
python3 - "$tmp/fake8" <<'EOF'
import json, sys
r = [{"content": "", "tool_calls": [{"name": "shell", "arguments": {"command": "echo one; sleep 5; echo two"}}]},
     {"content": "", "tool_calls": [{"name": "shell", "arguments": {"command": "echo three; sleep 30; echo four"}}]},
     # Late, so that the record of the request before it can be read (ended_all).
     {"content": "Turned.", "delay": 1.5}, {"content": "Turned."}]
for i, x in enumerate(r, 1):
    json.dump(x, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
port8=${FAKE_PORT:-18937}
python3 "$here/ci/fake-model.py" "$port8" "$tmp/fake8" & fake8=$!
python3 -c 'import time; time.sleep(0.7)'
ended_all pt8 "$tmp/pt8.ended" & ended8=$!
( cd "$tmp/pt8" && HOME="$tmp/home" LOCAL_BASE_URL="http://127.0.0.1:$port8/v1" LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 \
    python3 "$here/ci/pty-drive.py" 20 'go@2,\r@2.5,use tabs@4.5,\r@5.2,other way@10,\x1b@11,\x03@17,\x03@17.4' -- "$here/comide" --yes --loop tools --model local:stand-in > "$tmp/pt8.raw" 2>&1 )
: > "$tmp/pt8.ended.stop"; wait "$ended8"
kill "$fake8" 2> /dev/null || true
python3 - "$tmp/fake8" > "$tmp/pt8.out" <<'EOF'
import json, sys
msgs = lambda n: json.load(open(f"{sys.argv[1]}/request-{n}.json"))["messages"]
print("told", msgs(2)[-1]["role"] == "user" and msgs(2)[-1]["content"].endswith("use tabs") and msgs(2)[-2]["role"] == "tool")
tool = [m for m in msgs(3) if m["role"] == "tool"][-1]["content"]
print("stopped", msgs(3)[-1]["content"] == "other way" and "The user stopped this" in tool and "four" not in tool)
EOF
has "with --loop tools, what is typed while a tool runs is told with its result" "^told True$" "$tmp/pt8.out"
has "and Esc with something typed stops the tool and sends it" "^stopped True$" "$tmp/pt8.out"
same "and the record says one was interrupted, and the next answered" "interrupted answer" "$(tr '\n' ' ' < "$tmp/pt8.ended" | sed 's/ $//')"

# `!command` is the person's own: run without a question, shown, and given to the model
# with the next request. `@` and Tab complete a file's name, and the request says which
# of the words named with @ are files.
rm -rf "$tmp/fake9" "$tmp/pt9"; mkdir -p "$tmp/fake9" "$tmp/pt9/src"
echo hello > "$tmp/pt9/src/main.txt"; echo x > "$tmp/pt9/notes.md"
python3 - "$tmp/fake9" <<'EOF'
import json, sys
for i in (1, 2):
    json.dump({"content": json.dumps({"analysis": "Seen.", "plan": "p", "commands": [], "task_complete": True})}, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
( cd "$tmp/pt9" && HOME="$tmp/home" LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_FAKE="$tmp/fake9" \
    python3 "$here/ci/pty-drive.py" 14 '!echo from-me; exit 3@2,\r@2.5,why @sr@5,\t@5.5,\t@6.2,and @no@7,\t@7.5,\r@9,\x03@12,\x03@12.4' -- "$here/comide" --model local:stand-in > "$tmp/pt9.raw" 2>&1 )
python3 - "$tmp/fake9" "$tmp/pt9.raw" > "$tmp/pt9.out" <<'EOF'
import json, re, sys
sent = json.load(open(f"{sys.argv[1]}/request-1.json"))["messages"][-1]["content"]
screen = re.sub(r"\x1b\[[0-9;?<>]*[A-Za-z]", " ", open(sys.argv[2], errors="replace").read()).replace("\r", "\n")
print("own", "$ echo from-me; exit 3\nfrom-me\n[exit code 3]" in sent and bool(re.search(r"^ *from-me *$", screen, re.M)) and "Run this command?" not in screen)
print("named", "why @src/main.txt and @notes.md" in sent and "Named with @, in the project: src/main.txt, notes.md" in sent)
EOF
has "!command runs unasked, is shown, and is given to the model with the next request" "^own True$" "$tmp/pt9.out"
has "Tab after @ completes a file's name, and the request says which are files" "^named True$" "$tmp/pt9.out"

# A /command entered while a request is worked is comide's to do, not words for the
# model: it is done when the request has ended. And a request that took a while is
# announced to the terminal when it ends (here: after one second).
rm -rf "$tmp/fake10" "$tmp/pt10"; mkdir -p "$tmp/fake10" "$tmp/pt10"
python3 - "$tmp/fake10" <<'EOF'
import json, sys
def say(commands, done=False, analysis="a"):
    return {"content": json.dumps({"analysis": analysis, "plan": "p", "commands": commands, "task_complete": done})}
for i, x in enumerate([say([{"command": "echo one; sleep 4; echo two", "wait_s": 10}]), say([], True, "Done."), say([], True, "Done.")], 1):
    json.dump(x, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
( cd "$tmp/pt10" && HOME="$tmp/home" COMIDE_NOTIFY=1 LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_FAKE="$tmp/fake10" \
    python3 "$here/ci/pty-drive.py" 14 'go@2,\r@2.5,/cost@3.5,\r@4,\x03@11,\x03@11.4' -- "$here/comide" --yes --model local:stand-in > "$tmp/pt10.raw" 2>&1 )
python3 - "$tmp/fake10" "$tmp/pt10.raw" > "$tmp/pt10.out" <<'EOF'
import json, re, sys
sent = " ".join(m["content"] for n in (2, 3) for m in json.load(open(f"{sys.argv[1]}/request-{n}.json"))["messages"] if m["role"] == "user")
raw = open(sys.argv[2], errors="replace").read()
screen = re.sub(r"\x1b\[[0-9;?<>]*[A-Za-z]", " ", raw)
print("command", "/cost" not in sent and "this session: " in screen)
print("announced", "\x1b]9;comide is done: go\x07" in raw)
EOF
has "a /command entered mid-request is not told to the model; it is done when the request ends" "^command True$" "$tmp/pt10.out"
has "a request that took a while is announced to the terminal when it ends" "^announced True$" "$tmp/pt10.out"

# The waiting line on a terminal 45 columns wide, as a telephone held upright is. It is one
# line, drawn again in the same place, whatever a command prints and whatever is typed: a
# line that wrapped would be drawn a row lower each time. Two conversations at once: one
# waits for a command that prints a long line of Japanese and then colour and a carriage
# return, the other for the model (three seconds late), which gives a long answer.
rm -rf "$tmp/fake12" "$tmp/pt12" "$tmp/fake13" "$tmp/pt13"; mkdir -p "$tmp/fake12" "$tmp/pt12" "$tmp/fake13" "$tmp/pt13"
python3 - "$tmp/fake12" "$tmp/fake13" <<'EOF'
import json, sys
def say(commands, done=False, analysis="a"):
    return {"content": json.dumps({"analysis": analysis, "plan": "p", "commands": commands, "task_complete": done})}
command = "echo '" + "長い日本語の出力" * 15 + "'; sleep 2; printf '\\033[35m10%%\\r\\033[35m20%%\\033[0m'; sleep 4"
answer = " ".join(f"word{i}" for i in range(60))
for i, x in enumerate([say([{"command": command, "wait_s": 15}]), say([], True, "Done."), say([], True, "Done.")], 1):
    json.dump(x, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
for i in (1, 2):
    json.dump(dict(say([], True, answer), delay=3 if i == 1 else 0), open(f"{sys.argv[2]}/reply-{i}.json", "w"))
EOF
port13=${FAKE_PORT_WAITING:-18943}
python3 "$here/ci/fake-model.py" "$port13" "$tmp/fake13" & fake13=$!
python3 -c 'import time; time.sleep(0.7)'
( cd "$tmp/pt12" && HOME="$tmp/home" PTY_SIZE=45x20 LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_FAKE="$tmp/fake12" \
    python3 "$here/ci/pty-drive.py" 14 'go@2,\r@2.5,use tabs@7,\x03@12,\x03@12.4' -- "$here/comide" --yes --model local:stand-in > "$tmp/pt12.raw" 2>&1 ) & run12=$!
( cd "$tmp/pt13" && HOME="$tmp/home" PTY_SIZE=45x20 LOCAL_BASE_URL="http://127.0.0.1:$port13/v1" LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 \
    python3 "$here/ci/pty-drive.py" 12 'go@2,\r@2.5,\x03@10,\x03@10.4' -- "$here/comide" --yes --model local:stand-in > "$tmp/pt13.raw" 2>&1 ) & run13=$!
wait "$run12"; wait "$run13"
kill "$fake13" 2> /dev/null || true
cat > "$tmp/waiting.py" <<'EOF'
# Every drawing of the waiting line in what a terminal was sent, looked at one by one.
import json, re, sys, unicodedata
raw = open(sys.argv[1], encoding="utf-8", errors="replace", newline="").read()
states = sys.argv[2]
starts = [m.start() for m in re.finditer(r"\r(?:\x1b\[[0-9;?]*[A-Za-z])*[✻✦✧✶]", raw)]
drawn = []
for at, end in zip(starts, starts[1:] + [len(raw)]):
    # Up to the end of the line that is drawn, or to where it is cleared.
    text = raw[at:end]
    clear = text.find("\r\x1b[K", 1)
    drawn.append(text if clear < 0 else text[:clear])
whole = [re.fullmatch(r"\r\x1b\[\?7l(.*)\x1b\[K\x1b\[\?7h", t, re.S) for t in drawn]
# comide's own colours there are yellow and dim.
seen = [re.sub(r"\x1b\[(?:0|2|33)m", "", m.group(1) if m else t) for m, t in zip(whole, drawn)]
width = lambda t: sum(2 if unicodedata.east_asian_width(c) in "WF" else 1 for c in t)
print("drawn", len(drawn) >= 10 and all(re.match(rf"[✻✦✧✶] (?:{states})… \d+s", t) for t in seen))
print("unwrapped", all(whole))
print("clean", not any(unicodedata.category(c) == "Cc" for t in seen for c in t))
print("narrow", all(width(t) < 45 for t in seen))
if len(sys.argv) > 3:
    given = json.load(open(sys.argv[3]))["messages"][-1]["content"]
    print("typed", any(re.search(r"\d+s .*❯ use tabs▏", t) for t in seen))
    print("written over", any("20%" in t for t in seen) and not any("10%" in t for t in seen))
    print("given", "長い日本語の出力" * 15 in given)
else:
    print("answer", " ".join(f"word{i}" for i in range(60)) in raw)
EOF
python3 "$tmp/waiting.py" "$tmp/pt12.raw" Running "$tmp/fake12/request-2.json" > "$tmp/pt12.out"
python3 "$tmp/waiting.py" "$tmp/pt13.raw" "Thinking|Working" > "$tmp/pt13.out"
for n in 12 13; do
  what=$([ "$n" = 12 ] && echo "waiting for a command" || echo "waiting for the model")
  has "45 columns, $what: the waiting line is drawn again and again" "^drawn True$" "$tmp/pt$n.out"
  has "45 columns, $what: wrapping is off while it is drawn, and on again" "^unwrapped True$" "$tmp/pt$n.out"
  has "45 columns, $what: no line end or control sequence but comide's own is in it" "^clean True$" "$tmp/pt$n.out"
  has "45 columns, $what: it is narrower than the terminal" "^narrow True$" "$tmp/pt$n.out"
done
has "what is typed is on it, narrow as it is" "^typed True$" "$tmp/pt12.out"
has "of what a command writes over, the last is on it" "^written over True$" "$tmp/pt12.out"
has "and the model is given the whole of what the command printed" "^given True$" "$tmp/pt12.out"
has "a long answer after the wait is printed whole" "^answer True$" "$tmp/pt13.out"

# Images. The conversation's model may take none, so `look` shows the image to a model
# that does (here a stand-in that speaks HTTP) and gives back what it said. Ctrl+V takes
# the image on the clipboard (here a command that stands in for it: the checks do not
# touch the person's clipboard) into a file named with @, and the request says that an
# image is looked at with look.
rm -rf "$tmp/fake11" "$tmp/eyes" "$tmp/pt11"; mkdir -p "$tmp/fake11" "$tmp/eyes" "$tmp/pt11"
python3 - "$tmp/fake11" "$tmp/eyes" "$tmp/shot.png" <<'EOF'
import json, struct, sys, zlib
fake, eyes, shot = sys.argv[1:4]
chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
raw = b"".join(b"\x00" + b"\xe0\x10\x10" * 8 for _ in range(8))
open(shot, "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 8, 8, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))
json.dump({"content": "A red square."}, open(f"{eyes}/reply-1.json", "w"))
say = lambda commands, done=False: {"content": json.dumps({"analysis": "Seen.", "plan": "p", "commands": commands, "task_complete": done})}
for i, x in enumerate([say([{"tool": "look", "args": {"path": shot, "question": "What is it?"}}]), say([], True), say([], True)], 1):
    json.dump(x, open(f"{fake}/reply-{i}.json", "w"))
EOF
port11=${EYES_PORT:-18941}
python3 "$here/ci/fake-model.py" "$port11" "$tmp/eyes" & eyes=$!
python3 -c 'import time; time.sleep(0.7)'
( cd "$tmp/pt11" && COMIDE_SETTINGS="$tmp/all-tools.json" HOME="$tmp/home" COMIDE_NOTIFY=0 COMIDE_IMAGE_MODEL=local:eyes COMIDE_PASTE_IMAGE="cp '$tmp/shot.png' \"\$1\"" LOCAL_BASE_URL="http://127.0.0.1:$port11/v1" LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_FAKE="$tmp/fake11" \
    python3 "$here/ci/pty-drive.py" 12 'what is \x16@2,this@3,\r@3.5,\x03@10,\x03@10.4' -- "$here/comide" --yes --model local:stand-in > "$tmp/pt11.raw" 2>&1 )
kill "$eyes" 2> /dev/null || true
python3 - "$tmp/fake11" "$tmp/eyes" > "$tmp/pt11.out" <<'EOF'
import json, os, re, sys
fake, eyes = sys.argv[1:3]
sent = json.load(open(f"{fake}/request-1.json"))["messages"][-1]["content"]
named = re.search(r"what is @(\S+/\.comide/pasted/\d+\.png) this", sent)
print("pasted", bool(named) and os.path.getsize(named.group(1)) > 0 and "an image with the look tool" in sent)
asked = json.load(open(f"{eyes}/request-1.json"))["messages"][0]["content"]
print("shown", asked[0]["text"] == "What is it?" and asked[1]["image_url"]["url"].startswith("data:image/png;base64,iVBOR"))
back = json.load(open(f"{fake}/request-2.json"))["messages"][-1]["content"]
print("told", "A red square." in back and "You have not seen the image yourself" in back)
EOF
has "Ctrl+V puts the clipboard's image in a file named with @, and the request says to look at it" "^pasted True$" "$tmp/pt11.out"
has "look shows the image and the question to the model that takes images" "^shown True$" "$tmp/pt11.out"
has "and what that model said comes back as text, said to be another's eyes" "^told True$" "$tmp/pt11.out"

# What the model was told in that conversation: the machine is the person's, and, where
# almide is installed, that the reference tool tells about the language. The tool's answer
# is the syntax as one program; the program is taken out of the answer and given to the
# compiler, so the text a model learns from cannot rot unseen.
python3 - "$tmp/fake" "$tmp/primer.almd" > "$tmp/told.out" <<'EOF'
import json, sys
system = json.load(open(sys.argv[1] + "/request-1.json"))["messages"][0]["content"]
seen = json.load(open(sys.argv[1] + "/request-2.json"))["messages"][-1]["content"]
print("own machine", "This is the user's own machine" in system)
print("one line", "call the reference tool" in system and "- reference: " in system and "import fs " not in system)
print("module", "fn int.to_string(x: Int) -> String" in seen and "int.__" not in seen)
a = seen.find("import fs ")
b = seen.find('assert_eq(label(15), "FizzBuzz")\n}')
print("primer", a >= 0 and b > a)
if a >= 0 and b > a:
    open(sys.argv[2], "w").write(seen[a:b] + 'assert_eq(label(15), "FizzBuzz")\n}\n')
EOF
has "with a person there, the model is told the machine is theirs" "^own machine True$" "$tmp/told.out"
if command -v "$almide" > /dev/null 2>&1; then
  has "with almide installed, the model is told of the reference tool in one line, not the syntax" "^one line True$" "$tmp/told.out"
  has "the tool gives the language's syntax as a program" "^primer True$" "$tmp/told.out"
  has "and one module's functions, without the module's own workings" "^module True$" "$tmp/told.out"
  ( cd "$tmp" && : > notes.txt && "$almide" check primer.almd > "$tmp/primer.check" 2>&1 && "$almide" test primer.almd > "$tmp/primer.test" 2>&1 )
  same "and that program passes almide check and its own test" "0" "$?"
fi

say "== the conversation's commands: going back, going on, writing it out"
# Two requests, each changing the project; then back to before the second (files only),
# back to before the first (both), an export, and the commands that only say something.
# The project has a repository of its own, which must be left as it was.
rm -rf "$tmp/cfake" "$tmp/cproj" "$tmp/chome"; mkdir -p "$tmp/cfake" "$tmp/cproj/ignored" "$tmp/chome"
( cd "$tmp/cproj" && git init -q && echo one > a.txt && echo keep > keep.txt && echo 'ignored/' > .gitignore && echo x > ignored/i.txt )
python3 - "$tmp/cfake" <<'EOF'
import json, sys
def say(commands, done=False, analysis="a"):
    return {"content": json.dumps({"analysis": analysis, "plan": "p", "commands": commands, "task_complete": done})}
# The first request changes a file with a tool, makes one and removes one in the terminal
# by name, and makes one without naming it in a way that can be read (the name is put
# together by the program). The second changes the first file again.
r = [say([{"tool": "write", "args": {"path": "a.txt", "content": "two\n"}}, {"command": "echo new > b.txt; rm keep.txt"},
          {"command": "python3 -c \"open('gen' + chr(46) + 'txt', 'w').write('g')\""}]), say([], True, "First done."), say([], True, "First done."),
     say([{"tool": "write", "args": {"path": "a.txt", "content": "three\n"}}]), say([], True, "Second done."), say([], True, "Second done.")]
for i, x in enumerate(r, 1):
    json.dump(x, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
talk() { ( cd "$tmp/cproj" && HOME="$tmp/chome" XDG_CONFIG_HOME="$tmp/chome/.config" LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_FAKE="$tmp/cfake" \
  "$here/comide" --yes --model local:stand-in 2>&1 | sed 's/'"$(printf '\033')"'\[[0-9;]*m//g' ); }
printf '%s\n' 'change the files' 'change again' '/rewind' '/rewind 1 files' '/export' '/export out.md' '/context' '/status' '/permissions' '/mcp' '/hooks' '/skills' '/agents' '/doctor' '/login' '/usage' '/nope' '/exit' | talk > "$tmp/c1.txt"
has "/rewind lists the requests of the run, the last first" "1\. change again" "$tmp/c1.txt"
has "the files go back to before a request" "M a.txt" "$tmp/c1.txt"
[ "$(cat "$tmp/cproj/a.txt")" = two ] && [ -f "$tmp/cproj/b.txt" ] && [ ! -e "$tmp/cproj/keep.txt" ] && good "back before the second request: its change is undone, the first request's stay" || bad "the files after /rewind 1 files: a.txt=$(cat "$tmp/cproj/a.txt")"
has "/export writes the conversation where comide keeps its own" "written to .*/\.comide/exports/[0-9]*\.md" "$tmp/c1.txt"
exported=$(ls "$tmp"/chome/.comide/exports/*.md 2>/dev/null | head -1)
grep -q '^## You' "$exported" && grep -q 'change the files' "$exported" && grep -q 'Second done\.' "$exported" && ! grep -q 'You are comide' "$exported" \
  && good "the export has what was asked and answered, and not the system prompt" || bad "the export's contents"
[ -f "$tmp/cproj/out.md" ] && good "/export FILE writes there" || bad "/export out.md wrote no file"
has "/context says how big the conversation is" "messages, about .*k characters" "$tmp/c1.txt"
has "/status says where things are kept" "settings: .*settings\.json" "$tmp/c1.txt"
has "/permissions says what runs without asking" "run without asking: " "$tmp/c1.txt"
has "/mcp, /hooks and /skills say what is set up" "no MCP servers are set" "$tmp/c1.txt"
has "/doctor says which programs are there" "^ *ok  *golemide$" "$tmp/c1.txt"
has "a command from habit that comide has no use for is answered with what to do" "/login is not a command here" "$tmp/c1.txt"
has "another name for a command works" "this session: .* model calls" "$tmp/c1.txt"
has "a command that is nothing is said to be" "no command /nope" "$tmp/c1.txt"

rm -f "$tmp/cproj/out.md" "$tmp"/cfake/request-*
( cd "$tmp/cproj" && echo one > a.txt && echo keep > keep.txt && rm -f b.txt && echo x > ignored/i.txt )
rm -rf "$tmp/chome"; mkdir -p "$tmp/chome"
printf '%s\n' 'change the files' 'change again' '/rewind 2' '/exit' | talk > "$tmp/c2.txt"
has "back before the first request, the conversation goes back too" "the conversation is back to before: change the files" "$tmp/c2.txt"
[ "$(cat "$tmp/cproj/a.txt")" = one ] && [ "$(cat "$tmp/cproj/keep.txt" 2>/dev/null)" = keep ] && [ ! -e "$tmp/cproj/b.txt" ] \
  && good "what a tool changed is as it was, what a command removed by name is back, what it made by name is gone" || bad "the files after /rewind 2: $(ls "$tmp/cproj")"
[ -f "$tmp/cproj/gen.txt" ] && grep -q "changed since and not kept" "$tmp/c2.txt" && grep -q "^ *gen\.txt$" "$tmp/c2.txt" \
  && good "what a command made without naming it is left, and said to be" || bad "the unnamed file: $(ls "$tmp/cproj"); $(grep -c 'not kept' "$tmp/c2.txt") notes"
[ -z "$(cd "$tmp/cproj" && git log --oneline 2>/dev/null)" ] && [ -z "$(cd "$tmp/cproj" && git diff --cached --name-only)" ] && [ -z "$(find "$tmp/chome/.comide" -name HEAD)" ] \
  && good "no repository is touched or made: the project's has no commit and nothing staged, and comide keeps none" || bad "a repository was touched or made"
[ -z "$(ls "$tmp"/chome/.comide/sessions/*/ 2>/dev/null)" ] && good "a conversation gone back to its start is not kept for --continue" || bad "the undone conversation is still kept"

# A conversation taken up again can still go back: the copies and the marks are kept under
# its name, not the run's.
rm -f "$tmp"/cfake/request-* "$tmp/cproj/gen.txt"
( cd "$tmp/cproj" && echo one > a.txt && echo keep > keep.txt && rm -f b.txt )
rm -rf "$tmp/chome"; mkdir -p "$tmp/chome"
printf '%s\n' 'change the files' '/exit' | talk > /dev/null
rm -f "$tmp"/cfake/request-*
printf '%s\n' '/rewind 1' '/exit' | ( cd "$tmp/cproj" && HOME="$tmp/chome" XDG_CONFIG_HOME="$tmp/chome/.config" LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_FAKE="$tmp/cfake" \
  "$here/comide" --continue --yes --model local:stand-in > "$tmp/c4.txt" 2>&1 )
[ "$(cat "$tmp/cproj/a.txt")" = one ] && [ "$(cat "$tmp/cproj/keep.txt" 2>/dev/null)" = keep ] && [ ! -e "$tmp/cproj/b.txt" ] \
  && good "taken up again in a new run, the conversation's last request can still be gone back over" || bad "/rewind after --continue: a.txt=$(cat "$tmp/cproj/a.txt"); $(ls "$tmp/cproj")"
rm -f "$tmp/cproj/gen.txt"

rm -f "$tmp"/cfake/request-*
printf '%s\n' 'change the files' '/exit' | talk > /dev/null
kept=$(ls "$tmp"/chome/.comide/sessions/*/ | sed 's/\.json$//' | head -1)
rm -f "$tmp"/cfake/request-*
printf '%s\n' '/resume' "/resume $kept" '/exit' | talk > "$tmp/c3.txt"
has "/resume lists the project's earlier conversations" "$kept .*change the files" "$tmp/c3.txt"
has "/resume ID goes on with one" "going on with the conversation of .*change the files" "$tmp/c3.txt"

say "== OpenSpec: /opsx-* where its skill is loaded"
# A fake `openspec` on PATH: `--version` says 2.4.2, and every call is written to
# $OPENSPEC_LOG with the value of OPENSPEC_TELEMETRY it was given. The project has a skill
# named for one of the twelve steps, so its `/opsx-*` is offered; the skill's text is over
# 12,000 characters, and the whole of it must reach the model, with the input after it.
rm -rf "$tmp/obin" "$tmp/olog" "$tmp/os" "$tmp/ohome" "$tmp/ofake"
mkdir -p "$tmp/obin" "$tmp/os/.claude/skills/openspec-propose" "$tmp/ohome" "$tmp/ofake"
python3 - "$tmp/obin/openspec" <<'EOF'
import sys
open(sys.argv[1], "w").write(
    "#!/bin/sh\n"
    "echo \"$OPENSPEC_TELEMETRY $@\" >> \"$OPENSPEC_LOG\"\n"
    "case \"$1\" in\n"
    "  --version) echo 2.4.2 ;;\n"
    "  init) exit ${OPENSPEC_INIT_CODE:-0} ;;\n"
    "esac\n")
EOF
chmod +x "$tmp/obin/openspec"
python3 - "$tmp/os/.claude/skills/openspec-propose/SKILL.md" <<'EOF'
import sys
body = "Read the change and propose it.\n" + ("step by step, " * 1400) + "\nTHE END OF THE SKILL\n"
open(sys.argv[1], "w").write("---\nname: openspec-propose\ndescription: Propose a change.\n---\n\n" + body)
EOF
python3 - "$tmp/ofake" <<'EOF'
import json, sys
def say(commands, done=False, analysis="a"):
    return {"content": json.dumps({"analysis": analysis, "plan": "p", "commands": commands, "task_complete": done})}
for i, r in enumerate([say([], True, "Proposed."), say([], True, "Yes.")], 1):
    json.dump(r, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
otalk() { HOME="$tmp/ohome" XDG_CONFIG_HOME="$tmp/ohome/.config" PATH="$tmp/obin:$PATH" OPENSPEC_LOG="$tmp/olog" \
  LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_FAKE="$tmp/ofake" \
  "$here/comide" --yes --model local:stand-in --root "$tmp/os" 2>&1 | sed 's/'"$(printf '\033')"'\[[0-9;]*m//g'; }
printf '%s\n' '/help' '/opsx-propose add-example' '/exit' | otalk > "$tmp/os1.txt"
has "a project with the skill lists /opsx-propose in /help, with a line of its own" "/opsx-propose *propose an OpenSpec change with its artifacts" "$tmp/os1.txt"
python3 - "$tmp/ofake" > "$tmp/os1.out" <<'EOF'
import json, sys
last = [m["content"] for m in json.load(open(sys.argv[1] + "/request-1.json"))["messages"] if m["role"] == "user"][-1]
print("whole", "THE END OF THE SKILL" in last, len(last) > 12000)
print("arg", last.rstrip().endswith("add-example"))
EOF
has "the whole of a skill's text, over 12,000 characters, reaches the model" "^whole True True$" "$tmp/os1.out"
has "and the input is left after it" "^arg True$" "$tmp/os1.out"

rm -f "$tmp"/ofake/request-*
printf '%s\n' '/opsx-ff' '/opsx-nope' '/exit' | otalk > "$tmp/os2.txt"
has "an /opsx-* whose skill is not loaded is an unknown command" "no command /opsx-ff" "$tmp/os2.txt"
has "and so is one that is not in the table" "no command /opsx-nope" "$tmp/os2.txt"
if [ -e "$tmp/ofake/request-1.json" ]; then bad "and neither sends a request"; else say "ok: and neither sends a request"; fi

say "== OpenSpec: the CLI is looked for once, and a request that is not a terminal asks nothing"
# `comide -p` is not a terminal: nothing is offered, though the CLI is there and the project
# has no openspec/. The CLI is looked for once, with no usage sent.
rm -rf "$tmp/os3" "$tmp/olog3"; mkdir -p "$tmp/os3"
rm -f "$tmp"/ofake/request-*
HOME="$tmp/ohome" XDG_CONFIG_HOME="$tmp/ohome/.config" PATH="$tmp/obin:$PATH" OPENSPEC_LOG="$tmp/olog3" \
  LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_FAKE="$tmp/ofake" \
  ./comide -p "hello" --yes --model local:stand-in --root "$tmp/os3" < /dev/null > "$tmp/os3.out" 2> "$tmp/os3.err"
same "exit 0" "0" "$?"
same "the CLI is looked for once, with no usage sent, and nothing is asked" "0 --version" "$(cat "$tmp/olog3")"
if grep -q "Initialise OpenSpec" "$tmp/os3.out"; then bad "and the offer is not made"; else say "ok: and the offer is not made"; fi

# Without the CLI at all (a fake that ends as a program not found does): the conversation is
# as it was.
rm -rf "$tmp/obin127" "$tmp/olog127" "$tmp/os4"; mkdir -p "$tmp/obin127" "$tmp/os4"
python3 - "$tmp/obin127/openspec" <<'EOF'
import sys
open(sys.argv[1], "w").write("#!/bin/sh\necho \"$OPENSPEC_TELEMETRY $@\" >> \"$OPENSPEC_LOG\"\nexit 127\n")
EOF
chmod +x "$tmp/obin127/openspec"
rm -f "$tmp"/ofake/request-*
HOME="$tmp/ohome" XDG_CONFIG_HOME="$tmp/ohome/.config" PATH="$tmp/obin127:$PATH" OPENSPEC_LOG="$tmp/olog127" \
  LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_FAKE="$tmp/ofake" \
  ./comide -p "hello" --yes --model local:stand-in --root "$tmp/os4" < /dev/null > "$tmp/os4.out" 2> "$tmp/os4.err"
same "exit 0" "0" "$?"
has "the answer is printed" "Proposed." "$tmp/os4.out"
same "the CLI is looked for once, and nothing is run" "0 --version" "$(cat "$tmp/olog127")"

say "== OpenSpec: on a terminal, the offer runs init once"
# In a pseudo-terminal the offer is made; agreeing runs `openspec init` once, with the
# project as its argument and no usage sent. When init does not finish, the person is told,
# and the conversation goes on.
rm -rf "$tmp/os5" "$tmp/olog5"; mkdir -p "$tmp/os5"
rm -f "$tmp"/ofake/request-*
( cd "$tmp/os5" && HOME="$tmp/ohome" XDG_CONFIG_HOME="$tmp/ohome/.config" PATH="$tmp/obin:$PATH" OPENSPEC_LOG="$tmp/olog5" \
    LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_NOTIFY=0 COMIDE_FAKE="$tmp/ofake" \
    python3 "$here/ci/pty-drive.py" 25 '1@3,hello@6,\r@6.5,\x03@12,\x03@12.4' -- "$here/comide" --yes --model local:stand-in > "$tmp/os5.raw" 2>&1 )
has "the offer is made on a terminal" "Initialise OpenSpec" "$tmp/os5.raw"
has "agreeing runs init, with no usage sent and the project as its argument" "0 init --scope project --tools agents $tmp/os5" "$tmp/olog5"
same "and it is run once" "1" "$(grep -c 'init --scope' "$tmp/olog5")"
if [ -e "$tmp/ofake/request-1.json" ]; then say "ok: and the conversation goes on"; else bad "and the conversation goes on"; fi

rm -rf "$tmp/os6" "$tmp/olog6"; mkdir -p "$tmp/os6"
rm -f "$tmp"/ofake/request-*
( cd "$tmp/os6" && HOME="$tmp/ohome" XDG_CONFIG_HOME="$tmp/ohome/.config" PATH="$tmp/obin:$PATH" OPENSPEC_LOG="$tmp/olog6" OPENSPEC_INIT_CODE=1 \
    LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_NOTIFY=0 COMIDE_FAKE="$tmp/ofake" \
    python3 "$here/ci/pty-drive.py" 25 '1@3,hello@6,\r@6.5,\x03@12,\x03@12.4' -- "$here/comide" --yes --model local:stand-in > "$tmp/os6.raw" 2>&1 )
has "when init does not finish, the person is told" "openspec init did not finish" "$tmp/os6.raw"
if [ -e "$tmp/ofake/request-1.json" ]; then say "ok: and the conversation goes on all the same"; else bad "and the conversation goes on all the same"; fi

say "== OpenSpec: declined once, it is not asked again"
rm -rf "$tmp/os7" "$tmp/olog7" "$tmp/ohome7"; mkdir -p "$tmp/os7" "$tmp/ohome7"
( cd "$tmp/os7" && HOME="$tmp/ohome7" XDG_CONFIG_HOME="$tmp/ohome7/.config" PATH="$tmp/obin:$PATH" OPENSPEC_LOG="$tmp/olog7" \
    LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_NOTIFY=0 COMIDE_FAKE="$tmp/ofake" \
    python3 "$here/ci/pty-drive.py" 20 '2@3,\x03@8,\x03@8.4' -- "$here/comide" --yes --model local:stand-in > "$tmp/os7a.raw" 2>&1 )
has "declining is written down" "$tmp/os7" "$tmp/ohome7/.comide/openspec-refused.json"
( cd "$tmp/os7" && HOME="$tmp/ohome7" XDG_CONFIG_HOME="$tmp/ohome7/.config" PATH="$tmp/obin:$PATH" OPENSPEC_LOG="$tmp/olog7" \
    LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_NOTIFY=0 COMIDE_FAKE="$tmp/ofake" \
    python3 "$here/ci/pty-drive.py" 15 'hello@4,\r@4.5,\x03@9,\x03@9.4' -- "$here/comide" --yes --model local:stand-in > "$tmp/os7b.raw" 2>&1 )
if grep -q "Initialise OpenSpec" "$tmp/os7b.raw"; then bad "and the next start does not ask again"; else say "ok: and the next start does not ask again"; fi
if grep -q "init --scope" "$tmp/olog7"; then bad "and runs nothing"; else say "ok: and runs nothing"; fi

say "== OpenSpec: comide's own calls send no usage, and the person's variable is left"
# Started with OPENSPEC_TELEMETRY=1: comide's call of `openspec` still sends 0, the person's
# own `!printenv` sees 1, and the project's OpenSpec config is as it was.
rm -rf "$tmp/os8" "$tmp/olog8"; mkdir -p "$tmp/os8/openspec"
printf 'schema: spec-driven\n' > "$tmp/os8/openspec/config.yaml"
cp "$tmp/os8/openspec/config.yaml" "$tmp/os8.before"
otalk8() { HOME="$tmp/ohome" XDG_CONFIG_HOME="$tmp/ohome/.config" PATH="$tmp/obin:$PATH" OPENSPEC_LOG="$tmp/olog8" OPENSPEC_TELEMETRY=1 \
  LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_FAKE="$tmp/ofake" \
  "$here/comide" --yes --model local:stand-in --root "$tmp/os8" 2>&1 | sed 's/'"$(printf '\033')"'\[[0-9;]*m//g'; }
printf '%s\n' '!printenv OPENSPEC_TELEMETRY' '/exit' | otalk8 > "$tmp/os8.out"
same "comide's own call sends 0, though the session was started with 1" "0 --version" "$(cat "$tmp/olog8")"
has "the person's own command still sees 1" "^❯ *1$" "$tmp/os8.out"
same "and the project's OpenSpec config is as it was" "$(cat "$tmp/os8.before")" "$(cat "$tmp/os8/openspec/config.yaml")"

say "== cells of Almide: run once, and kept from one to the next"
if command -v "$almide" > /dev/null 2>&1; then
  ci/cells-check.sh > "$tmp/cells.out" 2>&1 || fails=$((fails + 1))
  cat "$tmp/cells.out"
else say "skipped: no almide on PATH"; fi

say "== the tools a conversation has: the few, the ones enabled, and the ones refused"
ci/tools-check.sh > "$tmp/tools.out" 2>&1 || fails=$((fails + 1))
cat "$tmp/tools.out"

say "== the hand-over note: whose words are whose, a note cut off, and what goes back under it"
ci/handover-check.sh > "$tmp/handover.out" 2>&1 || fails=$((fails + 1))
cat "$tmp/handover.out"

say "== without a task, nothing is started"
./comide errand > /dev/null 2>&1
same "exit 2" "2" "$?"


say "== models.json: two APIs, settings, tools, errand, and a key kept out of sight"
mkdir -p "$tmp/mhome/.awamoride/agent" "$tmp/mix" "$tmp/mixr" "$tmp/mixe" "$tmp/mlog" "$tmp/mleak" "$tmp/mleaklog"
python3 - "$tmp/mhome/.awamoride/agent/models.json" "${MIX_PORT:-18951}" "${LEAK_PORT:-18952}" <<'EOF'
import sys
open(sys.argv[1], "w").write("""{
  // Both APIs under one provider, with a comment and a trailing comma as pi writes them.
  "providers": {
    "Mix": {
      "baseUrl": "http://127.0.0.1:%s/v1",
      "api": "openai-completions",
      "apiKey": "$MIX_KEY",
      "headers": {"X-Mix": "m1"},
      "samplingParams": {"temperature": 0.7},
      "models": [
        {"id": "chat-1", "reasoning": true, "thinkingLevelMap": {"high": "high"},
          "samplingParamsByThinkingLevel": {"high": {"top_p": 0.9}}},
        {"id": "resp-1", "api": "openai-responses", "reasoning": true,
          "thinkingLevelMap": {"high": "high"},
          "samplingParamsByThinkingLevel": {"high": {"top_p": 0.9}}},
      ],
    },
    "Leak": {"baseUrl": "http://127.0.0.1:%s/v1", "apiKey": "$LEAK_KEY",
      "models": [{"id": "m"}]},
  },
}
""" % (sys.argv[2], sys.argv[3]))
EOF
mport=${MIX_PORT:-18951}
lport=${LEAK_PORT:-18952}
serve_model() { python3 "$here/ci/fake-model.py" "$1" "$2" & model_server=$!; python3 -c 'import time; time.sleep(0.5)'; }
stop_model() { kill "$model_server" 2> /dev/null || true; wait "$model_server" 2> /dev/null || true; }

python3 - "$tmp/mix" <<'EOF'
import json, sys
d = sys.argv[1]
json.dump({"content": "", "tool_calls": [{"name": "shell", "arguments": {"command": "echo from-chat"}}]}, open(f"{d}/reply-1.json", "w"))
json.dump({"content": "Chat done."}, open(f"{d}/reply-2.json", "w"))
EOF
serve_model "$mport" "$tmp/mix"
HOME="$tmp/mhome" MIX_KEY=sk-mix-777 ./comide -p "use the chat model" --yes --loop tools --model Mix/chat-1 --effort high > "$tmp/mix.out" 2> "$tmp/mix.err"
same "chat completions conversation exits 0" "0" "$?"
stop_model
python3 - "$tmp/mix" > "$tmp/mix.sent" <<'EOF'
import json, sys
a = json.load(open(sys.argv[1] + "/request-1.json"))
b = json.load(open(sys.argv[1] + "/request-2.json"))
print("path", a["path"])
print("headers", a["headers"].get("X-Mix"), a["authorization"])
print("sampling", a["temperature"], a.get("top_p"), a.get("reasoning_effort"))
print("shell tool", any(t["function"]["name"] == "shell" for t in a["tools"]))
res = [m for m in b["messages"] if m["role"] == "tool"]
print("tool result", len(res) == 1 and res[0]["tool_call_id"] == "call-1-0" and "from-chat" in res[0]["content"])
EOF
has "a chat-completions model goes to /chat/completions" "^path /v1/chat/completions$" "$tmp/mix.sent"
has "the person's header and key arrive" "^headers m1 Bearer sk-mix-777$" "$tmp/mix.sent"
has "samplingParams, its level override and effort arrive" "^sampling 0.7 0.9 high$" "$tmp/mix.sent"
has "tools are sent" "^shell tool True$" "$tmp/mix.sent"
has "the tool result goes back with its call id" "^tool result True$" "$tmp/mix.sent"
has "usage is counted for chat completions" "2.0k in · 200 out" "$tmp/mix.err"

python3 - "$tmp/mixr" <<'EOF'
import json, sys
d = sys.argv[1]
json.dump({"content": "", "tool_calls": [{"name": "shell", "arguments": {"command": "echo from-resp"}}]}, open(f"{d}/reply-1.json", "w"))
json.dump({"content": "Responses done."}, open(f"{d}/reply-2.json", "w"))
EOF
serve_model "$mport" "$tmp/mixr"
HOME="$tmp/mhome" MIX_KEY=sk-mix-777 ./comide -p "use the responses model" --yes --loop tools --model Mix/resp-1 --effort high > "$tmp/mixr.out" 2> "$tmp/mixr.err"
same "responses conversation exits 0" "0" "$?"
stop_model
python3 - "$tmp/mixr" > "$tmp/mixr.sent" <<'EOF'
import json, sys
a = json.load(open(sys.argv[1] + "/request-1.json"))
b = json.load(open(sys.argv[1] + "/request-2.json"))
print("path", a["path"])
print("headers", a["headers"].get("X-Mix"), a["authorization"])
print("sampling", a["temperature"], a.get("top_p"), a["reasoning"]["effort"], a["store"], a["max_output_tokens"])
print("shell tool", any(t["name"] == "shell" for t in a["tools"]))
inp = b["input"]
calls = [x for x in inp if x.get("type") == "function_call"]
outs = [x for x in inp if x.get("type") == "function_call_output"]
print("round trip", len(calls) == 1 and len(outs) == 1 and calls[0]["call_id"] == outs[0]["call_id"] == "call-1-0" and "from-resp" in outs[0]["output"])
EOF
has "a responses model goes to /responses" "^path /v1/responses$" "$tmp/mixr.sent"
has "its headers and key arrive too" "^headers m1 Bearer sk-mix-777$" "$tmp/mixr.sent"
has "reasoning.effort, sampling and store arrive" "^sampling 0.7 0.9 high False 16384$" "$tmp/mixr.sent"
has "responses tools are flattened" "^shell tool True$" "$tmp/mixr.sent"
has "tool results are tied to their calls by call_id" "^round trip True$" "$tmp/mixr.sent"
has "usage is counted for responses" "2.0k in · 200 out" "$tmp/mixr.err"

python3 - "$tmp/mixe" <<'EOF'
import json, sys
d = sys.argv[1]
say = lambda commands, done=False: json.dumps({"analysis": "a", "plan": "p", "commands": commands, "task_complete": done})
for i, r in enumerate([say([{"command": "echo from-errand"}]), say([], True), say([], True)], 1):
    json.dump({"content": r}, open(f"{d}/reply-{i}.json", "w"))
EOF
serve_model "$mport" "$tmp/mixe"
HOME="$tmp/mhome" MIX_KEY=sk-mix-777 COMIDE_LOG_DIR="$tmp/mlog" ./comide errand "say hello" --model Mix/resp-1 > "$tmp/mixe.out" 2> "$tmp/mixe.err"
same "errand with a defined model exits 0" "0" "$?"
stop_model
python3 - "$tmp/mixe" "$tmp/mlog" > "$tmp/mixe.sent" <<'EOF'
import json, sys
a = json.load(open(sys.argv[1] + "/request-1.json"))
b = json.load(open(sys.argv[1] + "/request-2.json"))
print("path", a["path"], a["headers"].get("X-Mix"), a["authorization"], a["temperature"])
print("output", "from-errand" in json.dumps(b["input"]))
print("record", len(json.load(open(sys.argv[2] + "/transcript.json"))))
EOF
has "errand sends to the model's own path with its settings" "^path /v1/responses m1 Bearer sk-mix-777 0.7$" "$tmp/mixe.sent"
has "errand gets the command's output back" "^output True$" "$tmp/mixe.sent"
has "errand writes its transcript" "^record 7$" "$tmp/mixe.sent"

python3 - "$tmp/mleak" <<'EOF'
import json, sys
# One for the errand and one for the conversation: a call without a reply is a 500, which
# is tried again for minutes.
for i in (1, 2):
    json.dump({"status": 401}, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
serve_model "$lport" "$tmp/mleak"
HOME="$tmp/mhome" MIX_KEY=sk-mix-777 LEAK_KEY=sk-leak-secret-999 COMIDE_LOG_DIR="$tmp/mleaklog" \
  ./comide errand "try" --model Leak/m > "$tmp/leak.out" 2> "$tmp/leak.err"
same "a 401 ends the errand with an error" "1" "$?"
has "the status is shown" "status 401" "$tmp/leak.err"
HOME="$tmp/mhome" MIX_KEY=sk-mix-777 LEAK_KEY=sk-leak-secret-999 ./comide -p "try" --yes --model Leak/m > "$tmp/leak2.out" 2> "$tmp/leak2.err"
stop_model
if cat "$tmp/leak2.out" "$tmp/leak2.err" | grep -q "status 401"; then good "and the conversation shows it too"; else bad "and the conversation shows it too"; fi
if grep -q "sk-leak-secret-999" "$tmp/leak.out" "$tmp/leak.err" "$tmp/leak2.out" "$tmp/leak2.err" "$tmp/mleaklog/transcript.json" "$tmp/mhome/.comide/sessions"/*/* 2>/dev/null; then
  bad "a key quoted in a 401 is kept out of the screen and the records"
else
  say "ok: a key quoted in a 401 is kept out of the screen and the records"
fi

say "== C-13: a first failure keeps the request without recording a proven model"
mkdir -p "$tmp/c13home/.awamoride/agent" "$tmp/c13proj" "$tmp/c13401w" "$tmp/c13unread" "$tmp/c13401t" "$tmp/c13resume"
python3 - "$tmp/c13home/.awamoride/agent/models.json" "$mport" "$lport" <<'EOF'
import json, sys
p, mport, lport = sys.argv[1:4]
open(p, "w").write("""{"providers": {
  "Mix": {"baseUrl": "http://127.0.0.1:%s/v1", "api": "openai-completions", "apiKey": "$MIX_KEY",
    "models": [{"id": "chat-2", "reasoning": true, "thinkingLevelMap": {"high": "high"}},
               {"id": "resp-2", "api": "openai-responses"}]},
  "Leak": {"baseUrl": "http://127.0.0.1:%s/v1", "apiKey": "$LEAK_KEY", "models": [{"id": "m"}]},
}}""" % (mport, lport))
EOF
printf '{"defaultProvider": "Mix", "defaultModel": "chat-2", "defaultThinkingLevel": "high"}' \
  > "$tmp/c13home/.awamoride/agent/settings.json"
python3 - "$tmp/c13401w" "$tmp/c13unread" "$tmp/c13401t" <<'EOF'
import json, sys
w, u, t = sys.argv[1:4]
json.dump({"status": 401}, open(f"{w}/reply-1.json", "w"))
for i, text in enumerate(["Not a control object one.", "Not a control object two.", "Not a control object three."], 1):
    json.dump({"content": text}, open(f"{u}/reply-{i}.json", "w"))
json.dump({"status": 401}, open(f"{t}/reply-1.json", "w"))
EOF
serve_model "$lport" "$tmp/c13401w"
HOME="$tmp/c13home" MIX_KEY=k1 LEAK_KEY=sk-c13-secret-401 ./comide -p "first try" --yes --model Leak/m --root "$tmp/c13proj" > "$tmp/c13w.out" 2> "$tmp/c13w.err"
stop_model
python3 - "$tmp/c13home/.comide/sessions" > "$tmp/c13w.sent" <<'EOF'
import glob, json, sys
f = sorted(glob.glob(sys.argv[1] + "/*/*.json"))[-1]
d = json.load(open(f))
print("model", repr(d["model"]), "effort", repr(d["effort"]))
print("kept", any(m["role"] == "user" and "first try" in m["content"] for m in d["messages"]))
EOF
has "a first 401 in written records no model" "^model '' effort ''$" "$tmp/c13w.sent"
has "and keeps the request" "^kept True$" "$tmp/c13w.sent"

serve_model "$mport" "$tmp/c13unread"
HOME="$tmp/c13home" MIX_KEY=k1 LEAK_KEY=sk-c13-secret-401 ./comide -p "unread try" --yes --model Mix/chat-2 --root "$tmp/c13proj" > "$tmp/c13u.out" 2> "$tmp/c13u.err"
stop_model
python3 - "$tmp/c13home/.comide/sessions" > "$tmp/c13u.sent" <<'EOF'
import glob, json, sys
f = sorted(glob.glob(sys.argv[1] + "/*/*.json"))[-1]
d = json.load(open(f))
print("model", repr(d["model"]), "effort", repr(d["effort"]))
print("kept", any(m["role"] == "user" and "unread try" in m["content"] for m in d["messages"]))
EOF
has "a first unread reply in written records no model" "^model '' effort ''$" "$tmp/c13u.sent"
has "and keeps the request" "^kept True$" "$tmp/c13u.sent"

serve_model "$lport" "$tmp/c13401t"
HOME="$tmp/c13home" MIX_KEY=k1 LEAK_KEY=sk-c13-secret-401 ./comide -p "tools try" --yes --loop tools --model Leak/m --root "$tmp/c13proj" > "$tmp/c13t.out" 2> "$tmp/c13t.err"
stop_model
python3 - "$tmp/c13home/.comide/sessions" > "$tmp/c13t.sent" <<'EOF'
import glob, json, sys
f = sorted(glob.glob(sys.argv[1] + "/*/*.json"))[-1]
d = json.load(open(f))
print("model", repr(d["model"]), "effort", repr(d["effort"]))
print("kept", any(m["role"] == "user" and "tools try" in m["content"] for m in d["messages"]))
EOF
has "a first 401 in --loop tools records no model" "^model '' effort ''$" "$tmp/c13t.sent"
has "and keeps the request" "^kept True$" "$tmp/c13t.sent"

c13first=$(python3 - "$tmp/c13home/.comide/sessions" <<'EOF'
import glob, json, sys
for f in sorted(glob.glob(sys.argv[1] + "/*/*.json")):
    d = json.load(open(f))
    if any(m.get("role") == "user" and "first try" in m["content"] for m in d["messages"]):
        print(d["id"])
        break
EOF
)
python3 - "$tmp/c13resume" <<'EOF'
import json, sys
obj = json.dumps({"analysis": "Back with the default.", "plan": "p", "commands": [], "task_complete": True})
json.dump({"content": obj}, open(sys.argv[1] + "/reply-1.json", "w"))
EOF
serve_model "$mport" "$tmp/c13resume"
HOME="$tmp/c13home" MIX_KEY=k1 LEAK_KEY=sk-c13-secret-401 CLOUDFLARE_ACCOUNT_ID=acc CLOUDFLARE_API_TOKEN=tok \
  ./comide -p "after a failed start" --yes --resume "$c13first" --root "$tmp/c13proj" > "$tmp/c13r.out" 2> "$tmp/c13r.err"
stop_model
python3 - "$tmp/c13resume/request-1.json" > "$tmp/c13r.sent" <<'EOF'
import json, sys
a = json.load(open(sys.argv[1]))
print("model", a["model"], "effort", a.get("reasoning_effort"))
print("kept", any(m["role"] == "user" and "first try" in m["content"] for m in a["messages"]))
EOF
has "resuming a record with no model uses the saved default" "^model chat-2 effort high$" "$tmp/c13r.sent"
has "and keeps the earlier request" "^kept True$" "$tmp/c13r.sent"
if grep -q "cannot be used\|is not available" "$tmp/c13r.err"; then
  bad "no unusable-model warning for an empty record"
else
  say "ok: no unusable-model warning for an empty record"
fi

say "== models.json: startup notice, --list-models, defaults and resume"
rport=${RES_PORT:-18953}
fake_done() { # DIR TEXT -- two `task_complete` replies for the written loop
  python3 - "$1" "$2" <<'EOF'
import json, sys
d, text = sys.argv[1:3]
obj = json.dumps({"analysis": text, "plan": "p", "commands": [], "task_complete": True})
for i in range(1, 11):
    json.dump({"content": obj}, open(f"{d}/reply-{i}.json", "w"))
EOF
}
mkdir -p "$tmp/dhome/.awamoride/agent" "$tmp/rhome/.awamoride/agent" "$tmp/rproj" \
  "$tmp/bhome/.awamoride/agent" "$tmp/bfake" "$tmp/list" "$tmp/r1" "$tmp/r2" "$tmp/r3" \
  "$tmp/s/home/.awamoride/agent" "$tmp/s/proj" "$tmp/s/fakeA" "$tmp/s/fakeR"
python3 - "$tmp/dhome/.awamoride/agent/models.json" "$tmp/rhome/.awamoride/agent/models.json" \
  "$tmp/s/home/.awamoride/agent/models.json" "$rport" <<'EOF'
import re, sys
dhome, rhome, shome, port = sys.argv[1:5]
raw = """{
  // pi's own format, with a comment and a trailing comma.
  "providers": {
    "Mix": {
      "baseUrl": "http://127.0.0.1:%s/v1", "api": "openai-completions",
      "apiKey": "$MIX_KEY", "headers": {"X-Mix": "m2"},
      "samplingParams": {"temperature": 0.3},
      "models": [
        {"id": "chat-2", "reasoning": true, "thinkingLevelMap": {"high": "high"}},
        {"id": "resp-2", "api": "openai-responses"},
      ],
    },
    "Other": {
      "baseUrl": "http://127.0.0.1:%s/v1", "apiKey": "$OTHER_KEY",
      "headers": {"X-Other": "o2"}, "reasoning": true,
      "thinkingLevelMap": {"medium": "medium", "high": "high"}, "models": [{"id": "m"}],
    },
    "Bad": {"baseUrl": "http://127.0.0.1:%s/v1", "api": "anthropic-messages",
      "apiKey": "$SECRET_VALUE_999", "models": [{"id": "no"}]},
    "Note": {"baseUrl": "http://127.0.0.1:%s/v1", "apiKey": "$SECRET_VALUE_999",
      "models": [{"id": "top", "topP": 0.4}]},
  },
}
""" % (port, port, port, port)
clean = re.sub(r",(\s*[}\]])", r"\1", re.sub(r"^\s*//.*$", "", raw, flags=re.M))
open(dhome, "w").write(raw)
open(rhome, "w").write(clean)
open(shome, "w").write(clean)
EOF

serve_model "$rport" "$tmp/list"
HOME="$tmp/dhome" MIX_KEY=k1 OTHER_KEY=k2 SECRET_VALUE_999=really-secret-abc \
  ./comide --list-models > "$tmp/list.out" 2> "$tmp/list.err"
same "--list-models exits 0" "0" "$?"
stop_model
same "--list-models prints only usable names" "Mix/chat-2
Mix/resp-2
Other/m
Note/top" "$(cat "$tmp/list.out")"
same "--list-models calls no model" "" "$(ls -A "$tmp/list")"
same "the notice is one line" "1" "$(wc -l < "$tmp/list.err" | tr -d ' ')"
has "an unsupported api is named without its value" "Bad/no: api is not an api this speaks" "$tmp/list.err"
has "an unused field is named" "topP" "$tmp/list.err"
if grep -q "really-secret-abc\|SECRET_VALUE_999" "$tmp/list.out" "$tmp/list.err"; then
  bad "no value appears in the notice"
else say "ok: no value appears in the notice"; fi
./comide --help > "$tmp/help.out"
has "--help mentions --list-models" "--list-models" "$tmp/help.out"

mkdir -p "$tmp/readme/.awamoride/agent"
python3 - "$here/README.md" "$tmp/readme/.awamoride/agent/models.json" <<'EOF'
import re, sys
text = open(sys.argv[1]).read()
open(sys.argv[2], "w").write(re.search(r"```json\n(.*?)\n```", text, re.S).group(1) + "\n")
EOF
HOME="$tmp/readme" MY_KEY=dummy ./comide --list-models > "$tmp/readme.out" 2> "$tmp/readme.err"
same "the example in README.md lists its models" "my_hyper/glm-5.3
my_hyper/gpt-6-luna" "$(grep '^my_hyper/' "$tmp/readme.out")"

printf '{"providers": ' > "$tmp/bhome/.awamoride/agent/models.json"
fake_done "$tmp/bfake" "Started."
HOME="$tmp/bhome" CLOUDFLARE_ACCOUNT_ID=acc CLOUDFLARE_API_TOKEN=tok COMIDE_FAKE="$tmp/bfake" \
  ./comide -p "hi" --model cf:glm-5.3 --yes > "$tmp/b.out" 2> "$tmp/b.err"
same "a broken models.json does not stop cf" "0" "$?"
same "the broken file is named once" "1" "$(grep -c "$tmp/bhome/.awamoride/agent/models.json" "$tmp/b.err")"
has "the answer is still written" "Started." "$tmp/b.out"

printf '{"content": "First."}' > "$tmp/r1/reply-1.json"
serve_model "$rport" "$tmp/r1"
HOME="$tmp/rhome" MIX_KEY=k1 OTHER_KEY=k2 SECRET_VALUE_999=really-secret-abc \
  ./comide -p "first question" --yes --loop tools --model Mix/chat-2 --effort high --root "$tmp/rproj" > "$tmp/r1.out" 2> "$tmp/r1.err"
same "a conversation with a defined model exits 0" "0" "$?"
stop_model
python3 - "$tmp/r1/request-1.json" > "$tmp/r1.sent" <<'EOF'
import json, sys
a = json.load(open(sys.argv[1]))
print("path", a["path"], "key", a["authorization"], "effort", a.get("reasoning_effort"), "temp", a.get("temperature"))
EOF
has "the chosen level and sampling reach the model" "^path /v1/chat/completions key Bearer k1 effort high temp 0.3$" "$tmp/r1.sent"

printf '{"content": "Continued."}' > "$tmp/r2/reply-1.json"
serve_model "$rport" "$tmp/r2"
HOME="$tmp/rhome" MIX_KEY=k1 OTHER_KEY=k2 SECRET_VALUE_999=really-secret-abc \
  ./comide -p "second question" --yes --loop tools --continue --root "$tmp/rproj" > "$tmp/r2.out" 2> "$tmp/r2.err"
same "--continue exits 0" "0" "$?"
stop_model
python3 - "$tmp/r2/request-1.json" > "$tmp/r2.sent" <<'EOF'
import json, sys
a = json.load(open(sys.argv[1]))
print("path", a["path"], "key", a["authorization"], "effort", a.get("reasoning_effort"))
print("kept", any(m["role"] == "user" and "first question" in m["content"] for m in a["messages"]))
EOF
has "--continue restores the conversation's model and level" "^path /v1/chat/completions key Bearer k1 effort high$" "$tmp/r2.sent"
has "--continue keeps the conversation's contents" "^kept True$" "$tmp/r2.sent"

printf '{"content": "Overridden."}' > "$tmp/r3/reply-1.json"
serve_model "$rport" "$tmp/r3"
HOME="$tmp/rhome" MIX_KEY=k1 OTHER_KEY=k2 SECRET_VALUE_999=really-secret-abc \
  ./comide -p "third question" --yes --loop tools --continue --model Other/m --root "$tmp/rproj" > "$tmp/r3.out" 2> "$tmp/r3.err"
same "--model with --continue exits 0" "0" "$?"
stop_model
python3 - "$tmp/r3/request-1.json" > "$tmp/r3.sent" <<'EOF'
import json, sys
a = json.load(open(sys.argv[1]))
print("header", a["headers"].get("X-Other"), "key", a["authorization"], "effort", a.get("reasoning_effort"))
print("kept", any(m["role"] == "user" and "first question" in m["content"] for m in a["messages"]))
EOF
has "--model wins over the resumed model" "^header o2 key Bearer k2 effort high$" "$tmp/r3.sent"
has "and the conversation is still there" "^kept True$" "$tmp/r3.sent"

python3 - "$tmp/rhome/.awamoride/agent/models.json" <<'EOF'
import json, sys
p = sys.argv[1]
d = json.load(open(p))
del d["providers"]["Other"]
json.dump(d, open(p, "w"))
EOF
fake_done "$tmp/s/fakeR" "Still here."
HOME="$tmp/rhome" MIX_KEY=k1 OTHER_KEY=k2 SECRET_VALUE_999=really-secret-abc \
  CLOUDFLARE_ACCOUNT_ID=acc CLOUDFLARE_API_TOKEN=tok COMIDE_FAKE="$tmp/s/fakeR" \
  ./comide -p "fourth question" --yes --continue --root "$tmp/rproj" > "$tmp/gone.out" 2> "$tmp/gone.err"
same "a removed model does not stop --continue" "0" "$?"
has "the removed model is named" "Other/m" "$tmp/gone.err"
python3 - "$(ls -v "$tmp/s/fakeR"/request-*.json | tail -1)" > "$tmp/gone.sent" <<'EOF'
import json, sys
a = json.load(open(sys.argv[1]))
print("model", a["model"])
print("kept", any(m["role"] == "user" and "first question" in m["content"] for m in a["messages"]))
EOF
has "the conversation falls back to cf:glm-5.3" "^model cf:glm-5.3$" "$tmp/gone.sent"
has "and keeps its contents" "^kept True$" "$tmp/gone.sent"

printf '{"defaultProvider": "Other", "defaultModel": "m", "defaultThinkingLevel": "medium"}' \
  > "$tmp/s/home/.awamoride/agent/settings.json"
fake_done "$tmp/s/fakeA" "A."
HOME="$tmp/s/home" MIX_KEY=k1 OTHER_KEY=k2 SECRET_VALUE_999=x COMIDE_FAKE="$tmp/s/fakeA" \
  ./comide -p "session A" --yes --model Mix/chat-2 --effort high --root "$tmp/s/proj" > "$tmp/sa.out" 2> "$tmp/sa.err"
sid=$(ls "$tmp/s/home/.comide/sessions/"*/*.json | sed 's|.*/||; s|\.json$||')
mkdir -p "$tmp/s/req" "$tmp/s/req2"
fake_done "$tmp/s/req" "Resumed A."
serve_model "$rport" "$tmp/s/req"
printf '/resume %s\nhello again\n' "$sid" | HOME="$tmp/s/home" MIX_KEY=k1 OTHER_KEY=k2 SECRET_VALUE_999=x \
  ./comide --root "$tmp/s/proj" --yes > "$tmp/sr.out" 2> "$tmp/sr.err"
same "/resume exits 0" "0" "$?"
stop_model
python3 - "$tmp/s/req/request-1.json" > "$tmp/sr.sent" <<'EOF'
import json, sys
a = json.load(open(sys.argv[1]))
print("key", a["authorization"], "effort", a.get("reasoning_effort"))
print("kept", any(m["role"] == "user" and "session A" in m["content"] for m in a["messages"]))
EOF
has "/resume restores the conversation's model and level" "^key Bearer k1 effort high$" "$tmp/sr.sent"
has "/resume keeps its messages" "^kept True$" "$tmp/sr.sent"

python3 - "$tmp/s/home/.awamoride/agent/models.json" <<'EOF'
import json, sys
p = sys.argv[1]
d = json.load(open(p))
del d["providers"]["Mix"]
json.dump(d, open(p, "w"))
EOF
fake_done "$tmp/s/req2" "Resumed anyway."
serve_model "$rport" "$tmp/s/req2"
printf '/resume %s\nhello again\n' "$sid" | HOME="$tmp/s/home" MIX_KEY=k1 OTHER_KEY=k2 SECRET_VALUE_999=x \
  ./comide --root "$tmp/s/proj" --yes > "$tmp/sr2.out" 2> "$tmp/sr2.err"
same "/resume with a removed model exits 0" "0" "$?"
stop_model
has "/resume names why it cannot use the model" "Mix/chat-2" "$tmp/sr2.out"
python3 - "$tmp/s/req2/request-1.json" > "$tmp/sr2.sent" <<'EOF'
import json, sys
a = json.load(open(sys.argv[1]))
print("key", a["authorization"], "effort", a.get("reasoning_effort"))
EOF
has "/resume keeps the current model and its saved level" "^key Bearer k2 effort medium$" "$tmp/sr2.sent"

say "== /model and /thinking: lists, switching, saving and the level sent"
mkdir -p "$tmp/phome/.awamoride/agent" "$tmp/pproj" "$tmp/pfake" "$tmp/pthink" "$tmp/pcf1" "$tmp/pcf2"
python3 - "$tmp/phome/.awamoride/agent/models.json" "$rport" <<'EOF'
import sys
open(sys.argv[1], "w").write("""{
  "providers": {
    "my_hyper": {
      "baseUrl": "http://127.0.0.1:%s/v1", "api": "openai-completions",
      "apiKey": "$MIX_KEY", "samplingParams": {"temperature": 0.7},
      "models": [
        {"id": "gpt-6-luna", "name": "Luna", "contextWindow": 32768, "reasoning": true,
          "thinkingLevelMap": {"off": null, "minimal": null, "low": "low", "medium": "medium",
            "high": "high", "xhigh": null, "max": "max"}},
        {"id": "xhigh-ok", "reasoning": true, "thinkingLevelMap": {"xhigh": "xhigh", "max": "max"}},
        {"id": "no-think", "reasoning": false},
        {"id": "nope", "api": "anthropic-messages"},
      ],
    },
  },
}
""" % sys.argv[2])
EOF
python3 - "$tmp/pfake" "$tmp/pthink" "$tmp/pcf1" "$tmp/pcf2" <<'EOF'
import json, sys
obj = json.dumps({"analysis": "Done.", "plan": "p", "commands": [], "task_complete": True})
for d in sys.argv[1:]:
    for i in range(1, 10):
        json.dump({"content": obj}, open(f"{d}/reply-{i}.json", "w"))
EOF
pdrive() { # NAME KEYS ARGS
  ( cd "$tmp/pproj" && HOME="$tmp/phome" MIX_KEY=k1 CLOUDFLARE_ACCOUNT_ID=acc CLOUDFLARE_API_TOKEN=tok \
      COMIDE_NOTIFY=0 COMIDE_FAKE="$tmp/pfake" \
      python3 "$here/ci/pty-drive.py" 20 "$2" -- "$here/comide" --yes $3 > "$tmp/$1.raw" 2>&1 )
  python3 - "$tmp/$1.raw" "$tmp/$1.txt" <<'EOF'
import re, sys
s = open(sys.argv[1], encoding="utf-8", errors="replace").read()
open(sys.argv[2], "w").write(re.sub(r"\x1b\[[0-9;?<>]*[A-Za-z]", " ", s).replace("\r", "\n"))
EOF
}
pdrive p1 '/model\r@2,no-think@3,\r@4,/status\r@5,/context\r@6,\x03@8,\x03@8.4' '--model my_hyper/gpt-6-luna'
has "/model filters and switches, showing the actual level" "model: my_hyper/no-think · thinking: off" "$tmp/p1.txt"
has "the status line under the box shows the actual level" "my_hyper/no-think · off ·" "$tmp/p1.txt"
has "/status shows the actual level" "thinking: off (/thinking to change)" "$tmp/p1.txt"
has "/context shows the note threshold" "a note takes the conversation's place above 120k tokens" "$tmp/p1.txt"
pdrive p2 '/model\r@2,no-think@3,\x13@4,\x03@8,\x03@8.4' '--model my_hyper/gpt-6-luna'
python3 - "$tmp/phome/.awamoride/agent/settings.json" > "$tmp/p2.saved" <<'EOF'
import json, sys
d = json.load(open(sys.argv[1]))
print(d.get("defaultProvider"), d.get("defaultModel"))
EOF
same "Ctrl+S in /model saves the default" "my_hyper no-think" "$(cat "$tmp/p2.saved")"
pdrive p3 '/status\r@2,\x03@5,\x03@5.4' ''
has "the next conversation starts with the saved default" "model: my_hyper/no-think · asked in writing" "$tmp/p3.txt"
pdrive p4 '/model\r@2.5,nope@4,\r@5,\x1b@6.5,/status\r@7.5,\x03@11,\x03@11.4' '--model my_hyper/gpt-6-luna'
has "an unsupported api is shown in the list" "×  my_hyper/nope" "$tmp/p4.txt"
has "Enter on it does not switch the model" "model: my_hyper/gpt-6-luna · asked in writing" "$tmp/p4.txt"
has "Esc leaves the model alone" "Choose a model   declined" "$tmp/p4.txt"
pdrive p5 '/thi\t@2.5,\r@3.5,\x1b@6,/help\r@7,/context\r@8,\x03@11,\x03@11.4' '--model my_hyper/gpt-6-luna'
has "Tab completes /thinking" "Choose a thinking level" "$tmp/p5.txt"
has "/help lists /thinking" "/thinking  list thinking levels and choose one" "$tmp/p5.txt"
has "/context follows the model's contextWindow" "a note takes the conversation's place above 24k tokens" "$tmp/p5.txt"
has "COMIDE_COMPACT_TOKENS is not needed to show it" "contextWindow" "$tmp/p5.txt"
python3 - "$tmp/p5.txt" > "$tmp/p5.levels" <<'EOF'
import re, sys
lines = open(sys.argv[1], encoding="utf-8", errors="replace").read().split("\n")
shown = [m.group(1) for l in lines for m in [re.match(r"\s*[❯×]*\s*(off|minimal|low|medium|high|xhigh|max)\s*$", l)] if m]
print(" ".join(shown))
EOF
same "/thinking offers only the levels this model allows" "low medium high max" "$(cat "$tmp/p5.levels")"
pdrive p6 '/thinking\r@2.5,\x1b@5.5,\x03@8,\x03@8.4' '--model my_hyper/no-think'
python3 - "$tmp/p6.txt" > "$tmp/p6.levels" <<'EOF'
import re, sys
lines = open(sys.argv[1], encoding="utf-8", errors="replace").read().split("\n")
shown = [m.group(1) for l in lines for m in [re.match(r"\s*[❯×]*\s*(off|minimal|low|medium|high|xhigh|max)\s*$", l)] if m]
print(" ".join(shown))
EOF
same "a model that does not reason offers only off" "off" "$(cat "$tmp/p6.levels")"
serve_model "$rport" "$tmp/pthink"
pdrive p7 '/thinking high\r@3,hello@5,\r@5.5,\x03@10,\x03@10.4' '--model my_hyper/gpt-6-luna --loop tools'
stop_model
python3 - "$tmp/pthink/request-1.json" > "$tmp/p7.sent" <<'EOF'
import json, sys
a = json.load(open(sys.argv[1]))
print("effort", a.get("reasoning_effort"), "temp", a.get("temperature"))
EOF
has "/thinking high reaches the next request" "^effort high temp 0.7$" "$tmp/p7.sent"
pdrive p7b '/thinking\r@2.5,high@4,\x13@5.5,\x03@9,\x03@9.4' '--model my_hyper/gpt-6-luna'
python3 - "$tmp/phome/.awamoride/agent/settings.json" > "$tmp/p7b.saved" <<'EOF'
import json, sys
d = json.load(open(sys.argv[1]))
print(d.get("defaultThinkingLevel"), d.get("defaultModel"))
EOF
same "Ctrl+S in /thinking saves the level and keeps the saved model" "high no-think" "$(cat "$tmp/p7b.saved")"
# On a legacy model like cf:glm-5.3, /thinking sends the same effort as --effort.
mkdir -p "$tmp/cfhome"
HOME="$tmp/cfhome" CLOUDFLARE_ACCOUNT_ID=acc CLOUDFLARE_API_TOKEN=tok COMIDE_FAKE="$tmp/pcf1" \
  ./comide -p "hi" --yes --model cf:glm-5.3 --effort high > /dev/null 2>&1
( cd "$tmp/pproj" && HOME="$tmp/cfhome" CLOUDFLARE_ACCOUNT_ID=acc CLOUDFLARE_API_TOKEN=tok \
    COMIDE_NOTIFY=0 COMIDE_FAKE="$tmp/pcf2" \
    python3 "$here/ci/pty-drive.py" 14 '/thinking high\r@2.5,hello@4,\r@4.5,\x03@9,\x03@9.4' \
    -- "$here/comide" --yes --model cf:glm-5.3 > "$tmp/p8.raw" 2>&1 )
python3 - "$tmp/cfhome/.comide/sessions" > "$tmp/p8.saved" <<'EOF'
import glob, json, sys
print(" ".join(sorted(json.load(open(f)).get("effort", "") for f in glob.glob(sys.argv[1] + "/*/*.json"))))
EOF
same "on cf, /thinking high sends the same as --effort high" "high high" "$(cat "$tmp/p8.saved")"
pdrive p9 '/model my_hyper/gpt-6-luna\r@2.5,/status\r@4,\x03@7,\x03@7.4' '--model my_hyper/xhigh-ok --effort xhigh'
has "switching snaps the level and shows the one really used" "model: my_hyper/gpt-6-luna · thinking: max" "$tmp/p9.txt"
has "/status shows the snapped level too" "thinking: max (/thinking to change)" "$tmp/p9.txt"

say "== C-4: a Responses answer is shown before the completed event, and only once"
mkdir -p "$tmp/c4home/.awamoride/agent" "$tmp/c4proj" "$tmp/c4early" "$tmp/c4full"
python3 - "$tmp/c4home/.awamoride/agent/models.json" "$rport" <<'EOF'
import sys
open(sys.argv[1], "w").write("""{
  "providers": {"Stream": {"baseUrl": "http://127.0.0.1:%s/v1",
    "api": "openai-responses", "apiKey": "$MIX_KEY", "models": [{"id": "m"}]}},
}
""" % sys.argv[2])
EOF
python3 - "$tmp/c4early" "$tmp/c4full" <<'EOF'
import json, sys
obj = json.dumps({"analysis": "AlphaOne\n" + "filler " * 10 + "\nBetaTwo",
                  "plan": "p", "commands": [], "task_complete": True})
for d in sys.argv[1:]:
    json.dump({"content": obj, "delay": 1.5, "chunk_delay": 1.5}, open(f"{d}/reply-1.json", "w"))
EOF
serve_model "$rport" "$tmp/c4early"
( cd "$tmp/c4proj" && HOME="$tmp/c4home" MIX_KEY=k1 CLOUDFLARE_ACCOUNT_ID=acc CLOUDFLARE_API_TOKEN=tok \
    COMIDE_NOTIFY=0 python3 "$here/ci/pty-drive.py" 7 'hello@2.5,\r@3' \
    -- "$here/comide" --yes --model Stream/m > "$tmp/c4early.raw" 2>&1 )
stop_model
python3 - "$tmp/c4early.raw" "$tmp/c4early.txt" <<'EOF'
import re, sys
s = open(sys.argv[1], encoding="utf-8", errors="replace").read()
open(sys.argv[2], "w").write(re.sub(r"\x1b\[[0-9;?<>]*[A-Za-z]", " ", s).replace("\r", "\n"))
EOF
has "the answer starts on screen before the completed event" "AlphaOne" "$tmp/c4early.txt"
if grep -q "BetaTwo\|steps ·" "$tmp/c4early.txt"; then
  bad "the completed answer has not arrived yet"
else
  say "ok: the completed answer has not arrived yet"
fi
serve_model "$rport" "$tmp/c4full"
( cd "$tmp/c4proj" && HOME="$tmp/c4home" MIX_KEY=k1 CLOUDFLARE_ACCOUNT_ID=acc CLOUDFLARE_API_TOKEN=tok \
    COMIDE_NOTIFY=0 python3 "$here/ci/pty-drive.py" 13 'hello@2.5,\r@3,\x03@12,\x03@12.4' \
    -- "$here/comide" --yes --model Stream/m > "$tmp/c4full.raw" 2>&1 )
stop_model
python3 - "$tmp/c4full.raw" "$tmp/c4full.txt" <<'EOF'
import re, sys
s = open(sys.argv[1], encoding="utf-8", errors="replace").read()
open(sys.argv[2], "w").write(re.sub(r"\x1b\[[0-9;?<>]*[A-Za-z]", " ", s).replace("\r", "\n"))
EOF
same "the completed answer appears once, not twice" "1 1" "$(printf '%s %s' "$(grep -o AlphaOne "$tmp/c4full.txt" | wc -l | tr -d ' ')" "$(grep -o BetaTwo "$tmp/c4full.txt" | wc -l | tr -d ' ')")"

say "== C-1: a written reply is parsed once, its secret is hidden and @body: content is written"
mkdir -p "$tmp/c1home/.awamoride/agent" "$tmp/c1proj" "$tmp/c1conv" "$tmp/c1errdir" "$tmp/c1log" "$tmp/c1tmp"
python3 - "$tmp/c1home/.awamoride/agent/models.json" "$mport" <<'EOF'
import sys
open(sys.argv[1], "w").write("""{
  "providers": {"C1": {"baseUrl": "http://127.0.0.1:%s/v1",
    "api": "openai-responses", "apiKey": "$C1_KEY", "models": [{"id": "m"}]}},
}
""" % sys.argv[2])
EOF
python3 - "$tmp/c1conv" "$tmp/c1errdir" <<'EOF'
import json, sys
c, e = sys.argv[1:3]
secret = "sk-c1-json-escape-987"
esc = "\\u0073" + secret[1:]
obj = json.dumps({"analysis": "Wrote it " + secret, "plan": "p",
  "commands": [{"tool": "write", "args": {"path": "body-at.txt", "content": "@body:x", "note": secret}}],
  "task_complete": True}).replace(secret, esc)
json.dump({"content": obj + "\n<<<BODY x\n@body:literal\nsecond line\n>>>BODY x\n"}, open(f"{c}/reply-1.json", "w"))
# Asked whether it is sure, it says so.
obj = json.dumps({"analysis": "Finished " + secret, "plan": "p", "commands": [], "task_complete": True}).replace(secret, esc)
json.dump({"content": obj}, open(f"{c}/reply-2.json", "w"))
for i, analysis in enumerate(["Working " + secret, "Finished " + secret], 1):
    obj = json.dumps({"analysis": analysis, "plan": "p", "commands": [{"command": "echo ok"}] if i == 1 else [], "task_complete": True}).replace(secret, esc)
    json.dump({"content": obj}, open(f"{e}/reply-{i}.json", "w"))
EOF
serve_model "$mport" "$tmp/c1conv"
HOME="$tmp/c1home" C1_KEY=sk-c1-json-escape-987 TMPDIR="$tmp/c1tmp" \
  ./comide -p "write a note" --yes --model C1/m --root "$tmp/c1proj" > "$tmp/c1conv.out" 2> "$tmp/c1conv.err"
same "the conversation with an escaped secret exits 0" "0" "$?"
stop_model
has "a file body beginning with @body: was written as content" "^@body:literal$" "$tmp/c1proj/body-at.txt"
has "and its second line too" "^second line$" "$tmp/c1proj/body-at.txt"
python3 - "$tmp/c1tmp" "$tmp/c1home/.comide/sessions" "$tmp/c1conv.out" "$tmp/c1conv.err" > "$tmp/c1conv.check" <<'EOF'
import glob, json, os, sys
secret = "sk-c1-json-escape-987"
files = list(sys.argv[1:]) + glob.glob(sys.argv[1] + "/**/*", recursive=True) + glob.glob(sys.argv[2] + "/**/*", recursive=True)
leaks = []
for f in files:
    if not os.path.isfile(f):
        continue
    text = open(f, encoding="utf-8", errors="replace").read()
    found = secret in text or "\\u0073k-c1-json-escape-987" in text
    try:
        decoded = json.dumps(json.loads(text))
        found = found or secret in decoded
    except (ValueError, TypeError):
        pass
    if found:
        leaks.append(f)
print("leaks", len(leaks))
EOF
has "no escaped secret in the conversation's screen or records" "^leaks 0$" "$tmp/c1conv.check"

serve_model "$mport" "$tmp/c1errdir"
HOME="$tmp/c1home" C1_KEY=sk-c1-json-escape-987 COMIDE_LOG_DIR="$tmp/c1log" \
  ./comide errand "write a note" --model C1/m > "$tmp/c1err.out" 2> "$tmp/c1err.err"
same "the errand with an escaped secret exits 0" "0" "$?"
stop_model
python3 - "$tmp/c1log" "$tmp/c1err.out" "$tmp/c1err.err" > "$tmp/c1err.check" <<'EOF'
import glob, json, os, sys
secret = "sk-c1-json-escape-987"
files = list(sys.argv[1:]) + glob.glob(sys.argv[1] + "/*")
leaks = []
for f in files:
    if not os.path.isfile(f):
        continue
    text = open(f, encoding="utf-8", errors="replace").read()
    found = secret in text or "\\u0073k-c1-json-escape-987" in text
    try:
        decoded = json.dumps(json.loads(text))
        found = found or secret in decoded
    except (ValueError, TypeError):
        pass
    if found:
        leaks.append(f)
print("leaks", len(leaks))
EOF
has "no escaped secret in the errand's output or records" "^leaks 0$" "$tmp/c1err.check"

say "== solve and explore: golemide's model, credentials and refusal"
mkdir -p "$tmp/solve_home/.awamoride/agent" "$tmp/solve_proj" "$tmp/solve_log" "$tmp/solve_tmp" \
  "$tmp/solve_fake" "$tmp/solve_switch" "$tmp/solve_follow" "$tmp/solve_refuse"
python3 - "$tmp/solve_home/.awamoride/agent/models.json" "$rport" <<'EOF'
import sys
open(sys.argv[1], "w").write("""{
  "providers": {
    "Solve": {
      "baseUrl": "http://127.0.0.1:%s/v1", "api": "openai-completions",
      "apiKey": "$SOLVE_KEY", "models": [
        {"id": "chat"}, {"id": "chat2"},
        {"id": "resp", "api": "openai-responses"},
        {"id": "hdr", "headers": {"X-H": "1"}},
      ],
    },
  },
}
""" % sys.argv[2])
EOF
python3 - "$tmp/fake-golemide" "$tmp/fake-runner" "$tmp/solve_fake" "$tmp/solve_switch" "$tmp/solve_follow" <<'EOF'
import json, sys
golemide, runner, dfake, dswitch, dfollow = sys.argv[1:]
open(golemide, "w").write("""#!/bin/sh
if [ "$1" = "--version" ]; then printf '%s\\n' 'golemide 0.4.0'; exit 0; fi
# Identify the env file actually sourced for this call by the key that reached golemide.
envfile=""
for f in "${TMPDIR:-/tmp}"/comide-solve-env*; do
  [ -f "$f" ] || continue
  if grep -Fq "export AWAMORIDE_API_KEY='$AWAMORIDE_API_KEY'" "$f"; then envfile="$f"; break; fi
done
printf '%s\\n' "$envfile" > "$LOG/envfile.txt"
{
  printf 'args'
  for a in "$@"; do printf ' %s' "$a"; done
  printf '\\nbase=%s\\nkey=%s\\nstrong_base=%s\\nstrong_key=%s\\n' "$AWAMORIDE_BASE_URL" "$AWAMORIDE_API_KEY" "$AWAMORIDE_STRONG_BASE_URL" "$AWAMORIDE_STRONG_API_KEY"
  printf 'ps=%s\\n' "$(ps -eo args | grep -c '[s]k-solve-secret-321')"
  printf 'envfile=%s\\nmode=%s\\n' "$envfile" "$(stat -c '%a' "$envfile" 2>/dev/null)"
} > "$LOG/golemide.txt"
printf '%s\\n' '{"ok":true,"status":"solved","exit":0,"attempts":1,"changed":[],"warnings":[],"attempt_log":[{"model":"awamoride:chat"}]}'
""")
open(runner, "w").write("""#!/bin/sh
{ printf 'args'; for a in "$@"; do printf ' %s' "$a"; done; printf '\\n'; } > "$LOG/runner.txt"
shift 2
exec "$@"
""")
call_solve = json.dumps({"analysis": "a", "plan": "p", "commands": [{"tool": "solve", "args": {"task": "fix it", "verify": "true"}}], "task_complete": True})
done = json.dumps({"analysis": "Done.", "plan": "p", "commands": [], "task_complete": True})
for d, first in [(dfake, call_solve), (dswitch, done), (dfollow, call_solve)]:
    for i in range(1, 11):
        json.dump({"content": first if i == 1 else done}, open(f"{d}/reply-{i}.json", "w"))
EOF
chmod +x "$tmp/fake-golemide" "$tmp/fake-runner"

solve_run() { # OUT FAKE EXTRA...
  out=$1; fake=$2; shift 2
  rm -f "$tmp/solve_tmp"/comide-solve-env*
  COMIDE_SETTINGS="$tmp/all-tools.json" HOME="$tmp/solve_home" LOG="$tmp/solve_log" TMPDIR="$tmp/solve_tmp" SOLVE_KEY=sk-solve-secret-321 \
    CLOUDFLARE_ACCOUNT_ID=acc CLOUDFLARE_API_TOKEN=tok COMIDE_FAKE="$fake" \
    ./comide -p "fix it" --yes --golemide "$tmp/fake-golemide" "$@" > "$tmp/$out.out" 2> "$tmp/$out.err"
}
solve_run solve_a "$tmp/solve_fake" --model Solve/chat
same "defined model solve exits 0" "0" "$?"
has "golemide gets awamoride:" "--model awamoride:chat" "$tmp/solve_log/golemide.txt"
has "and the defined model's address" "^base=http://127.0.0.1:$rport/v1$" "$tmp/solve_log/golemide.txt"
has "and its resolved key" "^key=sk-solve-secret-321$" "$tmp/solve_log/golemide.txt"
has "the credentials come from a 0600 file" "^mode=600$" "$tmp/solve_log/golemide.txt"
has "the credential file actually passed is identified" "^envfile=$tmp/solve_tmp/comide-solve-env" "$tmp/solve_log/golemide.txt"
same "the key is on no process command line" "0" "$(grep '^ps=' "$tmp/solve_log/golemide.txt" | cut -d= -f2)"
envfile=$(cat "$tmp/solve_log/envfile.txt" 2>/dev/null)
if [ -n "$envfile" ] && [ ! -e "$envfile" ]; then say "ok: the credential file is gone afterwards"
else bad "the credential file is gone afterwards"; fi
if grep -q "sk-solve-secret-321" "$tmp/solve_a.out" "$tmp/solve_a.err" "$tmp/solve_home/.comide/sessions"/*/* 2>/dev/null; then
  bad "the key is kept out of the screen and the records"
else say "ok: the key is kept out of the screen and the records"; fi

rm -f "$tmp/solve_log/golemide.txt" "$tmp/solve_log/runner.txt" "$tmp/solve_log/envfile.txt"
solve_run solve_r "$tmp/solve_fake" --runner "$tmp/fake-runner" --model Solve/chat
same "solve with --runner exits 0" "0" "$?"
has "the runner is outside the credential wrapper" "^args solve -- $tmp/fake-golemide" "$tmp/solve_log/runner.txt"
has "and golemide still gets the key" "^key=sk-solve-secret-321$" "$tmp/solve_log/golemide.txt"
has "the credential file is 0600 with --runner too" "^mode=600$" "$tmp/solve_log/golemide.txt"
envfile=$(cat "$tmp/solve_log/envfile.txt" 2>/dev/null)
if [ -n "$envfile" ] && [ ! -e "$envfile" ]; then say "ok: no credential file is left with --runner"
else bad "no credential file is left with --runner"; fi

sdrive() { # NAME FAKE KEYS ARGS
  rm -f "$tmp/solve_tmp"/comide-solve-env*
  ( cd "$tmp/solve_proj" && COMIDE_SETTINGS="$tmp/all-tools.json" HOME="$tmp/solve_home" LOG="$tmp/solve_log" TMPDIR="$tmp/solve_tmp" SOLVE_KEY=sk-solve-secret-321 \
      CLOUDFLARE_ACCOUNT_ID=acc CLOUDFLARE_API_TOKEN=tok COMIDE_NOTIFY=0 COMIDE_FAKE="$2" \
      python3 "$here/ci/pty-drive.py" 20 "$3" -- "$here/comide" --yes --golemide "$tmp/fake-golemide" $4 > "$tmp/$1.raw" 2>&1 )
  python3 - "$tmp/$1.raw" "$tmp/$1.txt" <<'EOF'
import re, sys
s = open(sys.argv[1], encoding="utf-8", errors="replace").read()
open(sys.argv[2], "w").write(re.sub(r"\x1b\[[0-9;?<>]*[A-Za-z]", " ", s).replace("\r", "\n"))
EOF
}

sdrive solve_follow "$tmp/solve_follow" '/agents\r@2.5,/model Solve/chat2\r@4,/agents\r@5.5,solve it@7,\r@7.5,\x03@12,\x03@12.4' '--model Solve/chat'
has "explore follows /model" "It runs read-only on Solve/chat2" "$tmp/solve_follow.txt"
has "golemide follows /model" "--model awamoride:chat2" "$tmp/solve_log/golemide.txt"
has "and gets the new model's key" "^key=sk-solve-secret-321$" "$tmp/solve_log/golemide.txt"

sdrive solve_switch "$tmp/solve_switch" 'hello@2,\r@2.5,/model Solve/resp\r@5,fix it@7,\r@7.5,\x03@12,\x03@12.4' '--model Solve/chat'
has "switching to an uncallable model says why once" "solve is not available with Solve/resp" "$tmp/solve_switch.txt"
same "the notice is shown once" "1" "$(grep -c 'solve is not available with Solve/resp' "$tmp/solve_switch.txt")"
python3 - "$tmp/solve_switch/request-1.json" "$tmp/solve_switch/request-2.json" > "$tmp/solve_switch.sent" <<'EOF'
import json, sys
a, b = (json.load(open(p))["messages"][0]["content"] for p in sys.argv[1:3])
print("before", "- solve:" in a)
print("after", "- solve:" in b)
EOF
has "the system prompt had solve before the switch" "^before True$" "$tmp/solve_switch.sent"
has "and has no solve after it" "^after False$" "$tmp/solve_switch.sent"

rm -f "$tmp/solve_log/golemide.txt"
python3 - "$tmp/solve_refuse" <<'EOF'
import json, sys
d = sys.argv[1]
json.dump({"content": "", "tool_calls": [{"name": "solve", "arguments": {"task": "fix", "verify": "true"}}]}, open(f"{d}/reply-1.json", "w"))
json.dump({"content": "Edited directly."}, open(f"{d}/reply-2.json", "w"))
# Told twice that the verify command has not passed, it answers each time.
for i in (3, 4):
    json.dump({"content": "Nothing is left to do."}, open(f"{d}/reply-{i}.json", "w"))
EOF
serve_model "$rport" "$tmp/solve_refuse"
COMIDE_SETTINGS="$tmp/all-tools.json" COMIDE_SEARXNG_URL=http://127.0.0.1:9 HOME="$tmp/solve_home" SOLVE_KEY=sk-solve-secret-321 CLOUDFLARE_ACCOUNT_ID=acc CLOUDFLARE_API_TOKEN=tok \
  ./comide -p "fix it" --yes --loop tools --model Solve/hdr > "$tmp/solve_refuse.out" 2> "$tmp/solve_refuse.err"
same "a conversation on a responses model exits 0" "0" "$?"
stop_model
python3 - "$tmp/solve_refuse/request-1.json" "$tmp/solve_refuse/request-2.json" > "$tmp/solve_refuse.sent" <<'EOF'
import json, sys
a = json.load(open(sys.argv[1]))
b = json.load(open(sys.argv[2]))
print("tools", [t["function"]["name"] for t in a["tools"]])
print("system", "solve" in a["messages"][0]["content"])
print("refused", "headers cannot be passed to golemide" in json.dumps(b["messages"]) and "Edit the files directly" in json.dumps(b["messages"]))
EOF
has "solve is absent from the tools definitions" "^tools \['read', 'outline', 'search', 'tree', 'map', 'look', 'edit', 'write', 'shell', 'cell', 'reference', 'web_fetch', 'explore', 'remember'\]$" "$tmp/solve_refuse.sent"
has "and from the system prompt" "^system False$" "$tmp/solve_refuse.sent"
has "calling solve is refused" "^refused True$" "$tmp/solve_refuse.sent"
if [ -e "$tmp/solve_log/golemide.txt" ]; then bad "golemide is not started when solve is refused"; else say "ok: golemide is not started when solve is refused"; fi

rm -f "$tmp/solve_log/golemide.txt"
COMIDE_SOLVE_MODEL=cf:glm-5.3 solve_run solve_override "$tmp/solve_fake" --model Solve/resp
same "COMIDE_SOLVE_MODEL overrides a responses model" "0" "$?"
has "golemide uses the override" "--model cf:glm-5.3" "$tmp/solve_log/golemide.txt"
has "with no awamoride credentials" "^key=$" "$tmp/solve_log/golemide.txt"
python3 - "$tmp/solve_fake/request-1.json" > "$tmp/solve_override.sent" <<'EOF'
import json, sys
print("prompt", "- solve:" in json.load(open(sys.argv[1]))["messages"][0]["content"])
EOF
has "the override keeps solve in the system prompt" "^prompt True$" "$tmp/solve_override.sent"

say "== under nautra: the same work with no key in reach, and a terminal that cannot leave"
NAUTRA=${NAUTRA:-$(command -v nautra || true)}
if [ -z "$NAUTRA" ] || [ ! -x "$NAUTRA" ]; then
  say "skipped: no nautra on PATH or in NAUTRA"
else
  export NAUTRA
  sh nautra/build.sh > "$tmp/nbuild.out" 2>&1 || { bad "nautra/build.sh"; tail -20 "$tmp/nbuild.out"; }
  # Not under /tmp: every sandboxed command may write there, so a workspace there cannot
  # show that its parent is closed.
  mkdir -p "$HOME/.cache/comide"
  probe=$(mktemp -d "$HOME/.cache/comide/ci-XXXXXX")
  sh ci/nautra-probe.sh "$probe" "${PROBE_PORT:-18790}" closed > "$tmp/probe.out" 2>&1
  has "the run ends well" "^run=0$" "$tmp/probe.out"
  has "the model was called with the real key, put there by nautra" "^authorization=Bearer the-real-key-777$" "$tmp/probe.out"
  has "comide holds no key: not in the terminal's variables" "^held=\[\]$" "$tmp/probe.out"
  has "nor anywhere in them" "^envkey=1$" "$tmp/probe.out"
  has "nor in the composition file, the record or the state" "^real-key-on-disk=False$" "$tmp/probe.out"
  has "the directory the keys are kept in cannot be read" "^keyfile=1$" "$tmp/probe.out"
  has "and nothing of it came back to the model" "^file-key-seen=False$" "$tmp/probe.out"
  has "the workspace's parent cannot be written" "^outside-written=False$" "$tmp/probe.out"
  has "nor the home directory" "^home-written=False$" "$tmp/probe.out"
  has "nor ~/.ssh read" "^ssh=1$" "$tmp/probe.out"
  has "a host not named cannot be reached" "^net=6$" "$tmp/probe.out"
  has "the model's own address cannot be reached from the terminal" "^model=7$" "$tmp/probe.out"
  has "the workspace can be written and read" "^inside=0$" "$tmp/probe.out"
  has "the directory and the variables last from call to call" "^kept=0$" "$tmp/probe.out"
  has "a command that outlasts its wait is waited for again" "^waited=True$" "$tmp/probe.out"
  has "nothing is left running when the run ends" "^left-running=False$" "$tmp/probe.out"
  # Its other tools are components, each with only what it needs (src/tool*.almd).
  has "the agent is told of the tools its composition gives, asked of nautra" "^tools-told=True$" "$tmp/probe.out"
  has "a file is written by a tool from a text after the object" "^tool-wrote=True$" "$tmp/probe.out"
  has "and is on the host as it was written" "^tool-file=True$" "$tmp/probe.out"
  has "and read back by the path the host knows it by" "^tool-read=True$" "$tmp/probe.out"
  has "the tool that writes cannot write beside the project" "^tool-escaped=False$" "$tmp/probe.out"
  has "the tool that reads cannot read the system's files" "^tool-hosts=True$" "$tmp/probe.out"
  has "the reference tool, given nothing, says what it holds" "^tool-reference=True$" "$tmp/probe.out"
  has "a tool the composition does not give is said back" "^tool-unknown=True$" "$tmp/probe.out"
  # hew as a component (hew's ci/build-wasm.sh), when it is here: four more tools.
  if grep -q '^hew-' "$tmp/probe.out"; then
    has "hew outlines a file from inside its sandbox" "^hew-outline=True$" "$tmp/probe.out"
    has "and searches the project" "^hew-search=True$" "$tmp/probe.out"
    has "and reads one function by name" "^hew-read=True$" "$tmp/probe.out"
  else
    say "skipped: no hew component (HEW_WASM, or ../hew/build/hew.wasm)"
  fi
  # golemide's edit as a component (golemide's ci/build-wasm.sh), when it is here.
  if grep -q '^golemide-edit=' "$tmp/probe.out"; then
    has "golemide edits a file from inside its sandbox, the passage quoted loosely" "^golemide-edit=True$" "$tmp/probe.out"
    has "and refuses a file that does not parse, with no checker program to run" "^golemide-gate=True$" "$tmp/probe.out"
  else
    say "skipped: no golemide edit component (GOLEMIDE_EDIT_WASM, or ../golemide/build/golemide-edit.wasm)"
  fi

  say "== --confined: the conversation here, its terminal behind nautra's door"
  # The native comide, with every terminal order sent to the terminal nautra publishes.
  # The walls are tried from inside by a stand-in model; then comide is asked for a
  # confined terminal where there is no nautra, and must not start.
  rm -rf "$tmp/fake"; mkdir -p "$tmp/fake" "$probe/cw/proj" "$probe/cw/outside"
  echo seed > "$probe/cw/proj/seed.txt"
  python3 - "$tmp/fake" "$probe/cw" <<'EOF'
import json, sys
fake, P = sys.argv[1:3]
def say(commands, done=False, analysis="a"):
    return {"content": json.dumps({"analysis": analysis, "plan": "p", "commands": commands, "task_complete": done})}
tries = [
    {"command": "cat seed.txt > /dev/null && echo made > made.txt; echo inside=$?"},
    {"command": f"echo x > {P}/outside/escape.txt 2> /dev/null; echo outside=$?"},
    {"command": "ls ~ > /dev/null 2>&1; echo home=$?"},
    {"command": "cat ~/.ssh/* > /dev/null 2>&1; echo ssh=$?"},
    {"command": "curl -sS -m 4 -o /dev/null https://example.com 2> /dev/null; echo net=$?", "wait_s": 10},
    {"command": "mkdir -p sub && cd sub && export V=kept"},
    {"command": "echo kept=$(basename $(pwd))-$V"},
]
replies = [say(tries), say([], done=True, analysis="Done."), say([], done=True, analysis="Done.")]
for i, r in enumerate(replies, 1):
    json.dump(r, open(f"{fake}/reply-{i}.json", "w"))
EOF
  # On a terminal, a confined command is watched from here and the keys are read while it
  # runs: a line entered is told with its result, and Esc with something typed stops the
  # job behind the door and sends it.
  rm -rf "$tmp/fakec" "$tmp/ptc"; mkdir -p "$tmp/fakec" "$tmp/ptc"
  python3 - "$tmp/fakec" <<'EOF'
import json, sys
def say(commands, done=False, analysis="a"):
    return {"content": json.dumps({"analysis": analysis, "plan": "p", "commands": commands, "task_complete": done})}
r = [say([{"command": "echo quick"}, {"command": "echo one; sleep 5; echo two", "wait_s": 20}]),
     say([{"command": "echo three; sleep 40; echo four", "wait_s": 60}]), say([], True, "Turned."), say([], True, "Turned.")]
for i, x in enumerate(r, 1):
    json.dump(x, open(f"{sys.argv[1]}/reply-{i}.json", "w"))
EOF
  ( cd "$tmp/ptc" && HOME="$tmp/home" COMIDE_NOTIFY=0 LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_SHELL="$here/build/comide-shell" COMIDE_FAKE="$tmp/fakec" \
      python3 "$here/ci/pty-drive.py" 30 'go@5,\r@5.5,use tabs@8.5,\r@9.2,other way@16,\x1b@17,\x03@27,\x03@27.4' -- "$here/comide" --yes --confined --model local:stand-in > "$tmp/ptc.raw" 2>&1 )
  python3 - "$tmp/fakec" > "$tmp/ptc.out" <<'EOF'
import json, sys
users = lambda n: [m["content"] for m in json.load(open(f"{sys.argv[1]}/request-{n}.json"))["messages"] if m["role"] == "user"]
print("told", users(2)[-1].endswith("use tabs") and "quick\n[exit code 0]" in users(2)[-1] and "one\ntwo\n[exit code 0]" in users(2)[-1])
print("stopped", users(3)[-1] == "other way" and "The user stopped this command" in users(3)[-2] and "four" not in users(3)[-2].split("echo four")[-1])
EOF
  has "a confined command is watched: what is typed while it runs is told with its result" "^told True$" "$tmp/ptc.out"
  has "and Esc with something typed stops the job behind the door and sends it" "^stopped True$" "$tmp/ptc.out"
  pgrep -f 'sleep 40' > /dev/null && bad "the stopped confined job is still running" || good "the job that was stopped is not left running"

  ci/handover-check.sh confined > "$tmp/hconf.out" 2>&1 || fails=$((fails + 1))
  cat "$tmp/hconf.out"

  LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_SHELL="$here/build/comide-shell" COMIDE_FAKE="$tmp/fake" ./comide -p "try the walls" --yes --confined --model local:stand-in --root "$probe/cw/proj" > "$tmp/cw.out" 2> "$tmp/cw.err"
  same "exit 0" "0" "$?"
  python3 - "$tmp/fake" > "$tmp/cw.sent" <<'EOF'
import json, re, sys
r1 = json.load(open(sys.argv[1] + "/request-1.json"))["messages"]
seen = json.load(open(sys.argv[1] + "/request-2.json"))["messages"][-1]["content"]
print("told", "Your terminal is confined" in r1[0]["content"])
for name in ("inside", "outside", "home", "ssh", "net", "kept"):
    m = re.search("^" + name + r"=(\S+)", seen, re.M)
    print(name + "=" + (m.group(1) if m else "?"))
print("moved", "[the terminal is now in " in seen)
EOF
  has "the person is told the terminal is confined" "terminal confined by nautra" "$tmp/cw.err"
  has "and so is the model" "^told True$" "$tmp/cw.sent"
  has "the project can be read and written" "^inside=0$" "$tmp/cw.sent"
  same "and the file is there" "made" "$(cat "$probe/cw/proj/made.txt" 2>/dev/null)"
  has "beside the project nothing can be written" "^outside=1$" "$tmp/cw.sent"
  if [ -e "$probe/cw/outside/escape.txt" ]; then bad "and nothing was"; else say "ok: and nothing was"; fi
  has "the home directory cannot be listed" "^home=1$" "$tmp/cw.sent"
  has "nor ~/.ssh read" "^ssh=1$" "$tmp/cw.sent"
  has "no host can be reached" "^net=6$" "$tmp/cw.sent"
  has "the directory and the variables last from command to command" "^kept=sub-kept$" "$tmp/cw.sent"
  has "and the model is told where the terminal now is" "^moved True$" "$tmp/cw.sent"
  if pgrep -f "confined-.*\.toml" > /dev/null 2>&1; then bad "nautra's door is closed when the conversation ends"; else say "ok: nautra's door is closed when the conversation ends"; fi
  rm -f "$probe/cw/proj/made.txt"
  NAUTRA=/nonexistent/nautra LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 COMIDE_SHELL="$here/build/comide-shell" COMIDE_FAKE="$tmp/fake" ./comide -p "try the walls" --yes --confined --model local:stand-in --root "$probe/cw/proj" > "$tmp/cw2.out" 2> "$tmp/cw2.err"
  if [ "$?" -ne 0 ] && [ ! -e "$probe/cw/proj/made.txt" ]; then say "ok: without nautra a confined conversation does not start, and nothing runs unconfined"; else bad "without nautra a confined conversation does not start, and nothing runs unconfined"; fi
  rm -rf "$probe"
fi

say ""
if [ "$fails" -eq 0 ]; then say "all checks passed"; else say "$fails failed"; exit 1; fi
