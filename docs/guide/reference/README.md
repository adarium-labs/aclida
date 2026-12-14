# Reference

Reference pages are **information-oriented**: signatures, types, tables and
rules, without steps.

## API

- **[Command API](api-command.md)**
  The root command, sub-commands, handlers and the execution context

- **[Help API](api-help.md)**
  Help sections, categories, examples, layout, custom section renderers

- **[Exit Codes](api-exit-codes.md)**
  Declared exit codes, reserved codes, styles, framework statuses

- **[Validation API](api-validation.md)**
  Validators, relationship rules, conditions and effects, evaluation rules, declaration checks

- **[Internationalization](api-i18n.md)**
  The translation callback and the locale

## Platforms

- **[Windows Arguments and Environment](windows-arguments-environment.md)**
  Command-line splitting, wildcards, text and raw (WTF-8) values, environment names, `NO_COLOR`, file names,
  `Aclida.UTF_8.WTF_8`

## Tools

- **[Documentation Generation](doc-generation.md)**
  Where each declaration appears in the man and Markdown pages of `aclida-doc`

## CI

- **[CI Pipeline](ci-pipeline.md)**
  Triggers, job sets, billable minutes, runner routing, what `paths-ignore` may hide

- **[CI Build-Tree Caching](ci-caching.md)**
  What each CI job builds per string backend, the cache-entry key scheme, what
  a change invalidates, the size budget, and how to force a cold run
