# W1-RE report — hyperlinks only on detected capability

Packet: `workflow/track2-review-campaign/W1-RE-packet.md`
Branch: `track2/w1-re-hyperlinks` (base `f77671b`, from `c8af440`)
Status: **all gates green** — commit `fix(style): ...` on this branch.

---

## 1. Root cause (investigated on the unmodified tree)

Two independent defects combined on the help/demo path:

**(a) The emission decision never consulted the destination TTY.**
`Aclida.Style.Hyperlink` and `Aclida.Style.Try_Hyperlink`
(`libs/style/src/aclida-style.adb`, old lines 971-997 and 1004-1033) decided
from one expression only:

```ada
Support   : constant Termicap.Hyperlinks.Hyperlinks_Support := Capabilities.Hyperlinks.Support;
Emit_OSC8 : constant Boolean :=
  Support = Supported or else Support = Likely_Supported;
```

`Capabilities.TTY_Stdout` was never read. The capabilities record carries the
destination TTY state, but the emission path ignored it, so any caller that
handed in a capabilities record with a positive support value got OSC 8 even
when stdout was a pipe.

**(b) `Likely_Supported` counted as "the terminal supports hyperlinks".**
`Likely_Supported` is Termicap's *passive heuristic* (a `TERM` /
`TERM_PROGRAM` match). `../termicap/src/termicap-hyperlinks.ads` documents the
four states, and `../termicap/src/posix/termicap-capabilities.adb` shows the
base `Detect`/`Get` path calls only `Classify_Hyperlinks_Support`, which can
return `Unsupported`, `Likely_Supported` or `Unknown` — never `Supported`.
Only `Detect_Full`/`Get_Full` refines `Likely_Supported` through
`Refine_With_XTVERSION` to `Supported` (positive, version-gated detection).
Treating the passive guess as support is what made `TERM=xterm-256color`
produce OSC 8 when stdout was captured.

The demo `libs/cli/examples/help_styles_demo/src/help_styles_demo_main.adb`
did call the framework path (`Capabilities := Termicap.Capabilities.Get`, a
constant at program start), so it did **not** bypass detection — the gate was
missing inside `Aclida.Style`, and `Get` returned `Likely_Supported` for the
xterm identity. It needs no change.

Direct reproduction (stdout piped, so not a TTY), **before** the fix:

```
$ TERM=xterm-256color ./bin/help_styles_demo_main | grep Hyperlink | cat -v
Hyperlink:              ^[]8;;https://github.com/aclida-cli/aclida^[\aclida^[]8;;^[\
$ TERM=dumb ./bin/help_styles_demo_main | grep Hyperlink | cat -v
Hyperlink:              aclida
```

After the fix both `TERM` values give `Hyperlink:              aclida`.

Why the e2e missed it: the non-terminal scenario in
`libs/cli/examples/help_styles_demo/tests/help_styles_demo.md` only checks
`does not contain ^[[` — an OSC 8 introducer is `ESC ]`, not `ESC [`, so the
CSI filter never saw it. The defect's oracle is the default scenario's exact
`Hyperlink:              aclida` match, which the OSC 8 bytes break.

## 2. Fix (Aclida only)

One decision function, used by both entry points — no duplicated
`Support = ...` expression remains:

```ada
--  libs/style/src/aclida-style.adb
function Has_Detected_Hyperlinks
  (Capabilities : Termicap.Capabilities.Terminal_Capabilities) return Boolean is
begin
   return Capabilities.TTY_Stdout and then Capabilities.Hyperlinks.Support = Termicap.Hyperlinks.Supported;
end Has_Detected_Hyperlinks;
```

`Hyperlink` and `Try_Hyperlink` now both set
`Emit_OSC8 : constant Boolean := Has_Detected_Hyperlinks (Capabilities);`.
The gate is: destination is a TTY (`TTY_Stdout`) **and** support is the
positively detected `Supported`. `Likely_Supported`, `Unknown` and
`Unsupported` render the fallback. The `TTY_Stdout` field is the destination
indicator the framework already resolves: every live capability snapshot on
these paths comes from `Termicap.Capabilities.Get` (stdout stream), including
the `Forced_Color_Caps`/`Plain_Caps` rebuilds in
`aclida-cli-help-formatters.adb` and `aclida-cli-errors.adb`, which copy
`TTY_Stdout` through.

