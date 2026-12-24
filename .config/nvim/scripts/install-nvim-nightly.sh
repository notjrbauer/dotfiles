#!/usr/bin/env bash
# install-nvim-nightly.sh — download a Neovim release, extract it under a
# self-contained prefix, and symlink its binary onto $PATH. No Homebrew.
#
# Usage:
#   ./install-nvim-nightly.sh [channel]
#     channel : nightly (default) | stable
#
# Env overrides:
#   NVIM_PREFIX    dedicated install dir   (default: ~/.local/nvim-<channel>)
#   NVIM_BIN_LINK  symlink to create       (default: ~/.local/bin/nvim or nvim-stable)
#
# ~/.local/bin needs no sudo and .zprofile puts it AHEAD of the brew prefix,
# so this nvim wins over any brew-installed stable one.
#
# Stage and verify the release beside the current install before swapping it.
set -euo pipefail
unset CDPATH

CHANNEL="${1:-nightly}"
case "$CHANNEL" in
  nightly | stable) ;;
  *)
    echo "error: channel must be 'nightly' or 'stable' (got '$CHANNEL')" >&2
    exit 2
    ;;
esac

PREFIX="${NVIM_PREFIX:-$HOME/.local/nvim-$CHANNEL}"
if [[ $CHANNEL == nightly ]]; then
  BIN_LINK="${NVIM_BIN_LINK:-$HOME/.local/bin/nvim}"
else
  BIN_LINK="${NVIM_BIN_LINK:-$HOME/.local/bin/nvim-stable}"
fi
PREFIX="${PREFIX%/}"
if [[ $CHANNEL == stable && ( $PREFIX == "$HOME/.local/nvim-nightly" ||
      $PREFIX -ef "$HOME/.local/nvim-nightly" || $BIN_LINK == "$HOME/.local/bin/nvim" ) ]]; then
  echo "error: stable needs a separate prefix and link from nightly" >&2
  exit 1
