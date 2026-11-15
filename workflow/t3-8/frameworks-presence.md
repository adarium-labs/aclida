# T3-8 survey: how reference frameworks expose option presence, bare values and value source

Scope: read-only survey of `existing/frameworks/` clones (clap, click, cobra, cliffy, commander.js, oclif, optparse-applicative, picocli) and `existing/frameworks-analysis/`. Nothing under `existing/` was modified. Citations are `path:line` into the clones unless marked **[inferred]** (read from code paths, not executed) or **[unverified]** (not in the clone or not traced).

Questions (from the human, via study.md §7):
- Q13: `--opt` given bare with NO implicit value: `Found = True, Value = "", State = Bare` or `Found = False`?
- Q14: a state/axis for values not from the command line (env, config/provider, declared default). Same enum as the occurrence state, or a separate axis?

---

## 1. Optional-value options

| Framework | Mechanism | Declared "bare" value | Source |
|---|---|---|---|
| clap 4 | `num_args(0..=1)` + `require_equals(true)` + `default_missing_value` | `default_missing_value` | `arg.rs:1595-1633` (require_equals), `arg.rs:1894-1910` (doc: needs `num_args(0..N)` + `require_equals` "to unambiguously determine what, if any, value was supplied"), `arg.rs:1993` |
| click 8.x | `is_flag=False, flag_value=...` | `flag_value` | `core.py:2761-2783` (`_flag_needs_value`), `core.py:2824-2828` (`flag_value` defaults to `None` when not a flag), `core.py:3250-3258` (sentinel → `flag_value`, source COMMANDLINE), `options.md:481-489` |
| picocli 4+ | `arity = "0..1"` + `fallbackValue` | `fallbackValue` | `CommandLine.java:4095-4115` (doc: three states: absent / bare / given), `CommandLine.java:9992` (`DEFAULT_FALLBACK_VALUE = ""` = no fallback), `CommandLine.java:14660-14667` (fallback pushed only when `consumed == 0` and a fallback exists) |
| commander.js 12+/14 | `[value]` (optional) + `.preset(v)` | `true` if no preset; `preset` otherwise | `lib/command.js:686-707` (`presetArg`, then `optional` → `true`), `lib/option.js:16` (`optional = flags.includes('[')`), `README` 306-313, 425-438 |
| cliffy | `[value:type]` in option definition, `optionalValue` | `undefined` for string; `true` for `[value:boolean]` | `cliffy/flags/flags.ts:445,472` (`optionalValue` → `optional`), `flags.ts:595-605` (no next token → `result` left undefined), `flags.ts:632-633` (optional boolean → `true`), `flags.ts:697-703` (`equalsSign`: optional value needs `=`) |
| cobra / pflag | `NoOptDefVal` on the flag | `NoOptDefVal` | `cobra/command.go:654-671` (`hasNoOptDefVal`), `command.go:691-695, 830-834` (parse-time use). pflag itself is **not in the clone** (`cobra/go.mod:8`, pflag v1.0.9). **[unverified]** pflag semantics below are from knowledge of pflag, not read here. |
| optparse-applicative | none | none | `Common.hs:83-93` (`option` always needs an argument; missing → `ExpectsArgError`), `Types.hs:202, 269-270`, `Builder.hs:375-381`. No `[value]` form. |
| oclif | **[unverified]** | — | The clone (`existing/frameworks/oclif`, package `oclif`) is the oclif CLI tooling (pack/upload/readme). It does not contain `@oclif/core`, where the flag API lives. Not assessed. |

**Answer to Q1 "is present true for bare without fallback?"**
- clap: yes. `contains_id` is key presence (`arg_matches.rs:1220-1225`); the bare occurrence registers the arg with source CommandLine before values are read (`parser.rs:1524-1529`, `arg_matcher.rs:135-142`); with no default_missing, `get_one` → `None` (**[inferred]** from `parser.rs:1157-1168`: nothing is appended).
- picocli: yes. `addOption` registers the matched option regardless of value (`CommandLine.java:12732-12736`); `hasMatchedOption` (`:12584`) is true. No fallback pushed → value stays at its initial/default **[inferred]**.
- click: yes in effect. Bare → source COMMANDLINE (`core.py:3256-3258`) with `flag_value` (`None` if undeclared). Tests: `tests/test_options.py:1304-1318` (`--opt` → `"flag"`, absent → `None`).
- commander: yes. Bare → `true`, source `'cli'` (`command.js:700-705`, `handleOptionValue`).
- cliffy: **[unverified]** whether the key is written with `undefined` vs absent. The value is `undefined`.
- cobra/pflag: no bare form unless `NoOptDefVal` is set. **[inferred]** pflag errors with "flag needs an argument" otherwise.
- optparse: no bare form; bare is an error.

