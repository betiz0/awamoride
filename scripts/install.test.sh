#!/bin/sh
# Checks scripts/install.sh the way a person uses it: a temporary HOME, and the release
# served from a local HTTP server.
#
#   scripts/install.test.sh VERSION OUT
#
# VERSION is the release the archive in OUT was built as (scripts/build-release.sh
# VERSION OUT); OUT holds awamoride-linux-x64.tar.gz and its .sha256.
#
# Eight things are checked:
#   1. the version that was installed runs;
#   2. the golemide in libexec/ is the one comide uses;
#   3. an archive whose sha256 does not match is refused, and the installed version stays;
#   4. --uninstall leaves ~/.comide alone;
#   5. the latest stable release is looked up, with gh when curl cannot;
#   6. --update goes up and never down by itself, and fetches nothing when it stays;
#   7. `awamoride update` changes the installed version, or leaves it as it was;
#   8. `awamoride update` refuses wrong arguments and a tree install.sh did not make.
#
# 5 to 8 use the same archive packed again under other versions, and a temporary HOME of
# their own. GitHub is never asked: where its URL is used, curl and gh are stand-ins.
#
# Nothing is written to the real ~/.awamoride: HOME is a temporary directory.
set -u

[ $# -eq 2 ] || { echo "usage: $0 VERSION OUT" >&2; exit 2; }
version=$1
out=$(cd "$2" && pwd) || exit 2
here=$(cd "$(dirname "$0")/.." && pwd)
archive=awamoride-linux-x64.tar.gz

fails=0
say()   { printf '%s\n' "$*"; }
ok()    { say "ok: $*"; }
bad()   { say "FAIL: $*"; fails=$((fails + 1)); }
same()  { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1"; say "  expected: $2"; say "  actual:   $3"; fi; }
has()   { if grep -q -- "$2" "$3" 2>/dev/null; then ok "$1"; else bad "$1"; say "  no '$2' in $3"; fi; }
lacks() { if grep -q -- "$2" "$3" 2>/dev/null; then bad "$1"; say "  found '$2' in $3"; else ok "$1"; fi; }

tmp=$(mktemp -d)
srv=
cleanup() { [ -n "$srv" ] && kill "$srv" 2>/dev/null; rm -rf "$tmp"; }
trap cleanup EXIT

home=$tmp/home
www=$tmp/www
proj=$tmp/proj
mkdir -p "$home" "$proj" "$www/awamoride-v$version" "$www/awamoride-v$version-bad"
cp "$out/$archive" "$out/$archive.sha256" "$www/awamoride-v$version/"
# The same archive, damaged, under another tag. Its .sha256 is the true one, so what
# refuses it is the sha256 check and nothing else.
cp "$out/$archive" "$www/awamoride-v$version-bad/$archive"
printf 'x' >> "$www/awamoride-v$version-bad/$archive"
cp "$out/$archive.sha256" "$www/awamoride-v$version-bad/$archive.sha256"

port=$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1]); s.close()') || exit 2
( cd "$www" && exec python3 -m http.server "$port" --bind 127.0.0.1 ) > "$tmp/http.log" 2>&1 &
srv=$!
i=0
while [ "$i" -lt 100 ]; do
  curl -fsS "http://127.0.0.1:$port/" > /dev/null 2>&1 && break
  i=$((i + 1))
  sleep 0.1
done
base=http://127.0.0.1:$port

install() { # install VERSION
  env -u COMIDE_GOLEMIDE HOME="$home" VERSION="$1" AWAMORIDE_RELEASE_BASE_URL="$base" \
    sh "$here/scripts/install.sh"
}

link=$home/.awamoride/bin/awamoride
golemide=$home/.awamoride/versions/$version/libexec/golemide

say "== 1. the version that was installed runs"
if install "$version" > "$tmp/install.out" 2>&1; then ok "install.sh exits 0"; else bad "install.sh exits 0"; sed 's/^/  /' "$tmp/install.out"; fi
[ -x "$link" ] && ok "~/.awamoride/bin/awamoride is there" || bad "no $link"
same "awamoride --version says the version" "awamoride $version" "$(HOME="$home" "$link" --version 2>&1 | head -1)"

say "== 2. the golemide in libexec/ is the one comide uses"
[ -x "$golemide" ] && ok "libexec/golemide is there" || bad "no $golemide"
gver=$("$golemide" --version 2>&1 | head -1)
case $gver in
  golemide\ *) ok "and it runs: $gver" ;;
  *) bad "libexec/golemide does not run: $gver" ;;
esac
# comide says at startup when the golemide it is given is not there. The model is stood
# in for (COMIDE_FAKE), so the run ends at once and touches no network.
mkdir -p "$tmp/fake"
python3 - "$tmp/fake" <<'EOF'
import json, sys
json.dump({"content": json.dumps({"analysis": "a", "plan": "p", "commands": [], "task_complete": True})},
          open(sys.argv[1] + "/reply-1.json", "w"))
