# "Did you mean?" for commands and enumeration values.
Output "docs/assets/suggestions.gif"
Set Height 420
Source docs/assets/tapes/common.tape

Type "showcase_app isntall ada" Enter
Sleep 4s
Type "showcase_app install ada --format yaml1" Enter
Sleep 5s
Screenshot "docs/assets/suggestions.png"
Sleep 3s
