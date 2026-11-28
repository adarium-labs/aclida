# KI-051 spike 2: identity without reuse, growing arena, open hierarchy, handlers

Standalone Alire crate `ki051_ownership2` (not part of `libs/cli`), the second spike of the KI-051 study
(`workflow/ki-051-root-ownership/SYNTHESIS.md`). It answers the oracles that spike 1
(`spikes/ki-051-ownership/`) left open and the two cross-reviews raised (F-001, F-003, C1, C2, C6, C7, C11, C13).
Toolchain: GNAT 15.2.1 (`gnat_native`), gnatprove 15.1.0, sparklib 15.1.0, anystrings at `914f551` (path pin),
uxstrings 0.9.4+alpha-20260718, alr 2.1.0. Proof: `--level=2 --prover=cvc5,z3,altergo` (`ki051_ownership2.gpr`).

## Units

| unit | role | oracle |
|---|---|---|
| `K2.Identities` | issuer of root identities: `range 0 .. 2**63-1`, `Initial_Condition => Last_Issued = 0`, `Issue` with `Pre => Last_Issued < MAX_IDENTITY`, `Post => Last_Issued = Last_Issued'Old + 1` | a |
| `K2.Arguments` | open class-wide hierarchy (`Abstract_Argument`, `Flag_Argument`), pool-specific `Argument_Ptr`, `Free` | b, c |
| `K2.Arenas` | the arena: heap table of owning slots that grows on demand (4, 8, 16 … up to `MAX_ARGUMENTS = 256`), one definite `Descriptor` per slot (family, bounds), `Decl_View` / `Extends`, `Flag_Handle`, the parser (`Record_Token`), `Clear` | b, c |
| `K2.Typed_Integers` | typed generic (shape of `Aclida.CLI.Types.Constrained.Integers`): its own extension, its own `Option_Handle`, `Owns` by descriptor, `Get_Value` proved to convert to `T` | c |
| `K2.User_Code` | `World`, the External abstract state of user code (ADR-0042 § 1-2) | d |
| `K2.Handlers` | `Exit_Code`, `Execution_Context`, `Handler_Outcome` (returned / raised with the exception name) | d |
| `K2.Roots` | the limited root: `Initialize` / `Destroy` / `Add_Subcommand` / `Add_Flag` / `Insert_Argument`; the E-pull core `Prepare_Run` / `Run_Status` (`Global => null`); the dispatch B-CB-1 `Invoke_Handler` (`Global => (In_Out => User_Code.World)`, body `Off`, catches exceptions); in its private part the **closed** class of bindings (`Abstract_Binding`, `Invoke`) | a, b, d, e |
| `K2.Roots.Bindings` | generic `(Env_Type, Valid)`: `Handler_Access` (access-to-subprogram with `Pre`), `Bind` (proves `Valid`), the owned binding object; body of `Invoke` `SPARK_Mode => Off` (part of B-CB-1) | d |
| `K2.Run_Driver` | the driver B-CB-2: `Run` (function with `Side_Effects`, `Global => (In_Out => User_Code.World)`), body `Off` | d, e |
| `K2.App` | an application: two instances (`Ports`, `Levels`), a handler `Serve` and its environment of captured handles | c, d |
| `K2.Scenario` | the SPARK client: every positive oracle | a–e |
| `K2.Report` | output and run-time probes (body `SPARK_Mode => Off`: Text_IO, exception handlers) | a |
| `ki051_ownership2.adb` | the main, **SPARK On**, `Pre => Last_Issued = NO_IDENTITY` | a |
| `src/negative/` | probes that must be rejected (`KI051_NEGATIVE=yes`) | a, b, d, f |

`Off` code: the body of `K2.Report` (I/O and the exception handlers of the run-time probes); the dispatch B-CB-1
(the bodies of `K2.Roots.Invoke_Handler` and `K2.Roots.Bindings.Invoke`); the driver B-CB-2 (the body of
`K2.Run_Driver.Run`). See "T1 and R4-001".
No `pragma Assume`, no `Annotate (GNATprove, …)` justification anywhere.

