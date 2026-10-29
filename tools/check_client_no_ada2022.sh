#!/usr/bin/env bash
# check_client_no_ada2022.sh
# W5-Q5 regression guard: a crate created with `alr init` must build against
# aclida_cli without adding -gnat2022 to its own compiler switches.
#
# aclida_cli exports -gnat2022 through its Alire [environment] (ADAFLAGS
# append).  Alire merges the environment entries of the whole solution, and
# the generated config reads ADAFLAGS, so the client and every dependency are
# compiled in Ada 2022 mode without the client touching its .gpr.
#
# Why not one `pragma Ada_2022;` per library unit: gprbuild compiles an
# imported library's sources in the ROOT project's switches, so the pragma
# only rescues the units that carry it; aclida_cli's closure includes
# third-party specs that rely on the command-line mode (termicap and sparklib
# use bracket aggregates in .ads files with no pragma).  Measured: the pragma
# route fails on spark-containers-formal-hash_tables.ads:29 and on
# termicap-clipboard.ads:264 with "illegal character".  See
# .opencode/ada-lessons-learned.md ("Alire / Build System").
#
# Environment:
#   Default                      the shared crate cache: the probe resolves
#                                and builds like any `alr build`, and may add
#                                releases to the user's Alire store.
#   CHECK_CLIENT_FRESH_CACHE=1   a private crate cache instead (the toolchain
#                                store stays shared, see below); slower,
#                                needs network.
#   (Alire *settings* are always isolated.)
#
# Exit codes: 0 the client built and ran; 1 build/run failed; 2 bad setup.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CLI_DIR="$REPO_ROOT/libs/cli"

if ! command -v alr >/dev/null 2>&1; then
   echo "check_client_no_ada2022: alr not found" >&2
   exit 2
fi
if [[ ! -f "$CLI_DIR/alire.toml" ]]; then
   echo "check_client_no_ada2022: $CLI_DIR/alire.toml not found" >&2
   exit 2
fi

