#!/usr/bin/env bash
# prove_lib.sh
# Shared resolution for the proof scripts: which crates exist, which gnatprove
# produced a cache, and where that cache and a crate's capture live (source
# this file, do not run it).
#
# tools/prove.sh WRITES into that layout and tools/prove_diff.sh READS from it,
# so the two must agree on it down to the directory name: the helpers here are
# the single definition, and neither script rebuilds a path by hand.
#
# Every function takes the repository root as its first argument (the scripts
# compute it differently and neither may rely on the other's global).

#  Every crate this repository proves, in dependency order: a crate is listed
#  after every crate whose project imports it (`with "aclida_<x>.gpr"`), so a
#  full run proves a dependency before its dependents. docgen imports
#  aclida_cli.gpr, so it comes last.
PROVE_CRATES=(common style reflow layout aclida_terminal cli docgen)

#  Is this a crate name this repository proves?
prove_is_crate() {
   case " ${PROVE_CRATES[*]} " in
      *" $1 "*) return 0 ;;
      *) return 1 ;;
   esac
}

#  Identity of the prover stack that produced a cache: gnatprove's own version
#  line plus the version line of each prover it can call, folded into one
#  path-safe token. A VC proved by another solver build is a different VC.
prove_version_token() {
   local repo="$1" raw token
   raw="$( cd "$repo/libs/cli" && alr exec -- gnatprove --version 2>/dev/null )" || true
   token="$(printf '%s\n' "$raw" |
      grep -E '^(FSF|Why3|.*(Alt-Ergo|cvc5|Z3|CVC4) version)' |
      sed -E 's|/[^ ]*/||g' | head -6 | tr '\n' ' ' |
      sed -E 's/This is //; s/git tag [^ ]* //; s/branch [^ ]*//; s/- 64 bit//' |
      sed -E 's/[^A-Za-z0-9._-]+/_/g; s/^_+//; s/_+$//')"
   printf '%s\n' "${token:-unknown}"
}

#  Root of the cache tree. Everything below it is what CI saves and restores;
#  PROOF_CACHE_DIR moves the whole tree, never part of it.
prove_cache_root() {
   local repo="$1"
   printf '%s\n' "${PROOF_CACHE_DIR:-$repo/.proof-cache}"
}