No CLI call site changed: `aclida-cli-help-formatters.adb` (~365) calls
`Aclida.Style.Hyperlink`, so it inherits the gate. The errors package builds
capability snapshots but does not emit hyperlinks today; the demo uses the
framework `Get` path.

### Files changed

| File | Change |
|---|---|
| `libs/style/src/aclida-style.adb` | new `Has_Detected_Hyperlinks` gate; both entry points use it |
| `libs/style/src/aclida-style.ads` | package-header duty note for the gate |
| `libs/style/tests/src/aclida_style_test_support.{ads,adb}` | `Make_Caps` gains `TTY_Stdout : Boolean := True` |
| `libs/style/tests/src/aclida_style_builder_tests.adb` | local `renames` spec updated |
| `libs/style/tests/src/aclida_style_hyperlink_tests.adb` | Likely now falls back; new Supported + non-TTY (total and Result); new tags |
| `libs/style/examples/hyperlink_fallback/src/hyperlink_fallback.adb` | four-state demo gains a Supported-non-TTY row; Likely row now plain |
| `libs/style/examples/hyperlink_fallback/tests/hyperlink_fallback.md` | scenario asserts the amended policy (see §5) |
| `requirements/llr/llr_27_style_hyperlink.yaml` | FUNC-STYLE-032 and FUNC-STYLE-037 amended |
| `docs/requirements-migration-map.md` | regenerated by `gmake validate-reqs` (shows the new `decision`) |

### Requirement ids touched

- `llr_27_style_hyperlink.3` (FUNC-STYLE-032): now specifies the
  destination-plus-detection gate; `meta.decision` cites CONOPS §5.1 and
  Track 2 W1 A1 (3).
- `llr_27_style_hyperlink.8` (FUNC-STYLE-037): `Try_Hyperlink` follows the
  same gate; a non-TTY destination is not a URL fault (still `Ok` fallback).
- Parent HLR `hlr_11_style.8` already says "when the terminal supports
  hyperlinks"; no LLR/HLR split or new statement was needed. `conops.md` was
  not touched.

## 3. Behavior change for real terminals (plainly)

Only `Supported` emits OSC 8. `Supported` is produced **only** by the full
detection path, `Termicap.Capabilities.Get_Full` / `Detect_Full`, after
`Refine_With_XTVERSION` confirms the emulator and version. The base
`Get`/`Detect` path used by the CLI today never returns `Supported`, so:

> **Every terminal that was previously getting hyperlinks through the base
> capability path now loses them.** That includes all the terminals Termicap
> classifies `Likely_Supported` by passive heuristic: Alacritty, foot,
> Ghostty, iTerm2, JediTerm, kitty, Konsole, mintty, VSCode, VTE, Warp,
> Windows Terminal, WezTerm, and Xterm — plus any terminal whose XTVERSION
> would have promoted it. They fall back to the plain label until the CLI
> resolves capabilities through `Get_Full`/`Detect_Full` (the positive
> `Supported` path), which is the human's "emit only on detected capability".

This is the intended consequence of A1 (3), not a regression in the gate: the
gate is correct, and the capability source is the next lever. No terminal is
wrongly *receiving* OSC 8 after this change.

## 4. Baseline reproduction (tests first)

The new tests were written before the body change and run against the
unmodified `libs/style/src/aclida-style.adb` (restored from `HEAD` for the
log):

```
FAIL Style Hyperlink Tests : Hyperlink: Likely_Supported falls back (no OSC 8)
FAIL Style Hyperlink Tests : Hyperlink: Supported on a non-TTY falls back (no OSC 8)
FAIL Style Hyperlink Tests : Try_Hyperlink: Supported on a non-TTY returns Ok fallback

Total Tests Run:   174
Successful Tests:  171
Failed Assertions: 3
Unexpected Errors: 0
```

