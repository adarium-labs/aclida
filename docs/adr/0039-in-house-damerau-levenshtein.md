# In-house Bounded Damerau-Levenshtein Distance for Typo Suggestions

* Status: accepted (human decision 2026-11-03: replace the distance crate with an in-house proved Damerau-Levenshtein)
* Deciders: Project maintainers
* Date: 2026-11-03
* Constrained by: ADR-0003 (verification ladder, no `pragma Assume`), ADR-0006 (`String_Type`),
  ADR-0015 (captured handles)
* Requirements: `llr_19_config.15` (length cap), `llr_9_val.5` (FUNC-VAL-004, suggestion distance)

## Context and Problem Statement

Typo suggestions (`Aclida.CLI.Suggestions`) compare user input with every valid command and option
name. The comparison used `Distance.Textual.Damerau_Levenshtein`, a generic from the vendored
`distance` crate. The crate's body is outside the project's proof scope (`--no-subprojects`), so its
38 checks sat in the proof baseline as unproved, and it ran on user input, which the framework's
AoRTE goal (ADR-0003) cannot accept as an unproved external obligation.

How should the framework compute the suggestion distance so that its inputs and its work are bounded
and provable, without changing what users see for ordinary typos?

## Decision Drivers

* **Provable on user input.** Every index, overflow and loop bound must be discharged in this
  repository, with contracts the callers can meet; no `pragma Assume`.
* **Same results.** Suggestions for inputs within the cap must not change; a differential test
  against the crate is the acceptance criterion.
* **Bounded work and memory.** Stack buffers are sized by the configuration, never by caller data.
* **Small surface.** The algorithm is a single dynamic programme; no new third-party dependency.

## Considered Options

* **Option A: keep the `distance` crate and exclude it from proof.** No code to write, but 38
  unproved checks stay in the baseline and the framework depends on code it cannot prove.
* **Option B: promote `distance` to a proved crate of this repository.** Brings a second package into
  the proof boundary and a second release line, for a single algorithm.
* **Option C: write an in-house optimal string alignment distance (chosen).** About 80 lines in
  `Aclida.CLI.Damerau_Levenshtein`, proved with the project's own contracts, with a length cap taken
  from the Alire configuration variable `Max_Suggestion_Input_Length`.

## Decision Outcome

Chosen option: **Option C**. The algorithm is the optimal string alignment distance (the restricted
Damerau-Levenshtein: a substring is never edited twice), which is what the crate computed. The
function takes two `Wide_Wide_String` inputs no longer than the cap, indexes them relative to `'First`,
and keeps three fixed rows bounded by the cap. Callers measure the length on the `String_Type` first,
so an over-cap token is never converted. A name or token longer than the cap gets no suggestion; this
is requirement `llr_19_config.15`.

### Consequences

* Good: the distance is proved (0 findings on the unit), and the suggestion code no longer has any
  unproved check of its own: `prove-diff cli` shows 42 entries fixed (38 crate checks, 4 suggestions
  checks) and 0 new.
* Good: no dependency. `distance` is removed from `libs/cli` and `libs/style`.
* Good: a differential run against the crate on 1,274,652 pairs (exhaustive short strings, random
  and mutated pairs up to the cap) found 0 mismatches.
* Bad: the project owns the algorithm now. A future change of the suggestion metric is a code change
  and a requirement change, not a dependency upgrade.
* Bad: the cap is a behaviour limit. A name longer than the cap is never suggested, where the crate
  would have computed a distance. The cap is configurable through `Max_Suggestion_Input_Length`
  (16 to 4096, default 256).
* Neutral: the stack use is three rows of `cap + 1` naturals, about 3 KB at the default cap and
  about 49 KB at the maximum.