EOF
# A PATH with no golemide in it: what comide is given is then the one the launcher puts
# in COMIDE_GOLEMIDE, and nothing else.
plainpath=/usr/bin:/bin
run() { # run OUTFILE
  env -u COMIDE_GOLEMIDE HOME="$home" PATH="$plainpath" COMIDE_FAKE="$tmp/fake" COMIDE_NOTIFY=0 \
    LOCAL_BASE_URL=http://127.0.0.1:9/v1 LOCAL_API_KEY=none COMIDE_SEARXNG_URL=http://127.0.0.1:9 \
    "$link" -p hi --model local:stand-in --root "$proj" > "$1" 2>&1
  return 0
}
run "$tmp/with.out"
lacks "comide finds the bundled golemide" "golemide was not found" "$tmp/with.out"
mv "$golemide" "$tmp/golemide.away"
run "$tmp/without.out"
mv "$tmp/golemide.away" "$golemide"
has "and without it comide says so" "golemide was not found" "$tmp/without.out"

say "== 3. an archive whose sha256 does not match is refused"
if install "$version-bad" > "$tmp/bad.out" 2>&1; then bad "the damaged archive was installed"; else ok "the damaged archive was refused"; fi
has "and the reason is the sha256" "sha256" "$tmp/bad.out"
same "the installed version is still the one before" "$version" "$(basename "$(dirname "$(dirname "$(readlink "$link")")")")"
same "and it still runs" "awamoride $version" "$(HOME="$home" "$link" --version 2>&1 | head -1)"
[ -d "$home/.awamoride/versions/$version-bad" ] && bad "the refused version was left in versions/" || ok "the refused version was not left in versions/"

say "== 4. --uninstall leaves ~/.comide alone"
[ -d "$home/.comide" ] && ok "~/.comide was made by the run above" || bad "~/.comide is not there to keep"
if env -u COMIDE_GOLEMIDE HOME="$home" sh "$here/scripts/install.sh" --uninstall > "$tmp/uninstall.out" 2>&1; then ok "--uninstall exits 0"; else bad "--uninstall exits 0"; sed 's/^/  /' "$tmp/uninstall.out"; fi
[ -d "$home/.comide" ] && ok "~/.comide is still there" || bad "~/.comide was removed"
[ -e "$home/.awamoride/versions" ] && bad "~/.awamoride/versions is still there" || ok "~/.awamoride/versions is gone"
[ -e "$link" ] && bad "the link is still there" || ok "the link is gone"

# --- the same program as several versions ------------------------------------------
mkdir -p "$tmp/pack"
tar xzf "$out/$archive" -C "$tmp/pack"
publish() { # publish VERSION
  mkdir -p "$www/awamoride-v$1"
  printf '%s\n' "$1" > "$tmp/pack/awamoride-linux-x64/VERSION"
  ( cd "$tmp/pack" && tar cf - awamoride-linux-x64 | gzip -1 > "$www/awamoride-v$1/$archive" )
  ( cd "$www/awamoride-v$1" && sha256sum "$archive" > "$archive.sha256" )
}
for v in 0.1.1 0.2.0-rc.2 0.2.0-rc.10 0.2.0 0.3.0; do publish "$v"; done
printf 'x' >> "$www/awamoride-v0.3.0/$archive"   # 0.3.0 does not match its sha256
# 0.4.0 matches its sha256, but the program in it does not start.
mv "$tmp/pack/awamoride-linux-x64/comide" "$tmp/comide.away"
printf '#!/bin/sh\necho "stand-in: cannot start" >&2\nexit 127\n' > "$tmp/pack/awamoride-linux-x64/comide"
chmod +x "$tmp/pack/awamoride-linux-x64/comide"
publish 0.4.0
mv "$tmp/comide.away" "$tmp/pack/awamoride-linux-x64/comide"

home=$tmp/home-update
link=$home/.awamoride/bin/awamoride
mkdir -p "$home"
# The version is what the arguments say: a VERSION in the environment (the release
# workflow has one) is taken out, but for the case that is about it.
from_here() { # from_here COMMAND...
  env -u VERSION -u COMIDE_GOLEMIDE HOME="$home" AWAMORIDE_RELEASE_BASE_URL="$base" \
    AWAMORIDE_RELEASE_LATEST_URL="$base/latest.json" "$@"
}
latest()  { printf '{\n  "tag_name": "awamoride-v%s",\n  "draft": false\n}\n' "$1" > "$www/latest.json"; }
start()   { install "$1" > "$tmp/start.out" 2>&1 || { bad "could not install $1 to start from"; sed 's/^/  /' "$tmp/start.out"; }; }
now()     { HOME="$home" "$link" --version 2>&1 | head -1; }
fetched() { grep -c "GET .*$archive " "$tmp/http.log"; }
exits() { # exits WHAT EXPECTED COMMAND...   (what it says is in $tmp/said.out and .err)
  what=$1 expected=$2
  shift 2
  "$@" > "$tmp/said.out" 2> "$tmp/said.err"
  code=$?
  same "$what" "$expected" "$code"
  [ "$code" = "$expected" ] || sed 's/^/  /' "$tmp/said.out" "$tmp/said.err"
}