The same suite passes 174/174 with the fix. Tags: `llr_27_style_hyperlink.3`
on the total-form tests, `llr_27_style_hyperlink.8` on the `Try_Hyperlink`
tests.

## 5. Note on `hyperlink_fallback` e2e

The style example's scenario encoded the old policy ("LikelySupp … gets an
OSC 8 hyperlink"). The packet forbids editing the *defect's* scenario
(`help_styles_demo`, untouched) to make it pass. This is a different scenario
that is itself a test of the amended LLR: it was updated to assert the new
behavior (`LikelySupp` and `Supported-NoTTY` plain), and it gained a
Supported-non-TTY assertion. No assertion was deleted or weakened; no `TERM`
was forced anywhere; the emission decision is the only fix.

## 6. Gates

Command tails as run on the final tree. `shared.gpr:3:09: warning: there are
no sources of language "Ada" in this project` is a pre-existing gprbuild
project warning (it appears on the base tree too); it is not a compiler
diagnostic on a compiled unit. `grep -iE "error|warning"` on G1 also matches
the `[Ada] aclida-errors.adb` echo lines.

### G1a — `cd libs/style && alr build`

```
   [archive]      libaclida_style.a
   [index]        libaclida_style.a
Success: Build finished successfully in 1.37 seconds.
exit=0
```

Zero Ada compiler messages (only the pre-existing `shared.gpr` project warning).

### G1b — `cd libs/cli && alr build`

```
   [archive]      libaclida_cli.a
   [index]        libaclida_cli.a
Success: Build finished successfully in 10.10 seconds.
exit=0
```

### G2 — `libs/style` test suite

```
Total Tests Run:   174
Successful Tests:  174
Failed Assertions: 0
Unexpected Errors: 0
exit=0
```

### G3 — `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests`

```
Total Tests Run:   1938
Successful Tests:  1938
Failed Assertions: 0
Unexpected Errors: 0
exit=0
```

### G4 — `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`

```
Successful Tests:  1938
Failed Assertions: 0
Unexpected Errors: 0
ok: backend wide_wide_string — 1938 tests passed

=== summary ===
ok  uxstring
ok  wide_wide_string
exit=0
```

### G5a — `TERM=xterm-256color tools/run_e2e.sh`

```
ok    standard          libs/style/examples/hyperlink_fallback/tests
ok    standard          libs/docgen/tests/e2e
exit=0
```

28 scenario dirs `ok`, 0 `FAIL`.

### G5b — `TERM=dumb tools/run_e2e.sh`

```
ok    standard          libs/style/examples/hyperlink_fallback/tests
ok    standard          libs/docgen/tests/e2e
exit=0
```

28 scenario dirs `ok`, 0 `FAIL`. The defect's own oracle is identical under
both `TERM` values.

### G6a — `gmake validate-reqs`

```
status undetermined (meta.status_note): 0
violations: 0
map written: …/docs/requirements-migration-map.md
uv run … reqs trace --complete --layers CONOPS,HLR,LLR --chain …/requirements/trace_chain.yaml
52 file(s): 0 error(s), 0 warning(s)
exit=0
```

### G6b — `gmake trace-check`

```
/Users/…/obj/analysis/test_inventory.json: 122 packages, 2482 checks from 4 inventories
uv run … reqs trace --complete --chain …/requirements/trace_chain.yaml
52 file(s): 0 error(s), 0 warning(s)
exit=0
```

## 7. DO NOT compliance

- No merge/rebase/push, `main` untouched, `../termicap` untouched, no
  `config/*_config.*`, lockfiles or `requirements/conops.md` edits.
- No `pragma Assume`, `Annotate … Assume`, suppressed checks, `Warnings (Off)`,
  new exception handlers, or `Ada.Text_IO` outside the ADR-0019 allowlist (the
  style example already used it and only gained a capability row).
- No test deleted, skipped or weakened; the Likely scenario was retargeted to
  the amended requirement, and a non-TTY assertion was added.

---

# W1-RE2 — active hyperlink detection (A3 "RE-Q1: do B")

