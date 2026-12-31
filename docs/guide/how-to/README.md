# How-To Guides

How-to guides are **task-oriented** recipes: the steps for one task, for a
reader who already knows the basics (see the
[tutorial](../tutorials/01-getting-started.md)).

## Project Setup

- **[Use Aclida in an Alire Crate](use-aclida-in-a-crate.md)**
  Get the sibling checkouts, pin `aclida_cli`, select Ada 2022

## Project Workflow

- **[Run the CI Workflow Locally](run-ci-locally.md)**
  Validate `.github/workflows/ci.yml` under `act` before pushing

- **[Run CI on a Self-Hosted Runner](self-hosted-runner.md)**
  An ephemeral, disposable ARM64 runner on your own machine; the routing
  variable, the teardown, and the public-repository warning

## Arguments and Validation

- **[Validate User Input](validate-input.md)**
  Typed values, validators, relationship rules, fatal and warning rules, secrets

- **[Convert Text at the Boundary](convert-text-at-the-boundary.md)**
  Latin-1, `Unbounded_String` and `Wide_Wide_String` to and from `UTF_8_String`; checking octets from outside

## Commands and Shortcuts

- **[Add Command Shortcuts](command-shortcuts.md)**
  Expand a word into a command line before parsing, with diagnostics that name the shortcut

## Help and Exit Status

- **[Customize Help Output](customize-help.md)**
  Categories, the environment-variable section, examples, a custom section renderer

- **[Declare Exit Codes](declare-exit-codes.md)**
  Document exit statuses, return your own, reject a run from a hook

## Shell Integration

- **[Generate and Install Shell Completions](shell-completions.md)**
  Scripts for bash, zsh, fish, PowerShell, and shells you register

## Localization

- **[Write a Translator and Handle Its Failures](translate-messages.md)**
  The callback, the msgid fallback and `Compose_Identity`, what a raising callback does

## SPARK Verification

- **[Prove Incrementally](prove-incrementally.md)**
  Re-prove one unit, one subprogram, or what changed; reuse cached VCs; read the
  delta against the committed proof baseline

## Documentation

- **[Generate Man Pages](man-pages.md)**
  Export documentation as man pages

- **[Generate Markdown Documentation](markdown-docs.md)**
  Export documentation as GFM/CommonMark for static sites