Revisions: `59db3224` (r2) had an open binding class with a dispatching ghost validity (`Valid_For`,
`Lemma_Extends`, `Bindings_Valid`): 400 checks, 4 unproved (termination). This revision (r3, review T1) closes the
class and puts the call into the handler behind the ADR-0042 boundary: 366 checks, 0 unproved, but `Run` (On,
`Global => null`) still called the `Off` body directly (review R4-001). This revision (r5) follows ADR-0042's
E-pull model: 368 checks, 0 unproved.

## Commands

```bash
cd spikes/ki-051-ownership-2
ulimit -v 6000000
STRING_TYPE=<b> alr -n build -- -j2
STRING_TYPE=<b> alr -n exec -- bin/<b>/ki051_ownership2                       # run-<b>.txt
STRING_TYPE=<b> alr -n exec -- gnatprove -P ki051_ownership2.gpr --no-subprojects -j2 \
   --output=oneline --level=2 --report=all                                    # gnatprove-level2-<b>.txt
STRING_TYPE=standard alr -n build -- -XASSERTIONS=off -j2                     # no -gnata
STRING_TYPE=standard alr -n exec -- bin/standard-noassert/ki051_ownership2     # run-standard-noassert.txt
# negative probes, one unit per command (an ownership error stops the analysis):
STRING_TYPE=standard alr -n exec -- gnatprove -P ki051_ownership2.gpr -XKI051_NEGATIVE=yes \
   --no-subprojects -j2 --output=oneline --level=2 --report=fail -u <unit>    # gnatprove-negative-standard.txt
```

## Results

### Run (identical on standard, wide_wide_string, vss, uxstring: `run-<b>.txt`)

```text
scenario: serve_status= 2 port= 8080 verbose=TRUE bad_port_status= 64 after_late_declaration= 1 arena_capacity= 16 (MAX_ARGUMENTS= 256)
stale read after Destroy: rejected by the precondition (Assertion_Error)
old handle after re-Initialize (same slot 1): rejected by the precondition (Assertion_Error)
fresh handle after re-Initialize: accepted (FALSE)
foreign binding: rejected by the precondition of Bind (Assertion_Error)
driver, Stop (no handler on the root command): status 0
driver, Stop (rejected token): status 64
driver, Call_Handler raised: status 3 (callback-error), no exception escaped
```

`Root_Command'Size`: 2368 bits (296 bytes) on standard and wide_wide_string, 3392 bits (424 bytes) on uxstring,
6464 bits (808 bytes) on vss; the arena header is 256 bits. Ten arguments use 16 slots. For comparison, a libs/cli
root today is 2 828 864 bytes (standard) and 9 128 576 bytes (vss), `spikes/ki-051-ownership/measure/sizes.txt`.

### GNATprove level 2 (`gnatprove-level2-<b>.txt`, summary from `obj/<b>/no/gnatprove/gnatprove.out`)

| backend | checks | flow | provers | unproved | messages |
|---|---:|---:|---:|---:|---|
| standard | 368 | 131 | 237 | 0 | none |
| wide_wide_string | 368 | 131 | 237 | 0 | none |
| vss | 368 | 131 | 237 | 0 | none |
| uxstring | — | — | — | — | GNAT BUG DETECTED in `k2-arguments.adb` (`Free`), see below |

Proved on the three backends, among others: 10 "absence of resource or memory leak" checks (the moves of
`Grow`/`Move_Slot`, the deallocation of the old table, `Insert`, `Clear`, `Bind`, the two roots of the scenario at
end of scope), termination 56/56, "precondition of main program proved" (from `Initial_Condition`).

## T1 and R4-001 (reviews of the synthesis): termination of the binding validity, and E-pull

