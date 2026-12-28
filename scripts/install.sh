#!/bin/sh
# Installs awamoride for one person, without root.
#
#   VERSION=0.1.0 sh install.sh     that version (the tag is awamoride-v0.1.0)
#   sh install.sh                   the latest stable release
#   sh install.sh --update [0.1.0]  the same, but only when there is something to change:
#                                   this is what `awamoride update` runs
#   sh install.sh --uninstall       remove it
#
# The latest release is looked up and the archive is fetched with curl, and with `gh` when
# curl fails and `gh` is logged in (a private repository). Its sha256 is checked, and the
# unpacked program's --version must exit 0 and say the version being installed, before
# anything already here is replaced: when a step fails, the version that is installed
# stays as it was.
#
#   ~/.awamoride/versions/<VERSION>/   the unpacked release
#   ~/.awamoride/bin/awamoride         a link to it
#
# The shell's config file is not touched: when ~/.awamoride/bin is not on PATH, the line
# to add is printed. ~/.comide and ~/.config/comide are comide's own and are never
# touched, not even by --uninstall.
#
#   AWAMORIDE_RELEASE_BASE_URL   where the release is fetched from
#                                (default: https://github.com/betiz0/awamoride/releases/download)
#   AWAMORIDE_RELEASE_LATEST_URL where the latest stable release is looked up
#                                (default: GitHub's releases/latest API)
# `gh` stands in only for the default of each.
set -eu

repo=betiz0/awamoride
default_base=https://github.com/$repo/releases/download
default_latest=https://api.github.com/repos/$repo/releases/latest

say()  { printf '%s\n' "$*"; }
note() { printf '%s\n' "$*" >&2; }
die()  { note "error: $*"; exit 1; }

usage() {
  cat <<'EOF'
usage: install.sh [--uninstall]
       VERSION=x.y.z install.sh
       install.sh --update [x.y.z]

  VERSION=x.y.z   the release to install (the tag is awamoride-vx.y.z);
                  without it, the latest stable release
  --update        change nothing when that version is already the one in use, or
                  when no version is named and the one in use is newer
  --uninstall     remove ~/.awamoride/versions and the link, and keep
                  ~/.comide and ~/.config/comide
EOF
}

# https only, and a redirect only to https, for the real releases; a plain http base
# (AWAMORIDE_RELEASE_BASE_URL or AWAMORIDE_RELEASE_LATEST_URL, for testing) is fetched as
# it is.
curl_get() { # curl_get URL DEST
  case $1 in
    https://*) curl -q --proto =https --proto-redir =https --tlsv1.2 -fsSL "$1" -o "$2" ;;
    *)         curl -fsSL "$1" -o "$2" ;;
  esac
}

gh_ready() { command -v gh > /dev/null 2>&1 && gh auth status > /dev/null 2>&1; }

# Whether version A is newer than version B. `sort -V` puts "~" before everything, so with
# the first "-" made a "~" a prerelease comes before the release it leads to.
newer() { # newer A B
  [ "$1" != "$2" ] || return 1
  last=$(printf '%s\n%s\n' "$1" "$2" | sed 's/-/~/' | LC_ALL=C sort -V | tail -1)
  [ "$last" = "$(printf '%s\n' "$1" | sed 's/-/~/')" ]
}

uninstall=0
update=0
version=${VERSION:-}
for arg in "$@"; do
  case $arg in
    --uninstall) uninstall=1 ;;
    --update)    update=1 ;;
    -h|--help)   usage; exit 0 ;;
    -*)          die "unknown option: $arg" ;;
    *)           version=$arg ;;
  esac
done

home=${HOME:-}
[ -n "$home" ] || die "HOME is not set"
root=$home/.awamoride

if [ "$uninstall" = 1 ]; then
  rm -rf "$root/versions"
  rm -f "$root/bin/awamoride"
  rmdir "$root/bin" 2>/dev/null || true
  rmdir "$root" 2>/dev/null || true
  say "Removed awamoride: $root/versions and the link in $root/bin."
  say "Kept: $home/.comide and $home/.config/comide."
  exit 0
fi

base=${AWAMORIDE_RELEASE_BASE_URL:-$default_base}
latest_url=${AWAMORIDE_RELEASE_LATEST_URL:-$default_latest}

