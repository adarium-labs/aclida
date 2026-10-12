# help_styles_demo

Visually demonstrates the `config-v2` palettes: the **13 help roles** of
`Aclida.CLI.Help.Help_Styles` — the per-root record applied with
`Root.Set_Help_Styles (App, Styles)` — and the **4 error roles** of
`Aclida.CLI.Errors.Error_Styles`, passed to
`Errors.Format_Error_Color (Error, Styles)`.  The program renders five
sections: **Default palettes** (every help and error role labelled side by side
with representative sample text), **Per-root palette override** (starts from
`Default_Help_Styles`, changes three roles, applies them to one root and renders
its help), **Plain palette** (the `(others => Aclida.Style.Default_Style)`
recipe), **Error palette** (the standalone error formatter with a custom
`Error_Styles`), and **Background mode** (prints the terminal background
detected by `Aclida.Style.Current_Background_Mode`, which is the value adaptive
styles resolve against).

```bash
cd libs/cli/examples/help_styles_demo
alr build
./bin/help_styles_demo_main
```

ANSI escape sequences appear as colours on a capable TTY; piping to a file
produces plain labelled text via capability downsampling.
