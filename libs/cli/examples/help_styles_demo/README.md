# help_styles_demo

Visually demonstrates the `Aclida.Defaults.Help_Styles` palette — the 17-field
`Help_Styles_Configuration` record that drives the default help renderer's colour
output.  The program renders three sections: **Default palette** (all 17 fields
labelled side-by-side with representative sample text so you can see each role's
colour at a glance), **Runtime override** (replaces `Error_Message` with
`Bright_Red + Bold` at run time without touching the other 16 fields, showing the
field-level override pattern), and **Background mode** (prints the terminal
background detected by `Aclida.Style.Current_Background_Mode`, which is the
value adaptive styles such as `Suggestion_Invalid` resolve against).

```bash
cd libs/cli/examples/help_styles_demo
alr build
./bin/help_styles_demo_main
```

ANSI escape sequences appear as colours on a capable TTY; piping to a file
produces plain labelled text via capability downsampling.
