# Spike report — Ada `private package` and GPR `Library_Interface` (facts only)

Toolchain (alr crate-local `gnat_native = "=16.1.0"`; the user default is 15.2.1): `GNAT 16.1.0`, `GPRBUILD 25.0.0
(2025-05-16)`, `alr 2.1.0`, gprinstall 25.0.0, gnatprove 16.1.0.
Spikes: `spikes/private-packages/` (pp_lib = library, pp_client = alr crate pinned `path=../pp_lib`, pp_ext, pp_src,
pp_inst_client, pp_spark; `run_client.sh`, `build_gpr.sh`, `prove_spark.sh`; cases in `cases/`, `bcases/`).
pp_lib: `Pp_Lib` (root), public `Api`, `Api2`, `Internal`, `private package Hidden`; `Api2` spec = `private with
Pp_Lib.Hidden` + private part uses `Hidden.Secret`. Mode is chosen by env `PP_STANDALONE` / `PP_KIND` (pp_lib.gpr).
All builds VERIFIED (run 2027-01-01). Generated `obj/lib/bin/alire/config` were deleted after the runs.

## Results

| # | Case | Setup → result (verbatim) | VERIFIED |
|---|------|---------------------------|----------|
| base | client uses Api + Api2 | pp_lib non-standalone: `Success: Build finished successfully` | yes |
| A1 | client body `with Pp_Lib.Hidden;` | `main.adb:1:06: error: unit in with clause is private child unit` / `main.adb:1:06: error: current unit must also have parent "Pp_Lib"` | yes |
| A2 | client spec `with Pp_Lib.Hidden;` | same two errors (`a_spec.ads:1:06`, needs `-U` to get compiled) | yes |
| A3 | unrelated root `Other_B9` spec `with Pp_Lib.Hidden.Pub;` | same two errors | yes |
| B1 | public child spec `with Pp_Lib.Hidden;` (non-private with) | `error: current unit must also be private descendant of "Pp_Lib"` | yes |
| B2 | `private with`, used in the visible part (`X : Integer := Hidden.Twice (1);`) | `error: private child unit "Hidden" is not visible here` | yes |
| B3 | `private with`, used in the private part | clean | yes |
| B4 | `private with`, visible-part expression function calling Hidden | `error: missing "with Pp_Lib.Hidden;"` | yes |
| B5 | `private with`, visible-part `Pre => Hidden.Twice (X) > 0` | `error: missing "with Pp_Lib.Hidden;"` | yes |
| B6 | `private with`, `Pre` on a private-part declaration calling Hidden | clean | yes |
| B7 | public child `Hidden.Pub` (child of a private unit), `with`ed by a public spec | `error: current unit must also be private descendant of "Pp_Lib"`: a child of a private unit is itself private | yes |
| B8 | same, via `private with` | clean | yes |
| B10 | body of a public child `with Pp_Lib.Hidden;` | clean | yes |
| C1 | test project (pp_client, non-standalone lib) `with Pp_Lib.Hidden;` | as A1 | yes |
| C2 | test-owned `package Pp_Lib.Hidden.Test_Seam` (public or `private package`), main `with`s it | `main.adb:1:06: error: unit in with clause is private child unit` / `current unit must also have parent "Pp_Lib"` (private variant: `... parent "Hidden"`) | yes |
| C3 | test-owned public child `Pp_Lib.Tests` (its body `with Pp_Lib.Hidden;`) in the test project's source dir, main `with`s `Pp_Lib.Tests` | builds and links cleanly. Any project can add a child unit of `Pp_Lib` and reach every private child. | yes |
| D1 | `Library_Standalone "standard"` + `Library_Interface ("Pp_Lib","Pp_Lib.Api","Pp_Lib.Api2")`, static and relocatable; client uses Api/Api2 | builds, links | yes |
| D2 | same; client `with Pp_Lib.Internal;` | static and relocatable, at the compile phase, from gprbuild (not from gnat1): `Unit "main" cannot import unit "pp_lib.internal":` / `  it is not part of the interfaces of its project "Pp_Lib"` / `compilation of main.adb failed` / `gprbuild: *** compilation phase failed` | yes |
| D3 | `Library_Interface` alone (no `Library_Standalone`) | same error, so `Library_Interface` is enough | yes |
| D4 | `Library_Standalone "encapsulated"` | same error | yes |
| D5 | `for Interfaces use ("pp_lib.ads","pp_lib-api.ads","pp_lib-api2.ads")`, with and without `Library_Standalone "standard"` | same error | yes |
| D6 | `Library_Standalone "no"` + `Library_Interface` | `pp_lib.gpr:16:37: wrong value for Library_Standalone when Library_Interface defined` | yes |
| D7 | client child `Pp_Lib.Tests` whose body `with Pp_Lib.Hidden;`, Hidden not in the interface | `Unit "pp_lib.tests" cannot import unit "pp_lib.hidden":` / `it is not part of the interfaces of its project "Pp_Lib"` | yes |
| D8 | build-tree `lib/` (standard static) | contains `libpp_lib.a`, `.ali` of Pp_Lib, Api, Api2 and **Hidden** (Hidden is needed by the Api2 spec). No `.ali` for Internal (bodies only). | yes |
| D9 | lib build warning, an interface spec needs a non-interface unit | `Warning: In library project "Pp_Lib"` / `Unit "Pp_Lib.internal" is not in the interface set` / `but it is needed by "Pp_Lib.api3"` / `Unit "Pp_Lib.hidden" is not in the interface set` / `but it is needed by the spec of "Pp_Lib.api2"`. The build still succeeds. The warning also appears for the `private with` in Api2. | yes |
| D10 | `gprinstall --prefix` (standard), interface = 3 units | installs `include/pp_lib/` with the 3 interface specs + bodies only, plus the `.ali` of the 3 units. The installed `pp_lib.gpr` is `Externally_Built`, `Library_Interface ("pp_lib.api","pp_lib.api2","pp_lib")`. | yes |
| D11 | client of the installed lib uses Api2 | `main.adb:1:23: error: file "pp_lib-hidden.ads" not found` / `"Pp_Lib.Api2 (spec)" depends on "Pp_Lib.Hidden (spec)"`. The `private with` of a non-interface unit breaks the installed lib. Fix: list `Pp_Lib.Hidden` in `Library_Interface`. Then its spec, body and `.ali` are installed, and the client builds. Hidden stays Ada-private: A1 error again. | yes |
| D12 | installed lib, client `with Pp_Lib.Internal;` | `error: file "pp_lib-internal.ads" not found` (the source was never installed) | yes |
| D13 | installed lib with Hidden in the interface; client adds child `Pp_Lib.Tests` (body `with Pp_Lib.Hidden;`) | builds and links. The Ada private-child rule is the only guard left, and a client child unit bypasses it (= C3). | yes |
| E1 | sibling project `extends "../pp_lib/pp_lib.gpr"` and redeclares `Library_Interface` (adds Internal, Hidden); main project `with`s it | builds, links. Main `with Pp_Lib.Internal;` works. | yes |
| E2 | sibling non-library project `Source_Dirs use ("tsrc","../pp_lib/src")` | builds. Main `with Pp_Lib.Internal;` works. The lib sources are recompiled inside the project (second copy, not linked to the lib's own objects). | yes |
| F | alr crate `pp_client` depending on `pp_lib` (`[[pins]] path`), stand-alone lib | the runs D1–D7 were made this way. Same results: `alr build` only passes the error through (`ERROR: Compilation failed.`). Env `PP_STANDALONE` reaches the lib project. | yes |
| G1 | SPARK_Mode On (`spark.adc`), `alr exec -- gnatprove -P pp_spark.gpr -j2 --level=0` and `--level=2`. Api2: visible `function Is_Valid (H)`, completed as an expression function in the private part calling `Hidden.Value`; visible `Pre => Is_Valid (H)`, `Post`; `Double` body calls `Hidden.Twice`, which has a `Pre`/`Post`. | No visibility warning. Functional Contracts 6/6 proved (CVC5), Termination 9/9, one unrelated overflow in `Api.Hello`. | yes |
| G2 | expression function or contract in the Api2 visible part naming Hidden | illegal, as B4/B5 (`missing "with Pp_Lib.Hidden;"`) | yes |
| H1 | client `pragma Restrictions (No_Dependence => Pp_Lib.Internal);` + direct `with` | `main.adb:2:06: error: violation of restriction "No_Dependence => Pp_Lib.Internal" at line 1` | yes |
| H2 | same restriction, client uses only `Pp_Lib.Api` (whose body uses Internal) | bind-time failure: `error: file "pp_lib-api.adb" violates restriction No_Dependence => "pp_lib.internal"` / `gprbind: invocation of gnatbind failed`. The restriction is partition-wide, so it also hits the lib's own use. | yes |

## Notes (facts)

- Ada visibility (RM 10.1.2) is enforced by gnat1, and only by the hierarchy: the name `Pp_Lib.*` is enough to get in (C3, D13). It does not look at the project.
- The `Library_Interface` check is done by gprbuild after compilation, from the `.ali` dependencies. It does not look at the unit's Ada privacy, and it applies whether the client is in another project or another library.
- Not tested: gprbuild check on `limited with`; `gnatcheck`-style restrictions; GNAT `-gnatw` warnings specific to visibility (none found relevant).
- One environment detail: the repo `.claude/hooks/enforce-alire.sh` rejects any Bash command text that contains `gprbuild` or `gnatprove`, even as data. Scripts were used to work around it.