Packet: `workflow/track2-review-campaign/W1-RE2-packet.md`
Branch: `track2/w1-re-hyperlinks` (on top of `4137dd5`)
Status: **all gates green**.

## 1. Layer chosen and why

`Aclida.Style` (`libs/style`). It is the lowest Aclida crate that already
depends on Termicap **and** already owns the OSC 8 emission policy
(`Has_Detected_Hyperlinks`, `Hyperlink`, `Try_Hyperlink`). `Aclida.Terminal`
sits at the same layer but is an output-buffer abstraction with no hyperlink
knowledge; putting the refinement there would have meant a second
hyperlink-policy seam. Keeping detection next to the gate also lets the active
refinement feed straight into the single existing gate.

## 2. Tests first (before the body existed)

The eight new cases were written against the new seam and compiled against the
unmodified `libs/style/src/aclida-style.{ads,adb}`. The build failed exactly on
the missing API (the expected baseline failure):

```
aclida_style_hyperlink_tests.adb:676:12: error: "Refresh_Hyperlink_Cache" not declared in "Style"
aclida_style_hyperlink_tests.adb:679:14: error: "Hyperlink_Capabilities" not declared in "Style"
...
aclida_style_hyperlink_tests.adb:803:14: error: "Hyperlink_Capabilities" not declared in "Style"
aclida_style_hyperlink_tests.adb:831:55: error: unmatched actual "Stream" in call
```

After the body landed the same suite is 182/182 (174 before + 8 new).

## 3. API and cache

New public surface in `libs/style/src/aclida-style.ads`:

```ada
type XTVERSION_Query is access function (Timeout_Ms : Natural)
  return Termicap.XTVERSION.XTVERSION_Result;
type Capabilities_Provider is access function (Stream : Termicap.TTY.Stream_Kind)
  return Termicap.Capabilities.Terminal_Capabilities;

function Hyperlink_Capabilities
  (Stream           : Termicap.TTY.Stream_Kind := Termicap.TTY.Stdout;
   Query            : XTVERSION_Query := Termicap.XTVERSION.IO.Query_And_Identify'Access;
   Passive_Provider : Capabilities_Provider := Termicap.Capabilities.Get'Access)
   return Termicap.Capabilities.Terminal_Capabilities
with Side_Effects;

procedure Refresh_Hyperlink_Cache;
```

- Passive snapshot via `Termicap.Capabilities.Get (Stream)` (production
  default), then, **only when the destination stream is a TTY and the passive
  `Support` is `Likely_Supported`**, exactly one
  `Termicap.XTVERSION.IO.Query_And_Identify (100)` and
  `Termicap.Hyperlinks.Refine_With_XTVERSION`.
- Non-TTY destination, `Unsupported`, and `Unknown` return the passive value
  with **no query**.
- The query and the passive provider are injected through function-access
  parameters; the tests pass synthetic inputs and never open a terminal.
- **Cache**: body-private `Protected_Hyperlink_Cache`, one slot per
  `Termicap.TTY.Stream_Kind`, stores the refined
  `Terminal_Capabilities`. The first call per stream performs the decision;
  every later call returns the cached record, so the XTVERSION query runs at
  most once per stream per run. `Refresh_Hyperlink_Cache` clears it.
- `Get_Full` / `Detect_Full` are never referenced.

The TTY flag used for the active decision is the one of the stream being
resolved (`TTY_Stdout` / `TTY_Stderr` / `TTY_Stdin`), and the emission gate
`Has_Detected_Hyperlinks` was made stream-aware (still the single gate). Both
`Hyperlink` and `Try_Hyperlink` gained a trailing
`Stream : Termicap.TTY.Stream_Kind := Termicap.TTY.Stdout`, so every existing
call site is source-compatible and stdout remains the default.

## 4. Call sites switched

| Site | Old | New |
|---|---|---|
| `libs/cli/src/aclida-cli-help-formatters.adb` `Forced_Color_Caps` (stdout; feeds `Aclida.Style.Hyperlink` in `Format_Terminal_Color`) | `Termicap.Capabilities.Get` | `Aclida.Style.Hyperlink_Capabilities` |
| `libs/cli/examples/help_styles_demo/src/help_styles_demo_main.adb` `Caps` (feeds `Aclida.Style.Hyperlink`) | `Termicap.Capabilities.Get` | `Aclida.Style.Hyperlink_Capabilities` |