Revision r2 proved the handler call itself: `Run` required `Bindings_Valid` (every binding's environment owned),
a ghost quantification over the owned bindings that dispatches to `Valid_For`, preserved by each declaration
through a dispatching ghost lemma. GNATprove 15.1.0 left 4 termination checks unproved
(`k2-roots.adb:21,22,24`, `k2-roots.ads:205` at `59db3224`, "dispatching call to Valid_For might be
nonterminating [possible explanation: call could hide recursive calls]"). Two ways to remove them were tried:

1. **Close the class** (`t1-closed-hierarchy.patch`, `t1-closed-hierarchy.txt`): `Abstract_Binding` and its
   primitives moved into the private part of `K2.Roots`, extended only by the child generic. Same 400 checks, the
   same 4 messages: GNATprove does not use visibility to bound a dispatch.
2. **A non-dispatching object invariant** (`src/negative/k2-probe_invariant.ads`): the invariant "the environment
   of this binding is owned" as a `Type_Invariant` of the binding: "type invariant on tagged types is not yet
   supported". Without `'Tag` and without ghost components (see "Open hierarchy"), no other form ties a stored
   environment to its instance's predicate.

Retained: the class stays closed and the dispatching ghost validity is gone. Revision r3 made the body of `Invoke`
`Off` and called it from `Run`, an On subprogram with `Global => null` (review R4-001: the effect on user code was
not declared, and the proved core still made the call, contrary to ADR-0042 § 2 and § 4). Revision r5 follows
ADR-0042's E-pull model:

- the core (On, `Global => null`, `Always_Terminates`): `K2.Roots.Prepare_Run` parses and returns an action, `Stop`
  with its exit code or `Call_Handler` on a bound command (proved `Post`); `K2.Roots.Run_Status` turns the action
  and the reported outcome into the exit code (a raised handler gives callback-error, 3);
- the dispatch B-CB-1 (spec `Global => (In_Out => K2.User_Code.World)`, bodies `Off`): `K2.Roots.Invoke_Handler`
  dispatches on the closed binding class and catches any exception into `Handler_Raised` with its name;
  `K2.Roots.Bindings.Invoke` calls the handler through `Handler_Access`;
- the driver B-CB-2 (`K2.Run_Driver.Run`, `Side_Effects`, `Global => (In_Out => K2.User_Code.World)`, body `Off`,
  8 statements): `Prepare_Run`, then `Invoke_Handler` for `Call_Handler`, then `Run_Status`. It is the only caller
  of the dispatch. `World` propagates to `K2.Scenario`, `K2.Report` and the main.

What stays proved: `Bind` requires `Valid (View, Env)`; every declaration only extends the view; the core asks
for the handler only on a bound command after an accepted parse; `Destroy` frees the bindings; the handler body is
proved under its precondition. Trusted (B-CB-1, B-CB-2): that the driver executes the requested action and
reports the real outcome, and that the handler's precondition holds at the call. B-CB-2 is tested per action
kind (`run-standard.txt`): `Stop` with no handler (0), `Stop` on a rejected token (64), `Call_Handler` returning
(the scenario: 2), `Call_Handler` raising (3, no exception escapes).

### Semantics of the handler's precondition at the call, with and without `-gnata`

- With assertions enabled (`-gnata`, the spike's default), Ada evaluates the `Pre` of `Handler_Access` at the call
  in `Invoke` and the `Pre` of `Bind`. A misuse a non-SPARK client can write (binding another root's handles) is
  rejected at `Bind` (`run-standard.txt`: "foreign binding: rejected by the precondition of Bind").
- Without assertions (`ASSERTIONS=off`, `run-standard-noassert.txt`), neither is evaluated:

```text
stale read after Destroy: Constraint_Error (null table; no dangling access)
old handle after re-Initialize (same slot 1): NOT rejected (FALSE)
fresh handle after re-Initialize: accepted (FALSE)
foreign binding: NOT rejected; the handler read port= 8080 status= 3 (the slots of its own root)
```

  Every read stays an index into the current root's table: a stale handle after `Destroy` meets a null table
  (`Constraint_Error`), an old or foreign handle reads the current root's slot at that index (a wrong value, never
  a dangling access). A SPARK client cannot write any of these (static rejections, negatives above).

### Oracles

| oracle | what is proved (positive) | what is rejected (negative, `gnatprove-negative-standard.txt`) |
|---|---|---|
| a. identity, no reuse | the main's `Pre => Last_Issued = 0` is proved from `Initial_Condition`; the scenario's `Pre => Last_Issued <= MAX - 36` follows; destroy + re-`Initialize` of the same object gives slot 1 again under identity `First_Id + 1`, and `not Owns_Flag (View (App), Verbose)` is proved; 32 more roots in a loop, each alive next to `App` then destroyed, `Last_Issued = First_Id + 1 + K`, no handle crosses | `k2-neg_identity.adb:17` `Initialize` with no knowledge of the issuer: "cannot prove Last_Issued < MAX_IDENTITY"; `:25` the last identity is issued (proved) and `:27` the next one is rejected (same message): exhaustion is a precondition, never a wrap; `:41` old handle after re-`Initialize` at the same place: "cannot prove Refers (View, Flag.Ref)" |
| b. growing owner table | `Grow` doubles the table, moves every owning slot (`Move_Slot`), frees the old table: leak checks proved; capacity bound `View.Count < MAX_ARGUMENTS` in every `Insert`; nothing preallocated (16 slots for 10 arguments) | `k2-neg_identity.adb:55` declaration 257: "cannot prove Values_View (Root).Count < MAX_ARGUMENTS" |
| c. open typed hierarchy | two instances of `K2.Typed_Integers` extend the class-wide hierarchy; their handles stay owned across 7 later declarations and 3 runs (frames `Extends`, `View = View'Old`); `Get_Value` proves the conversion to `T` from the descriptor bounds; value 70 000 for `Port_Type` is refused by the parser (status 64) | a `Ports` handle cannot be passed to `Levels` (distinct types, compile time); `k2-neg_handler.adb:14,15`: a typed read not covered by the binding is rejected |
| d. handler through access-to-subprogram, captured handles, `Values` | `Bind` proves `Valid (View, Env)` and stores `Env` (record of handles) by value in an owned binding of a closed class; `Run` calls the handler through `Handler_Access` (`Pre => Is_Valid (Values) and then Valid (View (Values), Env)`) from the `Off` body of `Invoke` (ADR-0042 boundary, checked under `-gnata`); the handler proves its reads with no library variable; `Values` is a separate `in` parameter, the context carries no view | `k2-neg_handler.adb:8`: a handle read from a library variable: "cannot prove Refers (View, Flag.Ref)"; `k2-neg_bind_global.adb:9`: "access to subprogram with global effects is not allowed in SPARK" (ADR-0042 M3) |
| e. `Run` | a function with `Side_Effects`, called as `Status := Run (App, Tokens, Context)`; `Post`: live, same view | — |
| f. missing probes | — | `k2-neg_moved.adb:19`: a heap root used after `Q := P`: "dereference from "P" is not readable … object was moved" (error E0010); `k2-arenas-neg_forget.adb:12`: `Clear` frees the table but not its children: "resource or memory leak might occur"; `k2-roots-neg_forget.ads:11`: `Destroy` forgets the bindings: "postcondition might fail, cannot prove Root.Bindings (C) = null" |

## Open hierarchy: why membership is a descriptor, not a tag

Three forms were tried before the descriptor:

1. `X'Tag` in a ghost model: rejected by GNATprove ("attribute "Tag" is not allowed in SPARK").
2. A ghost component holding a functional sequence of class-wide elements: "aspect "Ghost" must apply to an object,
   package, subprogram or type" (no ghost record components in GNAT 15).
3. A ghost functional sequence with `Logical_Equal` element equality, exported by a ghost function: SPARKlib
   requires ghost code disabled for such instances (`spark-containers-functional-vectors.ads:369-372`, link-time
   `Check_Or_Fail`), and mixing `Ghost => Ignore` for the model with `Check` for the preconditions is refused
   ("incompatible ghost policies in effect"). Handles would then lose their `-gnata` run-time check (BRIEF.md:59-61).

The descriptor (family, bounds) is definite and executable: frames are array equalities, as for spike 1's `Kinds`,
and the run-time probes keep working. Consequence for libs/cli: the parsed value of a typed argument is stored in
the slot in its family's representation (here `Long_Long_Long_Integer` for the integer family), not in the
extension, because a downcast to an instance's extension cannot be proved from a descriptor. The extensions keep
the declaration data (constraints, defaults, help) and the dispatching behaviour.

Also rejected (T1): `k2-probe_invariant.ads:12`: "type invariant on tagged types is not yet supported".

## uxstring

Spike 2 builds and runs on uxstring (`run-uxstring.txt`), and GNATprove 15.1.0 crashes on it
(`gnatprove-level2-uxstring.txt`):

```text
+===========================GNAT BUG DETECTED==============================+
| 1.0 (spark) GCC error:                                                   |
| could not add file …/obj/uxstring/no/gnatprove/ada___k2__arguments__free.gnat-json to the session:
File …/ada___k2__arguments__free.mlw, marked by (* ERROR: *)(...):
This term has type bool, but is expected to have type _gnatprove_standard.
Main.__type_of_heap -> bool                                                |
| Compiling …/spikes/ki-051-ownership-2/src/k2-arguments.adb                |
```

Minimal reproducer: spike 1's probe a (`spikes/ki-051-ownership/src/negative/ki051-probe_a.ad[sb]`, 25 lines:
`Ada.Unchecked_Deallocation` of a plain record whose only component is a `String_Type`), same bug box
(`spikes/ki-051-ownership/gnatprove-probes-uxstring.txt:5-13`). Under uxstring `String_Type` is a private wrapper
whose full view holds `UXStrings.UXString`, tagged and controlled.

Is the main code already affected? One bounded command per crate (`ulimit -v 6000000`, `timeout 1800`, uxstring,
`--mode=all --level=0`, one unit):

- `libs/common`, unit `aclida-containers-string_vectors.adb` (`SPARK.Containers.Formal.Vectors` of `String_Type`):
  **21 errors** in the instance, all of the form "memory accessed through objects of access type is referenced in
  Post but missing from the Global" (`uxstring-libs-common.txt`). Proof of `libs/common` on uxstring is broken
  today, independently of KI-051 (the probe g shape of spike 1).
- `libs/cli`, unit `aclida-cli-command.adb` (the command registry): **267 errors**, all SPARK legality, e.g.
  `aclida-cli-command.adb:230:16: error: "Exit_Code_Entry" is not allowed in SPARK (due to entity declared with
  SPARK_Mode Off)` and the instance errors of `Exit_Code_Vectors` (`aclida-cli-command.ads:175`); 189 of them in
  the spec, 78 in the body (`uxstring-libs-cli.txt`). `Exit_Code_Entry` (`aclida-cli-command.ads:159-166`) holds a
  `String_Type` with no explicit default; under uxstring the full view of `String_Type` is `SPARK_Mode => Off`
  (`anystring/src/strings/uxstring/string_types.ads:384-392`). Inferred, not verified: an explicit
  `:= Null_String_Value` default, as in this spike, may remove this class; the GNAT BUG class above would remain.

So uxstring proof fails today on both crates for two distinct reasons: a GNATprove 15.1.0 crash on heap objects
holding a `String_Type`, and SPARK legality/flow errors on composite types and formal containers of `String_Type`.
Neither comes from KI-051.
