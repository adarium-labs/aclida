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
#             Accepted limits: no full Ada parser; granularity is the line (a one-line header edited
#             in any way counts as added masking text); character literals are told from attribute
#             ticks by the preceding token (a reserved word allows a literal, an identifier, ')' or
#             a literal does not), so exotic uses of ' after other tokens may be misread; string
#             literals are assumed to end on their line (Ada rule); masking constructs built by
#             generic instantiation, renaming or a pragma hidden in a preprocessing step are not seen;
#             a masking construct in a file outside libs/ is out of scope (see Scope).
#   TESTS     a change to an Ada source under libs/*/src comes with a change under libs/*/tests/,
#             and every added test procedure (Test_* in a libs/*/tests/ .adb) carries a
#             --@covers tag on one of the five lines after its header.
#   TRACE     when requirements/ or a libs/*/tests/ file changed, `make validate-reqs` passes
#             (static: schema, EARS, trace and migration lineage; no tracer build, no Ada
#             toolchain).
#   BACKENDS  an added Ada line under libs/ handles strings (String_Type, To_String_Type,
#             To_Latin_1, Wide_*, UTF*, Code_Point, Character_Type, Unbounded_String):
#             NEEDS-EVIDENCE with the backend command the coder must run and report.
#   FORMAT    the changed Ada sources under libs/ pass `gnatformat --check` (no file is
#             rewritten); NEEDS-EVIDENCE when gnatformat is not installed.
#
# Scope: the Ada checks (MASKING, TESTS, TRACE, BACKENDS, FORMAT) look at libs/** only;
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
MASK_RE='pragma[[:space:]]+assume|annotate[[:space:]]*(=>|\()[[:space:]]*\(?[[:space:]]*gnatprove[[:space:]]*,[[:space:]]*(false_positive|intentional)|spark_mode[[:space:]]*(=>|\()[[:space:]]*\(?[[:space:]]*off|pragma[[:space:]]+warnings[[:space:]]*\([[:space:]]*off|exempt_(on|off)|annotate[[:space:]]*\([[:space:]]*xcov'
# Masking constructs may span lines and may hang on a declaration header (an aspect ending in ';' or
# 'is'). Per file with added lines, the whole source is normalised once: Ada string literals and
# character literals are blanked (so a '--' or a ';' inside one is not code, and masking text inside
# one is not a construct), comments stripped, blank lines dropped, whitespace squeezed, lines joined
# with one space, lower-cased for matching. MASK_RE is then run over that text, so the form (pragma or
# aspect, one line or many) does not matter. A hit is looked at when any line of its statement is
# added: the statement runs from the previous ';', 'is' or 'begin' to the next ';' or 'is'. It FAILs
# when a line of the matched masking text itself is added; when only other lines of the statement are
# added (a formal parameter on a header that already carried the aspect) it is a NEEDS-EVIDENCE note.
# A hit is reported once per statement, at the line where its match starts, with the original text
# from that line's start to the statement end. Output lines: "F <loc>: <text>" or "N <file:line>".
# The patterns travel in the environment: awk -v would apply escape processing to them.
MASKS_ALL="$(MASK_RE="$MASK_RE" awk -F'\t' '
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
function last_end(seg, sep,   t, acc, q) {
   t = seg; acc = 0
   while ((q = index(t, sep)) > 0) { acc += q + length(sep) - 2; t = substr(t, q + length(sep) - 1) }
   return acc
}
function any_added(path, from, to,   i) {
   for (i = from; i <= to; i++) if ((path SUBSEP lno[i]) in aset) return 1
   return 0
}
BEGIN {
   split("when return then else elsif if in of and or not xor is mod rem abs case while until", kwl, " ")
   for (i in kwl) kw[kwl[i]] = 1
}
$1 == "A" && $2 ~ /^libs\/.*\.ad[sb]$/ {
   if (!($2 in known)) { npaths++; pathname[npaths] = $2; known[$2] = 1 }
   aset[$2 SUBSEP $3] = 1
}
END {
   for (p = 1; p <= npaths; p++) {
      path = pathname[p]
      T = ""; TO = ""; nn = 0; k = 0
      while ((getline l < path) > 0) {
         k++
         prep(l)
         if (PB == "") continue
         nn++; lno[nn] = k
         if (T != "") { T = T " "; TO = TO " " }
         lstart[nn] = length(T) + 1
         T = T PB; TO = TO PO
      }
      close(path)
      low = tolower(T) " "
      split("", kind); split("", txt)
      pos = 1
      while (pos <= length(low) && match(substr(low, pos), ENVIRON["MASK_RE"])) {
         s = pos + RSTART - 1; e = s + RLENGTH - 1
         rest = substr(low, e + 1, 400)
         a = index(rest, ";"); b = index(rest, " is ")
         if (a == 0 && b == 0) te = e
         else if (b == 0 || (a > 0 && a < b)) te = e + a
         else te = e + b + 2
         j = s - 1
         while (j >= 1 && substr(low, j, 1) != ";") j--
         seg = substr(low, j + 1, s - j - 1)
         off = last_end(seg, " is "); k2 = last_end(seg, " begin "); if (k2 > off) off = k2
         off = j + off + 1
         while (off < s && substr(low, off, 1) == " ") off++
         bl = line_of(off); el = line_of(te); ml = line_of(s); me = line_of(e)
         pos = e + 1
         if (!any_added(path, bl, el)) continue
         kd = any_added(path, ml, me) ? "F" : "N"
         if (!(te in kind) || (kd == "F" && kind[te] == "N")) {
            kind[te] = kd
            txt[te] = (kd == "F") ? "F " path ":" lno[ml] ": " substr(TO, lstart[ml], te - lstart[ml] + 1) : "N " path ":" lno[ml]
         }
      }
      for (t in kind) print txt[t]
   }
}' "$RECORDS" | sort)"
MASKS="$(awk 'substr($0, 1, 2) == "F " { print substr($0, 3) }' <<<"$MASKS_ALL")"
MASK_NOTES="$(awk 'substr($0, 1, 2) == "N " { print substr($0, 3) }' <<<"$MASKS_ALL")"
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
   report MASKING NEEDS-EVIDENCE "$note pre-existing masking in a modified statement"