`aclida-cli-errors.adb` (`Plain_Caps`, `Forced_Color_Caps`, `Format_Suggestions`)
also calls `Get`, but it feeds only `Aclida.Terminal.Render_To_String_Type` —
it emits no hyperlink. It was deliberately left on `Get`: switching it would
issue a second XTVERSION query on stderr for output that can never contain
OSC 8, against the one-query-per-run goal. `grep` confirms those are the only
production/example `Capabilities.Get` paths that reach `Aclida.Style.Hyperlink`.

`Has_Detected_Hyperlinks` remains the only emission gate (`Stream`-aware now).

## 5. Requirement ids

- `llr_27_style_hyperlink.3` (FUNC-STYLE-032): amended — destination-stream
  TTY flag plus detected capability, active confirmation by exactly one
  bounded XTVERSION query per stream per run only for a passively
  `Likely_Supported` TTY destination, no query otherwise, no
  `Get_Full`/`Detect_Full`. `meta.decision` cites CONOPS §5.1, Track 2 A1 (3)
  and A3, W1-RE2. `implemented_by` gains `Aclida.Style.Hyperlink_Capabilities`
  and `Aclida.Style.Refresh_Hyperlink_Cache`.
- `llr_27_style_hyperlink.2` (FUNC-STYLE-031): signature amended for the
  trailing `Stream` parameter.
- `llr_27_style_hyperlink.8` (FUNC-STYLE-037): wording aligned to the
  destination-stream TTY flag and active confirmation.
- `docs/requirements-migration-map.md` regenerated by `gmake validate-reqs`.
- `requirements/conops.md` untouched.

## 6. RRE-N2

`libs/style/examples/hyperlink_fallback/alire.toml:6` changed from
`OSC 8 emission when Supported / Likely_Supported (FUNC-STYLE-033)` to
`OSC 8 emission only when Supported on a TTY (FUNC-STYLE-032)`.

## 7. Worst-case latency added per run

**100 ms** — one XTVERSION query, bounded by `XTVERSION_TIMEOUT_MS = 100`
in `Aclida.Style`. It is issued only for a TTY destination whose passive
class is `Likely_Supported`, and only once per stream per run (cached). The
underlying passive `Termicap.Capabilities.Get` cost is pre-existing. Two
destination streams would be at most 2 × 100 ms; production currently only
emits hyperlinks on stdout, so the observed ceiling is 100 ms.

## 8. Gate tails

### G1a — `cd libs/style && alr build`

```
   [archive]      libaclida_style.a
   [index]        libaclida_style.a
Success: Build finished successfully in 1.31 seconds.
```

Zero Ada compiler messages (only the pre-existing `shared.gpr` project
warning, present on the base tree too).

### G1b — `cd libs/cli && alr build`

```
   [archive]      libaclida_cli.a
   [index]        libaclida_cli.a
Success: Build finished successfully in 9.94 seconds.
```

### G2a — `libs/style` test suite

```
Total Tests Run:   182
Successful Tests:  182
Failed Assertions: 0
Unexpected Errors: 0
```

### G2b — `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests`

```
Total Tests Run:   1938
Successful Tests:  1938
Failed Assertions: 0
Unexpected Errors: 0
```

### G3 — `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`

```
Total Tests Run:   1938
Successful Tests:  1938
Failed Assertions: 0
Unexpected Errors: 0
ok: backend wide_wide_string — 1938 tests passed

=== summary ===
ok  uxstring
ok  wide_wide_string
```

### G4a — `TERM=xterm-256color tools/run_e2e.sh`

```
exit=0, 28 scenario dirs ok, 0 FAIL
ok    standard          libs/cli/examples/help_styles_demo/tests
ok    standard          libs/style/examples/hyperlink_fallback/tests
ok    standard          libs/docgen/tests/e2e
```

### G4b — `TERM=dumb tools/run_e2e.sh`

