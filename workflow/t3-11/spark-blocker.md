# T3-11: study of the SPARK guard-write blocker (lot L1)

Status: STUDY. No source of the lot is changed. Spikes are throwaway projects under `/tmp` (listed in § 7), proved with the repository's gnatprove (`alr exec -- gnatprove`, FSF 15.0 / gnatprove 15.1.0, GNAT 15.2).

Constraints taken as given:

- `study.md` § H (final): A2 numbered; containment in the `Call_Sites` helpers; a numbered `callback-error`, exit 3; the guard disables the translator for the rest of the run and is restored on rollback.
- ADR-0003 hygiene rule and the human refusal: no false or admitted `Global => null`, no hidden effect. The proof stays honest. AoRTE is the blanket target.

## 1. Summary

- The 33 new findings are 11 functions of `libs/cli/src/aclida-cli-validation.ads`, three messages each (`E0005`, `violation of aspect SPARK_Mode`, `explain` hint). No other unit is hit. The cause is the generated `Global` of the function, computed through an Off body.
- **Finding that corrects the study.** The body of `Aclida.CLI.Validation` is **SPARK_Mode Off** (it has no `SPARK_Mode` of its own, and the repository's own gnatprove report says `skipped; body is SPARK_Mode => Off` for every subprogram of the unit). `study.md` § 3.1 (last bullet) and § 7 (third bullet) assumed the body was On. It is not: nothing in `validation.adb` is proved, before or after L1. Only the 11 function *declarations* are in the SPARK view.
- Five options were spiked. Verdicts: **A** (translate at render) legal and proved, but raw validator messages become English unless an application calls a new render function (observable change; the LLR text itself is not contradicted); **B** (flag in the result) legal, but the flag reaches the run only if the application returns the result to it, so the numbered record and the guard are not guaranteed; **C** (`Side_Effects`) legal and honest, with real caller restrictions; **D** (Off declarations) legal, honest, no behaviour change, a repository precedent (B-VAL-1); **E** (guard as an abstract state) *looks* legal but **hides the effect**: refused.
- **Recommendation: D now** (11 Off declarations, a boundary entry), **A as a separate, human-decided follow-up** if the human wants the built-in validators in SPARK. D changes no behaviour of § H and leaves the baseline's finding set unchanged (the proved-check count was not compared, § 8).

## 2. Exact cause

### 2.1 Call chain

```
Aclida.CLI.Validation.Not_Empty            validation.ads:192 (spec On), validation.adb:218 (body Off)
  -> Call_Sites.Tr / Tr_Template           i18n-call_sites.ads (spec Off), .adb:68 / :88
    -> Tr_Template_ST                      .adb:97
      -> Consult                           .adb:44
        -> Contain                         .adb:26  (on an exception under Fallback)
          -> Translator_Failure.Set_Translator_Disabled   translator_failure.adb:26
            -> Disabled_Flag := True                      translator_failure.adb:13   (the write)
```

The other validators reach the same `Tr` / `Tr_Template` (`validation.adb`: 8 helper calls, `Tr` at 222, 231, 254, 303, 320, 336 and `Tr_Template` at 267, 282, 410). `Apply` calls `Max_Length`, `Min_Length` and `Matches_Pattern`; `Validate_All` and `Validate_First_Failure` call `Apply`.

### 2.2 How GNATprove sees it

1. Phase 2 of a run, "generation of Global contracts", computes a `Global` for every subprogram that has no `Global` aspect, from the **direct references and the call closure of its body, even when the body is `SPARK_Mode => Off`** (the result is stored as `GG EK_GLOBALS` lines in the `.ali` files).
2. A **function declaration in a SPARK_Mode On specification** must not have an output global. The check runs on the declaration and does not care that the body is Off: `function "X" with output global "…Disabled_Flag" is not allowed in SPARK [E0005]`.
3. Before L1, `Translate` and `Consult` only **read** `Translator_Disabled` / `Active_Translation_Installed` (an `Input`), which is legal for a function. L1's `Contain` **writes** `Disabled_Flag`, so the closure of every translating function gains an `Output`.
4. When the analysis meets E0005 it skips the whole unit ("flow analysis and proof skipped for this unit (error during checking of SPARK_Mode)", `libs/cli/obj/standard/gnatprove/gnatprove.out`, line 4846). So the damage is also "the unit is no longer analysed at all".

Reproduced in `/tmp/spk0` (mini project, same shape) and in `/tmp/spkR` (the real `validation.ads` through an extending project, 13 s): the same 11 functions, the same message.

### 2.3 Which SPARK-On units are affected

The only new findings in `/tmp/t311l1-provediff.log` are in `aclida-cli-validation.ads` (33 = 11 functions x 3). The other units that call the helpers keep the call inside an Off body or an Off island, or are procedures:

| Unit | SPARK status of the unit | Helper calls | Verdict |
|---|---|---|---|
| `aclida-cli-validation` | spec On, **body Off (default)** | 8, in function bodies | **11 function declarations rejected** |
| `types-constrained-{strings,integers,floats,…}` | spec On, body Off | 1 to 20 each | no finding (callers are procedures or Off declarations) |
| `arity`, `execution`, `help`, `help-list_layout`, `hooks` | On, with Off islands | the calls sit in `SPARK_Mode => Off` islands | no finding |
| `help-builder`, `help-renderer`, `prerequisites-predicates`, `middleware_chain-callbacks`, `completion-*` | spec On, body Off | several | no finding |
| `root_command`, `errors`, `diagnostics*`, `shortcuts`, `i18n-parse_messages`, `validation-concrete_*`, `validation-typed_rules` | Off | many | not in SPARK |
| `parsing-parser`, `parsing` | On | none (comment mentions of `Localized_Message` only) | no finding |

The scan is a grep of `Call_Sites`, `I18n_Calls`, `Localized_Message` (34 units) plus the `SPARK_Mode` lines of each; the proof evidence is `prove_diff` itself (zero other new finding). Count per unit: validation.ads 11 functions.

The only callers of the 11 functions are tests (`aclida_validation_tests`, `aclida_i18n_tests`, `aclida_integration_tests`) and the documentation: **no framework unit and no SPARK unit calls them**. They are a public validator library that an application calls from its own code (the guide says to call `Validate_All` yourself).

### 2.4 Latent exposure

Any future function declaration in a SPARK On specification whose (Off) body reaches `Consult` will fail the same way. The plan's lots 3 to 7 add procedures and `Boolean` data (guard, snapshot) only; a function that **reads** the guard is legal. The trap is a function that reaches the helpers. `prove_diff` catches it (§ 6).

## 3. Options

All spikes: legality = `gnatprove --mode=flow`; "proved" = `--mode=all --level=2`.

### 3.A Translate at render

SPARK-On code builds a key (`Kind`), a parameter and the English default: pure. An Off renderer translates, on the pattern of `I18n.Parse_Messages` (B-I18N-1, T3-6a).

- **Spike `/tmp/spkA`**: `Val.Not_Empty` and `Val.Max_Length` with the body **SPARK_Mode On**, returning `Result (Ok, Message (Kind, Param, Default))`, with a `Post`; `Render.Localized` (Off) calls the seam and writes the guard. Result: legal, the postcondition proved, 0 unproved. The validators can leave the "body Off" state.
- **Types that change**: the error of `Single_Results` (today `Aclida.Errors.String_Error`, one `Message`, in `libs/common`) must carry key, context, parameters and default (a record on the model of `Call_Sites.Translated_Text`, `Diagnostics`' own text). So `Validation_Failure`, `Add_Error`, `Get_Error`, `Get_All_Errors` and the aggregate change; `root_command.adb:4386` and `:4602` (the `Val.Validation_Result` consumers) translate at their render.
- **Behaviour and requirement impact, in three parts.**
  - (a) *What the requirement text says.* `llr_16_i18n.4` (`requirements/llr/llr_16_i18n.yaml`, statement 4) fixes the parameter contract (as-is, unformatted, fixed per-msgid order), the verbatim rendering of the callback's return value, and the plural tuple. It says **nothing about when** a message is translated and nothing about "exactly once, at the call". `llr_16_i18n.3` says that "every framework-rendered translatable message" is produced by invoking the callback and rendered verbatim; it too does not fix the moment. An earlier version of this note read a timing rule into `.4`. That was wrong.
  - (b) *What the tests and the observable behaviour are today.* The built-in validators return a `Validation_Result` whose message is **already translated**: `Test_Validation_Pattern_Callback_Params` (`aclida_i18n_tests.adb:1534`, `--@covers llr_16_i18n.4`) installs a callback, calls `Matches_Pattern`, reads `Errs.Get_Message (Get_Error (R))` and asserts the callback's text, one seam call, the msgid and the parameter. `Test_Validation_Value_Check_Messages_Identity_Exact` (`--@covers llr_16_i18n.1`) pins the identity text. An application that prints `Get_Message` or `Get_All_Errors` therefore prints translated text today. That is observable behaviour, pinned by tests, not by the requirement text.
  - (c) *What A would change.* `Get_Message` (in `libs/common`, SPARK) and `Get_All_Errors` cannot consult the seam. Under A they return the **English default**; the translated text exists only through a render step that the application must call (for example a new Off `Validation.Localized_Message (Error)`). An application that prints the result as it does today gets untranslated text. The two tests above are re-pointed at the render function; the callback-count assertion moves with them.
  - *Does A need an LLR change?* Not forced, but not decided by the text alone: it depends on the rendering contract that A defines. If A publishes a render function and states that the raw accessors carry the default text, then `.3` ("framework-rendered") and `.4` (parameters, verbatim) still hold as written, because the framework renders through that function; a one-sentence clarification of `.3` (a validator's error value carries its default text, and `Localized_Message` is its rendering) is advisable for traceability, and the guide (`api-validation.md`) and the inventory row N of `docs/tech-specs/i18n.md` must state the contract. If the contract were "the accessors return translated text" (today's behaviour), A cannot satisfy it. So the open point is the contract, not a pinned LLR sentence: a human decision (Q-S2).
- Public API: breaking (free pre-release, AGENTS.md "PROJECT STATUS").
- Baseline impact: could improve (the validator bodies could leave the Off state); not measured.
- Cost: **L** (validation spec/body, `Aggregate_Result`, the common error or a new error type, 2 `root_command` sites, new Off render unit with the msgid literals for the `.pot` extractor, about 8 tests, an optional clarification of `llr_16_i18n.3`, guide `api-validation.md`, inventory row N).
- § H conformity: containment, guard and record are untouched (the render is Off and uses `Consult`). It changes the *moment* of translation for 8 messages, which § H does not decide and the LLR text does not fix; the observable change is in (c) above, so it is a human decision on the rendering contract (Q-S2).

### 3.B Errors as values through the result

`Consult` returns `(Text, Failed)`; the flag travels in the validator's result; the run records it.

- **Spike `/tmp/spkB`**: `Seam.Consult` reads the guard and returns `Translation (Value, Failed)`; `Val.Result` has a `Translator_Failed` field; the run sets the guard when the flag is true. Legal, 0 findings (the function only reads the guard).
- **The flaw is not legality, it is reach.** The validators are called by the application, not by the framework. The result goes back to the application, which never hands it to the run. So the failure is **never recorded** and the guard is never set. The § H record (numbered `callback-error`, exit 3, disabled for the rest of the run) is lost for these 11 entry points, and inside one `Validate_All` the translator is called again after it failed (the guard is not yet set). This resembles the silent fallback of study Option B, which the human rejected (H.Q1), but it is an analogy, not an equivalence: B here would still use the default text and could record the failure when the application returns the result to the run; when it does not (the usual case for these validators), B also loses the immediate guard and the numbered report that Option B of the study kept inside the run.
- Signatures: `Tr_*` get a second family returning a record (the 322 existing call sites are not touched), `Validation_Result` gains a field, `String_Validator_Function` is unchanged.
- Verdict: **forces a behaviour change** for these entry points (no guaranteed record or guard; reporting depends on the application). Not recommended.

### 3.C `Side_Effects` aspect (SPARK function with side effects)

- **Support**: gnatprove 15.1 accepts `with Side_Effects` (the crate already requires `gnatprove ^15.1.0`); GNAT 15.2 compiles it, including `'Access` to a plain access type (`gprbuild` of `/tmp/spkC`, no message).
- **Spike `/tmp/spkC`** and the real unit (§ 3.F):
  - the 11 declarations with `Side_Effects`: the E0005 of the declarations disappears;
  - the effect stays **visible**: a SPARK caller with `Global => null` is rejected (`"guard.flag" must be listed in the Global aspect of "Main"`). Honest;
  - a call is legal **only as the right-hand side of an assignment statement**: not in an expression or a contract (`E0018: call to a function with side effects outside of assignment or object declaration`), **not in a declarative part** (`E0018 … in declarative part`);
  - `Not_Empty'Access` from SPARK code is illegal (`access to function with side effects is not allowed in SPARK`), and the aspect **cannot be put on an access-to-function type** (`aspect "Side_Effects" must apply to a subprogram`). So `String_Validator_Function` cannot carry it, and the documented use `Add_String_Validator (Chain, Not_Empty'Access)` is legal only from non-SPARK callers (it compiles in Ada);
  - it propagates: `Apply`, `Validate_All`, `Validate_First_Failure` need it as well (already in the 11); any future SPARK caller needs the guard in its own `Global` and an assignment form. The guard is a variable of the Off private package `Translator_Failure`, so such a caller would name a non-SPARK variable in its `Global` (not spiked: no such caller exists).
- Behaviour: none. Public API: none for Ada callers (the aspect has no Ada meaning). Finding set against the baseline: unchanged (measured, § 3.F); the count of previously proved checks was not compared (§ 8).
- Cost: **S**. Conformity with § H: yes. With ADR-0003: yes (the effect is declared, not hidden).
- Downside: newer feature, strong caller restrictions, spreads to every later SPARK-spec function that translates.

### 3.D Declarations Off

The 11 declarations get `with SPARK_Mode => Off` in the SPARK On specification. Same shape as B-VAL-1 (`Empty_Validators`, `Count_Of_Validators`, `Append_Validator`: "Off operations declared in the SPARK On specification").

- **Spike `/tmp/spkD`**: legal; a SPARK caller of the Off function is rejected (`"Not_Empty" is not allowed in SPARK (due to entity declared with SPARK_Mode Off)`), so nothing can rely on a pure view of it. Honest: it claims nothing.
- Real unit (§ 3.F): the 11 errors are gone and the unit is analysed again.
- Behaviour: none. Public API: none. No SPARK caller exists, so nothing is lost. **Finding set against the baseline: unchanged** (measured, § 3.F; the count of proved checks was not compared, § 8): the unit proves nothing today either (its body is Off; the report lists every subprogram as `skipped; body is SPARK_Mode => Off`).
- Cost: **S** (11 aspects, one boundary entry, one ADR note). Conformity with § H: yes. With ADR-0003 / `docs/proof/boundaries.md` rules: yes ("explicit, documented `SPARK_Mode => Off` boundary", entry added in the same commit).

### 3.E Other candidates

- **E1. Guard as an abstract state of a SPARK package (`Abstract_State => State`, with or without `External`), the write done by a procedure with `Global => (Output => State)`, called by the Off `Contain`.** Spike `/tmp/spkE`: the 11-function shape is **accepted, E0005 disappears**. But a SPARK procedure `Main` with `Global => null` that calls the function is **also accepted**: GNATprove does not propagate the declared effect of the SPARK-spec procedure through the Off caller (`seam.ali`: `EK_GLOBALS seam__tr … proper_output 0`). That is a **hidden effect** the proof does not see: exactly what the human refused. Not an option, and worth a note in § 6 (do not model the guard this way).
- **E2. A function with `Global => (Output => …)`**: rejected by the front end (`E0014: global mode "Output" is not applicable to function`).
- **E3. Guard read-only in the functions, write done by the run after the function returns.** The function must leave a trace; the only honest trace is the result (= B). A global write is the problem itself.
- **E4. Make the validators procedures** (`Global => (In_Out => …)`, as ADR-0042's `User_Code.World` does for callback dispatch). Honest, but `String_Validator_Function` is a function access type and the functions are the public API: a rewrite for no gain over D.
- **E5. Access-to-function to the seam with an access-type contract that says no `Global`.** It is the admitted lie by another name. Refused.

### 3.F Real-unit spikes (`/tmp/spkR`)

An extending project (`extends aclida_cli.gpr`, its own object directory under `/tmp`, a private copy of the VC cache) overrides `aclida-cli-validation.ads`; nothing under the repository is written. Each of D and C is a whole-crate `cli` proof (about 10 min wall, 30 min CPU, `-j6`, on a loaded machine): it was the only way to compare with the baseline, since `-u` does not restrict an extending project. The two runs have exactly the baseline's finding set. That shows no new finding and no new error; it does **not** show an identical count of previously proved checks (the baseline records findings only, so a lost proved check would not appear). Limitation kept in § 8.

| Variant | Result on the real unit |
|---|---|
| control (unmodified) | the 11 functions, E0005, as in the log |
| D: 11 x `with SPARK_Mode => Off` | `gnatprove --no-subprojects -k` of the whole `cli` crate: **131 findings, 0 errors**; findings compared with `tools/proof_baseline/cli.txt` by the repository's own normaliser: **0 new, 0 fixed** (identical set). The unit is analysed again. |
| C: 11 x `with Side_Effects` | same run: **131 findings, 0 errors, 0 new, 0 fixed** against the baseline. |

## 4. Option table

| Option | Spike | Legal | Proved | Behaviour change vs § H | Public API | Baseline | Cost | ADR-0003 honest |
|---|---|---|---|---|---|---|---|---|
| A render | `spkA` | yes | yes (Post, body On) | none to § H; observable: raw validator messages become English, translated text only through a new render call (tests re-pointed; LLR text not contradicted, contract to define) | breaking | could improve (not measured) | L | yes |
| B result flag | `spkB` | yes | n/a | **yes**: record and guard only if the application returns the result to the run | field added | same | M | yes, but loses § H |
| C Side_Effects | `spkC`, real | yes | n/a | none | none (Ada) | same | S | yes |
| D Off declarations | `spkD`, real | yes | n/a | none | none | same | S | yes (precedent B-VAL-1) |
| E1 abstract state | `spkE` | accepted | n/a | none | none | same | S | **no: hides the effect** |
| E2 / E4 / E5 | `spkE` | rejected / API rewrite / lie | | | | | | no |

## 5. Recommendation

**D, now. A later, only if the human wants the validators proved.**

Reasons:

1. No behaviour change: § H is untouched (contain in the helpers, numbered record, guard disabled for the rest of the run, restored on rollback). B can lose the record and the guard depending on the application, and A changes the observable text of raw validator results unless a render call is made.
2. The proof stays honest. Nothing is claimed about the 11 functions; they are outside SPARK by declaration, like the B-VAL-1 operations. Nothing is lost: their body was never analysed, and no SPARK unit calls them.
3. It scales. C makes every later SPARK-spec function that translates carry the aspect and forces its callers into the assignment form; D is one line and one register entry.
4. It restores the analysis of the unit (today the whole unit is skipped).

C is an acceptable alternative if the human prefers the effect to stay machine-visible (and accepts the caller restrictions). E1 must not be used.

A is the "right design" in the AGENTS.md sense (the validators become provable, matching B-I18N-1), but it changes what an application that prints a validator result sees, and it needs a rendering contract (Q-S2): it deserves its own decision and lot, not a fix inside L1.

## 6. Questions for the human

- **Q-S1. How to clear the 33 legality errors in L1?**
  - (a) D: 11 declarations `SPARK_Mode => Off`, boundary entry B-VAL-2, ADR-0042 note **(recommended)**.
  - (b) C: `Side_Effects` on the 11 declarations.
  - (c) A now: translate at render, in L1 (cost L; changes the observable text of raw validator results; needs a rendering contract).
  - (d) B: flag in the result. The numbered record and the guard are not guaranteed: they follow only when the application returns the result to the run, and the usual case (these validators are called by the application) loses both. This resembles the silent fallback that H.Q1 rejected, but it is an analogy, not an equivalence (§ 3.B).
- **Q-S2. Do the built-in validators ever need to be in SPARK, and under which rendering contract?**
  - (a) No: they stay a documented Off boundary, messages translated at the call as today **(recommended)**.
  - (b) Yes, later, as its own task (A), with the contract "a validator result carries the English default; the application renders it through `Validation.Localized_Message`". Consequence: `Get_Message` / `Get_All_Errors` return untranslated text; tests re-pointed; `llr_16_i18n.3` gets a clarifying sentence (optional), guide and inventory updated.
  - (c) Yes, with the contract "the raw accessors keep returning translated text": not achievable under A (the SPARK accessors cannot consult the seam), so it would need D or C instead.
- **Q-S3. Rule for later lots.** A function declared in a SPARK On specification must not reach `Consult`: it is declared Off and registered in `docs/proof/boundaries.md`, and `prove_diff` is a gate of lots 4 to 7 (not only `gmake prove` of the I18n units). Accept **(recommended)**, or choose C as the standing rule?
- **Q-S4. Correction of the study.** Accept that `study.md` § 3.1 (last bullet) and § 7 (third bullet) are corrected: `validation.adb` is Off, so no SPARK-On unit relies on the "no exception from the callee" assumption in it. Accept **(recommended)**.

## 7. Impact on the lots

L1 (committed, `8a0c6e29`):

- `Call_Sites`, `Contain`, `Translator_Failure`, tests: **no change**.
- With D: `libs/cli/src/aclida-cli-validation.ads` (11 aspects); `docs/proof/boundaries.md` (entry B-VAL-2, "Off operations declared in the SPARK On specification", status in force, not-claimed list: the 11 functions are not analysed, they consult the translator and may set the guard); B-CB-3 "Why Off" gains a sentence naming them; `docs/adr/0042` amendment gets one sentence; `workflow/t3-11/study.md` § 3.1 (last bullet) and § 7 corrected.
- No requirement, no test, no `.pot` change (msgids unchanged).
- Gate: re-run `tools/prove_diff.sh cli` after the change (measured on the spike copy: 131 findings, 0 new, 0 errors; proved-check count not compared, § 8).

Lots 4 to 7:

- Lot 3 (guard accessors): procedures and a `Boolean` read: legal.
- Lot 4 (run, observer): all in `root_command` (Off): no effect.
- Lot 5 (rollback): the snapshot type of `middleware_chain.ads` gets a `Boolean` field (data): legal. A function that *reads* the guard is legal.
- Lot 7: the gate "`gmake prove` for the I18n units" must become `prove_diff` on the whole `cli` crate, because the finding appeared in `Validation`, not in `I18n`.
- Rule (Q-S3) for any new SPARK-spec function that translates.

## 8. Spikes and method

| Dir | What | Result |
|---|---|---|
| `/tmp/spk0` | control: SPARK spec, Off body, Off `Call_Sites`-like chain writing a variable | E0005, same as the repository |
| `/tmp/spkA` | A: key + default, body On, Off renderer | legal, proved |
| `/tmp/spkB` | B: `(Value, Failed)` | legal |
| `/tmp/spkC` | C: `Side_Effects`, plus SPARK callers | legal; E0018 in expression and declarative part; no `'Access`; effect visible |
| `/tmp/spkD` | D: `with SPARK_Mode => Off` on the declarations | legal; SPARK caller rejected |
| `/tmp/spkE` | E: abstract state | accepted, **effect hidden** (`Global => null` caller accepted) |
| `/tmp/spkR` | the real `validation.ads`, extending project, own object directory | § 3.F |

Commands: `cd libs/cli && timeout --kill-after=30 600 alr exec -- gnatprove -P /tmp/<spk>/spk.gpr --mode=flow|all --level=2 -j2`. The `.ali` `GG` lines of `/tmp/spkE/obj/gnatprove/*.ali` are the evidence for E1.

Not done:

- No spike of a SPARK caller naming `Disabled_Flag` (a variable of an Off package) in its `Global` under C.
- No measurement of A's cost beyond the file count above.
- **Limitation.** An identical finding set (D and C) does not establish an identical count of previously proved checks: `tools/proof_baseline/cli.txt` lists findings only, and the proved-check total of `validation.ads` before L1 was not measured. The argument that nothing proved is lost rests on the repository report (every subprogram of the unit is `skipped; body is SPARK_Mode => Off`, so none of its bodies yielded a proved check) and on the 11 declarations carrying no contract. A before/after comparison of the `Total` row of `gnatprove.out` for the `cli` crate would close it; it was not done.