#  prove_physical_under ROOT PATH: the physical form of PATH on stdout when it names a place
#  strictly below the physical ROOT; status 1, nothing printed, otherwise. PATH must be absolute
#  and need not exist: its longest existing prefix is resolved with `cd -P`, and every component
#  after that prefix must be a plain name (not empty, `.` or `..`). A symlink met in a directory
#  at or below the physical ROOT is refused, wherever it points; a symlink above ROOT (such as
#  /tmp on macOS) is resolved. Nothing is created. A path holding a newline is refused.
prove_physical_under() {
   local root="$1" path="$2" phys_root cur="" part base phys i=0
   local -a parts
   case "$path" in /*) ;; *) return 1 ;; esac
   case "$path" in *$'\n'*) return 1 ;; esac
   phys_root="$(cd -P -- "$root" 2>/dev/null && pwd -P)" && [ -n "$phys_root" ] || return 1
   while [ "$path" != / ] && [ "${path%/}" != "$path" ]; do path="${path%/}"; done
   IFS=/ read -r -a parts <<<"${path#/}" || return 1
   while [ "$i" -lt "${#parts[@]}" ]; do
      part="${parts[$i]}"
      if [ -L "$cur/$part" ]; then
         base="$(cd -P -- "${cur:-/}" 2>/dev/null && pwd -P)" || return 1
         case "$base/" in "$phys_root"/*) return 1 ;; esac
      elif [ ! -e "$cur/$part" ]; then
         break
      fi
      cur="$cur/$part"
      i=$((i + 1))
   done
   phys="$(cd -P -- "${cur:-/}" 2>/dev/null && pwd -P)" && [ -n "$phys" ] || return 1
   while [ "$i" -lt "${#parts[@]}" ]; do
      part="${parts[$i]}"
      case "$part" in "" | . | ..) return 1 ;; esac
      phys="${phys%/}/$part"
      i=$((i + 1))
   done
   case "$phys" in "$phys_root"/?*) printf '%s\n' "$phys" ;; *) return 1 ;; esac
}

#  Directory holding one crate's VC cache (`vc/<generation>/`, see prove_generation) and its
#  capture (`last-run.txt`): <root>/<prover token>/<crate>.
prove_cache_dir() {
   local repo="$1" crate="$2"
   printf '%s/%s/%s\n' \
      "$(prove_cache_root "$repo")" "$(prove_version_token "$repo")" "$crate"
}

#  Revision of the rule that decides what a VC generation may hold (admission, the key inputs
#  below). Bump it when that rule changes: every existing generation then stops being used.
PROOF_CACHE_POLICY=4

#  SHA-256 of one file, hex on stdout; sha256sum (Linux) or shasum (macOS). Status 1, nothing on
#  stdout, when the tool is missing, fails, or prints no digest: a failed hash is never a blank one.
prove_sha256() {
   local out
   if command -v sha256sum >/dev/null 2>&1; then
      out="$(sha256sum "$1")" || return 1
   elif command -v shasum >/dev/null 2>&1; then
      out="$(shasum -a 256 "$1")" || return 1
   else
      return 1
   fi
   out="${out%% *}"
   [ -n "$out" ] || return 1
   printf '%s\n' "$out"
}

#  SHA-256 of standard input, hex on stdout. Same status contract as prove_sha256.
prove_sha256_stdin() {
   local out
   if command -v sha256sum >/dev/null 2>&1; then
      out="$(sha256sum)" || return 1
   elif command -v shasum >/dev/null 2>&1; then
      out="$(shasum -a 256)" || return 1
   else
      return 1
   fi
   out="${out%% *}"
   [ -n "$out" ] || return 1
   printf '%s\n' "$out"
}

#  `LABEL=SHA256` of FILE on stdout. Status 1 when FILE is not a regular file or cannot be hashed.
prove_hash_line() {
   local hash
   [ -f "$2" ] || return 1
   hash="$(prove_sha256 "$2")" && [ -n "$hash" ] || return 1
   printf '%s=%s\n' "$1" "$hash"
}

#  Generation of the VC cache: `p<policy>-<first 16 hex of sha256>`, over the policy revision,
#  the effective --memlimit (MEMLIMIT, `default` when none), the OS and architecture, and the
#  content hash of each binary the run uses (gnatprove, gnatwhy3, the memcached wrapper and the
#  provers) plus the sorted content of the Why3 drivers. A VC is only replayed to the toolchain
#  that proved it. Prints the generation on stdout. When a piece cannot be resolved, prints its
#  name on stderr and returns 1: the caller then runs without the cache.
#  Args: REPO MEMLIMIT.
prove_generation() {
   local repo="$1" memlimit="$2" name tool line prefix libexec drivers listing text hash file os
   tool="$(cd "$repo/libs/cli" 2>/dev/null && alr exec -- which gnatprove 2>/dev/null)" || tool=""
   if [ -z "$tool" ] || [ ! -f "$tool" ]; then
      printf '%s\n' "gnatprove" >&2
      return 1
   fi
   prefix="$(cd -P "$(dirname "$tool")/.." 2>/dev/null && pwd)" || prefix=""
   libexec="$prefix/libexec/spark"
   os="$(uname -sm 2>/dev/null)" && [ -n "$os" ] || { printf '%s\n' "uname" >&2; return 1; }
   text="policy=$PROOF_CACHE_POLICY
memlimit=$memlimit
uname=$os"
   line="$(prove_hash_line gnatprove "$tool")" || { printf '%s\n' "gnatprove" >&2; return 1; }
   text="$text
$line"
   #  The solvers: the one on PATH (alr) and the one gnatprove ships under libexec, when each
   #  exists. Both are keyed, so either one changing changes the generation.
   for name in alt-ergo cvc5 z3; do
      tool="$(cd "$repo/libs/cli" 2>/dev/null && alr exec -- which "$name" 2>/dev/null)" || tool=""
      line="$(prove_hash_line "$name@path" "$tool")" || line=""
      [ -n "$line" ] && text="$text
$line"
      line="$(prove_hash_line "$name@libexec" "$libexec/bin/$name")" || line=""
      [ -n "$line" ] && text="$text
$line"
      if ! printf '%s\n' "$text" | grep -qE "^$name(@path|@libexec)="; then
         printf '%s\n' "$name" >&2
         return 1
      fi
   done
   for name in gnatwhy3 spark_memcached_wrapper; do
      line="$(prove_hash_line "$name" "$libexec/bin/$name")" || { printf '%s\n' "$name" >&2; return 1; }
      text="$text
$line"
   done
   drivers="$libexec/share/why3"
   #  Any failure inside the pipeline (cd, find, sort, one hash) fails the listing, so no driver is
   #  ever recorded with a blank digest.
   listing="$(set -o pipefail; cd "$drivers" 2>/dev/null && find . -type f | LC_ALL=C sort |
      while IFS= read -r file; do
         hash="$(prove_sha256 "$file")" || exit 1
         printf '%s  %s\n' "$hash" "$file"
      done)" || listing=""
   if [ -z "$listing" ]; then
      printf '%s\n' "Why3 drivers ($drivers)" >&2
      return 1
   fi
   hash="$(printf '%s\n' "$listing" | prove_sha256_stdin)" || { printf '%s\n' "sha256" >&2; return 1; }
   text="$text
drivers=$hash"
   hash="$(printf '%s\n' "$text" | prove_sha256_stdin | cut -c1-16)"
   if [ -z "$hash" ] || ! [[ "$hash" =~ ^[0-9a-f]{16}$ ]]; then
      printf '%s\n' "sha256" >&2
      return 1
   fi
   printf 'p%s-%s\n' "$PROOF_CACHE_POLICY" "$hash"
}

#  The capture tools/prove.sh writes for a crate, under the CURRENT namespace
#  only. A capture from another gnatprove build or from an older layout is not
#  the one to compare: a caller that finds nothing here must say so and stop,
#  never fall back to a neighbouring directory.
prove_capture_file() {
   local repo="$1" crate="$2"
   printf '%s/last-run.txt\n' "$(prove_cache_dir "$repo" "$crate")"
}

#  Directory of a crate's PARTIAL captures (`--unit`, `--subp`, `--changed` runs): one file per
#  selection, see tools/prove.sh. A full run replaces last-run.txt and clears this directory.
prove_partial_dir() {
   local repo="$1" crate="$2"
   printf '%s/partial\n' "$(prove_cache_dir "$repo" "$crate")"
}

#  The partial captures of a crate, one path per line, sorted; nothing when there are none.
prove_partial_captures() {
   local repo="$1" crate="$2" file dir
   dir="$(prove_partial_dir "$repo" "$crate")"
   for file in "$dir"/*.txt; do
      [ -f "$file" ] && printf '%s\n' "$file"
   done
   return 0
}

#  The marker a run that did not analyse leaves on its crate. It is cleared only by a full run
#  that analyses: until then the crate's captures are not trusted (tools/prove_diff.sh fails it).
prove_failed_marker() {
   local repo="$1" crate="$2"
   printf '%s/failed\n' "$(prove_cache_dir "$repo" "$crate")"
}

#  Namespaces that hold a capture for a crate but are not the current one:
#  what to list when the current one is empty, so the reader can tell "never
#  proved" from "proved by another tool build".
prove_stale_captures() {
   local repo="$1" crate="$2" root candidate
   root="$(prove_cache_root "$repo")"
   for candidate in "$root"/*/"$crate"/last-run.txt; do
      [ -f "$candidate" ] || continue
      [ "$candidate" = "$(prove_capture_file "$repo" "$crate")" ] && continue
      printf '%s\n' "$candidate"
   done
   return 0
}