```
exit=0, 28 scenario dirs ok, 0 FAIL
ok    standard          libs/style/examples/hyperlink_fallback/tests
ok    standard          libs/docgen/tests/e2e
```

### G5a — `gmake validate-reqs`

```
57 file(s): 0 error(s), 0 warning(s)
status undetermined (meta.status_note): 0
violations: 0
52 file(s): 0 error(s), 0 warning(s)
exit=0
```

### G5b — `gmake trace-check`

```
obj/analysis/test_inventory.json: 122 packages, 2490 checks from 4 inventories
52 file(s): 0 error(s), 0 warning(s)
exit=0
```

## 9. Manual terminal note (G6)

No interactive human TTY is available to this worker (stdout is captured), so
the requested "real terminal" run cannot be observed directly. A pseudo-tty
experiment (`pty.fork`, `TERM=xterm-256color`,
`libs/cli/examples/help_styles_demo/bin/help_styles_demo_main`) showed
`NO_OSC8` — correct, because the pty has no emulator to answer the XTVERSION
query and the passive `Likely_Supported` therefore stays unconfirmed. Timing
the same binary under the pty, `TERM=dumb` (no query) ran in ~1.21 s and
`TERM=xterm-256color` (one 100 ms query) in ~1.37 s, consistent with the
bounded 100 ms addition. On a real terminal whose XTVERSION reports a
known-good emulator/version, `Refine_With_XTVERSION` promotes to `Supported`
and `Has_Detected_Hyperlinks` admits OSC 8 on the stdout path.

---

# W1-RE3 — atomic hyperlink cache + no public test seam

Packet: `workflow/track2-review-campaign/W1-RE3-packet.md`
Branch: `track2/w1-re-hyperlinks` (on top of `9707cca`; W1-RE2 at `8f65f7a`)
Status: **all gates green**.

Addresses the two W1-RE2 P1 findings (RRE2-F1, RRE2-F2) per the human GO
(A4 "Q5: yes").

## 1. Final public API (`libs/style/src/aclida-style.ads`)

Exactly three declarations remain for the hyperlink decision:

```ada
function Needs_Confirmation
  (Passive : Termicap.Hyperlinks.Hyperlinks_Result; Is_TTY : Boolean) return Boolean;

function Refine_For_Destination
  (Passive : Termicap.Capabilities.Terminal_Capabilities;
   Is_TTY  : Boolean;
   XTV     : Termicap.XTVERSION.XTVERSION_Result)
   return Termicap.Capabilities.Terminal_Capabilities;

function Hyperlink_Capabilities
  (Stream : Termicap.TTY.Stream_Kind := Termicap.TTY.Stdout)
   return Termicap.Capabilities.Terminal_Capabilities
with Side_Effects;
```

- `Needs_Confirmation` and `Refine_For_Destination` are side-effect free: no
  I/O, no cache access. `Refine_For_Destination` is the whole decision, so the
  tests drive it with synthetic `XTVERSION_Result` values and never open a
  terminal.
- `Hyperlink_Capabilities` keeps the production path: passive
  `Termicap.Capabilities.Get`, the TTY + `Likely_Supported` test, the bounded
  100 ms `Query_And_Identify`, `Refine_With_XTVERSION`, and the per-stream
  cache.
- Removed from the public spec: `type XTVERSION_Query`, `type
  Capabilities_Provider`, the injectable `Query` / `Passive_Provider`
  parameters of `Hyperlink_Capabilities`, and
  `procedure Refresh_Hyperlink_Cache`. Production code can no longer inject
  capabilities, inject a query, or reset the cache; the process-wide cache has
  no public mutator. `Has_Detected_Hyperlinks` stays body-local.
- `with Termicap.XTVERSION.IO;` moved from the spec to the body (only the body
  calls the query); `with Termicap.Hyperlinks;` added to the spec for
  `Needs_Confirmation`.

`Hyperlink` / `Try_Hyperlink` are unchanged.

## 2. Cache protocol (body) and the once-per-run argument

