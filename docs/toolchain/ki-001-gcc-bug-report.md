# DRAFT — GCC Bugzilla report for KI-001 (not submitted)

> Status: **draft, not sent.** Submit at https://gcc.gnu.org/bugzilla/
> (product `gcc`, component `tree-optimization` — or `ada` if triage prefers)
> only after maintainer approval. See `docs/known-issues.md` KI-001.

---

**Summary:** ICE in const_vector_mask_from_tree, at expr.cc:14259 vectorizing
default init of `array (Boolean) of <controlled>` on aarch64-apple-darwin

**Component:** tree-optimization (loop vectorizer → RTL expand)
**Version:** 16.1.0
**Target:** aarch64-apple-darwin24.6.0 (host = build = target)
**Keywords:** ice-on-valid-code

## Description

Compiling a spec that declares a library-level object of an array type
**indexed by `Standard.Boolean`** whose component type is **controlled**
crashes during RTL expansion when the loop vectorizer is enabled (`-O2`, `-O3`,
or `-O1 -ftree-loop-vectorize`). The vectorizer reports the compiler-generated
initialization loop as "vectorized using 16 byte vectors and unroll factor 16"
(for a 2-element array), then expansion of a boolean mask vector constant
aborts.

Not reproduced with the same compiler when:

- the index type is a user enumeration with 2 literals (`type E is (Lo, Hi)`),
  a 3-literal enumeration, or the integer range `1 .. 2`;
- the component is a non-controlled record with default-initialized
  components;
- `-fno-tree-loop-vectorize` is given (at `-O2` or `-O3`), or at `-O1`.

Not reproduced with GNAT FSF 13.2.0, 14.2.0 and 15.1.0 for
x86_64-apple-darwin (run under Rosetta) at `-O2`/`-O3`. A GCC 16 x86_64 or an
aarch64 GCC 15 build was not available to narrow target vs. version.

## Reproducer (`r3.ads`, no other file needed)

```ada
with Ada.Finalization;
package R3 is
   type Rec is new Ada.Finalization.Controlled with record
      A : Integer := 0;
   end record;
   type Arr is array (Boolean) of Rec;
   X : Arr;
end R3;
```

## Command

```text
$ gcc -c -O2 r3.ads
during RTL pass: expand
+===========================GNAT BUG DETECTED==============================+
| 16.1.0 (aarch64-apple-darwin24.6.0) GCC error:                           |
| in const_vector_mask_from_tree, at expr.cc:14259                         |
| No source file position information available                            |
| Compiling r3.ads                                                         |
| Please submit a bug report; see https://gcc.gnu.org/bugs/ .              |
| Use a subject line meaningful to you and us to track the bug.            |
| Include the entire contents of this bug box in the report.               |
| Include the exact command that you entered.                              |
| Also include sources listed below.                                       |
+==========================================================================+

Please include these source files with error report
Note that list may not be accurate in some cases,
so please double check that the problem can still
be reproduced with the set of files listed.
Consider also -gnatd.n switch (see debug.adb).

r3.ads

raised TYPES.UNRECOVERABLE_ERROR : comperr.adb:421
```

Flag matrix on `r3.ads` (GCC 16.1.0 aarch64):

| Flags                            | Result |
|----------------------------------|--------|
| `-O1`                            | ok     |
| `-O1 -ftree-loop-vectorize`      | ICE    |
| `-O2`, `-O3`                     | ICE    |
| `-O2 -fno-tree-loop-vectorize`   | ok     |
| `-O3 -fno-tree-loop-vectorize`   | ok     |
| `-O2 -gnatp`                     | ICE    |
| `-O2 -mcpu=generic`              | ICE    |

`-fopt-info-vec-optimized` at `-O1 -ftree-loop-vectorize`:
`r3.ads:7:4: optimized: loop vectorized using 16 byte vectors and unroll factor 16`

## `gcc -v`

```text
Target: aarch64-apple-darwin24.6.0
Configured with: ../src/configure --prefix=.../aarch64-darwin/gcc/install
  --enable-languages=c,ada,c++ --enable-libstdcxx --enable-libstdcxx-threads
  --enable-libada --with-pkgversion=GNAT-FSF-builds --disable-nls
  --without-libiconv-prefix --disable-libstdcxx-pch --enable-lto
  --disable-multilib --disable-libcilkrts
  --with-build-sysroot=/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk
  --build=aarch64-apple-darwin24.6.0
Thread model: posix
gcc version 16.1.0 (GNAT-FSF-builds)
```

Host: macOS 26.7, Apple Silicon. Toolchain from Alire (`gnat_native=16.1.0`,
GNAT-FSF-builds).

## Context (for us, not for the report)

In Aclida the pattern comes from `Aclida.CLI.Types.Constrained.Enumerations`
instantiated with `T => Boolean` (`Constrained.Booleans`), whose private part
declares `array (T) of String_Type`; under the `vss` anystrings backend
`String_Type` is `VSS.Strings.Virtual_String` (controlled). The ICE only shows
when the library is built as a dependency (Alire release profile: `-O3
-gnatn`), not in the library's own development build (`-Og`). Workaround:
per-file `-fno-tree-loop-vectorize` in `libs/cli/aclida_cli.gpr`.

Pitfall met while bisecting: `gcc -c -o other_name.o r3.ads` or `-o /dev/null`
does not compile at all ("gnat1: incorrect object file name") and looks like a
pass; keep the object name matching the unit.

Before submitting: search bugzilla for duplicates (`const_vector_mask_from_tree`),
and if possible retest on current GCC trunk / 16 branch and on an x86_64 GCC 16
to fill the "Known to fail / work" fields.
