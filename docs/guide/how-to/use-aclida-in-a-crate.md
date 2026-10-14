# How To: Use Aclida in an Alire Crate

This guide adds the `aclida_cli` crate to an existing Alire crate. The crate
is not published in the Alire index yet (version `0.1.0-dev`), so it is used
from a local copy of the repository.

## Problem

`alr with aclida_cli --use=<path>` fails with
`Pin path is not a valid directory: <parent>/anystring`, or your crate does
not compile against the Aclida specifications.

## Steps

### 1. Get the sibling checkouts

The Aclida crates pin six pre-release dependencies by relative path
(`../../../<name>` in `libs/*/alire.toml`). Alire resolves these pins as
soon as you add `aclida_cli` to your crate, so the six checkouts must exist
**before** step 2; otherwise `alr with` fails with
`Pin path is not a valid directory: <parent>/anystring`. They live next to
the Aclida copy, in the same parent directory:

```mermaid
flowchart TD
    Parent["parent directory"]
    Parent --> Aclida["aclida/: the Aclida repository"]
    Parent --> Anystring["anystring/"]
    Parent --> Functional["functional/"]
    Parent --> Radix["radix_literals/"]
    Parent --> Termicap["termicap/"]
    Parent --> Umwi["umwi/"]
    Parent --> Vss["vss_text/"]
```

Put the repository at `<parent>/aclida`, then let its script fetch the six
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
| `anystring` | `https://github.com/adarium-labs/anystring.git` | `648d2cf` |
| `umwi` | `https://github.com/mosteo/umwi.git` | `9b9bd64` |
| `radix_literals` | `https://github.com/adarium-labs/radix_literals.git` | `026e1ba` |
| `termicap` | `https://github.com/adarium-labs/termicap.git` | `2883ec6` |
| `functional` | `https://github.com/abitofhelp/functional.git` | `9795914` |
| `vss_text` | `https://github.com/AdaCore/vss-text.git` | `7dd4c48` |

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

### 3. Select Ada 2022

The Aclida specifications use Ada 2022 syntax; the switches that `alr init`
generates do not select it. Add `-gnat2022` to the compiler switches of your
`.gpr`, for example:

```ada
   package Compiler is
      for Default_Switches ("Ada") use Your_Crate_Config.Ada_Compiler_Switches & ("-gnat2022");
   end Compiler;
```

### 4. Build

```bash
alr build
```

## Troubleshooting

* **`Pin path is not a valid directory: <parent>/<name>`.** A sibling is
  missing next to the Aclida copy: run step 1 again.
* **`checkout-siblings: <name>: cannot fetch from <remote>`** (exit 1). No
  network access to the remote, or the remote moved: check
  `tools/ci/siblings.txt`.
* **`illegal character, replaced by "("`** in an Aclida specification. The
  crate does not compile in Ada 2022: see step 3.

## See Also

- [Getting Started](../tutorials/01-getting-started.md): the same setup as part of a first program
- [`tools/ci/siblings.txt`](../../../tools/ci/siblings.txt) and `tools/ci/checkout-siblings.sh`
