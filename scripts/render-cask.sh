#!/bin/sh
# Prints the Homebrew cask for a release, from packaging/homebrew/kinbar.rb.template.
#   scripts/render-cask.sh 1.2.3 <sha256> > Casks/kinbar.rb   (in ALU-syntax/homebrew-tap)
set -eu
cd "$(dirname "$0")/.."
VERSION=${1:?usage: scripts/render-cask.sh <version> <sha256>}
SHA=${2:?usage: scripts/render-cask.sh <version> <sha256>}
case "$SHA" in *[!0-9a-f]*|"") echo "sha256 must be lowercase hex" >&2; exit 1 ;; esac
sed -e "s/@VERSION@/${VERSION#v}/g" -e "s/@SHA256@/$SHA/g" packaging/homebrew/kinbar.rb.template