say "== 5. the latest stable release is looked up"
latest 0.1.1
exits "install.sh without a version exits 0" 0 from_here sh "$here/scripts/install.sh"
same "and installs what the lookup says" "awamoride 0.1.1" "$(now)"

rm "$www/latest.json"
exits "a lookup that gets 404 exits 1" 1 from_here sh "$here/scripts/install.sh"
has "and says the latest release is not known" "latest stable release is not known" "$tmp/said.err"
same "and the installed version stays" "awamoride 0.1.1" "$(now)"

# A curl that cannot reach GitHub (and passes the local server on), and a gh that is
# logged in and knows of 0.2.0.
mkdir -p "$tmp/stand-in"
realcurl=$(command -v curl)
cat > "$tmp/stand-in/curl" <<EOF
#!/bin/sh
case "\$*" in *github*) echo "curl: (22) 404" >&2; exit 22 ;; esac
exec "$realcurl" "\$@"
EOF
cat > "$tmp/stand-in/gh" <<EOF
#!/bin/sh
echo "\$*" >> "$tmp/gh.log"
case "\$1 \$2" in
  "auth status") exit 0 ;;
  "api repos/betiz0/awamoride/releases/latest") cat "$tmp/gh.says"; exit "\$(cat "$tmp/gh.exits")" ;;
esac
exit 1
EOF
chmod +x "$tmp/stand-in/curl" "$tmp/stand-in/gh"
private() { # private COMMAND...
  from_here env -u AWAMORIDE_RELEASE_LATEST_URL PATH="$tmp/stand-in:$PATH" "$@"
}
echo 1 > "$tmp/gh.exits"; echo '{"message":"Not Found","status":"404"}' > "$tmp/gh.says"
exits "when gh finds no release either it exits 1" 1 private sh "$here/scripts/install.sh"
has "and says so" "latest stable release is not known" "$tmp/said.err"
same "and the installed version stays" "awamoride 0.1.1" "$(now)"
echo 0 > "$tmp/gh.exits"; echo awamoride-v0.2.0 > "$tmp/gh.says"
exits "when curl cannot look it up, gh does" 0 private sh "$here/scripts/install.sh"
same "and the version gh says is installed" "awamoride 0.2.0" "$(now)"

rm -f "$tmp/gh.log"
latest 0.1.1
exits "when curl can look it up" 0 from_here env PATH="$tmp/stand-in:$PATH" sh "$here/scripts/install.sh"
[ -e "$tmp/gh.log" ] && bad "gh was asked all the same" || ok "gh is not asked"

# Every command on PATH but gh, in one directory.
mkdir -p "$tmp/no-gh"
( IFS=:; for dir in $PATH; do
    for f in "$dir"/*; do
      name=${f##*/}
      [ -x "$f" ] && [ ! -d "$f" ] && [ "$name" != gh ] && [ ! -e "$tmp/no-gh/$name" ] && ln -s "$f" "$tmp/no-gh/$name"
    done
  done ) 2>/dev/null
PATH="$tmp/no-gh" command -v gh > /dev/null 2>&1 && bad "gh is still on the PATH without it" || ok "a PATH without gh"
start 0.1.1; latest 0.2.0
exits "without gh, what curl can look up is updated to" 0 from_here env PATH="$tmp/no-gh" "$link" update
same "and the latest is in use" "awamoride 0.2.0" "$(now)"

say "== 6. --update goes up, and never down by itself"
older=0.1.1
for v in 0.2.0-rc.2 0.2.0-rc.10 0.2.0; do
  start "$older"; latest "$v"
  exits "--update from $older to $v exits 0" 0 from_here sh "$here/scripts/install.sh" --update
  same "and $v is in use" "awamoride $v" "$(now)"
  latest "$older"; before=$(fetched)
  exits "--update in $v with $older the latest exits 0" 0 from_here sh "$here/scripts/install.sh" --update
  same "and $v stays" "awamoride $v" "$(now)"
  same "and nothing is fetched" "$before" "$(fetched)"
  has "and it names the version in use" "$v" "$tmp/said.out"
  has "and the latest one" "$older" "$tmp/said.out"
  older=$v
