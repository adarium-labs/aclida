# Live TAB completion in Bash: commands, option values, options.
Output "docs/assets/completion.gif"
Set Height 560
Source docs/assets/tapes/common.tape

Type "source <(showcase_app completion bash)" Enter
Sleep 2s
Type "showcase_app ins"
Sleep 1s
Tab
Sleep 2s
Type "ada --format "
Sleep 1s
Tab
Tab
Sleep 4s
Ctrl+C
Type "showcase_app tag svc-x --"
Sleep 1s
Tab
Tab
Sleep 5s
Ctrl+C
Sleep 1s
Screenshot "docs/assets/completion.png"
Sleep 3s
