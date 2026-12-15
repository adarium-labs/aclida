#!/usr/bin/env bash
# prove_findings.sh
# Normalise GNATprove diagnostics into the stable "finding" lines the proof
# baselines are made of (source this file, do not run it).
#
# A finding is one diagnostic a proof run reports and a human has to accept or
# fix. Two classes are kept:
#
#   error   a SPARK legality / flow error (`file:l:c: error: ...`), the class
#           KI-039 pins for libs/cli;
#   check   an unproved check (`file:l:c: high|medium|low: ...`).
#
# Warnings, notes, info messages and the phase banners are not findings: they
# carry no accept-or-fix decision.
#
# A line is `crate|file|kind|severity|detail`:
#   crate     the crate the run was scoped to (`style`, `cli`, ...);
#   file      the BASE name of the reported source, so the absolute paths of
#             dependency builds do not leak into the baseline;
#   kind      `error` or `check`;
#   severity  `error`, or `high`/`medium`/`low` for a check;
#   detail    the message with EVERY source position erased (`:12:3` -> `:N`,
#             `at line 12` -> `at line N`) and the prover-status decoration
#             removed (prove_findings_strip_status).
#
# Two properties matter, and they pull in opposite directions:
#
#   * POSITIONS ARE ERASED, so moving a subprogram or its callers (which
#     shifts line numbers without saying anything new) is not a delta;
#   * MULTIPLICITY IS KEPT. The output is a multiset, one line per diagnostic,
#     never deduplicated: the same check reported twice in one file is two
#     lines, and a second instance of a known check therefore shows up as a
#     delta. Deduplicating here would mask exactly the regression a baseline
#     exists to catch.
#
# Erasing positions makes identical diagnostics at different lines the same
# line; multiplicity tells them apart and survives a pure line shift, because
# the number of occurrences of a message in a file does not change when the
# code moves. Diags that name their owner (`on "Matches_Name"`, `subprogram at
# ...`) already carry a subprogram discriminator inside `detail`, and keep it:
# the position inside it is erased, the name is not.
#
# The input must be a gnatprove capture in `--output=oneline` form (one
# diagnostic per line); tools/prove.sh passes that switch for exactly this
# reason. `--output=pretty` interleaves source excerpts and would parse into
# noise.
#
# Functions (stdout, line-oriented, locale-stable):
#   prove_findings FILE CRATE   sorted finding lines of one capture
#   prove_findings_counts       `total errors checks` from finding lines
#   prove_findings_analysed FILE  true when the capture reached the analysis

# Erase source positions from a diagnostic message, in one place so that every
# baseline is normalised identically.
prove_findings_strip_positions () {
   sed -E 's/:[0-9]+(:[0-9]+)*/:N/g; s/at line [0-9]+/at line N/g'
}

# Erase the prover-status decoration gnatprove appends to an unproved check.
# The same check is reported with a different status from run to run (a prover
# that hit its step limit on one run and gave up on the next), and the
# counter-example hint `(e.g. when X = Y)` comes and goes with it. None of these
# words says which check it is, so they are removed on BOTH sides of the
# comparison:
#   ` (e.g. when ...)`                       counter-example hint, before `[reason ...]`
#   ` [provers ... proof]`                   status, last bracket of the message
#   ` (step limit reached)`,
#   ` (step and memory limit reached)`,
#   ` (provers gave up)`                     status, parenthesised form
# The hint's value may not contain `(`, `)` or `[`: such a hint is kept, which
# can only show up as a spurious NEW, never as two checks merged into one.
prove_findings_strip_status () {
   sed -E \
      -e 's/ \(e\.g\. when [^()[]*\)//' \
      -e 's/ \[provers [^]]*\]$//' \
      -e 's/ \((step |step and memory )?limit reached\)$//' \
      -e 's/ \(provers gave up\)$//'
}

# The comparable form of a diagnostic detail: positions and status erased. Run
# on the capture side by prove_findings and on the baseline side by
# prove_diff.sh, so both are normalised identically.
prove_findings_normalise () {
   prove_findings_strip_positions | prove_findings_strip_status
}

# The finding lines of a capture, as `crate|file|kind|severity|detail`.
#   `<path>.ad[bs]:<line>:<col>: <severity>: <detail>`
prove_findings_extract () {
   awk -v crate="$2" '
      {
         if (match($0, /\.ad[bs]:[0-9]+:[0-9]+: (error|high|medium|low): /) == 0) {
            next
         }
         # RSTART points at the dot of the extension: the path ends there.
         path = substr($0, 1, RSTART - 1) "." substr($0, RSTART + 1, 3)
         sub(/^.*\//, "", path)
         # The severity is the last word before the matched tail.
         severity = substr($0, 1, RSTART + RLENGTH - 1)
         sub(/: $/, "", severity)
         sub(/^.*: /, "", severity)
         detail = substr($0, RSTART + RLENGTH)
         kind = (severity == "error") ? "error" : "check"
         printf "%s|%s|%s|%s|%s\n", crate, path, kind, severity, detail
      }' "$1"
}

# FILE CRATE -> sorted finding lines, duplicates preserved (see MULTIPLICITY
# above). sort(1) without -u is what makes the comparison a multiset
# difference: comm(1) reports the surplus lines of an added duplicate.
prove_findings () {
   prove_findings_extract "$1" "$2" | prove_findings_normalise | sort
}

# BASELINE FILE -> its finding lines, normalised and sorted exactly as prove_findings
# sorts a capture (the `#key=value` header lines are not findings and are dropped).
# Both sides of every comparison go through here, so they cannot drift apart.
prove_baseline_findings () {
   grep -v '^#' "$1" | prove_findings_normalise | sort
}

# Finding lines on stdin -> `total errors checks` on stdout.
prove_findings_counts () {
   awk -F'|' '{ n++; if ($3 == "error") e++; else c++ }
      END { printf "%d %d %d\n", n, e + 0, c + 0 }'
}

# FILE -> 0 when the capture reached the analysis (gnatprove logs its report
# at the end of every run that analysed). A capture without that marker died
# before reporting, so an empty finding set from it means nothing.
prove_findings_analysed () {
   [ -s "$1" ] && grep -q 'Summary logged in' "$1"
}
