Fix parser limitation with options to allow `--option value` in addition of `--option=value`

Basicly all described in "Known Limitations" of `.apm/Memory/Phase_07_5_api-refactoring/Task_7_5_7_Refactor_Examples.md`:

1. Parser requires `=` syntax for options (`--port=3000` not `--port 3000`)
2. Root_Command doesn't support nested subcommands (remote add/remove/list)
3. Help generation doesn't show custom option long names properly

---

Plus: in `./bin/flags_demo` short flags like `-d` is not works while `--debug` works.

---

Ok, the `./bin/options_demo` is not works with `--port 1234`:

```
./bin/options_demo --port 1234
=== Options Demo Output ===

Port (-p, --port):
  ERROR: 'true' is not valid (must be 0..65535)
```

the short version `./bin/options_demo -p 1234` also not working.

The short version should be POSIX compliant (e.g. `-p 1234`, `-vp1234`), check https://pubs.opengroup.org/onlinepubs/9799919799/

Furthemore, as I can see in the code (in `libs/cli/examples/options_demo/src/options_demo_handler.adb` , line 42), the user SHALL NOT have to convert the string to the type, the parser should do it automatically, and so, the user get the type-safe value in the handler.
And, also, the Handler SHALL NEVER be called if the option/flag/arguments/command is not valid.

I also want a `Long_Description` for commands that will be shown in the help for example:

```
./bin/options_demo --help
``` 

should show the long description of the root command, and short description of subcommands, while `./bin/options_demo remote --help` should show the long description of the `remote` subcommand.
By default, if no Long_Description is provided, the short description is used.


----

Il faut faire un petit refactoring pour les short options, pour qu'elles soient POSIX compliant.
> It should supports any ASCII option name that is not `-`, `;` or `:`.

Ajouter la commande `help` et `version`.
Et faite en sorte que l'ajout de l'option/commande pour l'aide et la version se fasse « à la fin », après que l'utilisateur est défini toute sa CLI. Donc vraissemblamenet, au moment du RUN ou du PARSE.
Et pour le help, il doit check si la version short `-h` est déjà utilisé par une autre option/flag, si c'est le cas, it dois utilise `-?` à la place.


- in generated help, also show allowed values for options (like pos args), and also show for an option/flag/command if it's deprecated
- I would like to be able to add commands in a category (global, and not displayed by default, but where the CLI creator can create categories to sort commands by logical categories, like in docker for example). This will be used in the generated help.
- Also add an epilogue field for help (empty and so not displayed by default) 

---

- like commands categories, add options categories
- The documentation (everything except the user documentation) should be updated to reflect the code that has been produced. The goal is to have documentation that is up to date and accurately reflects the code, particularly for functional specifications.

---

I want to implement the following functional requirements (cf `docs/requirements/02-functional.sdoc`):

- FUNC-VAL-003
- FUNC-VAL-004 (using Levenshtein distance algorithm). I guess it is partially implemented.
- FUNC-VAL-005
- FUNC-HELP-003

Create the spec and implement it for the following feature:

- for options/flags/commands aliases, show it in the help (for eg for `git status` it should `git st` in the help of `git status` in a dedicated section). For flag, just below the flag description, below allowed values.

---

Change the string system to use one similar to aclida-ai-tests with a signature package that let the user to choose the string type at compile time with an environment variable.

Add suggestions for arguments (pos args and options) for those uses enum type or a list of allowed string values.

fix bug with `--long=value` detected as `--` invalid value.
fix bug where `--no-` is not detected as a valid option.
Deep refactoring of validation of relationships, in order to allow the comparison of enum values for examples, instead of its corresponding string value.