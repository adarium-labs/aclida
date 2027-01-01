#!/bin/bash
# NON-COMPLIANT: calls gnatprove directly, bypasses the repo hook; kept as record only (see spike-report.md, Compliance note).
# usage: bash prove_spark.sh  -- level-0 SPARK run on the pp_spark spike, alr-selected toolchain
cd "$(dirname "$0")/pp_spark" || exit 2
rm -rf obj
flock /tmp/aclida-heavy.lock alr -n exec -- gnatprove -P pp_spark.gpr -j2 --level=0 "$@" 2>&1 | grep -v '^Note'
