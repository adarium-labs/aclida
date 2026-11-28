# Rustc-style diagnostics: typed range, enumeration, relationship rule.
Output "docs/assets/diagnostics.gif"
Source docs/assets/tapes/common.tape
Set Height 760

Type "showcase_app install ada --port 70000" Enter
Sleep 3s
Ctrl+L
Type "showcase_app install ada --format xml" Enter
Sleep 3s
Ctrl+L
Type "showcase_app --verbose --quiet install ada" Enter
Sleep 3s
Ctrl+L
Type "showcase_app tag svc-x --ratio 1.5 --checksum 0x1" Enter
Sleep 3s
