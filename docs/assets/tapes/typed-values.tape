# Typed values and where they come from: CLI > environment > default.
Output "docs/assets/typed-values.gif"
Set Height 560
Source docs/assets/tapes/common.tape

Type "showcase_app install ada --port 8443 --host repo.example.com --format json --token s3cr3t" Enter
Sleep 5s
Type "SHOWCASE_HOST=repo.example.com SHOWCASE_PORT=9000 SHOWCASE_FORMAT=yaml showcase_app install ada" Enter
Sleep 5s
Type "showcase_app tag svc-backend --ratio 0.75 --checksum 0xCAFEBABE" Enter
Sleep 4s
Screenshot "docs/assets/typed-values.png"
Sleep 3s
