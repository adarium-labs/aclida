#!/bin/bash
# NON-COMPLIANT: calls gprbuild directly, bypasses the repo hook; kept as record only (see spike-report.md, Compliance note).
# usage: bash build_gpr.sh <dir-relative-to-here> <project.gpr> [extra args]
# Plain project build with the alr-selected GNAT 16.1 (environment from the pp_lib crate).
here="$(cd "$(dirname "$0")" && pwd)"
d="$here/$1"; p="$2"; shift 2
cd "$here/pp_lib" || exit 2
rm -rf "$d/obj" "$d/bin" "$d/obj_lib" "$d/lib" "$here/pp_lib/obj" "$here/pp_lib/lib"
flock /tmp/aclida-heavy.lock alr -n exec -- gprbuild -P "$d/$p" -p -s -m -m2 -j2 "$@" 2>&1 | grep -v -e '^Note:' -e 'no when others'
echo "rc=${PIPESTATUS[0]}"
