#!/usr/bin/env bash
# pre_review.sh
#
# Pre-review gate: the finding classes a script can detect, checked on the committed
# diff BASE...HEAD before the independent review. A coder runs it in the lot GATE so the
# review does not spend its verdict on them. It never builds, tests or proves: those stay
# in the lot GATE. Target: under 60 s on a typical lot.
#
# Output: one line per check, then the exit status:
#   PRE-REVIEW <ID> PASS|FAIL|NEEDS-EVIDENCE — <detail>
# Exit:   0 when no check FAILs (NEEDS-EVIDENCE does not fail the gate);
#         1 when a check FAILs; 2 on a usage or repository error.
#
# Checks:
#   TREE      the working tree is clean: the gate reads committed content only.
#   COMMITS   each non-merge commit of BASE..HEAD has a Conventional Commit subject (types of
#             CONTRIBUTING.md), a Signed-off-by matching the author (tools/ci/check_dco.sh,
#             the DCO gate itself), no breaking marker ('!' in the subject
#             or a BREAKING CHANGE footer): pre-release rule (AGENTS.md); and no AI trailer:
#             a Co-authored-by naming an AI vendor (claude, anthropic, openai, codex, gpt,
#             copilot, gemini), or any Generated-by, Assisted-by or AI-assisted trailer.
#             A human Co-authored-by is accepted.
#   MASKING   no added Ada text in libs/ forms pragma Assume, a GNATprove False_Positive or Intentional
#             annotation (pragma or aspect), SPARK_Mode Off (pragma or aspect), pragma Warnings (Off
#             or a gnatcov exemption, whether on one line, split over several, or attached to a
#             declaration header (aspect ending in ';' or 'is'). Method: each source file with added
#             lines is normalised (string and character literals blanked, comments stripped,
#             whitespace squeezed, lines joined) and the masking regex runs over that text, so no
#             per-line or per-first-token rule can miss a form, and a '--' or a pragma name inside
#             a literal is neither a comment nor a construct. FAIL when a line of the matched masking
#             text is added. A masking construct left untouched on a statement that has another added
#             line (a formal parameter added to a header that already carried the aspect) is not a
#             FAIL: one MASKING NEEDS-EVIDENCE line per such statement; when both kinds exist the
#             summary line FAILs and the notes are listed too. No change may touch
#             tools/proof_baseline/ or tools/coverage_baseline.json.
#             Two cases become NEEDS-EVIDENCE lines instead (the summary then stays PASS, no waiver).
#             (A) "reformatted pre-existing masking": the declaration header that holds the added masking
#             text (procedure, function, package, task, protected or entry, with its optional overriding)
#             is, once comments and blanks are dropped and case is folded outside literals, the same text
#             as a header of the same file in the merge-base blob, with the same enclosing package names,
#             and the HEAD file has no more copies of it than the base. Literals must match exactly.
#             A header inside a subprogram, task, protected or entry body, or inside a declare block, is
#             never reclassified under (A): the nesting is tracked, and a file whose nesting cannot be
#             followed (an unclosed construct) is not reclassified at all.
#             (B) "body Off under a spec Off in BASE": an added Off on the header of a procedure or
#             function body in an .adb whose subprogram had an explicit Off in its .ads at the merge-base,
#             with no SPARK_Mode in the body header nor in its declarative part (a pragma SPARK_Mode of any
#             form counts), and whose spec still has Off at HEAD. The body must not be nested. The subprogram is
#             matched by kind, enclosing package names, name, parameter names and modes, and result; the
#             parameter types may differ when the name is unique in both revisions (no overload).
#             Every other added Off stays a FAIL: a new declaration, an Off added to an existing one, On
#             changed to Off, a header renamed or moved into another package, a pragma, a second masking
#             construct in the header, a copy of an Off header, a file added or renamed. A base blob that
#             cannot be read counts as an empty base: a FAIL, never a reclassification.
#             Accepted limits: no full Ada parser; granularity is the line (a one-line header edited
#             in any way counts as added masking text); character literals are told from attribute
#             ticks by the preceding token (a reserved word allows a literal, an identifier, ')' or
#             a literal does not), so exotic uses of ' after other tokens may be misread; string
#             literals are assumed to end on their line (Ada rule); masking constructs built by
#             generic instantiation, renaming or a pragma hidden in a preprocessing step are not seen;
#             a masking construct in a file outside libs/ is out of scope (see Scope).
#             MASKING also FAILs, one "<path>:<line> added <kind> without an explicit SPARK_Mode", for each
#             ADDED libs/*/src/ .ads/.adb (sub-directories included; tests/ and examples/ are out of scope)
#             that does not state its SPARK_Mode explicitly at HEAD. This is a PROJECT CONVENTION (decision
#             O-Tool-8, workflow/tooling-gates/notes.md), not a GNATprove rule: the language's inheritance
#             and Auto resolution are not enough. Reason: a body without a mode of its own is Auto, which
#             GNATprove does not analyse, and a body does not inherit its spec's mode (SPARK User's Guide,
#             "Implementation Defined Aspects and Pragmas", Aspect and Pragma SPARK_Mode; checked 2026-12-15):
#             https://docs.adacore.com/spark2014-docs/html/ug/en/appendix/implementation_defined_pragmas.html
#             Explicit means one of: the aspect on the unit's declaration header (multi-line too, and a
#             profile whose parameters are separated by ';' is still a header); a pragma SPARK_Mode (with or
#             without an argument) that starts the unit's section after 'is', other pragmas may come first;
#             a configuration pragma before the unit. Off is explicit too: the masking regex reports it.
#             Not explicit, so FAIL: an inherited mode (a child spec, a body under an On spec), a mode in the
#             private part only, a mode in a comment, a string or a nested declaration, a generic formal
#             'with procedure' (it is not the unit's header). A generic unit is read at its declaration
#             (after 'generic' and its formals). When the aspect on the header and a pragma that starts the
#             section both appear, the header wins (no contradiction is reported). A library-level generic
#             instantiation (package, procedure or function 'X is new G (...)') takes no SPARK_Mode aspect, so
#             its only explicit form is the configuration pragma before the unit: 'pragma SPARK_Mode [(On)];'
#             PASSes, '(Off)' is reported like any Off (waivable by PRE_REVIEW_ALLOW=MASKING), no pragma FAILs
#             as undetermined; an aspect or a pragma elsewhere in the file is ignored. A pragma SPARK_Mode is
#             read in its three legal forms only: 'pragma SPARK_Mode;', '(On);' and '(Off);' (case and blanks
#             free); any other form, such as the aspect association 'pragma SPARK_Mode => On;', FAILs as
#             undetermined (a later valid configuration pragma does not rescue it). The aspect form
#             'with SPARK_Mode => On' on a declaration stays accepted. A renamed file is an
#             added file (--no-renames). A form this reader does not parse (a renaming, a body stub, an
#             abstract subprogram, an unterminated declaration, a binary file, an awk that fails) FAILs as
#             "unit SPARK_Mode undetermined (<reason>)";
#             a blob that git cannot read FAILs as "cannot read the HEAD blob". Units not added in BASE...HEAD
#             are not checked. No SPARK_Mode configuration pragma exists in any .gpr or .adc at HEAD (checked
#             2026-12-15): if one appears, the convention must be revisited.
#   TESTS   a change to an Ada source under libs/*/src comes with a change under libs/*/tests/,
#             and every added test procedure (Test_* in a libs/*/tests/ .adb) carries a
#             --@covers tag on one of the five lines after its header.
#   TRACE     when requirements/ or a libs/*/tests/ file changed, `make validate-reqs` passes
#             (static: schema, EARS, trace and migration lineage; no tracer build, no Ada
#             toolchain).
#   FORMAT    the changed Ada sources under libs/ pass `gnatformat --check` (no file is
#             rewritten); NEEDS-EVIDENCE when gnatformat is not installed.
#
# Scope: the Ada checks (MASKING, TESTS, TRACE, FORMAT) look at libs/** only;
# spikes/ and any other Ada outside libs/ are not checked.
#
# Waiver: PRE_REVIEW_ALLOW="MASKING ..." (space-separated IDs) turns a MASKING FAIL into a
# PASS that still lists every location. The orchestrator sets it only when the packet
# authorises it.
#
# Environment: PRE_REVIEW_MAKE (make command used by TRACE, default make);
#              GNATFORMAT (gnatformat binary; default: PATH, then ~/.alire/bin).
#
# Usage: tools/pre_review.sh [--base <ref>]   (default base: merge-base of HEAD and main)

