VERDICT: SHIPS
[
  {
    "id": "W5-TERRA-001",
    "priority": "P2",
    "confidence": "high",
    "category": "API reference completeness",
    "file": "docs/guide/reference/api-command.md",
    "line": 144,
    "statement": "`function Make_Topic (...) return Command;` is presented in the constructor signature block while omitting its actual `Long_Description : String_Type := Empty_String` parameter.",
    "evidence": "At 8f5dad3, `Aclida.CLI.Command.Make_Topic` is declared in `libs/cli/src/aclida-cli-command.ads:301-303` as `function Make_Topic (Name : String_Type; Description : String_Type := Empty_String; Long_Description : String_Type := Empty_String) return Command`. The ellipsis makes this the one constructor in that otherwise signature-oriented block for which a reader cannot learn the callable profile/default from the guide. No executable guide program is affected."
  }
]
