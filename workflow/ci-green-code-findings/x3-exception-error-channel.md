# X3 — exceptions as the value-conversion error channel (design finding)

Source: Track 1 staleness map §3 X3 (`workflow/track1-docs-cleanup/staleness-map.md`
on branch `track1-docs-cleanup`); CONOPS §7.1 "never an exception used for
control flow" (`requirements/conops.md:168-174`). Status: **proposal — needs
an ADR and a human decision; not a mechanical fix.** Measured on cf79393.

## Facts

- `Add_Value_From_String` is an abstract primitive of `Abstract_Argument`
  (`libs/cli/src/aclida-cli-arguments.ads:722`) with no error result: a value
  that does not convert or validate is signalled by an exception.
- The constrained value families raise `Constraint_Error` with a translated
  message (about 60 `raise` sites in `libs/cli/src/aclida-cli-types-constrained-*.adb`,
  e.g. `…-integers.adb:634,714`: "messages are routed through the seam BEFORE
  the raise").
- Every value source catches it and turns it into a diagnostic
  (`libs/cli/src/aclida-cli-commands-root_command.adb`):
  argv options `:4078` (`when E : Constraint_Error`), positionals `:3994`,
  standalone environment variables `:4303,4327,4338` (`when E : others`),
  configuration-provider fields `:4475`, declared defaults `:4751`,
  validation `:6113`, completion word index `:6899`.
- 68 calls of `Add_Value_From_String` in `libs/cli/src/*.adb`.

So the env-binding sites flagged by pass-1 are one instance of a
framework-wide design: the conversion pipeline's error channel is the
exception, caught at each source boundary.

## Why it matters now

- CONOPS §7.1 (signed) forbids exceptions as control flow; the code uses them
  as the normal "invalid user input" path.
- ADR-0003 (amended 2026-10-06 on `track1-docs-cleanup`) sets AoRTE/Silver on
  `libs/cli`: SPARK forbids exception handlers in SPARK code, so every unit on
  this path stays `SPARK_Mode => Off` while the channel is an exception.
- `when E : others` also swallows genuine defects (Storage_Error,
  Program_Error) and reports them as "invalid value".

## Options

1. **Result-returning conversion.** Change the primitive to
   `procedure Add_Value_From_String (Arg : in out Abstract_Argument; Value : String_Type; Outcome : out Conversion_Outcome)`
   (or a function returning `Aclida.Results` per ADR-0010); the constrained
   families return the translated message instead of raising; each source
   boundary appends a diagnostic on failure. Largest change (all families,
   68 call sites, tests that expect `Constraint_Error`), but it matches
   CONOPS §7.1 and ADR-0010 and unblocks SPARK on the parsing path.
2. **Two-step validate-then-add.** Add a pure `Check_Value (Arg, Value) return Conversion_Outcome`
   that the boundaries call first; `Add_Value_From_String` keeps a
   precondition `Check_Value (…) = Ok` and never raises for user input.
   Smaller blast radius, provable shape (precondition instead of handler),
   costs a double conversion.
3. **Narrow the handlers only.** Replace `when E : others` by
   `when E : Constraint_Error` everywhere. Cheap, stops masking defects, but
   leaves the CONOPS §7.1 tension and the SPARK blocker.

**Recommendation:** option 2 as the target (ADR in the Track 3 / SPARK prep
band, since it is the shape gnatprove can discharge), with option 3 applied
immediately as a defect fix, after checking which exceptions the families
and the user-supplied validators can raise (not verified here: a validator
callback may raise something other than `Constraint_Error`).
Decision owner: the human; route to Track 2 (review campaign W1/W2) or
Track 3 (proofability inventory).