Body-local protected type `Protected_Hyperlink_Cache`, one slot per
`Termicap.TTY.Stream_Kind`, with `State : (Slot_Empty, Slot_In_Progress,
Slot_Ready)`:

```ada
procedure Reserve (Stream; Owner : out Boolean; Ready : out Boolean;
                   Caps : out Terminal_Capabilities);
entry Wait (Termicap.TTY.Stream_Kind) (Caps : out Terminal_Capabilities)
   when Slots (Stream).State = Slot_Ready;
procedure Publish (Stream; Caps);
```

`Hyperlink_Capabilities (Stream)`:

1. `Reserve` atomically reads and writes the slot: `Slot_Ready` returns the
   value (`Ready => True`); `Slot_Empty` flips to `Slot_In_Progress` and
   returns `Owner => True`; `Slot_In_Progress` returns neither. Protected
   procedures are mutually exclusive, so the claim/write is atomic — the
   W1-RE2 read-then-write gap (RRE2-F1) is gone.
2. A caller that is neither owner nor ready blocks on `Wait (Stream)`; the
   entry family's barrier is `State = Slot_Ready`.
3. The owner calls `Termicap.Capabilities.Get` and, only when
   `Needs_Confirmation`, the bounded `Query_And_Identify (100)` **outside** the
   protected object — no potentially blocking operation runs inside a
   protected action — then `Publish`es the refined record, setting
   `Slot_Ready` and releasing the waiters.

Once-per-run argument: a slot only ever moves `Slot_Empty → Slot_In_Progress →
Slot_Ready`; the state never returns to `Slot_Empty` and no public reset
exists. Exactly one caller can observe `Slot_Empty` for a stream (the test and
the transition happen inside one protected procedure), so exactly one owner
runs the query; every other concurrent caller either reads a ready slot or
waits for that owner's `Publish`. Hence the XTVERSION query for a stream is
computed exactly once per process, including under concurrent first callers.
This is a review argument on the protocol, deliberately not a unit test: the
production seam a test would need to count queries is exactly what RRE2-F2
removed.

## 3. Rewritten tests (`libs/style/tests/src/aclida_style_hyperlink_tests.adb`)

The W1-RE2 active-detection tests were bound to the removed hooks (injected
`Query` / `Passive_Provider`, `Refresh_Hyperlink_Cache`, a shared `Query_Calls`
counter). They are rewritten onto the pure seam; every rewrite keeps its
intent:

| W1-RE2 test (removed hook) | W1-RE3 test (pure) | Intent kept |
|---|---|---|
| `Test_Active_Known_Good_Promotes` | `Test_Refine_Known_Good_Promotes` | known-good XTVERSION promotes to `Supported`, `Needs_Confirmation` true, `Hyperlink` emits OSC 8 |
| `Test_Active_Timeout_Stays_Likely` | `Test_Refine_Timeout_Stays_Likely` | timeout keeps `Likely_Supported`; plain fallback |
| `Test_Active_Wrong_Terminal_Stays_Likely` | `Test_Refine_Wrong_Terminal_Stays_Likely` | terminal outside the known-good table keeps `Likely_Supported`; plain fallback |
| (new, required coverage) | `Test_Refine_Parse_Error_Stays_Likely` | parse error keeps `Likely_Supported`; plain fallback |
| `Test_Active_Non_TTY_No_Query` | `Test_Refine_Non_TTY_No_Query` | non-TTY never warrants a query (`Needs_Confirmation` false) and stays plain |
| `Test_Active_Unsupported_No_Query` | `Test_Refine_Unsupported_No_Query` | `Unsupported` never warrants a query; unchanged |
| `Test_Active_Unknown_No_Query` | `Test_Refine_Unknown_No_Query` | `Unknown` never warrants a query; unchanged |
| `Test_Active_Query_Once_Per_Stream` | retired | once-per-run is argued from the protocol (§2); it cannot be unit-tested once the seam is gone |
| `Test_Active_Stderr_Refines_For_Stderr` | `Test_Refine_Stderr_Destination` | a confirmed stderr TTY emits OSC 8 while the non-TTY stdout stream falls back |

