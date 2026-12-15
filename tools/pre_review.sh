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
#             MASKING also FAILs, one "<path>:1 unit has no SPARK_Mode" per unit, when an ADDED
#             libs/*/src/ .ads/.adb has no effective SPARK_Mode at HEAD (blob, not the disk). Rule
#             (SPARK User's Guide, "Implementation Defined Aspects and Pragmas", Aspect and Pragma
#             SPARK_Mode; checked 2026-12-15):
#             https://docs.adacore.com/spark2014-docs/html/ug/en/appendix/implementation_defined_pragmas.html
#             A unit section's mode is explicit: the aspect on the declaration header, or a pragma first
#             in the section (after 'is'), or a configuration pragma before the unit. A body does not
#             inherit its spec's mode. A public child spec without one takes its parent's visible mode;
#             a private child spec its parent's private-part mode. Auto (no mode) is not analysed by
#             GNATprove: FAIL. Off is not a FAIL here (the masking regex reports it). No SPARK_Mode
#             configuration pragma exists in any .gpr or .adc at HEAD: if one appears, the Auto default
#             changes and this rule must be revisited.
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
# shellcheck source=format_selection.sh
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
# UNIT_AWK reads one Ada source (HEAD blob) and prints "<visible> <private> <kind>": the explicit
# SPARK_Mode of the visible section of the library unit and of its private part (on, off or none),
# and the unit kind (public, private, separate or none). Comments and literals are blanked first.
# A mode comes from the declaration header (aspect, cut at the ' is' that opens the section), from a
# pragma that starts the section (after 'is'), or from a configuration pragma before the unit. Only
# the first top-level package, procedure or function statement is the unit: nested declarations and
# generic formal parts are not read.
# shellcheck disable=SC2016 # the awk program is single-quoted on purpose
UNIT_AWK='
function trim(s) { gsub(/^ +| +$/, "", s); return s }
function mode_of(h,   p, q, pos, pre, aft, rest) {
   p = 1
   while (p <= length(h)) {
      q = index(substr(h, p), "spark_mode")
      if (q == 0) break
      pos = p + q - 1
      pre = (pos == 1) ? " " : substr(h, pos - 1, 1)
      aft = substr(h, pos + 10, 1)
      if (pre ~ /[a-z0-9_]/ || aft ~ /[a-z0-9_]/) { p = pos + 10; continue }
      rest = substr(h, pos + 10)
      sub(/^ *(=>|\()? */, "", rest)
      if (rest ~ /^off([^a-z0-9_]|$)/) return "off"
      return "on"
   }
   return "none"
}
{
   line = $0
   sub(/\r$/, "", line)
   gsub(/\t/, " ", line)
   n = length(line)
   out = ""
   i = 1
   while (i <= n) {
      c = substr(line, i, 1)
      if (c == "-" && substr(line, i + 1, 1) == "-") break
      if (c == "\"") {
         out = out "\"\""
         i++
         while (i <= n) {
            c = substr(line, i, 1)
            if (c == "\"") {
               if (substr(line, i + 1, 1) == "\"") { i += 2; continue }
               break
            }
            i++
         }
         i++
         continue
      }
      if (c == "\047" && substr(line, i + 2, 1) == "\047") { out = out "_"; i += 3; continue }
      out = out c
      i++
   }
   T = T " " out
}
END {
   T = tolower(T)
   gsub(/ +/, " ", T)
   n = split(T, st, ";")
   lead = "none"; vis = "none"; priv = "none"; kind = "none"; found = 0
   for (i = 1; i <= n && !found; i++) {
      s = trim(st[i])
      if (s == "") continue
      if (s ~ /^pragma spark_mode/) { lead = mode_of(s); continue }
      if (s ~ /^(with|use|pragma) /) continue
      if (s ~ /^separate /) { kind = "separate"; found = 1; continue }
      k = s
      pv = 0
      if (k ~ /^private /) { pv = 1; k = substr(k, 9) }
      if (k ~ /^(package|procedure|function) /) {
         found = 1
         kind = pv ? "private" : "public"
         if (match(k, / is( |$)/)) { hdr = substr(k, 1, RSTART - 1); rest = substr(k, RSTART + RLENGTH) }
         else { hdr = k; rest = "" }
         vis = mode_of(hdr)
         if (vis == "none" && rest ~ /^pragma spark_mode/) vis = mode_of(rest)
         if (vis == "none") vis = lead
      }
   }
   for (i = 1; i <= n; i++) {
      s = trim(st[i])
      if (s ~ /^private pragma spark_mode/) { priv = mode_of(substr(s, 9)); break }
   }
   print vis, priv, kind
}'
# unit_info <rev> <path>: "<visible> <private> <kind>" of the unit at <rev>, or the word unreadable
# (no blob) or binary (NUL byte). A git or awk failure is returned as a non-zero status.
unit_info() {
   local blob
   blob="$(mktemp "$WORK/unit.XXXXXX")"
   if ! git show "$1:$2" > "$blob" 2>/dev/null; then
      rm -f "$blob"
      echo unreadable
      return 0
   fi
   if (( $(LC_ALL=C tr -cd '\000' < "$blob" | wc -c) > 0 )); then
      rm -f "$blob"
      echo binary
      return 0
   fi
   awk "$UNIT_AWK" "$blob" || { rm -f "$blob"; return 1; }
   rm -f "$blob"
}
# spark_effective <rev> <path> <spec|body>: on, off or auto, the SPARK_Mode that governs the section.
# A body has no mode of its own unless it states one (no inheritance from the spec). A public child
# spec with no mode takes its parent's visible mode; a private child spec the parent's private-part
# mode, else the parent's visible mode. Auto (none) is not analysed by GNATprove.
spark_effective() {
   local rev="$1" path="$2" section="$3" info vis kind base parent pinfo ppriv
   if ! info="$(unit_info "$rev" "$path")"; then echo unreadable; return 0; fi
   read -r vis _ kind <<<"$info"
   if [[ "$vis" == unreadable || "$vis" == binary ]]; then echo "$vis"; return 0; fi
   if [[ "$section" == body ]]; then
      if [[ "$vis" == none ]]; then echo auto; else echo "$vis"; fi
      return 0
   fi
   if [[ "$vis" != none ]]; then echo "$vis"; return 0; fi
   base="$(basename "$path" .ads)"
   if [[ "$kind" == separate || "$base" != *-* ]]; then echo auto; return 0; fi
   parent="$(dirname "$path")/${base%-*}.ads"
   if ! git cat-file -e "$rev:$parent" 2>/dev/null; then echo auto; return 0; fi
   if [[ "$kind" == private ]]; then
      if ! pinfo="$(unit_info "$rev" "$parent")"; then echo unreadable; return 0; fi
      read -r _ ppriv _ <<<"$pinfo"
      if [[ "$ppriv" != none ]]; then echo "$ppriv"; return 0; fi
   fi
   spark_effective "$rev" "$parent" spec
}
# Added units under libs/*/src/ (status A in BASE...HEAD): each must have an effective SPARK_Mode.
NOMODE=""
ADDED_SRC="$(git diff --no-renames --name-status "$BASE_SHA...HEAD" \
   | awk -F'\t' '$1 == "A" && $2 ~ /^libs\/[^\/]+\/src\/([^\/]+\/)*[^\/]+\.ad[sb]$/ { print $2 }')"
while IFS= read -r unit_path; do
   [[ -n "$unit_path" ]] || continue
   case "$unit_path" in
      *.ads) section=spec ;;
      *) section=body ;;
   esac
   mode="$(spark_effective HEAD "$unit_path" "$section")"
   case "$mode" in
      on|off) ;;
      auto) NOMODE="${NOMODE:+$NOMODE; }$unit_path:1 unit has no SPARK_Mode" ;;
      unreadable) NOMODE="${NOMODE:+$NOMODE; }$unit_path:1 cannot read the HEAD blob" ;;
      binary) NOMODE="${NOMODE:+$NOMODE; }$unit_path:1 binary file, SPARK_Mode not read" ;;
   esac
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
      report FORMAT NEEDS-EVIDENCE "gnatformat not found; run gnatformat --no-project -w 120 --charset utf-8 --check on the ${#ada_files[@]} changed Ada file(s) and report the result"
   elif fmt_out="$("$gf" "${FORMAT_OPTIONS[@]}" --check "${ada_files[@]}" 2>&1)"; then
      report FORMAT PASS "${#ada_files[@]} changed Ada file(s) gnatformat-clean"
   else
      report FORMAT FAIL "not gnatformat-clean: $(join_list "$fmt_out") (run gmake format)"
   fi
fi

exit "$RC"