#  The GNATprove result directory of ONE crate, exactly as the crate's project
#  computes its Object_Dir (`obj`): libs/<crate>/obj/gnatprove. The path is
#  printed whether or not it exists; it is NEVER discovered by searching obj/,
#  because a stale tree left by an earlier run would be found as readily as
#  this one.
prove_proof_dir() {
   local repo="$1" crate="$2"
   printf '%s/libs/%s/obj/gnatprove\n' "$repo" "$crate"
}

#  Same, but an absent directory is an error (status 1, message on stderr), and
#  so is one whose report `gnatprove.out` is not newer than MARKER (a file taken
#  before the prover started) when MARKER is given: that tree was left by an
#  earlier run.
prove_require_proof_dir() {
   local repo="$1" crate="$2" marker="${3:-}" dir
   dir="$(prove_proof_dir "$repo" "$crate")" || exit 2
   if [ ! -d "$dir" ]; then
      echo "prove: $crate: no proof directory ($dir)" >&2
      return 1
   fi
   if [ -n "$marker" ] && [ ! "$dir/gnatprove.out" -nt "$marker" ]; then
      echo "prove: $crate: $dir/gnatprove.out was not written by this run (stale tree)" >&2
      return 1
   fi
   printf '%s\n' "$dir"
}

#  VC cache admission. A cache entry is kept only when its WHOLE content is one complete proved
#  answer of an accepted form; anything else is refused and never replayed. A refusal is not an
#  error: prove_cache_scrub deletes the entry, and the VC is simply proved again.
#
#  The accepted forms are listed in PROVE_CACHE_FORMS, tried in that order. Each form is one
#  predicate, prove_cache_form_<name> FILE (awk, exit 0 when FILE is exactly that form). A new form
#  is a new predicate and one more name in the list: one commit, revertable alone. Every form is
#  EXACT and ORDERED over the whole file; only empty lines are allowed at its end (and, for
#  alt_ergo_valid, before and between its two lines). Human decision A-Cache-Q2: nothing else.
#
#  Accepted forms:
#    z3_unsat_stats  line 1 is exactly `unsat`; then ONE syntactically complete z3 statistics
#                    block (a line `(:key value`, then lines ` :key value`; the block closes on
#                    a line ending with `)`, which may be the first line itself).
#    z3_warn_unsat_stats  one or more z3 warnings
#                    `WARNING: (L,C): pattern does not contain all quantified variables.`, then
#                    the z3_unsat_stats form.
#    cvc5_unsat_stats  line 1 `unsat`; line 2 exactly `(error "Can't get-info :reason-unknown when
#                    the last result wasn't unknown!")` (cvc5 asked for a reason after an answer);
#                    then one or more statistics lines `name = value` (`name::sub = value`).
#    alt_ergo_valid  empty lines, exactly one line of the shape the pinned driver's `valid` rule
#                    matches (alt_ergo_gnatprove_smt2.drv, line 11): `; File "F", line N,
#                    characters A-B: Valid (T) (S steps) (goal G)`; empty lines; exactly one `unsat`.
#  Refused whatever it looks like: a second answer (`unsat` twice, a model error such as
#  `(error "cannot get model ...")`), an unknown/sat/timeout/crash line, any other text.
PROVE_CACHE_FORMS=(z3_unsat_stats z3_warn_unsat_stats cvc5_unsat_stats alt_ergo_valid)

