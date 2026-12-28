#!/bin/sh
# Builds the awamoride release for Linux x86_64 (glibc).
#
#   scripts/build-release.sh VERSION OUT
#
# VERSION goes in the archive's VERSION file and in the release tag (awamoride-vVERSION);
# OUT is where awamoride-linux-x64.tar.gz and awamoride-linux-x64.tar.gz.sha256 land.
#
# The main program is built from this repository with the Almide on PATH. golemide is
# built from the commit docs/versions.md names: cloned from GitHub, or taken from
# $GOLEMIDE_SRC when that is set (a checkout of golemide). Both binaries are stripped,
# and the archive carries the licenses of everything in it.
#
#   ALMIDE          the Almide compiler            (default: almide)
#   GOLEMIDE_SRC    a golemide checkout to build   (default: cloned from GitHub)
#   GOLEMIDE_REPO   where golemide is cloned from  (default: https://github.com/O6lvl4/golemide)
set -eu

[ $# -eq 2 ] || { echo "usage: $0 VERSION OUT" >&2; exit 2; }
version=$1
out=$2
here=$(cd "$(dirname "$0")/.." && pwd)
almide=${ALMIDE:-almide}
golemide_repo=${GOLEMIDE_REPO:-https://github.com/O6lvl4/golemide}
name=awamoride-linux-x64

command -v "$almide" > /dev/null 2>&1 || { echo "error: $almide is not on PATH" >&2; exit 1; }
mkdir -p "$out"
out=$(cd "$out" && pwd)

# --- the versions this is built from ---------------------------------------------
versions=$here/docs/versions.md
if [ ! -f "$versions" ]; then
  # Nothing to read the golemide commit from: write the record this build starts from.
  mkdir -p "$here/docs"
  cat > "$versions" <<'EOF'
# The versions this is built from

| part | version | commit |
|---|---|---|
| [Almide](https://github.com/almide/almide) | 0.71.3 | `1d9ad4a030d9fbf73907d9acfbdeb44ba8b99bd2` |
| [golemide](https://github.com/O6lvl4/golemide) | 0.4.1 | `570314efb81771bc91917f2b22761c6caa80bba5` |
EOF
fi
row=$(awk -F'|' 'tolower($2) ~ /golemide/ { print; exit }' "$versions")
gversion=$(printf '%s\n' "$row" | awk -F'|' '{ gsub(/[ \t`]/, "", $3); print $3 }')
gcommit=$(printf '%s\n' "$row" | awk -F'|' '{ gsub(/[ \t`]/, "", $4); print $4 }')
[ -n "$gcommit" ] || { echo "error: no golemide commit in $versions" >&2; exit 1; }
echo "== golemide $gversion ($gcommit)"

# --- build -----------------------------------------------------------------------
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
stage=$work/$name
mkdir -p "$stage/bin" "$stage/libexec" "$stage/licenses"

echo "== building comide"
( cd "$here" && "$almide" build src/main.almd -o "$stage/comide" )

echo "== building golemide"
if [ -n "${GOLEMIDE_SRC:-}" ]; then
  ( cd "$GOLEMIDE_SRC" && tar cf - . ) | ( mkdir -p "$work/golemide" && cd "$work/golemide" && tar xf - )
else
  git clone --quiet "$golemide_repo" "$work/golemide"
  git -C "$work/golemide" checkout --quiet "$gcommit" \
    || { echo "error: golemide has no commit $gcommit" >&2; exit 1; }
fi
( cd "$work/golemide" && "$almide" build -o "$stage/libexec/golemide" )

if command -v strip > /dev/null 2>&1; then
  strip "$stage/comide" "$stage/libexec/golemide"
else
  echo "warning: strip is not on PATH; the binaries are not stripped" >&2
fi

# --- the archive -----------------------------------------------------------------
cp "$here/bin/awamoride" "$here/bin/comide" "$stage/bin/"
# What `awamoride update` runs.
cp "$here/scripts/install.sh" "$stage/libexec/install.sh"
printf '%s\n' "$version" > "$stage/VERSION"

cp "$here/LICENSE" "$stage/licenses/LICENSE"
cp "$here/LICENSE-MIT" "$stage/licenses/LICENSE-MIT"
cp "$here/LICENSE-APACHE" "$stage/licenses/LICENSE-APACHE"
cp "$work/golemide/LICENSE-MIT" "$stage/licenses/golemide-LICENSE-MIT"
cp "$work/golemide/LICENSE-APACHE" "$stage/licenses/golemide-LICENSE-APACHE"
cat > "$stage/licenses/components.txt" <<EOF
The programs in this archive, and the license each is under.

  comide     the agent this archive runs                MIT or Apache-2.0
  golemide   the editor and solver beside it            MIT or Apache-2.0
  llm        the model client comide and golemide use   MIT or Apache-2.0
  gramide    the syntax trees golemide checks with      MIT or Apache-2.0
  Almide     the language and its standard library      MIT or Apache-2.0
  almai      the model client library                   MIT

comide, golemide, llm, gramide and Almide are under the MIT license or the Apache
License 2.0, at the choice of the one who uses them; almai is under the MIT license.
The texts are beside this file: LICENSE, LICENSE-MIT and LICENSE-APACHE for this
repository, golemide-LICENSE-MIT and golemide-LICENSE-APACHE for golemide.

Built from:
  comide    this repository
  golemide  $gversion ($gcommit)
  Almide    $($almide --version)
EOF

rm -f "$out/$name.tar.gz" "$out/$name.tar.gz.sha256"
( cd "$work" && tar czf "$out/$name.tar.gz" "$name" )
( cd "$out" && sha256sum "$name.tar.gz" > "$name.tar.gz.sha256" )

echo "== $name.tar.gz ($(wc -c < "$out/$name.tar.gz") bytes)"
echo "== $name.tar.gz.sha256"
