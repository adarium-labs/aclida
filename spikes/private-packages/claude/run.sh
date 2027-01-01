#!/bin/bash
# usage: G_IFACE=no|iface bash run.sh <main.adb under mains/>. Builds g_client (alr, pinned ../g_lib) and runs bin/main.
here="$(cd "$(dirname "$0")" && pwd)"
cd "$here/g_client" || exit 2
rm -rf src obj bin ../g_lib/obj ../g_lib/lib; mkdir src
cp "$here/mains/$1" src/main.adb
flock /tmp/aclida-heavy.lock alr -n build -- -s -m -m2 -j2 2>&1 | grep -v -e '^Note:' -e '^ *\[mkdir\]' -e '^Setup'
rc=${PIPESTATUS[0]}; echo "build rc=$rc"
[ "$rc" = 0 ] && ./bin/main
exit 0