#  Shared by the two z3 forms: prove_cache_awk_z3 FILE WARN (WARN 1: one or more warnings first).
prove_cache_awk_z3() {
   awk -v warn="$2" '
      seen == 0 {
         if (warn && $0 ~ /^WARNING: \([0-9]+,[0-9]+\): pattern does not contain all quantified variables\.$/) {
            nwarn++
            next
         }
         if ($0 == "unsat" && (!warn || nwarn > 0)) { seen = 1; next }
         bad = 1; exit
      }
      state == 0 {
         if ($0 ~ /^\(:[^ ]+ +[^ ]+\)$/) state = 2
         else if ($0 ~ /^\(:[^ ]+ +[^ ]+$/) state = 1
         else { bad = 1; exit }
         next
      }
      state == 1 {
         if ($0 ~ /^ :[^ ]+ +[^ ]+\)$/) state = 2
         else if ($0 !~ /^ :[^ ]+ +[^ ]+$/) { bad = 1; exit }
         next
      }
      state == 2 { if ($0 != "") { bad = 1; exit } ; next }
      END { exit (bad || !seen || state != 2) ? 1 : 0 }
   ' "$1"
}

#  Form z3_unsat_stats (see above). Any other line, a second block, a missing closing `)`, an
#  error line or a warning in the block, is a refusal.
prove_cache_form_z3_unsat_stats() {
   prove_cache_awk_z3 "$1" 0
}

#  Form z3_warn_unsat_stats (see above): the warning text is matched exactly.
prove_cache_form_z3_warn_unsat_stats() {
   prove_cache_awk_z3 "$1" 1
}

#  Form cvc5_unsat_stats (see above). The statistics grammar is the one of the real entries:
#  a name of letters, digits, `_`, `:`, `.`, `-` and inner spaces, then ` = `, then a value.
prove_cache_form_cvc5_unsat_stats() {
   awk -v msg='(error "Can'"'"'t get-info :reason-unknown when the last result wasn'"'"'t unknown!")' '
      NR == 1 { if ($0 != "unsat") { bad = 1; exit } ; next }
      NR == 2 { if ($0 != msg) { bad = 1; exit } ; next }
      $0 == "" { tail = 1; next }
      tail == 0 && $0 ~ /^[A-Za-z_][A-Za-z0-9_:. -]* = .+$/ { nstat++; next }
      { bad = 1; exit }
      END { exit (bad || NR < 3 || nstat == 0) ? 1 : 0 }
   ' "$1"
}

