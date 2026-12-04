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

#  Directory holding one crate's VC cache (`vc/`) and its capture
#  (`last-run.txt`): <root>/<prover token>/<crate>.
prove_cache_dir() {
   local repo="$1" crate="$2"
   printf '%s/%s/%s\n' \
      "$(prove_cache_root "$repo")" "$(prove_version_token "$repo")" "$crate"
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
