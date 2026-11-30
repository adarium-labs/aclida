#!/usr/bin/env bash
# prove_lib.sh
# Shared resolution for the proof scripts: which crates exist, which anystrings
# backend is in force, which gnatprove produced a cache, and where that cache
# and a crate's capture live (source this file, do not run it).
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

#  The anystrings backends the crates' projects accept. Read from the
#  `String_Type_Choice` type in libs/*/*.gpr; `custom` is allowed there too but
#  needs a hand-written string type, which no project in this repository
#  builds, so a proof run over it would prove a configuration that does not
#  exist and is refused.
PROVE_BACKENDS=(standard wide_string wide_wide_string uxstring vss)

#  Is this a crate name this repository proves?
prove_is_crate() {
   case " ${PROVE_CRATES[*]} " in
      *" $1 "*) return 0 ;;
      *) return 1 ;;
   esac
}

#  Print the backend to use, or fail with a message naming the accepted ones.
#  Exit 2: a bad value here silently decides the cache namespace and the
#  build directory, so it must not be guessed at.
prove_backend() {
   local backend="${1:-standard}"
   case " ${PROVE_BACKENDS[*]} " in
      *" $backend "*) printf '%s\n' "$backend" ;;
      *)
         echo "prove: unknown STRING_TYPE '$backend' (accepted: ${PROVE_BACKENDS[*]})" >&2
         exit 2
         ;;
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
#  (`last-run.txt`): <root>/<prover token>/<backend>/<crate>.
prove_cache_dir() {
   local repo="$1" crate="$2" backend
   backend="$(prove_backend "${STRING_TYPE:-standard}")" || exit 2
   printf '%s/%s/%s/%s\n' \
      "$(prove_cache_root "$repo")" "$(prove_version_token "$repo")" "$backend" "$crate"
}

#  The capture tools/prove.sh writes for a crate, under the CURRENT namespace
#  only. A capture from another gnatprove build, another backend or the older
#  flat layout is not the one to compare: a caller that finds nothing here must
#  say so and stop, never fall back to a neighbouring directory.
prove_capture_file() {
   local repo="$1" crate="$2"
   printf '%s/last-run.txt\n' "$(prove_cache_dir "$repo" "$crate")"
}

#  Namespaces that hold a capture for a crate but are not the current one:
#  what to list when the current one is empty, so the reader can tell "never
#  proved" from "proved by another tool build / backend".
prove_stale_captures() {
   local repo="$1" crate="$2" root candidate
   root="$(prove_cache_root "$repo")"
   for candidate in "$root"/*/*/"$crate"/last-run.txt; do
      [ -f "$candidate" ] || continue
      [ "$candidate" = "$(prove_capture_file "$repo" "$crate")" ] && continue
      printf '%s\n' "$candidate"
   done
   return 0
}

#  Crates whose project appends the wide-string encoding to the build directory
#  (`Backend_Dir` in libs/<crate>/*.gpr): obj/wide_string/<encoding>. common and
#  docgen name only obj/<STRING_TYPE>.
PROVE_ENCODING_CRATES=(style reflow layout aclida_terminal cli)

#  The GNATprove result directory of ONE crate for the backend (and encoding)
#  in force, derived from the same STRING_TYPE / ANYSTRING_WIDE_ENV_ENCODING
#  values the prover is invoked with, exactly as the crate's project computes its
#  Object_Dir: libs/<crate>/obj/<backend>[/<encoding>]/gnatprove. The path is
#  printed whether or not it exists; it is NEVER discovered by searching obj/,
#  because a stale tree of another backend would be found as readily as this one.
prove_proof_dir() {
   local repo="$1" crate="$2" backend dir
   backend="$(prove_backend "${STRING_TYPE:-standard}")" || exit 2
   dir="$repo/libs/$crate/obj/$backend"
   case "$backend" in
      wide_string | wide_wide_string)
         case " ${PROVE_ENCODING_CRATES[*]} " in
            *" $crate "*) dir="$dir/${ANYSTRING_WIDE_ENV_ENCODING:-utf_8}" ;;
         esac
         ;;
   esac
   printf '%s/gnatprove\n' "$dir"
}

#  Same, but an absent directory is an error (status 1, message on stderr), and
#  so is one whose report `gnatprove.out` is not newer than MARKER (a file taken
#  before the prover started) when MARKER is given: that tree was left by an
#  earlier run. Never falls back to another backend's directory.
prove_require_proof_dir() {
   local repo="$1" crate="$2" marker="${3:-}" dir
   dir="$(prove_proof_dir "$repo" "$crate")" || exit 2
   if [ ! -d "$dir" ]; then
      echo "prove: $crate: no proof directory for STRING_TYPE=${STRING_TYPE:-standard} ($dir)" >&2
      return 1
   fi
   if [ -n "$marker" ] && [ ! "$dir/gnatprove.out" -nt "$marker" ]; then
      echo "prove: $crate: $dir/gnatprove.out was not written by this run (stale tree)" >&2
      return 1
   fi
   printf '%s\n' "$dir"
}