done
touch "$home/.awamoride/versions/0.2.0/mark"; before=$(fetched)
exits "without --update the same version is installed again" 0 from_here sh "$here/scripts/install.sh" 0.2.0
same "from a new archive" "$((before + 1))" "$(fetched)"
[ -e "$home/.awamoride/versions/0.2.0/mark" ] && bad "the old files are still there" || ok "in place of the old files"

say "== 7. awamoride update"
start 0.1.1; latest 0.2.0
exits "awamoride update exits 0" 0 from_here "$link" update
same "and the latest stable release is in use" "awamoride 0.2.0" "$(now)"
before=$(fetched)
exits "once more, it exits 0" 0 from_here "$link" update
has "and says it is the latest" "latest stable release already" "$tmp/said.out"
exits "awamoride update 0.2.0 in 0.2.0 exits 0" 0 from_here "$link" update 0.2.0
same "neither fetches anything" "$before" "$(fetched)"
same "and 0.2.0 stays" "awamoride 0.2.0" "$(now)"
exits "awamoride update 0.1.1 goes back" 0 from_here "$link" update 0.1.1
same "to 0.1.1" "awamoride 0.1.1" "$(now)"
exits "awamoride update 0.2.0-rc.2 takes a prerelease" 0 from_here "$link" update 0.2.0-rc.2
same "when it is named" "awamoride 0.2.0-rc.2" "$(now)"
exits "a VERSION in the environment is not looked at" 0 from_here env VERSION=9.9.9 "$link" update
same "the latest stable release is what is installed" "awamoride 0.2.0" "$(now)"
lacks "and 9.9.9 is not asked for" "9\.9\.9" "$tmp/http.log"

start 0.1.1; latest 0.3.0
exits "an archive that does not match its sha256 exits 1" 1 from_here "$link" update
has "and the reason is the sha256" "sha256 does not match" "$tmp/said.err"
same "and the version before still runs" "awamoride 0.1.1" "$(now)"
latest 0.4.0
exits "a program that does not start is not updated to" 1 from_here "$link" update
has "and the reason is that it does not start" "does not start" "$tmp/said.err"
same "and the version before still runs" "awamoride 0.1.1" "$(now)"
exits "nor is it installed without --update" 1 from_here sh "$here/scripts/install.sh"
has "for the same reason" "does not start" "$tmp/said.err"
same "and the version before still runs" "awamoride 0.1.1" "$(now)"
[ -e "$home/.awamoride/versions/0.4.0" ] && bad "0.4.0 was left in versions/" || ok "0.4.0 was not left in versions/"
exits "a version that is not published exits 1" 1 from_here "$link" update 0.9.0
same "and the version before still runs" "awamoride 0.1.1" "$(now)"
rm "$www/latest.json"
exits "a lookup that fails exits 1" 1 from_here "$link" update
has "and says the latest release is not known" "latest stable release is not known" "$tmp/said.err"
same "and the version before still runs" "awamoride 0.1.1" "$(now)"
exits "a private repository is updated through gh" 0 private "$link" update
same "to the version gh says" "awamoride 0.2.0" "$(now)"

start 0.1.1; latest 0.2.0
mkdir -p "$home/.local/bin"
ln -s "$link" "$home/.local/bin/awamoride"
exits "it updates through a link from elsewhere" 0 from_here "$home/.local/bin/awamoride" update
same "to the latest" "awamoride 0.2.0" "$(now)"
start 0.1.1
ln -s "$home" "$tmp/home-link"
exits "and with a HOME that is a link" 0 from_here env HOME="$tmp/home-link" "$link" update
same "to the latest" "awamoride 0.2.0" "$(now)"

say "== 8. what awamoride update refuses"
start 0.1.1
state() { ( cd "$home/.awamoride" && find . -printf '%p %l %T@\n' | sort ); }
state > "$tmp/before.state"; requests=$(wc -l < "$tmp/http.log")
exits "a source checkout is refused" 1 from_here "$here/bin/awamoride" update
has "with the reason" "was not put there by install.sh" "$tmp/said.err"
exits "--help exits 0" 0 from_here "$link" update --help
has "and prints the usage" "^usage: awamoride update" "$tmp/said.out"
misused() { # misused ARG...
  exits "awamoride update $* exits 2" 2 from_here "$link" update "$@"
  has "with the usage on stderr" "^usage: awamoride update" "$tmp/said.err"
}
misused --pre
misused latest
misused 0.2
misused ../0.2.0
misused ""
misused 0.1.1 0.2.0
state > "$tmp/after.state"
if cmp -s "$tmp/before.state" "$tmp/after.state"; then ok "~/.awamoride is as it was"; else bad "~/.awamoride was changed"; fi
same "and nothing was asked of the server" "$requests" "$(wc -l < "$tmp/http.log")"

say ""
if [ "$fails" -eq 0 ]; then say "all checks passed"; else say "$fails failed"; exit 1; fi
