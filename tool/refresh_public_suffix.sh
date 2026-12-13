#!/bin/sh
# Download a fresh public suffix list into the vault core.
# Run this when preparing an app update. The list is MPL-2.0 data.
# After it finishes, set the snapshot date in
# rust/src/core/PUBLIC_SUFFIX_NOTICE.txt to match the file header.
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
dest="$root/rust/src/core/public_suffix_list.dat"
curl -fsSL -o "$dest" https://publicsuffix.org/list/public_suffix_list.dat
echo "Updated $dest"
echo "Set the snapshot date in rust/src/core/PUBLIC_SUFFIX_NOTICE.txt."
