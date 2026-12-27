#!/bin/sh
# Installs awamoride for one person, without root.
#
#   VERSION=0.1.0 sh install.sh     that version (the tag is awamoride-v0.1.0)
#   sh install.sh                   the latest stable release
#   sh install.sh --uninstall       remove it
#
# The archive is fetched with curl, and with `gh release download` when curl fails and
# `gh` is logged in (a private repository). Its sha256 is checked, and the unpacked
# program's --version must say the version being installed, before anything already here
# is replaced: when a step fails, the version that is installed stays as it was.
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
set -eu

repo=betiz0/awamoride
default_base=https://github.com/$repo/releases/download
latest_api=https://api.github.com/repos/$repo/releases/latest

say()  { printf '%s\n' "$*"; }
note() { printf '%s\n' "$*" >&2; }
die()  { note "error: $*"; exit 1; }

usage() {
  cat <<'EOF'
usage: install.sh [--uninstall]
       VERSION=x.y.z install.sh

  VERSION=x.y.z   the release to install (the tag is awamoride-vx.y.z);
                  without it, the latest stable release
  --uninstall     remove ~/.awamoride/versions and the link, and keep
                  ~/.comide and ~/.config/comide
EOF
}

# https only, and a redirect only to https, for the real releases; a plain http base
# (AWAMORIDE_RELEASE_BASE_URL, for testing) is fetched as it is.
curl_get() { # curl_get URL DEST
  case $1 in
    https://*) curl -q --proto =https --proto-redir =https --tlsv1.2 -fsSL "$1" -o "$2" ;;
    *)         curl -fsSL "$1" -o "$2" ;;
  esac
}

uninstall=0
version=${VERSION:-}
for arg in "$@"; do
  case $arg in
    --uninstall) uninstall=1 ;;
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

# --- which version ---------------------------------------------------------------
if [ -z "$version" ]; then
  say "Looking for the latest stable release..."
  # /releases/latest is the newest release that is neither a draft nor a prerelease.
  version=$(curl_get "$latest_api" - | sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"awamoride-v\([^"]*\)".*/\1/p' | head -1) \
    || die "could not ask GitHub for the latest release"
  [ -n "$version" ] || die "could not find the latest release; set VERSION=x.y.z"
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
  if [ "$base" = "$default_base" ] && command -v gh > /dev/null 2>&1 && gh auth status > /dev/null 2>&1; then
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

said=$("$pkg/bin/awamoride" --version 2>&1 | head -1)
[ "$said" = "awamoride $version" ] \
  || die "the unpacked program says '$said', not 'awamoride $version'"
say "the unpacked program runs: $said"

# --- put it in place -------------------------------------------------------------
previous=
if [ -L "$root/bin/awamoride" ]; then
  target=$(readlink "$root/bin/awamoride" 2>/dev/null || true)
  case $target in
    */versions/*/bin/awamoride) previous=$(basename "$(dirname "$(dirname "$target")")") ;;
  esac
fi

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
