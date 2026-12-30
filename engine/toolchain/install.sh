#!/bin/sh
# Installs the version of Blood that engine/toolchain/VERSION names (or BLOOD_VERSION=...) into ~/.blood, beside the ones that are there. The default of this Mac is not changed: the line `toolchain:` in a package.blood decides which version runs. Blood checks the SHA-256 of what it loads
set -eu
HERE=$(cd "$(dirname "$0")" && pwd); VER="${BLOOD_VERSION:-$(cat "$HERE/VERSION")}"; REPO="${BLOOD_TOOLCHAIN_REPO:-anomalyco/blood}"
if [ -x "$HOME/.blood/toolchains/v$VER/blood" ]; then echo "Blood $VER is already installed at $HOME/.blood/toolchains/v$VER"; "$HOME/.blood/toolchains/v$VER/blood" --version; exit 0; fi
if [ -x "$HOME/.blood/bin/blood" ]; then "$HOME/.blood/bin/blood" toolchain install "$VER"; "$HOME/.blood/toolchains/v$VER/blood" --version; exit 0; fi
# nothing there yet: Blood's own installer (it makes this version the default)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/blood-install.XXXXXX"); trap 'rm -rf "$tmp"' EXIT
curl -fsSL "https://raw.githubusercontent.com/$REPO/v$VER/tools/install/install.sh" -o "$tmp/install.sh"; sh "$tmp/install.sh" --version "$VER" --repo "$REPO"; "$HOME/.blood/bin/blood" --version
