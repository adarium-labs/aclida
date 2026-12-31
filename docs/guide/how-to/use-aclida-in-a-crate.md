# How To: Use Aclida in an Alire Crate

This guide adds the `aclida_cli` crate to an existing Alire crate. The crate
is not published in the Alire index yet (version `0.1.0-dev`), so it is used
from a local copy of the repository.

## Problem

`alr with aclida_cli --use=<path>` fails with
`Pin path is not a valid directory: <parent>/termicap`, or your crate does
not compile against the Aclida specifications.

## Steps

### 1. Get the sibling checkouts

The Aclida crates pin four pre-release dependencies by relative path
(`../../../<name>` in `libs/*/alire.toml`). Alire resolves these pins as
soon as you add `aclida_cli` to your crate, so the four checkouts must exist
**before** step 2; otherwise `alr with` fails with
`Pin path is not a valid directory: <parent>/termicap`. They live next to
the Aclida copy, in the same parent directory:

```mermaid
flowchart TD
    Parent["parent directory"]
    Parent --> Aclida["aclida/: the Aclida repository"]
    Parent --> Functional["functional/"]
    Parent --> Radix["radix_literals/"]
    Parent --> Termicap["termicap/"]
    Parent --> Umwi["umwi/"]
```

Put the repository at `<parent>/aclida`, then let its script fetch the four
siblings at their published commits:

```bash
cd <parent>/aclida
bash tools/ci/checkout-siblings.sh
```

The script reads [`tools/ci/siblings.txt`](../../../tools/ci/siblings.txt)
(one `name|remote|commit` row per sibling), creates or fetches
`<parent>/<name>` for each row, checks out the pinned commit, and checks that
the commit belongs to a branch or tag of the remote. It prints
`ok     <name> @ <commit>` per sibling and exits with 0, or with 1 when a
commit cannot be fetched or verified. It is idempotent: run it again after
pulling a new `siblings.txt`. The pins at the time of writing:

| Sibling | Remote | Commit |
|---------|--------|--------|
| `umwi` | `https://github.com/mosteo/umwi.git` | `20ffbd514bd3f062f83a56f85b6a5af662894d05` |
| `radix_literals` | `https://github.com/adarium-labs/radix_literals.git` | `7fcdeb1e5f81acda27cd79aa1a64c53510afaa33` |
| `termicap` | `https://github.com/adarium-labs/termicap.git` | `a5401a29fca6ef4b2a10c606779c3fd7a3022b5f` |
| `functional` | `https://github.com/abitofhelp/functional.git` | `9795914f8c0c3ad82921ddf2f589b8d5413a2014` |

`SIBLINGS_DIR=<dir>` makes the script place the checkouts in `<dir>`
instead; it then also creates symbolic links `<parent>/<name>` to them,
replacing links of the same name.

The script needs `bash`, `git` and HTTPS access to GitHub.

### 2. Pin `aclida_cli` in your crate

```bash
cd /path/to/your_crate
alr with aclida_cli --use=<parent>/aclida/libs/cli
```

Alire adds `aclida_cli = "~0.1.0-dev"` to `[[depends-on]]` and a path pin
(written relative to your crate) to `[[pins]]`.

`aclida_cli` exports `-gnat2022` through its Alire environment, so the
generated `.gpr` needs no change.

That export is **solution-wide**: it applies to every crate in your build,
not only to `aclida_cli`. The reason is that aclida cannot carry the mode
per unit — some of its dependencies (the SPARK containers, `termicap`) use
Ada 2022 syntax in specs that carry no `pragma Ada_2022`, and gprbuild
compiles an imported library's sources with the root project's switches.
Consequences:

* every crate in your solution compiles in Ada 2022 mode;
* your own Ada 2012 dependencies are now compiled under Ada 2022 rules, so
  code that is legal only in Ada 2012, or that changes meaning in Ada 2022,
  may fail to build or behave differently. Ada 2022 also reserves new words
  — `parallel`, for one. GNAT 15.1.2 currently accepts it as an identifier,
  but a future GNAT may reject such a dependency.

There is no way to switch the export off from your crate: an
`[environment] ADAFLAGS.append = "-gnat2012"` in your manifest is merged
alongside aclida's, not instead of it (`ADAFLAGS` becomes
`-gnat2022:-gnat2012`, which gcc rejects), and adding `-gnat2012` to your
GPR's `Compiler` switches puts aclida's own specs in 2012 mode, so the build
fails. If a dependency of yours cannot be compiled in Ada 2022 mode, build
it in a separate crate that does not depend on `aclida_cli`.

### 3. Build

```bash
alr build
```

## Troubleshooting

* **`Pin path is not a valid directory: <parent>/<name>`.** A sibling is
  missing next to the Aclida copy: run step 1 again.
* **`checkout-siblings: <name>: cannot fetch from <remote>`** (exit 1). No
  network access to the remote, or the remote moved: check
  `tools/ci/siblings.txt`.

## See Also

- [Getting Started](../tutorials/01-getting-started.md): the same setup as part of a first program
- [Convert Text at the Boundary](convert-text-at-the-boundary.md): conversions between `UTF_8_String` and the standard string types
- [`tools/ci/siblings.txt`](../../../tools/ci/siblings.txt) and `tools/ci/checkout-siblings.sh`