# --- the version in use, as the link says ----------------------------------------
previous=
if [ -L "$root/bin/awamoride" ]; then
  target=$(readlink "$root/bin/awamoride" 2>/dev/null || true)
  case $target in
    */versions/*/bin/awamoride) previous=$(basename "$(dirname "$(dirname "$target")")") ;;
  esac
fi

# --- which version ---------------------------------------------------------------
named=$version
if [ -z "$version" ]; then
  say "Looking for the latest stable release..."
  # /releases/latest is the newest release that is neither a draft nor a prerelease.
  if answer=$(curl_get "$latest_url" -); then
    version=$(printf '%s\n' "$answer" | sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"awamoride-v\([^"]*\)".*/\1/p' | head -1)
    why="there is no awamoride release in the answer from $latest_url"
  else
    why="could not fetch $latest_url"
  fi
  if [ -z "$version" ] && [ "$latest_url" = "$default_latest" ] && gh_ready; then
    note "curl could not find it; trying gh api (a private repository)"
    # On an error gh prints GitHub's answer where the tag would be, so only a tag is taken.
    answer=$(gh api "repos/$repo/releases/latest" --jq .tag_name) || true
    version=$(printf '%s\n' "$answer" | sed -n 's/^awamoride-v//p' | head -1)
    why="neither curl nor gh could find one"
  fi
  [ -n "$version" ] || die "the latest stable release is not known: $why. A version can be named instead (see --help)"
fi

if [ "$update" = 1 ] && [ -n "$previous" ]; then
  if [ "$version" = "$previous" ]; then
    if [ -n "$named" ]; then
      say "awamoride $version is already the version in use; nothing was changed"
    else
      say "awamoride $version is the latest stable release already; nothing was changed"
    fi
    exit 0
  fi
  if [ -z "$named" ] && newer "$previous" "$version"; then
    say "awamoride $previous is newer than the latest stable release, $version; nothing was changed"
    exit 0
  fi
fi
tag=awamoride-v$version
say "Installing awamoride $version"

# --- fetch -----------------------------------------------------------------------
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
archive=awamoride-linux-x64.tar.gz
url=$base/$tag/$archive

say "Downloading $url"
if ! curl_get "$url" "$tmp/$archive"; then
  if [ "$base" = "$default_base" ] && gh_ready; then
    note "curl could not fetch it; trying gh release download (a private repository)"
    ( cd "$tmp" && gh release download "$tag" --repo "$repo" \
        --pattern "$archive" --pattern "$archive.sha256" --clobber ) \
      || die "could not download $tag"
  else
    die "could not download $url"
  fi
fi
if [ ! -f "$tmp/$archive.sha256" ]; then
  curl_get "$url.sha256" "$tmp/$archive.sha256" || die "could not download $url.sha256"
fi

# --- check -----------------------------------------------------------------------
command -v sha256sum > /dev/null 2>&1 || die "sha256sum is not on PATH"
expected=$(awk 'NF { print tolower($1); exit }' "$tmp/$archive.sha256")
actual=$(sha256sum "$tmp/$archive" | awk '{ print $1 }')
[ "$expected" = "$actual" ] \
  || die "sha256 does not match (expected $expected, got $actual); the installed version is left alone"
say "sha256 ok"

tar xzf "$tmp/$archive" -C "$tmp" || die "could not unpack $archive"
pkg=$tmp/awamoride-linux-x64
[ -d "$pkg" ] || die "the archive has no awamoride-linux-x64/"

# The launcher prints the first line before it starts the program itself, so that line alone
# does not tell whether the program starts: the exit code does.
code=0
answer=$("$pkg/bin/awamoride" --version 2>&1) || code=$?
[ "$code" = 0 ] \
  || die "the unpacked program does not start (--version exits $code: $(printf '%s\n' "$answer" | tail -1)); the installed version is left alone"
said=$(printf '%s\n' "$answer" | head -1)
[ "$said" = "awamoride $version" ] \
  || die "the unpacked program says '$said', not 'awamoride $version'"
say "the unpacked program runs: $said"

# --- put it in place -------------------------------------------------------------
mkdir -p "$root/versions" "$root/bin"
rm -rf "$root/versions/$version"
mv "$pkg" "$root/versions/$version"
ln -sfn "$root/versions/$version/bin/awamoride" "$root/bin/awamoride"

# The version just before this one is kept; anything older goes.
for dir in "$root"/versions/*; do
  [ -d "$dir" ] || continue
  name=$(basename "$dir")
  [ "$name" = "$version" ] && continue
  [ "$name" = "$previous" ] && continue
  rm -rf "$dir"
done

# --- what the person has to know -------------------------------------------------
case ":${PATH:-}:" in
  *":$root/bin:"*) ;;
  *)
    say ""
    say "To put awamoride on your PATH, add this to your shell's config file:"
    say ""
    say "  export PATH=\"$root/bin:\$PATH\""
    say ""
    ;;
esac

found=$(command -v awamoride 2>/dev/null || true)
if [ -n "$found" ] && [ "$found" != "$root/bin/awamoride" ]; then
  note "note: another awamoride is found first on PATH: $found"
  note "      the one just installed is $root/bin/awamoride"
fi
if ! command -v almide > /dev/null 2>&1; then
  note "note: almide is not on PATH. The cell tool and the Almide reference need it;"
  note "      everything else works without it. See https://github.com/almide/almide"
fi

say "Installed awamoride $version"
say "  $root/bin/awamoride"
say "  $root/versions/$version"