# Cheap static half of the guard: the export must be in the [environment]
# table. Losing it (a merge, a reformat, a "tidy" manifest) fails here in
# milliseconds instead of as a puzzling third-party compile error below.
if ! awk '
   /^\[/ { in_env = ($0 ~ /^\[environment\][[:space:]]*$/) }
   in_env && /^[[:space:]]*ADAFLAGS\.append[[:space:]]*=[[:space:]]*"-gnat2022"/ { found = 1 }
   END { exit !found }
' "$CLI_DIR/alire.toml"; then
   echo "check_client_no_ada2022: $CLI_DIR/alire.toml no longer exports" >&2
   echo "  [environment] ADAFLAGS.append = \"-gnat2022\"" >&2
   exit 2
fi

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/aclida-client.XXXXXX")" || {
   echo "check_client_no_ada2022: mktemp failed" >&2
   exit 2
}
trap 'rm -rf "$TMP_DIR"' EXIT

# Isolate Alire's *settings* so the probe cannot mutate the user's global
# configuration: the probe gets a copy of settings.toml under $TMP_DIR.
#
# The release cache (vault) is NOT read-only in the default mode: it is
# symlinked to the user's Alire store, so the probe uses the shared cache
# exactly like any `alr build` of a user project and MAY add releases to it
# (resolving aclida's pins downloads or reuses crates there). That is the fast
# path, and it is the environment a real client sees.
# CHECK_CLIENT_FRESH_CACHE=1 opts into isolation of the crate vault: the probe
# gets an empty private cache, so no release (crate) is written to the user's
# store. It is slower and needs network access for the crates. The *toolchain*
# directory stays shared (settings.toml gets [toolchain] dir set to the user's
# one) and is only read: this machine carries an SDK fix in its installed GNAT
# wrapper, and a freshly deployed toolchain cannot link here
# ("library 'System' not found"), nor is a 630 MB re-download worth it.
# CI keeps the default: its ~/.local/share/alire is an ephemeral
# actions/cache entry restored per job and already shared by every job, so a
# private cache would only re-download what the runner has.
SETTINGS_DIR="$TMP_DIR/settings"
mkdir -p "$SETTINGS_DIR"
if [[ -n "${ALR_SETTINGS:-}" && -d "$ALR_SETTINGS" ]]; then
   USER_SETTINGS="$ALR_SETTINGS"
else
   USER_SETTINGS="${XDG_CONFIG_HOME:-$HOME/.config}/alire"
fi
[[ -f "$USER_SETTINGS/settings.toml" ]] && cp "$USER_SETTINGS/settings.toml" "$SETTINGS_DIR/" || true
[[ -d "$USER_SETTINGS/indexes" ]] && ln -s "$USER_SETTINGS/indexes" "$SETTINGS_DIR/indexes" || true
ALR_STORE="${XDG_DATA_HOME:-$HOME/.local/share}/alire"
if [[ "${CHECK_CLIENT_FRESH_CACHE:-0}" == "1" ]]; then
   mkdir -p "$SETTINGS_DIR/cache"
   # Read the installed toolchain instead of deploying a fresh one (see above).
   if [[ -d "$ALR_STORE/toolchains" && -f "$SETTINGS_DIR/settings.toml" ]]; then
      if grep -q '^\[toolchain\]' "$SETTINGS_DIR/settings.toml"; then
         awk -v dir="$ALR_STORE/toolchains" '
            /^\[toolchain\][[:space:]]*$/ { print; print "dir = \"" dir "\""; next }
            { print }
         ' "$SETTINGS_DIR/settings.toml" > "$SETTINGS_DIR/settings.toml.tmp" &&
            mv "$SETTINGS_DIR/settings.toml.tmp" "$SETTINGS_DIR/settings.toml"
      else
         printf '\n[toolchain]\ndir = "%s"\n' "$ALR_STORE/toolchains" >> "$SETTINGS_DIR/settings.toml"
      fi
   fi
else
   [[ -d "$ALR_STORE" ]] && ln -s "$ALR_STORE" "$SETTINGS_DIR/cache" || true
fi

alr_run () {
   alr -s "$SETTINGS_DIR" -n "$@"
}

cd "$TMP_DIR" || exit 2

alr_run init --bin client >/dev/null 2>&1 || {
   echo "check_client_no_ada2022: alr init failed" >&2
   exit 2
}
cd client || exit 2

# No -gnat2022 anywhere in the client's own configuration.
if grep -Rqs -- '-gnat2022' client.gpr config alire.toml; then
   echo "check_client_no_ada2022: the fresh client already selects Ada 2022" >&2
   exit 2
fi

# On Linux, optional system dependencies in the transitive solution can be
# unavailable (libgnutls/unixodbc via simple_components). An incomplete solve
# makes `alr -n with` default to No and return SUCCESS without adding anything.
# Accept the proposed solution explicitly: the build below still has to compile
# and run the real client, including every dependency its sources actually use.
alr_run -f with aclida_cli --use="$CLI_DIR" >with.log 2>&1 || {
   echo "check_client_no_ada2022: alr with aclida_cli failed" >&2
   tail -30 with.log >&2
   exit 2
}
# Guard against another successful no-op in the fixture setup.
if ! awk '
   /^\[/ { in_deps = ($0 ~ /^\[\[depends-on\]\][[:space:]]*$/) }
   in_deps && /^[[:space:]]*aclida_cli[[:space:]]*=/ { found = 1 }
   END { exit !found }
' alire.toml; then
   echo "check_client_no_ada2022: alr with did not add aclida_cli" >&2
   tail -30 with.log >&2
   exit 2
fi

cat > src/client.adb <<'ADA'
with Ada.Command_Line;

with Aclida.CLI.Commands.Root_Command;
with String_Types; use String_Types;

procedure Client is
   package Root renames Aclida.CLI.Commands.Root_Command;

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("client"),
        Description => To_String_Type ("W5-Q5 client build probe"),
        Handler     => null);

   Status : Root.Exit_Code;
begin
   Root.Set_Version (App, To_String_Type ("0.1.0"));
   Root.Set_Direct_Mode (App);
   Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Status));
end Client;
ADA

if ! alr_run build >build.log 2>&1; then
   echo "check_client_no_ada2022: the client failed to build without -gnat2022" >&2
   alr_run show --solve >&2 || true
   alr_run printenv >&2 || true
   tail -30 build.log >&2
   exit 1
fi

version="$(./bin/client --version 2>&1)" || {
   echo "check_client_no_ada2022: the client failed to run --version" >&2
   exit 1
}
case "$version" in
   *client*0.1.0*) ;;
   *)
      echo "check_client_no_ada2022: unexpected --version output: $version" >&2
      exit 1
      ;;
esac

echo "check_client_no_ada2022: ok (client built and ran without -gnat2022)"