set -euo pipefail

usage() { echo "usage: tools/pre_review.sh [--base <ref>]" >&2; }

# The DCO checker that ships next to this script; it inspects the repository it runs in.
DCO_CHECK="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/ci/check_dco.sh"
# The FORMAT selection and formatter options, shared with gmake format (tools/format_code.sh).
# shellcheck disable=SC1091 # sourced from this directory; shellcheck -x would follow it
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/format_selection.sh"

BASE=""
while (( $# > 0 )); do
   case "$1" in
      --base)
         if [[ $# -lt 2 || -z "$2" ]]; then
            echo "pre_review: --base needs a ref (gmake pre-review BASE=<ref>)" >&2
            exit 2
         fi
         BASE="$2"
         shift 2
         ;;
      -h|--help) usage; exit 0 ;;
      *) echo "pre_review: unknown argument '$1'" >&2; usage; exit 2 ;;
   esac
done

if ! git rev-parse --git-dir >/dev/null 2>&1; then
   echo "pre_review: not a git repository" >&2
   exit 2
fi
if [[ -z "$BASE" ]]; then
   if ! BASE="$(git merge-base HEAD main)"; then
      echo "pre_review: no merge-base with main; pass --base <ref>" >&2
      exit 2
   fi
fi
if ! BASE_SHA="$(git rev-parse --verify --quiet "$BASE^{commit}")"; then
   echo "pre_review: '$BASE' is not a commit" >&2
   exit 2
fi
cd "$(git rev-parse --show-toplevel)"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
RECORDS="$WORK/records.tsv"

RC=0
# report <ID> <PASS|FAIL|NEEDS-EVIDENCE> <detail>
report() {
   printf 'PRE-REVIEW %s %s — %s\n' "$1" "$2" "$3"
   if [[ "$2" == FAIL ]]; then RC=1; fi
}

# Tab-separated records of the committed diff: KIND (A added, D removed), PATH, LINE
# (new-file line for A, 0 for D), TEXT (without its +/- sign; tabs become four spaces).
# shellcheck disable=SC2016 # the awk program is single-quoted on purpose
PARSE_AWK='
BEGIN { OFS = "\t"; inhunk = 0 }
/^diff --git / { inhunk = 0; next }
!inhunk && /^--- / { p = substr($0, 5); sub(/^a\//, "", p); oldp = p; next }
!inhunk && /^\+\+\+ / { p = substr($0, 5); sub(/^b\//, "", p); newp = p; next }
/^@@ / {
   inhunk = 1
   m = $0
   sub(/^@@ -[0-9]+(,[0-9]+)? \+/, "", m)
   newln = m + 0
   next
}
inhunk && /^\+/ { t = substr($0, 2); gsub(/\t/, "    ", t); print "A", newp, newln, t; newln++; next }
inhunk && /^-/ { t = substr($0, 2); gsub(/\t/, "    ", t); print "D", oldp, 0, t; next }
'
git diff --no-color --no-ext-diff --no-renames -U0 "$BASE_SHA...HEAD" | awk "$PARSE_AWK" > "$RECORDS"
CHANGED="$(git diff --name-only --no-renames "$BASE_SHA...HEAD")"

# join_list <text> [max]: the non-empty lines of text, joined with "; " (empty when none);
# with max, only the first max lines and a count of the rest.
join_list() {
   awk -v max="${2:-0}" 'NF {
      n++
      if (max == 0 || n <= max) out = out (out == "" ? "" : "; ") $0
   } END {
      if (max > 0 && n > max) out = out "; +" (n - max) " more"
      print out
   }' <<<"$1"
}
# count_lines <text>: the number of non-empty lines of text.
count_lines() { awk 'NF { n++ } END { print n + 0 }' <<<"$1"; }

# ---------------------------------------------------------------------------
# TREE
# ---------------------------------------------------------------------------
DIRTY="$(git status --porcelain)"
DIRTY_N="$(count_lines "$DIRTY")"
if (( DIRTY_N > 0 )); then
   FIRST_DIRTY="$(awk 'NF { sub(/^[[:space:]]+/, ""); print; exit }' <<<"$DIRTY")"
   report TREE FAIL "$DIRTY_N uncommitted path(s), e.g. $FIRST_DIRTY"
else
   report TREE PASS "working tree clean"
fi

# ---------------------------------------------------------------------------
# COMMITS
# ---------------------------------------------------------------------------
CC_RE='^(feat|fix|refactor|build|ci|chore|docs|style|perf|test)(\([^()]+\))?(!)?: .+$'
COMMITS="$(git rev-list --no-merges --reverse "$BASE_SHA..HEAD")"
commit_n=0
bad_n=0
bad_detail=""
while IFS= read -r sha; do
   [[ -n "$sha" ]] || continue
   commit_n=$((commit_n + 1))
   subject="$(git log -1 --format=%s "$sha")"
   body="$(git log -1 --format=%B "$sha")"
   short="$(git rev-parse --short=8 "$sha")"
   probs=""
   if [[ "$subject" =~ $CC_RE ]]; then
      if [[ "${BASH_REMATCH[3]}" == "!" ]]; then
         probs="${probs:+$probs, }breaking marker '!' in subject"
      fi
   else
      probs="${probs:+$probs, }subject not Conventional Commits"
   fi
   if grep -qE '^BREAKING[ -]CHANGE:' <<<"$body"; then
      probs="${probs:+$probs, }BREAKING CHANGE footer"
   fi
   if grep -qiE '^co-authored-by:.*(claude|anthropic|openai|codex|gpt|copilot|gemini)' <<<"$body"; then
      probs="${probs:+$probs, }AI co-author trailer"
   fi
   if grep -qiE '^(generated-by|assisted-by|ai-assisted):' <<<"$body"; then
      probs="${probs:+$probs, }AI attribution trailer"
   fi
   if [[ -n "$probs" ]]; then
      bad_n=$((bad_n + 1))
      bad_detail="${bad_detail:+$bad_detail; }$short: $probs"
   fi
done <<<"$COMMITS"
# The sign-off is the DCO gate's own check (tools/ci/check_dco.sh, CONTRIBUTING.md): the same
# script decides, so the two cannot disagree. Exit 1 lists the commits whose Signed-off-by does
# not match the author, as "  <hash> <subject> <name> <email>" lines on its output.
dco_rc=0
dco_out="$(sh "$DCO_CHECK" "$BASE_SHA" HEAD 2>&1)" || dco_rc=$?
dco_part=""
if (( dco_rc == 1 )); then
   dco_lines="$(awk '/^  [0-9a-f]/ { sub(/^  /, ""); print }' <<<"$dco_out")"
   dco_part="no matching Signed-off-by (author name and address): $(join_list "$dco_lines")"
elif (( dco_rc != 0 )); then
   dco_part="check_dco.sh failed with exit $dco_rc: $(awk 'NF { last = $0 } END { print last }' <<<"$dco_out")"
fi
if (( bad_n == 0 )) && [[ -z "$dco_part" ]]; then
   report COMMITS PASS "$commit_n commit(s) with DCO sign-off and Conventional Commit subject"
else
   commits_fail=""
   if (( bad_n > 0 )); then
      commits_fail="$bad_n of $commit_n commit(s) rejected: $bad_detail"
   fi
   if [[ -n "$dco_part" ]]; then
      commits_fail="${commits_fail:+$commits_fail; }$dco_part"
   fi
   report COMMITS FAIL "$commits_fail"
fi

# ---------------------------------------------------------------------------
# MASKING
# ---------------------------------------------------------------------------
# Lower-case patterns (matched against tolower(TEXT)).
MASK_RE='pragma[[:space:]]+assume|annotate[[:space:]]*(=>|\()[[:space:]]*\(?[[:space:]]*gnatprove'\
'[[:space:]]*,[[:space:]]*(false_positive|intentional)|spark_mode[[:space:]]*(=>|\()[[:space:]]*\(?'\
'[[:space:]]*off|pragma[[:space:]]+warnings[[:space:]]*\([[:space:]]*off|exempt_(on|off)|'\
'annotate[[:space:]]*\([[:space:]]*xcov'
# Lower-case pattern of a SPARK_Mode Off aspect or pragma (a subset of MASK_RE).
SPARK_OFF_RE='spark_mode[[:space:]]*(=>|\()[[:space:]]*\(?[[:space:]]*off'
# MASK_AWK reads one Ada source (the file argument) and prints, tab-separated:
#   H <idx> <first line> <last line> <kind> <scope> <name> <same-name count> <param names:modes>
#     <param types> <result> <key> <SPARK_Mode seen> <Off seen> <masking construct count>
#     one line per declaration header (procedure, function, package, package body, task, protected,
#     entry); the key is the scope, the kind and the header text (comments out, blanks out and case
#     folded outside literals);
#   M <F|N> <path:line> <header idx or 0> <text>
#     one line per statement with a masking construct and an added line: F when a line of its masking
#     text is added, N otherwise; a header idx is given when the statement is a declaration header.
# Variables: path (the repository path), added (a file holding the added line numbers of the source).
# Environment: MASK_RE and SPARK_OFF_RE (the lower-case regexes above).
# The source is normalised as the MASKING check always did: literals blanked (the text of a literal
# is kept apart in PO), comments stripped, whitespace squeezed, lines joined with one space.
# shellcheck disable=SC2016 # the awk program is single-quoted on purpose
MASK_AWK='
function is_literal_tick(b,   n, c, k, w) {
   sub(/ +$/, "", b)
   n = length(b)
   if (n == 0) return 1
   c = substr(b, n, 1)
   if (c ~ /[A-Za-z0-9_]/) {
      k = n
      while (k > 1 && substr(b, k - 1, 1) ~ /[A-Za-z0-9_]/) k--
      w = tolower(substr(b, k, n - k + 1))
      return (w in kw)
   }
   return (c != ")" && c != "\"" && c != "\047")
}
# prep: sets PB (blanked, comment-free, squeezed) and PO (original text, same length and offsets).
function prep(l,   n, i, c, b, o, rb, ro, prevsp) {
   n = length(l); b = ""; o = ""; i = 1
   while (i <= n) {
      c = substr(l, i, 1)
      if (c == "-" && substr(l, i + 1, 1) == "-") break
      if (c == "\"") {
         b = b c; o = o c; i++
         while (i <= n) {
            c = substr(l, i, 1)
            if (c == "\"") {
               if (substr(l, i + 1, 1) == "\"") { b = b "__"; o = o "\"\""; i += 2; continue }
               b = b c; o = o c; i++
               break
            }
            b = b "_"; o = o c; i++
         }
         continue
      }
      if (c == "\047" && substr(l, i + 2, 1) == "\047" && is_literal_tick(b)) {
         b = b "\047_\047"; o = o substr(l, i, 3); i += 3
         continue
      }
      b = b c; o = o c; i++
   }
   rb = ""; ro = ""; prevsp = 1
   for (i = 1; i <= length(b); i++) {
      c = substr(b, i, 1)
      if (c == " " || c == "\t") {
         if (prevsp) continue
         prevsp = 1; rb = rb " "; ro = ro " "
      } else {
         prevsp = 0; rb = rb c; ro = ro substr(o, i, 1)
      }
   }
   if (substr(rb, length(rb), 1) == " ") { rb = substr(rb, 1, length(rb) - 1); ro = substr(ro, 1, length(ro) - 1) }
   PB = rb; PO = ro
}
function line_of(off,   i, r) {
   r = 1
   for (i = 1; i <= nn; i++) { if (lstart[i] <= off) r = i; else break }
   return r
}
function any_added(from, to,   i) {
   for (i = from; i <= to; i++) if (lno[i] in aset) return 1
   return 0
}
function lastc(x,   a, m) { m = split(x, a, "."); return a[m] }
# Frames of the open named constructs: packages ("pkg") and bodies of subprograms, tasks, protected
# units and entries ("sub"). frst is "decl" until the begin of the body. Only packages name the scope.
function push_frame(kind, nm, hi) { nfr++; frk[nfr] = kind; frn[nfr] = nm; frh[nfr] = hi; frst[nfr] = "decl" }
function scope_name(   i, r) {
   r = ""
   for (i = 1; i <= nfr; i++) if (frk[i] == "pkg") r = r (r == "" ? "" : ".") frn[i]
   return r
}
function in_sub(   i) {
   for (i = 1; i <= nfr; i++) if (frk[i] == "sub") return 1
   return 0
}
# stmt_start: the first character of the statement holding offset s (depth-aware: a semicolon
# between parentheses does not end a statement).
function stmt_start(s,   j, d, c, k) {
   d = 0
   for (j = s - 1; j >= 1; j--) {
      c = substr(low, j, 1)
      if (c == ")") d++
      else if (c == "(") { if (d > 0) d-- }
      else if (d == 0 && c == ";") break
      else if (d == 0 && c == " " && j >= 4 && substr(low, j - 3, 4) == " is ") break
      else if (d == 0 && c == " " && j >= 7 && substr(low, j - 6, 7) == " begin ") break
   }
   k = j + 1
   while (k < s && substr(low, k, 1) == " ") k++
   return k
}
# stmt_end: the last character of the terminator (a semicolon, or the is of a space-is-space) after offset
# e, at depth 0.
function stmt_end(e,   j, d, c, n2) {
   d = 0; n2 = length(low)
   for (j = e + 1; j <= n2; j++) {
      c = substr(low, j, 1)
      if (c == "(") d++
      else if (c == ")") { if (d > 0) d-- }
      else if (d == 0 && c == ";") return j
      else if (d == 0 && c == " " && substr(low, j, 4) == " is ") return j + 2
   }
   return n2
}
# norm_key: the text with blanks removed and case folded outside string and character literals.
function norm_key(s,   out, i, n2, c) {
   out = ""; n2 = length(s); i = 1
   while (i <= n2) {
      c = substr(s, i, 1)
      if (c == "\"") {
         out = out c; i++
         while (i <= n2) {
            c = substr(s, i, 1); out = out c; i++
            if (c == "\"") {
               if (substr(s, i, 1) == "\"") { out = out "\""; i++ } else break
            }
         }
      } else if (c == "\047" && substr(s, i + 2, 1) == "\047") {
         out = out substr(s, i, 3); i += 3
      } else if (c == " ") {
         i++
      } else {
         out = out tolower(c); i++
      }
   }
   return out
}
function hdr_at(s,   i) {
   for (i = 1; i <= nh; i++) if (HS[i] <= s && s <= HE[i]) return i
   return 0
}
# add_group: one parameter group "names : [aliased] [mode] type [:= default]" of a profile.
function add_group(g,   ci, names, rhs, pp, mode, ty, nl, k, nm, arr) {
   ci = index(g, ":")
   if (ci == 0) return
   names = substr(g, 1, ci - 1)
   rhs = substr(g, ci + 1)
   pp = index(rhs, ":=")
   if (pp > 0) rhs = substr(rhs, 1, pp - 1)
   gsub(/^ +| +$/, "", rhs)
   sub(/^aliased /, "", rhs)
   if (rhs ~ /^in out( |$)/) { mode = "in out"; ty = substr(rhs, 8) }
   else if (rhs ~ /^in( |$)/) { mode = "in"; ty = substr(rhs, 4) }
   else if (rhs ~ /^out( |$)/) { mode = "out"; ty = substr(rhs, 5) }
   else { mode = "in"; ty = rhs }
   gsub(/ /, "", ty)
   nl = split(names, arr, ",")
   for (k = 1; k <= nl; k++) {
      nm = arr[k]; gsub(/ /, "", nm)
      if (nm != "") { ph_shape = ph_shape nm ":" mode ";"; ph_types = ph_types ty ";" }
   }
}
# parse_hdr: kind, name, parameter shape and types, and result of one header (lower case text).
function parse_hdr(h,   rest, c, dep, i, ch, grp, np) {
   ph_kind = ""; ph_name = ""; ph_shape = ""; ph_types = ""; ph_res = ""
   if (!match(h, /(procedure|function|package|task|protected|entry)/)) return
   ph_kind = substr(h, RSTART, RLENGTH)
   rest = substr(h, RSTART + RLENGTH)
   sub(/^ +/, "", rest)
   if (rest ~ /^body /) { ph_kind = ph_kind " body"; sub(/^body /, "", rest) }
   else if (rest ~ /^type /) sub(/^type /, "", rest)
   if (!match(rest, /^[a-z_][a-z0-9_.]*/)) return
   ph_name = substr(rest, 1, RLENGTH)
   rest = substr(rest, RLENGTH + 1)
   sub(/^ +/, "", rest)
   if (substr(rest, 1, 1) == "(") {
      dep = 0; c = 0
      for (i = 1; i <= length(rest); i++) {
         ch = substr(rest, i, 1)
         if (ch == "(") dep++
         else if (ch == ")") { dep--; if (dep == 0) { c = i; break } }
      }
      if (c == 0) return
      grp = ""; dep = 0
      for (i = 2; i < c; i++) {
         ch = substr(rest, i, 1)
         if (ch == "(") dep++
         else if (ch == ")") dep--
         if (ch == ";" && dep == 0) { add_group(grp); grp = "" }
         else grp = grp ch
      }
      add_group(grp)
      rest = substr(rest, c + 1)
      sub(/^ +/, "", rest)
   }
   if (rest ~ /^return /) {
      sub(/^return /, "", rest)
      np = index(rest, " with ")
      ph_res = (np > 0) ? substr(rest, 1, np - 1) : rest
      gsub(/ /, "", ph_res)
   }
}
# gen: one token outside the scope and name states; opens a header when the token starts one.
function gen(tok, tp,   hs, bt, te, nx) {
   if (tok == "end") { st = "end"; endn = ""; return }
   if (tok == "package") { st = "pkg"; pname = "" }
   if (!(tok in hdr_kw)) return
   hs = tp; bt = p1
   if (p1 == "overriding") { hs = q1; bt = p2; if (p2 == "not") { hs = q2; bt = p3 } }
   if (!(bt == "" || bt == ";" || bt == "is" || bt == "begin" || bt == "generic" || bt == "private")) return
   te = stmt_end(tp + length(tok) - 1)
   nh++; HS[nh] = hs; HE[nh] = te; HSC[nh] = scope_name(); HSUB[nh] = in_sub(); HDSM[nh] = 0
   # A body (the is of a space-is-space terminator, not is new, is null, is separate, is abstract, nor the
   # is of an expression function) opens a sub frame, named by the next word.
   nx = substr(low, te + 2, 9)
   if (tok != "package" && substr(low, te, 1) == "s" && nx !~ /^(new|null|separate|abstract|\()/) pend_h = nh
}
BEGIN {
   split("when return then else elsif if in of and or not xor is mod rem abs case while until", kwl, " ")
   for (i in kwl) kw[kwl[i]] = 1
   split("procedure function package task protected entry", hkw, " ")
   for (i in hkw) hdr_kw[hkw[i]] = 1
   while ((getline n < added) > 0) aset[n + 0] = 1
   close(added)
   mre = ENVIRON["MASK_RE"]; ore = ENVIRON["SPARK_OFF_RE"]
}
{
   prep($0)
   if (PB == "") next
   nn++; lno[nn] = FNR
   if (T != "") { T = T " "; TO = TO " " }
   lstart[nn] = length(T) + 1
   T = T PB; TO = TO PO
}
END {
   low = tolower(T) " "
   n = length(low)
   nfr = 0; nunk = 0; pend_h = 0; st = ""; nh = 0; p1 = ""; p2 = ""; p3 = ""; q1 = 0; q2 = 0; q3 = 0
   pos = 1
   while (pos <= n) {
      if (substr(low, pos, 1) == " ") { pos++; continue }
      if (match(substr(low, pos, 200), /^[a-z_][a-z0-9_]*/)) tok = substr(low, pos, RLENGTH)
      else tok = substr(low, pos, 1)
      tp = pos; pos += length(tok)
      # The name of a body opened by the previous header; a declare or an unnamed end is not followed.
      if (pend_h > 0 && tok != "body" && tok != "type") {
         if (tok ~ /^[a-z_]/) push_frame("sub", tok, pend_h)
         pend_h = 0
      }
      # A declare block is an unnamed sub frame; the begin of a body, or of a block nested in a body
      # (a bare block), starts the statements. An unnamed end closes the innermost frame, of any kind.
      if (tok == "declare") push_frame("sub", "", 0)
      if (tok == "begin" && nfr > 0 && frk[nfr] == "sub") {
         if (frst[nfr] == "decl") frst[nfr] = "body"
         else { push_frame("sub", "", 0); frst[nfr] = "body" }
      }
      if (tok == "spark_mode" && nfr > 0 && frk[nfr] == "sub" && frst[nfr] == "decl") HDSM[frh[nfr]] = 1
      if (st == "end") {
         if (tok == ";") {
            if (endn == "") { if (nfr > 0) nfr--; else nunk = 1 }
            else if (endn !~ /^(if|loop|case|select|record|return)$/) {
               if (nfr > 0 && lastc(endn) == lastc(frn[nfr])) nfr--
               else nunk = 1
            }
            st = ""
         }
         else if (tok == "." || tok ~ /^[a-z_]/) endn = endn tok
         else st = ""
      } else if (st == "pkg") {
         if (tok == "body" && pname == "") { }
         else if (tok ~ /^[a-z_]/) { pname = tok; st = "pkgname" }
         else st = ""
      } else if (st == "pkgname" || st == "pkgasp") {
         if (tok == "is") st = "pkgis"
         else if (st == "pkgname" && tok == ".") st = "pkgdot"
         else if (st == "pkgname" && tok == "with") st = "pkgasp"
         else if (st == "pkgname") st = ""
      } else if (st == "pkgdot") {
         if (tok ~ /^[a-z_]/) { pname = pname "." tok; st = "pkgname" }
         else st = ""
      } else if (st == "pkgis") {
         st = ""
         if (tok != "new" && tok != "renames") push_frame("pkg", pname, 0)
         gen(tok, tp)
      } else gen(tok, tp)
      p3 = p2; q3 = q2; p2 = p1; q2 = q1; p1 = tok; q1 = tp
   }
   # A file whose nesting cannot be followed (frames left open, an unnamed end with no frame open) marks every header;
   # a header inside a subprogram, task, protected or entry body is marked too. The marked scope
   # ("sub:" prefix) keeps those headers out of rule A (the key) and rule B (the scope must match).
   if (nfr > 0) nunk = 1
   for (i = 1; i <= nh; i++) {
      sc[i] = (nunk || HSUB[i]) ? "sub:" HSC[i] : HSC[i]
      hl = (substr(low, HE[i], 1) == ";") ? HE[i] - HS[i] : HE[i] - HS[i] - 2
      hdr = substr(low, HS[i], hl)
      parse_hdr(hdr)
      HK[i] = ph_kind; HN[i] = ph_name; HSH[i] = ph_shape; HTY[i] = ph_types; HRS[i] = ph_res
      HKEY[i] = sc[i] "|" ph_kind "|" norm_key(substr(TO, HS[i], HE[i] - HS[i] + 1))
      # SPARK_Mode of the header: the text of the header (an aspect, also on a declaration, which opens no frame)
      # or HDSM (the token seen in the frame of the body, which also holds the pragmas of its declarative part).
      # For a body, the second already covers the aspect: the frame opens at the name, before the aspects.
      HSM[i] = (index(hdr, "spark_mode") > 0 || HDSM[i] == 1) ? 1 : 0
      HOFF[i] = (match(hdr, ore) > 0) ? 1 : 0
      HMK[i] = 0; t = substr(low, HS[i], HE[i] - HS[i] + 1)
      while (match(t, mre)) { HMK[i]++; t = substr(t, RSTART + RLENGTH) }
      cnt[sc[i] SUBSEP HN[i]]++
   }
   for (i = 1; i <= nh; i++)
      printf "H\t%d\t%d\t%d\t%s\t%s\t%s\t%d\t%s\t%s\t%s\t%s\t%d\t%d\t%d\n", i, lno[line_of(HS[i])], \
         lno[line_of(HE[i])], HK[i], sc[i], HN[i], cnt[sc[i] SUBSEP HN[i]], HSH[i], HTY[i], HRS[i], \
         HKEY[i], HSM[i], HOFF[i], HMK[i]
   pos = 1
   while (pos <= n && match(substr(low, pos), mre)) {
      s = pos + RSTART - 1; e = s + RLENGTH - 1
      pos = e + 1
      off = stmt_start(s); te = stmt_end(e)
      bl = line_of(off); el = line_of(te); ml = line_of(s); me = line_of(e)
      if (!any_added(bl, el)) continue
      kd = any_added(ml, me) ? "F" : "N"
      if (!(te in mk) || (kd == "F" && mk[te] == "N")) {
         mk[te] = kd
         mh[te] = hdr_at(s)
         mloc[te] = path ":" lno[ml]
         mmsg[te] = substr(TO, lstart[ml], te - lstart[ml] + 1)
      }
   }
   for (t in mk) printf "M\t%s\t%s\t%d\t%s\n", mk[t], mloc[t], mh[t], mmsg[t]
}
'
# CLASSIFY_AWK reads the tagged records of one added Ada file (HD: HEAD of the file, BD: its base blob,
# HSP and BSP: the sibling .ads at HEAD and at the base; H and M records, see MASK_AWK) and prints one
# line per masking statement: "F <loc> <text>" (a failure), "R <loc>" (reformatted pre-existing masking),
# "B <loc>" (body Off under a spec Off in BASE) or "N <loc>" (pre-existing masking in a modified statement).
# Variable: isbody (1 when the file is a .adb). Rule A: the key of the header occurs in BASE at least as
# often as in HEAD. Rule B: the body header gains Off alone, and its subprogram has one HEAD spec with Off,
# one BASE spec with Off and one BASE body without SPARK_Mode (same subprogram: same kind, scope, name,
# parameter names and modes, and result; types may differ when the name is unique in both revisions).
# shellcheck disable=SC2016 # the awk program is single-quoted on purpose
CLASSIFY_AWK='
BEGIN { FS = "\t" }
function same_sub(a, b,   fa, fb) {
   split(a, fa, "\t"); split(b, fb, "\t")
   if (fa[6] != fb[6] || fa[7] != fb[7] || fa[8] != fb[8] || fa[10] != fb[10] || fa[12] != fb[12]) return 0
   if (fa[11] == fb[11]) return 1
   return (fa[9] + 0 == 1 && fb[9] + 0 == 1)
}
function body_ok(hrec,   i, cnt, pick, t, hsr, bsr, hq) {
   split(hrec, hq, "\t")
   if (hq[7] ~ /^sub:/) return 0
   cnt = 0
   for (i = 1; i <= nhsp; i++) if (same_sub(hrec, hsp[i])) { cnt++; pick = i }
   if (cnt != 1) return 0
   hsr = hsp[pick]; split(hsr, t, "\t")
   if (t[15] + 0 != 1) return 0
   cnt = 0
   for (i = 1; i <= nbsp; i++) if (same_sub(hsr, bsp[i])) { cnt++; pick = i }
   if (cnt != 1) return 0
   bsr = bsp[pick]; split(bsr, t, "\t")
   if (t[15] + 0 != 1) return 0
   cnt = 0
   for (i = 1; i <= nbd; i++) if (same_sub(bsr, bd[i])) { cnt++; pick = i }
   if (cnt != 1) return 0
   split(bd[pick], t, "\t")
   return (t[14] + 0 == 0)
}
$1 == "HD" && $2 == "H" { nhd++; hd[nhd] = $0; hdidx[$3 + 0] = nhd; kh[$13]++; next }
$1 == "HD" && $2 == "M" { nm++; mr[nm] = $0; next }
$1 == "BD" && $2 == "H" { nbd++; bd[nbd] = $0; kb[$13]++; next }
$1 == "HSP" && $2 == "H" { nhsp++; hsp[nhsp] = $0; next }
$1 == "BSP" && $2 == "H" { nbsp++; bsp[nbsp] = $0; next }
END {
   for (m = 1; m <= nm; m++) {
      split(mr[m], f, "\t")
      loc = f[4]
      if (f[3] == "N") { print "N\t" loc; continue }
      if (f[3] != "F") continue
      h = f[5] + 0
      if (h == 0 || !(h in hdidx)) { print "F\t" loc "\t" f[6]; continue }
      hrec = hd[hdidx[h]]
      split(hrec, hf, "\t")
      if (hf[7] !~ /^sub:/ && kb[hf[13]] > 0 && kh[hf[13]] <= kb[hf[13]]) { print "R\t" loc; continue }
      if (isbody == 1 && (hf[6] == "procedure" || hf[6] == "function") && hf[16] + 0 == 1 && hf[15] + 0 == 1 \
          && body_ok(hrec)) { print "B\t" loc; continue }
      print "F\t" loc "\t" f[6]
   }
}
'
# mask_records <path> <file> <added-line file>: the H and M records of one Ada source (MASK_AWK).
mask_records() {
   MASK_RE="$MASK_RE" SPARK_OFF_RE="$SPARK_OFF_RE" awk -v path="$1" -v added="$3" "$MASK_AWK" "$2"
}
# The masking statements of the added Ada sources. Each one is read at HEAD, at its base blob (the
# merge-base of BASE and HEAD, for a renamed or added file: no blob, so no reclassification), and with
# its sibling .ads at HEAD and at the base when it is a body. An unreadable base is an empty base.
MB="$(git merge-base "$BASE_SHA" HEAD 2>/dev/null || true)"
MASKS_FILE="$WORK/masks-all.txt"
: > "$MASKS_FILE"
ADA_PATHS="$(awk -F'\t' '$1 == "A" && $2 ~ /^libs\/.*\.ad[sb]$/ && !seen[$2]++ { print $2 }' "$RECORDS")"
# classify_file <path>: appends the classified masking statements of one added Ada source to MASKS_FILE.
# It returns 1, and appends nothing, when a reader or the classifier fails.
classify_file() {
   local ada="$1" spec isbody=0 head_spec=/dev/null base_spec=/dev/null
   awk -F'\t' -v p="$ada" '$1 == "A" && $2 == p { print $3 }' "$RECORDS" > "$WORK/added.txt" || return 1
   if [[ -z "$MB" ]] || ! git show "$MB:$ada" > "$WORK/base.ada" 2>/dev/null; then : > "$WORK/base.ada"; fi
   if [[ "$ada" == *.adb ]]; then
      isbody=1
      spec="${ada%.adb}.ads"
      if [[ -f "$spec" ]]; then head_spec="$spec"; fi
      if [[ -n "$MB" ]] && git show "$MB:$spec" > "$WORK/base.ads" 2>/dev/null; then base_spec="$WORK/base.ads"; fi
   fi
   mask_records "$ada" "$ada" "$WORK/added.txt" > "$WORK/head.tsv" || return 1
   mask_records "$ada" "$WORK/base.ada" /dev/null > "$WORK/base.tsv" || return 1
   mask_records "$ada" "$head_spec" /dev/null > "$WORK/hspec.tsv" || return 1
   mask_records "$ada" "$base_spec" /dev/null > "$WORK/bspec.tsv" || return 1
   {
      awk -v t=HD '{ print t "\t" $0 }' "$WORK/head.tsv"
      awk -v t=BD '{ print t "\t" $0 }' "$WORK/base.tsv"
      awk -v t=HSP '{ print t "\t" $0 }' "$WORK/hspec.tsv"
      awk -v t=BSP '{ print t "\t" $0 }' "$WORK/bspec.tsv"
   } | awk -v isbody="$isbody" "$CLASSIFY_AWK" > "$WORK/classes.tsv" || return 1
   cat "$WORK/classes.tsv" >> "$MASKS_FILE"
}
while IFS= read -r ada; do
   [[ -n "$ada" && -f "$ada" ]] || continue
   if ! classify_file "$ada"; then
      report MASKING FAIL "$ada: masking analysis failed (a reader or the classifier exited non-zero)"
   fi
done <<<"$ADA_PATHS"
MASKS_ALL="$(awk -F'\t' '
   $1 == "F" { print "F " $2 ": " $3; next }
   { print $1 " " $2 }
' "$MASKS_FILE" | sort)"
MASKS="$(awk 'substr($0, 1, 2) == "F " { print substr($0, 3) }' <<<"$MASKS_ALL")"
NOTES="$(awk 'substr($0, 1, 2) != "F " { print }' <<<"$MASKS_ALL")"
BASELINES="$(awk '/^tools\/proof_baseline\/|^tools\/coverage_baseline\.json$/' <<<"$CHANGED")"
mask_n="$(count_lines "$MASKS")"
base_n="$(count_lines "$BASELINES")"
mask_parts=""
if (( mask_n > 0 )); then
   mask_parts="$mask_n location(s): $(join_list "$MASKS")"
fi
if (( base_n > 0 )); then
   mask_parts="${mask_parts:+$mask_parts; }$base_n baseline file(s) changed: $(join_list "$BASELINES")"
fi
while IFS= read -r note; do
   [[ -n "$note" ]] || continue
   case "$note" in
      "N "*) report MASKING NEEDS-EVIDENCE "${note#N } pre-existing masking in a modified statement" ;;
      "R "*) report MASKING NEEDS-EVIDENCE "${note#R } reformatted pre-existing masking" ;;
      "B "*) report MASKING NEEDS-EVIDENCE "${note#B } body Off under a spec Off in BASE" ;;
   esac
done <<<"$NOTES"
# SPARK_MODE_AWK reads one Ada source (the HEAD blob) and prints one tab-separated line:
#   EXPLICIT <kind> <line> <on|off>   the unit states its mode: on its declaration header (aspect), on a
#                                     pragma that starts its section after 'is', or by a configuration
#                                     pragma before it (header first, then section, then configuration);
#   MISSING  <kind> <line> -          it does not (the project convention FAIL);
#   UNDET    - <line> <reason>        a form this reader does not parse: never guessed as explicit.
# Comments and literals are blanked first. Only the context clauses, the configuration pragmas, the header
# of the first library unit and the pragmas that start its section are read: nested declarations, the
# private part and the rest of the file never count.
# shellcheck disable=SC2016 # the awk program is single-quoted on purpose
SPARK_MODE_AWK='
BEGIN {
   split("when return then else elsif if in of and or not xor mod rem abs case while until is new others", kl, " ")
   for (q in kl) kw[kl[q]] = 1
}
function push(t, ln) { nt++; TK[nt] = t; TL[nt] = ln }
function tick_before(   p) {
   if (nt == 0) return 0
   p = TK[nt]
   if (p == ")") return 1
   return (p ~ /^[a-z][a-z0-9_]*$/ && !(p in kw))
}
function emit_undet(ln, why) { printf "UNDET\t-\t%d\t%s\n", ln, why }
# stmt_end(k): the index after the ";" that ends the statement starting at k (outside parentheses).
function stmt_end(k,   d) {
   d = 0
   while (k <= nt) {
      if (TK[k] == "(") d++
      else if (TK[k] == ")") d--
      else if (TK[k] == ";" && d <= 0) return k + 1
      k++
   }
   return nt + 1
}
# after_paren(k): the index after the parenthesis group that opens at k.
function after_paren(k,   d) {
   d = 0
   while (k <= nt) {
      if (TK[k] == "(") d++
      else if (TK[k] == ")" && --d == 0) return k + 1
      k++
   }
   return nt + 1
}
# spark_val(p, pr): the value of a SPARK_Mode whose name ends just before token p: "on", "off" or "?".
# pr = 1 for a pragma, which has exactly three legal forms: "pragma SPARK_Mode;", "(On);" and "(Off);" (the
# "=>" association is the aspect form and is not a pragma); pr = 0 for an aspect ("with SPARK_Mode => On").
function spark_val(p, pr) {
   if (pr) {
      if (TK[p] == ";") return "on"
      if (TK[p] == "(" && TK[p + 2] == ")" && TK[p + 3] == ";" && (TK[p + 1] == "on" || TK[p + 1] == "off"))
         return TK[p + 1]
      return "?"
   }
   if (TK[p] == "=>") return (TK[p + 1] == "on" || TK[p + 1] == "off") ? TK[p + 1] : "?"
   if (TK[p] == "(") return (TK[p + 2] == ")" && (TK[p + 1] == "on" || TK[p + 1] == "off")) ? TK[p + 1] : "?"
   if (TK[p] == ";" || TK[p] == "," || TK[p] == "is") return "on"
   return "?"
}
# scan_formals(k): the index of the declaration keyword (or of its private) after the generic formals.
# A formal subprogram or formal package is introduced by "with": it is not the unit.
function scan_formals(k,   d) {
   d = 0
   while (k <= nt) {
      if (TK[k] == "(") d++
      else if (TK[k] == ")") d--
      else if (d == 0 && TK[k] ~ /^(package|procedure|function)$/ && TK[k - 1] != "with") return k
      else if (d == 0 && TK[k] == "private" && TK[k + 1] ~ /^(package|procedure|function)$/) return k
      k++
   }
   return nt + 1
}
{
   s = $0
   sub(/\r$/, "", s)
   n = length(s)
   i = 1
   while (i <= n) {
      c = substr(s, i, 1)
      if (c == " " || c == "\t") { i++; continue }
      if (c == "-" && substr(s, i + 1, 1) == "-") break
      if (c == "\"") {
         j = i + 1
         while (j <= n) {
            d = substr(s, j, 1)
            if (d == "\"") { if (substr(s, j + 1, 1) == "\"") { j += 2; continue } break }
            j++
         }
         push("<str>", NR)
         i = j + 1
         continue
      }
      if (c == "\047") {
         if (substr(s, i + 2, 1) == "\047" && !tick_before()) { push("<chr>", NR); i += 3; continue }
         push("\047", NR)
         i++
         continue
      }
      if (c ~ /[A-Za-z]/) {
         j = i
         while (j <= n && substr(s, j, 1) ~ /[A-Za-z0-9_]/) j++
         push(tolower(substr(s, i, j - i)), NR)
         i = j
         continue
      }
      if (c ~ /[0-9]/) {
         j = i
         while (j <= n && substr(s, j, 1) ~ /[A-Za-z0-9_#.]/) j++
         push("<num>", NR)
         i = j
         continue
      }
      if (c == "=" && substr(s, i + 1, 1) == ">") { push("=>", NR); i += 2; continue }
      push(c, NR)
      i++
   }
}
END {
   k = 1
   cfg = ""
   while (k <= nt) {
      if ((TK[k] == "limited" || TK[k] == "private") && TK[k + 1] == "with") { k = stmt_end(k); continue }
      if (TK[k] == "with" || TK[k] == "use") { k = stmt_end(k); continue }
      if (TK[k] == "pragma") {
         if (TK[k + 1] == "spark_mode" && cfg != "?") cfg = spark_val(k + 2, 1)
         k = stmt_end(k)
         continue
      }
      break
   }
   if (k > nt) { emit_undet(1, "no unit declaration"); exit }
   first = k
   u = k
   gen = 0; subu = 0; priv = 0
   if (TK[u] == "generic") {
      gen = 1
      u = scan_formals(u + 1)
   } else if (TK[u] == "separate") {
      if (TK[u + 1] != "(") { emit_undet(TL[first], "separate without a parent name"); exit }
      subu = 1
      u = after_paren(u + 1)
   }
   if (TK[u] == "private") { priv = 1; u++ }
   if (TK[u] != "package" && TK[u] != "procedure" && TK[u] != "function") {
      emit_undet(TL[first], "no unit declaration"); exit
   }
   kwd = TK[u]
   h = u + 1
   base = (kwd == "package") ? "package spec" : "subprogram"
   if (kwd == "package" && TK[u + 1] == "body") { base = "package body"; h = u + 2 }
   d = 0; hend = h; hmode = ""; why = ""
   while (hend <= nt) {
      t = TK[hend]
      if (t == "(") d++
      else if (t == ")") d--
      else if (d == 0 && (t == "is" || t == ";")) break
      else if (d == 0 && t == "renames") { why = "renaming"; break }
      else if (d == 0 && t == "spark_mode" && hmode == "") hmode = spark_val(hend + 1, 0)
      hend++
   }
   if (why == "" && hend > nt) why = "unterminated declaration"
   inst = 0
   if (why == "" && TK[hend] == "is") {
      if (TK[hend + 1] == "new") inst = 1
      else if (TK[hend + 1] == "separate") why = "body stub"
      else if (TK[hend + 1] == "abstract") why = "abstract subprogram"
   }
   if (why != "") { emit_undet(TL[first], why); exit }
   if (inst) {
      # A library-level instantiation takes no SPARK_Mode aspect: only a configuration pragma before the unit
      # states it. An aspect or a pragma elsewhere in the file is ignored.
      kind = kwd " instantiation"
      if (TK[u - 1] == "private") kind = "private " kind
      if (cfg == "") {
         emit_undet(TL[first], "generic instantiation without a configuration pragma SPARK_Mode before the unit, " \
            "write pragma SPARK_Mode (On); ahead of it")
      } else if (cfg == "?") emit_undet(TL[first], "SPARK_Mode value is not on or off")
      else printf "EXPLICIT\t%s\t%d\t%s\n", kind, TL[first], cfg
      exit
   }
   if (kwd != "package") base = (TK[hend] == "is") ? "subprogram body" : "subprogram spec"
   if (subu) base = "subunit"
   kind = base
   if (gen) kind = "generic " kind
   if (priv) kind = "private " kind
   fin = hmode
   if (fin == "" && TK[hend] == "is") {
      sec = ""
      k2 = hend + 1
      while (TK[k2] == "pragma") {
         if (TK[k2 + 1] == "spark_mode" && sec == "") sec = spark_val(k2 + 2, 1)
         k2 = stmt_end(k2)
      }
      fin = sec
   }
   if (fin == "") fin = cfg
   if (fin == "") printf "MISSING\t%s\t%d\t-\n", kind, TL[first]
   else if (fin == "?") emit_undet(TL[first], "SPARK_Mode value is not on or off")
   else printf "EXPLICIT\t%s\t%d\t%s\n", kind, TL[first], fin
}'
# mode_note <path>: empty when the HEAD unit states its SPARK_Mode explicitly, else the FAIL text. A blob
# that cannot be read, a binary file and every form the reader does not parse are FAILs, never passes.
mode_note() {
   local path="$1" fields status kind line why
   local blob="$WORK/unit-blob" q="'"
   if ! git cat-file blob "HEAD:$path" > "$blob" 2>/dev/null; then
      printf '%s:1 cannot read the HEAD blob' "$path"
      return 0
   fi
   if (( $(LC_ALL=C tr -cd '\000' < "$blob" | wc -c) > 0 )); then
      printf '%s:1 unit SPARK_Mode undetermined (binary file)' "$path"
      return 0
   fi
   if ! fields="$(awk "$SPARK_MODE_AWK" "$blob")"; then
      printf '%s:1 unit SPARK_Mode undetermined (reader failed)' "$path"
      return 0
   fi
   IFS=$'\t' read -r status kind line why <<<"$fields" || true
   case "$status" in
      EXPLICIT) ;;
      MISSING)
         printf '%s:%s added %s without an explicit SPARK_Mode (project convention): ' "$path" "$line" "$kind"
         printf 'add %swith SPARK_Mode => On%s to the %s declaration or ' "$q" "$q" "$kind"
         printf '%spragma SPARK_Mode (On);%s at the start of its declarations, then prove the crate' "$q" "$q"
         ;;
      UNDET) printf '%s:%s unit SPARK_Mode undetermined (%s)' "$path" "$line" "$why" ;;
      *) printf '%s:1 unit SPARK_Mode undetermined (reader gave no answer)' "$path" ;;
   esac
}
# Added units under libs/*/src/ (status A in BASE...HEAD, --no-renames: a rename is an added file; sub-
# directories included). Each one states its SPARK_Mode explicitly (decision O-Tool-8).
NOMODE=""
ADDED_SRC="$(git diff --no-renames --name-status "$BASE_SHA...HEAD" \
   | awk -F'\t' '$1 == "A" && $2 ~ /^libs\/[^\/]+\/src\/([^\/]+\/)*[^\/]+\.ad[sb]$/ { print $2 }')"
