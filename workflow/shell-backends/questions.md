# shell-backends — questions (implementation task)

Append-only. One entry per blocking question; `A` filled by a human.

---

## Q1 — `aclida_shell_backend_tests.adb` contains two mutually unsatisfiable assertions (BLOCKER)

**Raised by:** implementation task, 2026-10-12.
**Status:** BLOCKED — no `.adb` body was written; tests are frozen and were not edited.

### Observation

`Builtin_Registry` (lines 399–404) is documented as "A default registry (the four
built-ins)" and unconditionally calls `Register_Builtins`, which appends the four
built-in backends (lines 381–387):

```ada
procedure Register_Builtins (Reg : ...) is
begin
   for K in Shells.Shell_Kind loop
      Registry.Register (Reg.all, Builtins.Backend (K), Ignored);
   end loop;
end Register_Builtins;

function Builtin_Registry return ... is
   Reg : constant ... := new Registry.Shell_Backend_Registry;
begin
   Register_Builtins (Reg);
   return Reg;
end Builtin_Registry;
```

Two tests use `Builtin_Registry` and then register exactly one extra backend, but
assert contradictory registry sizes/positions:

- `Test_Register_Appends_In_Order` (lines 652–666): `Builtin_Registry` + `Toy` +
  `Second_Object` — asserts `Length = 6`, `Element (5) = Toy_Ptr`,
  `Element (6) = Second_Object'Access`. This requires the four built-ins to be
  present. 4 + 2 = 6. Consistent.
- `Test_Register_Returns_Success` (lines 697–703): `Builtin_Registry` + `Toy` —
  asserts `Length = 1`. This requires the registry to have started **empty**.
- `Test_Registry_Holds_Non_Owning_Handle` (lines 708–714): `Builtin_Registry` +
  `Toy` — asserts `Element (1) = Toy_Ptr`. This also requires the registry to have
  started **empty**.
- The collision tests (lines 722–748) use `Builtin_Registry` and require the
  built-ins to be present (`bash`, `pwsh` collisions), as do
  `Test_Selector_*`, `Test_Detect_*`, `Test_Builtin_Detection_Byte_Identical`.

No `Register`/`Length`/`Element` semantics can satisfy all of these at once:
`Builtin_Registry` is one helper with one behaviour, and the expectations of the
two "success/non-owning" tests differ from the append/collision tests for the
*same* starting state. This is not something the implementation bodies can
reconcile — llr_20_shell.42/.43 require append-and-preserve-order plus fail-fast
collisions, which is exactly what the append/collision tests assert.

### Assessment

This looks like a copy/paste defect in the test-generation output: the two
"success/non-owning" routines should have used a **fresh empty** registry
(`new Registry.Shell_Backend_Registry`) rather than `Builtin_Registry`. The commit
that introduced it (`c3a27fe`, then `35e6e5c`) was validated with `-gnatc` only
(no body existed), so the contradiction was never executed.

### Proposed minimal fix (test-generation re-run; do not patch here)

In `libs/cli/tests/src/aclida_shell_backend_tests.adb`:

- `Test_Register_Returns_Success`: replace
  `Reg : constant Registry.Shell_Backend_Registry_Access := Builtin_Registry;`
  with `Reg : constant Registry.Shell_Backend_Registry_Access := new Registry.Shell_Backend_Registry;`
- `Test_Registry_Holds_Non_Owning_Handle`: same replacement (then `Element (1)`
  and `Find` are about the toy exactly as asserted).

This changes no requirement and no other test.

### Escalation

Per `engine/workflow/tasks/implementation.md` § Escalation ("if a test contradicts
its requirement ... stop and escalate"), the implementation task is stopped. Once
the human approves the fix, re-run `test-generation`, then re-dispatch
`implementation` (the `.ads` specs and all other tests are unaffected and need no
change).

### A

**A77 (2026-10-12):** Approved — the two "success/non-owning" routines start from a
fresh empty registry. `Test_Register_Returns_Success` and
`Test_Registry_Holds_Non_Owning_Handle` now use
`new Registry.Shell_Backend_Registry`; `Builtin_Registry` stays the starting state
for the append, collision, selector, detection and IR routines. No requirement
changed. Re-dispatched to test-generation (this fix + a full re-audit of every
routine whose expectation depends on the starting registry state); then
implementation.