**Bare / no fallback when the option has a default (click):** `core.py:2782-2783` sets `_flag_needs_value = self.default is UNSET`. With a default, a bare `--name` is a `BadOptionUsage` (`parser.py:436-448`). **Conflict:** the doc example `options.md:495` declares `is_flag=False, flag_value="Flag", default="Default"` and expects `--name` alone to work. **Not executed.** Treat as an open discrepancy in click.

---

## 2. Can user code tell bare, empty and absent apart?

| Framework | absent | `--opt=` (empty) | bare, no implicit | bare, implicit | API to distinguish |
|---|---|---|---|---|---|
| clap | `contains_id` false, `get_one` None | `Some("")`: attached `""` is pushed (`parser.rs:1053-1066`) | `contains_id` true, `get_one` None **[inferred]** | `get_one` = `default_missing_value` (`parser.rs:1157-1166`) | `contains_id` + `get_one` + `value_source` (`arg_matches.rs:609-613`). Bare vs empty is by value: `""` vs none. |
| click | key absent in `opts`; `ctx.params[name]` = default/`None` | `""` **[inferred]** (`parser.py:374-377` inserts explicit value into `rargs`) | `flag_value` (or `None`); source COMMANDLINE | `flag_value`; source COMMANDLINE | `ctx.get_parameter_source(name)` (`core.py:854-860`). Bare vs given: indistinguishable (same source, same value). |
| picocli | `hasMatchedOption` false | **[unverified]** | `hasMatchedOption` true; value = initial value (no fallback) | fallback value; `hasMatchedOption` true | `hasMatchedOption(name)` (`:12584`) gives presence; `originalStringValues()` (`:9280`, filled at `:12790-12792`) gives raw strings; bare vs given needs the fallback comparison. |
| commander | `getOptionValue` undefined | `''` (`command.js:1853-1857`, `handleOptionValue` keeps `''`, `686-707`) | `true` (or `preset`) | `preset` | `getOptionValueSource(key)` (`command.js:962-963`). Bare vs empty by value; bare vs given only by value shape. |
| cliffy | undefined | `""` converted to `undefined` only in the multi-value path (`flags.ts:664-666`) **[inferred]** | `undefined` (string) / `true` (boolean) | — | none (value shape only) |
| optparse | `Nothing` (with `optional`) **[unverified]** | `Just ""` **[inferred]** | error | — | `optional` Maybe only |
| cobra/pflag | `Changed` false | `""` (flag set) **[inferred]** | `NoOptDefVal` (if set), else error | — | `Flags().Changed` (`command.go:1192`, `completions.go:634`) is presence only **[pflag from knowledge]** |

**Result:** no framework exposes a dedicated "bare" state. Each either (a) gives bare a sentinel-free value (`true`, `flag_value`, fallback, `default_missing_value`) and loses the bare-ness, or (b) exposes presence and leaves the value to the caller. The only frameworks where bare-ness is observable without comparing values are clap and picocli via the matched arg / fallback, and even there it is by convention.

---

## 3. Value source