New pure helpers `Known_Good_XTV`, `Wrong_Terminal_XTV`, `Timeout_XTV`,
`Parse_Error_XTV` and capability builders `Make_Likely_Non_TTY_Caps`,
`Make_Likely_Stderr_Caps` replace the injected providers and query hooks. No
test was deleted or weakened; no real terminal is opened. The style suite
stays 182/182.

## 4. Requirements

`requirements/llr/llr_27_style_hyperlink.3` (FUNC-STYLE-032) mentioned the
cache reset in `implemented_by`, so it was amended per
`engine/workflow/tasks/llr.md`: `Aclida.Style.Refresh_Hyperlink_Cache` removed,
`Aclida.Style.Needs_Confirmation` and `Aclida.Style.Refine_For_Destination`
added, and `meta.decision` records the atomic Reserve/Wait/Publish protocol and
the absence of a public test seam (cites W1-RE3). The statement text (the
behavior) is unchanged; `requirements/conops.md` untouched.
`docs/requirements-migration-map.md` regenerated by `gmake validate-reqs`.

## 5. Gates

Command tails as run on the final tree.

### G1a — `cd libs/style && alr build`

```
   [gprlib]       aclida_style.lexch
   [archive]      libaclida_style.a
   [index]        libaclida_style.a
Success: Build finished successfully in 1.38 seconds.
exit=0
```

Zero Ada compiler messages; the only diagnostic is the pre-existing
`shared.gpr:3:09: warning: there are no sources of language "Ada" in this
project` project warning (present on the base tree too).

### G1b — `cd libs/cli && alr build`

```
   [index]        libaclida_terminal.a
   [archive]      libaclida_cli.a
   [index]        libaclida_cli.a
Success: Build finished successfully in 9.75 seconds.
exit=0
```

Only the same pre-existing `shared.gpr` project warning.

### G2a — `libs/style` test suite

```
Total Tests Run:   182
Successful Tests:  182
Failed Assertions: 0
Unexpected Errors: 0
exit=0
```

### G2b — `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests`

```
Total Tests Run:   1938
Successful Tests:  1938
Failed Assertions: 0
Unexpected Errors: 0
exit=0
```

### G3 — `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`

```
ok: backend wide_wide_string — 1938 tests passed

=== summary ===
ok  uxstring
ok  wide_wide_string
exit=0
```

### G4a — `TERM=xterm-256color tools/run_e2e.sh`

```
exit=0; 28 scenario dirs ok; grep -c FAIL = 0
ok    standard          libs/style/examples/hyperlink_fallback/tests
ok    standard          libs/docgen/tests/e2e
```

### G4b — `TERM=dumb tools/run_e2e.sh`

```
exit=0; 28 scenario dirs ok; grep -c FAIL = 0
ok    standard          libs/style/examples/hyperlink_fallback/tests
ok    standard          libs/docgen/tests/e2e
```

### G5a — `gmake validate-reqs`

```
57 file(s): 0 error(s), 0 warning(s)
status undetermined (meta.status_note): 0
violations: 0
map written: …/docs/requirements-migration-map.md
52 file(s): 0 error(s), 0 warning(s)
exit=0
```

### G5b — `gmake trace-check`

```
/Users/…/obj/analysis/test_inventory.json: 122 packages, 2490 checks from 4 inventories
52 file(s): 0 error(s), 0 warning(s)
exit=0
```

## 6. DO NOT compliance

- No merge/rebase/push, `main` untouched, `../termicap` untouched, no
  `config/*_config.*`, lockfiles or `requirements/conops.md` edits.
- No `Get_Full` / `Detect_Full` call, no query inside a protected action (the
  owner path runs outside), no query on a non-TTY (`Needs_Confirmation`
  requires `Is_TTY`), timeout still 100 ms.
- No `pragma Assume`, `Annotate … Assume`, suppressed checks,
  `Warnings (Off)`, masking exception handlers, or `Ada.Text_IO`.
- No test deleted or weakened; the once-per-run hook test is retired only
  because its seam was the finding, and its guarantee is argued from the
  protocol; the rest are rewritten onto the pure decision with their intents
  preserved.