#  Form alt_ergo_valid (see above): the valid line is the one of the pinned driver's `valid` rule,
#  restricted to the shape the prover produces.
prove_cache_form_alt_ergo_valid() {
   awk '
      BEGIN {
         valid = "^; File \"[^\"]*\", line [0-9]+, characters [0-9]+-[0-9]+: Valid "
         valid = valid "\\([0-9.]+\\) \\([0-9]+ steps\\) \\(goal [^)]+\\)$"
      }
      state == 0 {
         if ($0 == "") next
         if ($0 ~ valid) {
            state = 1
            next
         }
         bad = 1; exit
      }
      state == 1 { if ($0 == "") next; if ($0 == "unsat") { state = 2; next } ; bad = 1; exit }
      state == 2 { if ($0 != "") { bad = 1; exit } ; next }
      END { exit (bad || state != 2) ? 1 : 0 }
   ' "$1"
}

#  The name of the first accepted form FILE is, on stdout (status 0); `refused` otherwise
#  (status 1). Also the debug helper: `prove_cache_form FILE` says why an entry is kept or not.
prove_cache_form() {
   local file="$1" form
   if [ -f "$file" ] && [ -r "$file" ]; then
      for form in "${PROVE_CACHE_FORMS[@]}"; do
         if "prove_cache_form_$form" "$file"; then
            printf '%s\n' "$form"
            return 0
         fi
      done
   fi
   printf 'refused\n'
   return 1
}

#  prove_cache_admitted FILE: status 0 when FILE is an accepted form, 1 otherwise.
prove_cache_admitted() {
   prove_cache_form "$1" >/dev/null
}

#  prove_cache_scrub DIR: delete every entry of DIR that prove_cache_admitted refuses. An entry is
#  a regular file named by 40 or 64 lowercase hex digits; any other file is left alone. Prints
#  `scrubbed N of M` (N deleted, M entries seen). Exits 1 when DIR cannot be read, is not a
#  generation directory or an entry cannot be deleted. A missing DIR holds nothing: `scrubbed 0 of 0`.
#  DIR must be named like a generation (p<policy>-<16 hex>). Its physical parent is resolved first;
#  the scrub then enters <physical parent>/<generation> and requires `pwd -P` to be exactly that, so
#  a generation swapped for a symlink after the check is refused before any entry is listed. Entries
#  are named by relative names only.
#  Test seam: PROVE_SCRUB_RACE_HOOK, an executable run between the checks and the pin; unset, nothing.
prove_cache_scrub() {
   local dir="$1" gen="${1##*/}" phys_parent
   if [ ! -d "$dir" ]; then
      printf 'scrubbed 0 of 0\n'
      return 0
   fi
   if [ -L "$dir" ] || [ ! -r "$dir" ] || [ ! -x "$dir" ] || ! [[ "$gen" =~ ^p[0-9]+-[0-9a-f]{16}$ ]] ||
      ! phys_parent="$(cd -P -- "${dir%/*}" 2>/dev/null && pwd -P)"; then
      printf 'prove_cache: cannot read %s\n' "$dir" >&2
      return 1
   fi
   [ -z "${PROVE_SCRUB_RACE_HOOK:-}" ] || "$PROVE_SCRUB_RACE_HOOK" || return 1
   (
      cd -P -- "$phys_parent/$gen" 2>/dev/null && [ "$(pwd -P)" = "$phys_parent/$gen" ] ||
         { printf 'prove_cache: cannot read %s\n' "$dir" >&2; exit 1; }
      seen=0 removed=0
      for entry in ./*; do
         [ -f "$entry" ] && [ ! -L "$entry" ] || continue
         name="${entry#./}"
         printf '%s\n' "$name" | grep -qE '^([0-9a-f]{40}|[0-9a-f]{64})$' || continue
         seen=$((seen + 1))
         if ! prove_cache_admitted "$entry"; then
            rm -f -- "$entry" || {
               printf 'prove_cache: cannot delete %s/%s\n' "$dir" "$name" >&2
               exit 1
            }
            removed=$((removed + 1))
         fi
      done
      printf 'scrubbed %d of %d\n' "$removed" "$seen"
   )
}