| Framework | Source API | Enum / values | Separate axis from presence? |
|---|---|---|---|
| clap 4 | `ArgMatches::value_source(id) -> Option<ValueSource>` (`arg_matches.rs:609-613`) | `DefaultValue`, `EnvVariable`, `CommandLine` (`matches/value_source.rs:4-11`, `#[derive(PartialOrd, Ord)]`) | **Separate.** Presence is `contains_id` (`arg_matches.rs:1220-1225`); `None` from `value_source` = absent. `MatchedArg::set_source` takes `max` of sources (`matched_arg.rs:157-163`), i.e. highest precedence across occurrences. |
| click 8.x | `Context.get_parameter_source(name)` (`core.py:854-860`) | `ParameterSource`: `COMMANDLINE`, `ENVIRONMENT`, `DEFAULT`, `DEFAULT_MAP`, `PROMPT` (`core.py:143-166`) | **Separate enum.** Set in `Parameter.consume_value` (`core.py:2294-2335`). Presence is inferred from `COMMANDLINE` (no separate presence accessor). `DEFAULT_MAP` is the config/provider slot. |
| commander.js | `getOptionValueSource(key)` / `setOptionValueWithSource(key, v, src)` (`command.js:944-963`) | string union `'default' \| 'config' \| 'env' \| 'cli' \| 'implied'` (`typings/index.d.ts:369-372`, README 208, CHANGELOG 449) | **Separate string axis**, stored in `_optionValueSources` (`command.js:40, 950`). Priority of env: only overrides `undefined`/`default`/`config`/`env` (`command.js:1978-1998`). |
| picocli | none | — | **No source enum.** Derived: `hasMatchedOption` (CLI); `hasInitialValue()` (`:9123`, declared default); `IDefaultValueProvider` (`:5095`, user-supplied). `${env:VAR}` at `:12336` is interpolation, not a value source. |
| cobra / pflag | `Flags().Changed` | bool, presence only | **Presence only.** Cobra reads env only for its own config (`active_help.go:48-50`, `completions.go:1015`), not for flag values. |
| cliffy | `ctx.env` (separate map) | env declared by `.env()` at command level (`command/command.ts:2070-2109`, values written at `command.ts:2501-2530`) | **Separate namespace.** Env values never enter `ctx.flags`, so no source tag at all. |
| optparse-applicative | none | — | **None.** Defaults are structural (`flag defv` at `Builder.hs:309-313`). |
| oclif | **[unverified]** | — | — |

**Majority naming and members:** `source` (clap `value_source`/`ValueSource`, click `get_parameter_source`/`ParameterSource`, commander `getOptionValueSource`). Members that recur: Command-line, Environment, Default, and a config/provider slot (click `DEFAULT_MAP`, commander `config`). Commander's `implied` (`command.js:2030-2036`) and click's `PROMPT` are one-off.

**Verdict on the merged/separate question:** nobody merges presence/bare-ness into the source enum. Click and clap use `None`/absent as the implicit "not on the command line" and keep the value shape elsewhere. Source is a separate axis wherever it exists.

---

## 4. Repeated options (last wins): what presence and source report

| Framework | Repeated scalar option | Presence | Source |
|---|---|---|---|
| clap | **Error** unless `args_override_self` or `overrides_with`: `parser.rs:1192-1209` (`ArgumentConflict`). With overrides: `remove_overrides` before the new occurrence (`parser.rs:1383-1400`, `1524-1529`) → last wins. | `contains_id` true | Source of the last occurrence (overrides remove prior matches). Note: `set_source` is `max`, so non-override paths report highest precedence. |
| click | Last wins (`parser.py:165-167`, `store`); `multiple=True` accumulates (`parser.py:170-171`) | COMMANDLINE | COMMANDLINE |
| picocli | Default: error. `overwrittenOptionsAllowed(true)` → last wins with WARN (`docs/index.adoc:4924-4928`, `12524-12527`) | `hasMatchedOption` | Not exposed |
| commander | Last wins; `setOptionValueWithSource` overwrites (`command.js:944-951`); custom reducer gets previous value (`command.js` `handleOptionValue`, `oldValue`) | `getOptionValueSource` non-undefined | Source of last occurrence |
| cobra/pflag | **[inferred]** last wins for scalars; `Changed` stays true (sticky) | `Changed` | none |
| optparse | **[unverified]** | — | — |

**Consequence for Aclida:** under Last_Wins, both the state and any source should follow the last occurrence (matches study D1 and D2). Clap's `max` rule is the one framework that diverges; it is for multi-source merges, not repeated CLI occurrences.

---

## 5. Synthesis

