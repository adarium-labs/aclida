# Shortcuts: the first word of argv is expanded before parsing, and the
# diagnostics show the expanded command line and name the shortcut.
Output "docs/assets/shortcuts.gif"
Set Height 460
Source docs/assets/tapes/common.tape

Type "showcase_app shortcut list" Enter
Sleep 4s
Type "showcase_app set-host repo.local" Enter
Sleep 4s
Type "showcase_app cg" Enter
Sleep 5s
Type "showcase_app cg database.url --bogus" Enter
Sleep 6s
Screenshot "docs/assets/shortcuts.png"
Sleep 3s
