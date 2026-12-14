# Windows Arguments and Environment Reference

Under Windows an Aclida application reads its command line and its environment itself, in UTF-16
(`GetCommandLineW`, `GetEnvironmentStringsW`), and converts them to UTF-8 or WTF-8. It does not use the argv of the GNAT
run-time, which replaces an unpaired surrogate with U+FFFD before the first Ada statement. This page lists what a
handler receives. On Unix the same getters apply and a well-formed value is the same octets.

Decision record: [ADR-0045](../../adr/0045-utf8-string-type.md), section 4.1 and its amendment of 2026-12-12.
Requirements: [`llr_8_parse`](../../../requirements/llr/llr_8_parse.yaml) and
[`llr_17_env`](../../../requirements/llr/llr_17_env.yaml).

## Which getter returns what

| Getter | Result for a value read on Windows |
|--------|------------------------------------|
| `Get_Value` (text, `Aclida.UTF_8.UTF_8_String`) | UTF-8, one U+FFFD per unpaired surrogate |
| `Get_Raw_Value`, `Get_Raw_Values` (`String`) | WTF-8: UTF-8, and `ED A0..BF 80..BF` for an unpaired surrogate |

For a well-formed value (no unpaired surrogate) the two getters return the same octets. The raw getter loses
nothing: the mapping between UTF-16 code-unit sequences and WTF-8 strings is a bijection.

| Command-line argument (UTF-16 units) | `Get_Raw_Value` (hex) | `Get_Value` (hex) |
|--------------------------------------|-----------------------|-------------------|
| `a`, U+D800, `b` | `61 ED A0 80 62` | `61 EF BF BD 62` |
| U+DC00 alone | `ED B0 80` | `EF BF BD` |
| U+D83D, U+DE00 (a pair, U+1F600) | `F0 9F 98 80` | `F0 9F 98 80` |
| `é` | `C3 A9` | `C3 A9` |

A text value is not the Algorithm R decoding of the WTF-8 octets, which would give three U+FFFD for one surrogate.

## Command-line splitting

The line is split with the grammar of the GNAT 16 run-time, not with the Microsoft C run-time or `CommandLineToArgvW`.
On a well-formed line without wildcards the result equals that of `Ada.Command_Line`.

| Rule | Example (line after `prog`) | Arguments |
|------|-----------------------------|-----------|
| Spaces and tabs separate arguments; leading and trailing ones give no argument | `  x<TAB>` | `x` |
| A double quote opens or closes a zone and is never kept | `"abc d` (unclosed: the rest of the line) | `abc d` |
| Two double quotes inside a zone keep no character and the zone stays open | `"a b""c d"` | `a bc d` |
| An empty zone is an empty argument | `""`, `"" x` | empty; empty and `x` |
| `2n` backslashes before a quote give `n` backslashes and a delimiter | `"a\\" b` | `a\` and `b` |
| `2n+1` backslashes before a quote give `n` backslashes and a literal quote | `a\\\"b c` | `a\"b` and `c` |
| Other backslashes are literal | `a\b\\c` | `a\b\\c` |

`argv[0]` is consumed and not returned. Non-BMP characters and unpaired surrogates reach the handler as their raw
octets.

The differences with the Microsoft C run-time, for instance `"a b""c d"` giving `a b"c` and `d` there, do not apply.

### Wildcards are not expanded

`*` and `?` are literal characters of an argument. The splitter never reads the file system, so `*.txt` and `"*.txt"`
reach the handler as `*.txt`, even when the current directory holds `1.txt` and `2.txt`. This is the one named
difference with `Ada.Command_Line`, which expands both to the file names. A program that relied on the expansion
under Windows has to list the directory itself. An argument with no match is passed as is, by both.

### Outer apostrophes are removed

As GNAT does, one outer pair of apostrophes is removed from an argument, after the double quotes are processed, when its
first and last units are both `'` and it holds at least two units.

| Line after `prog` | Arguments |
|-------------------|-----------|
| `'*.txt'` | `*.txt` |
| `'x'`, `"'x'"` | `x`, `x` |
| `''` | one empty argument |
| `'`, `'a`, `O'Brien` | unchanged |
| `'a b'` | `'a` and `b'` (apostrophes do not group) |
| `'"a b"'` | `a b` |

## Environment

The seam reads the environment as UTF-16 and gives each value in the same two forms, text and raw (WTF-8).

- A name is reported as absent, without an operating-system call, when it is empty, is not well-formed WTF-8, or
  contains NUL or `=`.
- A variable that is present with an empty value is distinct from an absent variable.
- A value is read with one `GetEnvironmentVariableW` into a buffer of 32 767 units plus the terminator.
- Windows compares names without regard to case; the binding keeps that behaviour.
- The wide environment block (`GetEnvironmentStringsW`) is bound and exercised by a private routine; it is not a public
  iteration API.

### `NO_COLOR`

`libs/style` and `libs/aclida_terminal` read `NO_COLOR` once through the seam. The rule of
[ADR-0019](../../adr/0019-terminal-output-abstraction.md) is unchanged: colour is disabled when the variable is present
with a non-empty value. `NO_COLOR` present and empty counts as not set; `NO_COLOR=1` disables colour.

## File names

For a well-formed value, the raw octets are UTF-8 and the narrow Ada file APIs (`Ada.Text_IO.Open`, `Ada.Directories`)
take them as they are, provided the GNAT file-name encoding on Windows is UTF-8. The GNAT run-time takes the code page
of its conversions from the environment variable `GNAT_CODE_PAGE`. The verified configuration is
`GNAT_CODE_PAGE=65001` (UTF-8); the behaviour without the variable is an observation on one host, not a guarantee.

Measured on one Windows host: a file named U+1F600 `.txt`, created with `CreateFileW`, opens through the narrow Ada API
with `GNAT_CODE_PAGE` absent and with `GNAT_CODE_PAGE=65001`. The ANSI code page (`CP_ACP`) was not measured: do not
rely on it. A name that holds an unpaired surrogate cannot go through the narrow API; use the wide path below.

## Passing a raw value to a wide Windows call

The public child package `Aclida.UTF_8.WTF_8` (`libs/common`, compiled on every platform) converts between raw values
and UTF-16 code units:

```ada
function Is_WTF_8 (S : String) return Boolean;

function To_UTF_16 (Raw : String) return Wide_String
with Pre => Is_WTF_8 (Raw);

function From_UTF_16 (Units : Wide_String) return String
with Pre => Units'Length <= Natural'Last / 3;
```

- `Is_WTF_8` holds for the empty string and for every sequence of minimal UTF-8 sequences and surrogate triplets. It is
  false for a surrogate pair written as two separate triplets: a pair must be in its four-octet form.
- `To_UTF_16` is the inverse of `From_UTF_16`: `To_UTF_16 (From_UTF_16 (Units)) = Units`. Its result starts at index 1
  and is at most `Raw'Length` units long.
- `From_UTF_16` gives a result that starts at index 1, is at most `3 * Units'Length` octets long and satisfies
  `Is_WTF_8`.

A program passes `To_UTF_16 (Aclida.CLI.Arguments.Get_Raw_Value (Handle))` to its own `*W` binding (`CreateFileW`,
`_wfopen`) without loss, an unpaired surrogate included.
