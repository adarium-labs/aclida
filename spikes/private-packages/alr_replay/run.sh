#!/bin/bash
# usage: [PP_STANDALONE=..] bash run.sh <r1_client|r2_client|r3_client>
# alr build only (client crate pins ../../pp_lib by path), then runs bin/main. No gprbuild/gnatprove call.
here="$(cd "$(dirname "$0")" && pwd)"
cd "$here/$1" || exit 2
rm -rf obj bin ../../pp_lib/obj ../../pp_lib/lib
flock /tmp/aclida-heavy.lock alr -n build -- -s -m -m2 -j2 2>&1 | grep -v -e '^Note:' -e '^ *\[mkdir\]' -e '^Setup'
rc=${PIPESTATUS[0]}; echo "build rc=$rc"
[ "$rc" = 0 ] && ./bin/main
exit 0
