# Sourced (hidden) by every tape. Puts `showcase_app` on PATH and strips the
# example's own i18n-seam preamble and hook trace lines, so the recordings only
# show the framework output. Colours are forced because stdout is piped.
SHOWCASE_BIN_DIR="${ACLIDA_ROOT:?}/libs/cli/examples/showcase_app/bin"
showcase_app() {
   FORCE_COLOR=1 "$SHOWCASE_BIN_DIR/showcase_app" "$@" 2>&1 |
      sed -e '/^--- i18n demo/,/^after clear\/detect/d' -e '/^\[hook /d'
   return "${PIPESTATUS[0]}"
}
export PS1='\[\e[1;32m\]$\[\e[0m\] '