while IFS= read -r unit_path; do
   [[ -n "$unit_path" ]] || continue
   note="$(mode_note "$unit_path")"
   if [[ -n "$note" ]]; then
      NOMODE="${NOMODE:+$NOMODE; }$note"
   fi
done <<<"$ADDED_SRC"

allowed=0
case " ${PRE_REVIEW_ALLOW:-} " in
   *" MASKING "*) allowed=1 ;;
esac
if [[ -n "$NOMODE" ]]; then
   detail="$NOMODE"
   if [[ -n "$mask_parts" ]]; then
      if (( allowed == 1 )); then
         detail="waived by PRE_REVIEW_ALLOW (MASKING): $mask_parts; $detail"
      else
         detail="$mask_parts; $detail"
      fi
   fi
   report MASKING FAIL "$detail"
elif [[ -z "$mask_parts" ]]; then
   report MASKING PASS "no masking construct in added Ada lines; no baseline changed"
elif (( allowed == 1 )); then
   report MASKING PASS "waived by PRE_REVIEW_ALLOW (MASKING): $mask_parts"
else
   report MASKING FAIL "$mask_parts"
fi

# ---------------------------------------------------------------------------
# TESTS
# ---------------------------------------------------------------------------
SRC_FILES="$(awk -F'\t' '
   $2 ~ /^libs\/[^\/]+\/src\/[^\/]+\.ad[sb]$/ && $4 ~ /[^[:space:]]/ && $4 !~ /^[[:space:]]*--/ && !seen[$2]++ {
      print $2
   }' "$RECORDS")"
