#!/bin/sh
# Checks scripts/install.sh the way a person uses it: a temporary HOME, and the release
# served from a local HTTP server.
#
#   scripts/install.test.sh VERSION OUT
#
# VERSION is the release the archive in OUT was built as (scripts/build-release.sh
# VERSION OUT); OUT holds awamoride-linux-x64.tar.gz and its .sha256.
#
# Four things are checked:
#   1. the version that was installed runs;
#   2. the golemide in libexec/ is the one comide uses;
#   3. an archive whose sha256 does not match is refused, and the installed version stays;
#   4. --uninstall leaves ~/.comide alone.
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

say ""
if [ "$fails" -eq 0 ]; then say "all checks passed"; else say "$fails failed"; exit 1; fi
