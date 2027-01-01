#!/bin/bash
# usage: bash run_client.sh <client-dir> <main-body.adb> [extra files...]  (paths relative to this dir;
# env PP_STANDALONE / PP_KIND pass through). Copies main body to <client>/src/main.adb and extras to src/,
# cleans obj of client+lib, builds via alr.
here="$(cd "$(dirname "$0")" && pwd)"
c="$1"; shift
main="$here/$1"; shift
cd "$here/$c" || exit 2
rm -rf src obj bin; mkdir src
cp "$main" src/main.adb
for f in "$@"; do cp "$here/$f" src/; done
rm -rf ../pp_lib/obj ../pp_lib/lib
flock /tmp/aclida-heavy.lock alr -n build -- -s -m -m2 -j2 $BUILD_ARGS 2>&1 | grep -v -e '^Note:' -e 'no when others' -e '^ *\[mkdir\]' -e '^Setup'
echo "rc=${PIPESTATUS[0]}"