done <<<"$MASK_NOTES"
allowed=0
case " ${PRE_REVIEW_ALLOW:-} " in
   *" MASKING "*) allowed=1 ;;
esac
if [[ -z "$mask_parts" ]]; then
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
   $1 == "A" && $2 ~ /^libs\/[^\/]+\/tests\/.*\.adb$/ && tolower($4) ~ /^[[:space:]]*procedure[[:space:]]+test_[a-z0-9_]+/ && $4 !~ /;[[:space:]]*$/ {
      print $2 "\t" $3 "\t" $4
   }' "$RECORDS")"
proc_n=0
untagged_n=0
untagged=""
while IFS=$'\t' read -r path line text; do
   [[ -n "$path" ]] || continue
   proc_n=$((proc_n + 1))
   if ! awk -v s="$line" 'NR > s && NR <= s + 5 && /^[[:space:]]*--@covers[[:space:]]/ { found = 1 } END { exit (found ? 0 : 1) }' "$path"; then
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
# BACKENDS
# ---------------------------------------------------------------------------
STR_RE='(^|[^a-z0-9_])(string_type|to_string_type|to_latin_1|wide_[a-z0-9_]*|utf[a-z0-9_]*|code_point|character_type|unbounded_string)'
STR_HITS="$(STR_RE="$STR_RE" awk -F'\t' '
   $1 == "A" && $2 ~ /^libs\/.*\.ad[sb]$/ && $4 !~ /^[[:space:]]*--/ && tolower($4) ~ ENVIRON["STR_RE"] { print $2 ":" $3 }' "$RECORDS")"
str_n="$(count_lines "$STR_HITS")"
if (( str_n == 0 )); then
   report BACKENDS PASS "no string-handling line in added Ada sources"
else
   report BACKENDS NEEDS-EVIDENCE "$str_n line(s) touch string handling ($(join_list "$STR_HITS" 5)); run libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string and report its result"
fi

# ---------------------------------------------------------------------------
# FORMAT
# ---------------------------------------------------------------------------
ADA_NAMES="$(git diff --name-only --no-renames --diff-filter=AM "$BASE_SHA...HEAD" -- 'libs/*.ads' 'libs/*.adb')"
ada_files=()
while IFS= read -r name; do
   if [[ -n "$name" && -f "$name" ]]; then
      ada_files+=("$name")
   fi
done <<<"$ADA_NAMES"
if (( ${#ada_files[@]} == 0 )); then
   report FORMAT PASS "no Ada source changed"
else
   gf=""
   if [[ -n "${GNATFORMAT:-}" ]]; then
      if gf_path="$(command -v "$GNATFORMAT")"; then gf="$gf_path"; fi
   elif gf_path="$(command -v gnatformat)"; then
      gf="$gf_path"
   elif [[ -x "$HOME/.alire/bin/gnatformat" ]]; then
      gf="$HOME/.alire/bin/gnatformat"
   fi
   if [[ -z "$gf" ]]; then
      report FORMAT NEEDS-EVIDENCE "gnatformat not found; run gnatformat --no-project -w 120 --charset utf-8 --check on the ${#ada_files[@]} changed Ada file(s) and report the result"
   elif fmt_out="$("$gf" --no-project -w 120 --charset utf-8 --check "${ada_files[@]}" 2>&1)"; then
      report FORMAT PASS "${#ada_files[@]} changed Ada file(s) gnatformat-clean"
   else
      report FORMAT FAIL "not gnatformat-clean: $(join_list "$fmt_out") (run gmake format)"
   fi
fi

exit "$RC"