fi
if [[ $PREFIX != /* || -L $PREFIX || -d $BIN_LINK ||
      $BIN_LINK == "$PREFIX" || $BIN_LINK == "$PREFIX"/* ]]; then
  echo "error: choose an absolute, dedicated install directory and a link outside it" >&2
  exit 1
fi
if [[ -e $PREFIX && ! -f $PREFIX/.dotfiles-nvim ]]; then
  # Older installations predate the marker. Recognize only the dedicated
  # default location, never a shared prefix like ~/.local or /usr/local.
  error="error: refusing to replace unmanaged prefix $PREFIX"
  if [[ ! -x $PREFIX/bin/nvim || ! -d $PREFIX/share/nvim/runtime ]]; then
    echo "$error. Choose a new NVIM_PREFIX." >&2
    exit 1
  elif [[ $PREFIX != "$HOME/.local/nvim-$CHANNEL" ]]; then
    echo "$error. An upgrade replaces the entire directory." >&2
    printf 'Only for a dedicated older Neovim install, run the following and retry.\n  touch %q\n' "$PREFIX/.dotfiles-nvim" >&2
    exit 1
  fi
fi
if [[ -L $BIN_LINK ]]; then
  case "$CHANNEL:$(readlink "$BIN_LINK")" in
    *:"$PREFIX/bin/nvim"|*:"$HOME/.local/nvim-stable/bin/nvim"|nightly:"$HOME/.local/nvim-nightly/bin/nvim") ;;
    *) echo "error: refusing to replace unrelated symlink $BIN_LINK" >&2; exit 1 ;;
  esac
elif [[ -e $BIN_LINK ]]; then
  echo "error: refusing to replace existing file $BIN_LINK" >&2
  exit 1
fi

# --- Resolve the release asset for this OS/arch --------------------------
os="$(uname -s)"
arch="$(uname -m)"
case "$os" in
  Darwin) os_tag="macos" ;;
  Linux)  os_tag="linux" ;;
  *) echo "error: unsupported OS '$os'" >&2; exit 1 ;;
esac
case "$arch" in
  arm64 | aarch64) arch_tag="arm64" ;;
  x86_64 | amd64)  arch_tag="x86_64" ;;
  *) echo "error: unsupported arch '$arch'" >&2; exit 1 ;;
esac

asset="nvim-${os_tag}-${arch_tag}.tar.gz"
url="https://github.com/neovim/neovim/releases/download/${CHANNEL}/${asset}"

echo "==> channel : $CHANNEL"
echo "==> asset   : $asset"
echo "==> prefix  : $PREFIX"
echo "==> symlink : $BIN_LINK"

# --- Download ------------------------------------------------------------
parent=$(dirname "$PREFIX")
mkdir -p "$parent"
tmp="$(mktemp -d "$parent/.nvim-install.XXXXXX")"
installed=0
link_stage=""
cleanup() {
  if [[ -n $link_stage ]]; then
    $maybe_sudo rm -f "$link_stage/nvim" || true
    $maybe_sudo rmdir "$link_stage" || true
  fi
  if [[ $installed == 0 && -d $tmp/previous ]]; then
    if [[ -e $PREFIX || -L $PREFIX ]] || ! mv "$tmp/previous" "$PREFIX"; then
      echo "Previous install retained in $tmp/previous" >&2
      return
    fi
  fi
  rm -rf "$tmp"
}
trap cleanup EXIT
tarball="$tmp/$asset"

echo "==> downloading $url"
if ! curl -fL --retry 3 --proto '=https' --tlsv1.2 -o "$tarball" "$url"; then
  echo "error: download failed. Does the '$asset' asset exist for '$CHANNEL'?" >&2
  exit 1
fi

# Sanity-check it is actually a gzip tarball, not an HTML error page.
if ! tar -tzf "$tarball" >/dev/null 2>&1; then
  echo "error: downloaded file is not a valid tar.gz (got an error page?)" >&2
  exit 1
fi

# --- Extract into a staging dir, then swap into place --------------------
stage="$tmp/stage"
mkdir -p "$stage"
# The tarball's single top-level dir is stripped so bin/ lib/ share/ land flat.
tar -xzf "$tarball" --strip-components=1 -C "$stage"

if [[ ! -x $stage/bin/nvim || ! -d $stage/share/nvim/runtime ]]; then
  echo "error: extracted archive is missing bin/nvim or its runtime" >&2
  exit 1
fi

# Best-effort: clear the quarantine xattr so the unsigned nightly runs cleanly.
xattr -dr com.apple.quarantine "$stage" 2>/dev/null || true

version=$("$stage/bin/nvim" --version)
touch "$stage/.dotfiles-nvim"

# --- Symlink onto PATH (sudo only if the target dir is not writable) -----
link_dir="$(dirname "$BIN_LINK")"
maybe_sudo=""
if ! mkdir -p "$link_dir" 2>/dev/null || [[ ! -w $link_dir ]]; then
  echo "==> $link_dir is not writable; using sudo for the symlink"
  maybe_sudo=sudo
  sudo mkdir -p "$link_dir"
fi
# Check physical paths too. A symlink or .. in the link directory can hide
# an overlap with the release directory we're about to replace.
physical_prefix=$(cd -P "$parent" && pwd -P)/${PREFIX##*/}
physical_dir=$(cd -P "$link_dir" && pwd -P)
if [[ $physical_dir/ == "$physical_prefix/"* || $physical_dir/${BIN_LINK##*/} == "$physical_prefix" ]]; then
  echo "error: choose a symlink outside the install directory" >&2
  exit 1
fi

# ln -sf may unlink the old entry before failing. Stage its replacement on
# the same filesystem so the final rename leaves the old link intact on error.
link_stage=$($maybe_sudo mktemp -d "$link_dir/.nvim-link.XXXXXX")
$maybe_sudo ln -s "$PREFIX/bin/nvim" "$link_stage/nvim"
if [[ -d $PREFIX ]]; then
  mv "$PREFIX" "$tmp/previous"
fi
mv "$stage" "$PREFIX"
if ! $maybe_sudo mv -f "$link_stage/nvim" "$BIN_LINK"; then
  mv "$PREFIX" "$stage"
  exit 1
fi
installed=1

# --- Verify --------------------------------------------------------------
echo "==> linked  $BIN_LINK -> $PREFIX/bin/nvim"
echo "==> version:"
printf '%s\n' "$version" | sed -n '1,3p'

name=${BIN_LINK##*/}
if ! resolved=$(command -v -- "$name") || [[ ! "$resolved" -ef "$BIN_LINK" ]]; then
  echo ""
  echo "note: '$name' does not resolve to '$BIN_LINK'. Check the order of directories on \$PATH."
fi
echo "==> done."
