# Rustc-style diagnostics: typed range, enumeration, relationship rule.
Output "docs/assets/diagnostics.gif"
Set Height 640
Source docs/assets/tapes/common.tape

Type "showcase_app install ada --port 70000" Enter
Sleep 4s
Type "showcase_app install ada --format xml" Enter
Sleep 5s
Type "showcase_app --verbose --quiet install ada" Enter
Sleep 5s
Type "showcase_app tag svc-x --ratio 1.5 --checksum 0x1" Enter
Sleep 4s
Screenshot "docs/assets/diagnostics.png"
Sleep 3s