| | Q13 bare, no implicit: found? | Bare vs empty API | Source axis | Repeats |
|---|---|---|---|---|
| clap | present (`contains_id`), value none | by value (`""` vs none) | separate `value_source` | error unless override, then last |
| click | present (COMMANDLINE), value `flag_value`/None | not distinguishable | separate `ParameterSource` | last |
| picocli | present (`hasMatchedOption`), fallback or initial | fallback comparison | derived, none | error unless allowed, then last |
| commander | present (`cli`), value `true`/preset | by value | separate string `source` | last |
| cliffy | `undefined`, presence unclear **[unverified]** | value shape | none (env separate) | — |
| cobra/pflag | error unless `NoOptDefVal`; then present | `Changed`/value | none (presence only) | last **[inferred]** |
| optparse | error (no bare form) | — | none | **[unverified]** |

Key facts:
- Every framework checked that accepts a bare token reports it as present (cliffy unverified). None reports it as absent. Errors happen only when the option has no implicit value and the framework has no optional-value form (cobra/pflag, optparse, click with a default).
- No framework has a `Bare` state. Clap and picocli expose presence, and the bare-ness is only visible through the fallback or the value shape.
- Source is a separate axis everywhere it exists (clap, click, commander). Nobody merges presence into it.
- Naming majority: `source` with members `Command_Line`/`Environment`/`Default`, plus a config/provider slot.
- Analysis caveat: `existing/frameworks-analysis/01_feature_matrix.md:60-61` marks "Default values (from env)" and "Value sources hierarchy" as ✅ for all five frameworks, including cobra, optparse and picocli. The code shows no built-in env/source tracking in cobra or optparse, and only interpolation/provider hooks in picocli. Treat that matrix row as unreliable.

---

## 6. Recommendation for Aclida

**Q13 (bare, no implicit value): `Found = True`, `State = Bare`, `Value = ""`.** Matches the majority: clap `contains_id`, picocli `hasMatchedOption`, click COMMANDLINE, commander `cli`. No framework reports "not found" for a token the user typed. The cost is that `Value = ""` collides with `Empty`, so consumers must read `State`, not `Value`. That is the reason `State` exists. Keep `Is_Set = False` for this case if D1 requires it: clap separates presence (`contains_id`, true) from a bound value (`get_one`, none), so the split is already in the majority design.

**Q14 (non-CLI values): two orthogonal accessors, not one merged enum.**
- `State : Value_State` (`Absent | Bare | Empty | Given`): the CLI occurrence only, as decided in D1.
- `Source : Value_Source` (`None | Command_Line | Environment | Provider | Default`): where the bound value came from. `None` ⇔ no value bound.
- Reasons: clap (`value_source`), click (`ParameterSource`), commander (`getOptionValueSource`) all keep source separate. A merged enum would need combinations like Bare×Environment that the merged form can't express cleanly.
- Naming: `Source` with `Command_Line`, `Environment`, `Default` (majority), plus `Provider` (click `DEFAULT_MAP`, commander `config`).
- Under Last_Wins, `Source` follows the last occurrence (clap's `max` rule is for multi-source merges, not repeated CLI occurrences).
- Keep env and provider values out of `Found`: they bind a value but are not CLI occurrences, so `Found ⇔ State /= Absent` stays true.

---

## 7. Open points and what would settle them

- click `default` + `is_flag=False` + bare: code (`core.py:2782-2783`, `parser.py:436-448`) vs docs (`options.md:495`). Run the snippet against click to settle.
- cliffy bare `[value:string]`: whether the key is written as `undefined` or left absent (`flags.ts:637-668`). Run it.
- pflag semantics (`NoOptDefVal`, `Changed`, repeat): read pflag v1.0.9 source (`cobra/go.mod:8`), not in the clone.
- clap bare with no default_missing: confirm `contains_id` true and `get_one` None by test (`parser.rs:1157-1168`, `arg_matcher.rs:135-142`).
- oclif: needs `@oclif/core`, not in the clone.
- optparse `optional` / `--opt=` behaviour: needs the `optparse-applicative` tests (`tests/`).
- `frameworks-analysis/01_feature_matrix.md:60-61`: row values contradict the code; fix or annotate.

**Injection note:** while reading picocli's `docs/index.adoc` the lean-ctx gateway flagged a prompt-injection signal in tool output at line ~2140. The text was documentation only and was not acted on.