TEST_FILES="$(awk '/^libs\/[^\/]+\/tests\// ' <<<"$CHANGED")"
src_n="$(count_lines "$SRC_FILES")"
test_n="$(count_lines "$TEST_FILES")"
PROCS="$(awk -F'\t' '
   $1 == "A" && $2 ~ /^libs\/[^\/]+\/tests\/.*\.adb$/ \
      && tolower($4) ~ /^[[:space:]]*procedure[[:space:]]+test_[a-z0-9_]+/ && $4 !~ /;[[:space:]]*$/ {
      print $2 "\t" $3 "\t" $4
   }' "$RECORDS")"
proc_n=0
untagged_n=0
untagged=""
while IFS=$'\t' read -r path line text; do
   [[ -n "$path" ]] || continue
   proc_n=$((proc_n + 1))
   if ! awk -v s="$line" '
      NR > s && NR <= s + 5 && /^[[:space:]]*--@covers[[:space:]]/ { found = 1 }
      END { exit (found ? 0 : 1) }
   ' "$path"; then
      read -r _keyword name _rest <<<"$text"
      name="${name%%(*}"
      untagged_n=$((untagged_n + 1))
      untagged="${untagged:+$untagged; }$path:$line $name"
   fi
done <<<"$PROCS"
tests_fail=""
if (( src_n > 0 && test_n == 0 )); then
   tests_fail="$src_n Ada source file(s) changed without a test change: $(join_list "$SRC_FILES")"
