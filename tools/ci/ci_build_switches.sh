#!/usr/bin/env bash
# ci_build_switches.sh
# The gprbuild switches every CI build passes to `alr build`, so a build tree
# restored from actions/cache is reused exactly when it is still correct.
#
# Why these three (the mechanics are in docs/guide/reference/ci-caching.md):
#
#   -s   Recompile when the compiler switches changed. A restored tree may
#        have been built with another profile (-O3 vs -Og) or, for the test
#        crates, another backend; gprbuild records the switches in the .ali
#        and -s is the documented way to make a mismatch rebuild. Without it a
#        warm tree could link objects compiled with the wrong switches.
#
#   -m   Do NOT recompile Ada code whose timestamps differ but whose checksums
#        match. actions/checkout rewrites every mtime, so without this a warm
#        tree recompiles wholesale.
#
#   -m2  Recompile Ada code whose timestamps MATCH but whose checksums differ.
#        The safety half of -m: together the two switches replace gprbuild's
#        timestamp rule with a content rule, so a restored tree is up to date
#        exactly when the sources are byte-identical, and an edited source is
#        still recompiled.
#
# Set ACLIDA_CI_BUILD_SWITCHES to override (empty string = gprbuild's default
# timestamp rule, which is correct but recompiles a restored tree).
#
# Sourced, not executed: it only sets the array ACLIDA_CI_GPRBUILD_SWITCHES.
#
# Usage:
#   source tools/ci/ci_build_switches.sh
#   alr -n build -- "${ACLIDA_CI_GPRBUILD_SWITCHES[@]}"

if [ -z "${ACLIDA_CI_BUILD_SWITCHES+set}" ]; then
   ACLIDA_CI_BUILD_SWITCHES="-s -m -m2"
fi

ACLIDA_CI_GPRBUILD_SWITCHES=()
# Word split on purpose: the default is a switch list, the override too.
# shellcheck disable=SC2034  # consumed by the sourcing script
read -r -a ACLIDA_CI_GPRBUILD_SWITCHES <<< "$ACLIDA_CI_BUILD_SWITCHES"