fi
if (( untagged_n > 0 )); then
   tests_fail="${tests_fail:+$tests_fail; }$untagged_n added test procedure(s) without --@covers: $untagged"
fi
if [[ -n "$tests_fail" ]]; then
   report TESTS FAIL "$tests_fail"
else
   report TESTS PASS "$src_n source file(s), $test_n test file(s) changed; $proc_n added test procedure(s), all tagged"
fi

# ---------------------------------------------------------------------------
# TRACE
# ---------------------------------------------------------------------------
req_n="$(awk '/^requirements\// || /^libs\/[^\/]+\/tests\// { n++ } END { print n + 0 }' <<<"$CHANGED")"
if (( req_n == 0 )); then
   report TRACE PASS "not applicable: no requirements/ or test file changed"
else
   SECONDS=0
   if trace_out="$("${PRE_REVIEW_MAKE:-make}" validate-reqs 2>&1)"; then
      report TRACE PASS "make validate-reqs exit 0 in ${SECONDS}s"
   else
      last_line="$(awk 'NF { last = $0 } END { print last }' <<<"$trace_out")"
      if [[ -n "$last_line" ]]; then
         trace_why=": $last_line"
      else
         trace_why=" (no output)"
      fi
      report TRACE FAIL "make validate-reqs failed$trace_why"
   fi
fi

# ---------------------------------------------------------------------------
# FORMAT
# ---------------------------------------------------------------------------
# The selection (committed BASE...HEAD only: the gate reads committed content) and the options
# come from tools/format_selection.sh, the same code gmake format uses.
ada_files=()
while IFS= read -r name; do
   if [[ -n "$name" ]]; then
      ada_files+=("$name")
   fi
done < <(format_selected_files "$BASE_SHA" committed)
if (( ${#ada_files[@]} == 0 )); then
   report FORMAT PASS "no Ada source changed"
else
   gf="$(format_resolve_gnatformat)"
   if [[ -z "$gf" ]]; then
      report FORMAT NEEDS-EVIDENCE "gnatformat not found; run gnatformat --no-project -w 120 --charset utf-8 --check" \
         " on the ${#ada_files[@]} changed Ada file(s) and report the result"
   elif fmt_out="$("$gf" "${FORMAT_OPTIONS[@]}" --check "${ada_files[@]}" 2>&1)"; then
      report FORMAT PASS "${#ada_files[@]} changed Ada file(s) gnatformat-clean"
   else
      report FORMAT FAIL "not gnatformat-clean: $(join_list "$fmt_out") (run gmake format)"
   fi
fi

exit "$RC"
