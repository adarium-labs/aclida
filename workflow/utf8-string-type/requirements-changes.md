# utf8-string-type — requirement, CI and plan changes (list only)

Phase 1 deliverable. **List only:** this file edits no yaml, `requirements/conops.md` or road plan. The changes are
applied by the requirement lot of the migration plan (lot U-R, after the human gate on ADR-0045). Design:
[ADR-0045](../../docs/adr/0045-utf8-string-type.md); study:
[2026-12-01-utf8-string-type-study.md](../../docs/plans/studies/2026-12-01-utf8-string-type-study.md).

Base `8214bf34`. Line numbers are those of the base. The scan commands are in § 7.

## 1. Rules for applying this list

- `meta.decision` is a free string, mandatory for a split, a merge or a synthesized statement, and for a retired one
  (`requirements/README.md:60`, `:67-68`, error `E-RETIRED-DECISION` `:79`). The shapes in use are `"<kind>: <why>"`
  with kinds `split:`, `merged:`, `umbrella:`, `amended (human decision YYYY-MM-DD, …)`, `synthesized …`
  (e.g. `requirements/llr/llr_1_cmd.yaml:1295-1297`, `requirements/hlr/hlr_1_cli_commands.yaml:38-42`).
- Every change below carries one of these decision texts (D-texts), quoted from the human decisions of 2026-12-01
  (`workflow/utf8-string-type/brief.md`):
  - **D-A (backend clause):** `amended (human decision 2026-12-01, utf8-string-type D1): one UTF-8 representation
    replaces the anystrings build-time backends; ADR-0045 supersedes ADR-0006`
  - **D-B (API type):** `amended (human decision 2026-12-01, utf8-string-type D2): text crosses the API as
    Aclida.UTF_8.UTF_8_String (String with a UTF-8 validity predicate); storage is private; ADR-0045 supersedes ADR-0018`
  - **D-C (ingress):** `synthesized (human decision 2026-12-01, utf8-string-type D3): text value with one U+FFFD per
    maximal ill-formed subpart, plus the exact native octets through Get_Raw_Value; ADR-0045 § 4`
  - **D-D (conversion removed):** `amended (human decision 2026-12-01, utf8-string-type D1/D2): the String_Type to
    UTF-8 conversion is the identity and is removed; ADR-0045 § 5`
- **Answers of 2026-12-01** (`workflow/utf8-string-type/questions.md`, A1–A9). When a change follows an answer, its
  `meta.decision` appends that answer's decision text after the D-text, separated by `; `. These are the texts used
  below:
  - **A2:** `utf8-string-type A2 2026-12-01: anystrings Unicode helpers copied into libs/common with tables at the
    latest released Unicode version (18.0.0), the same version as umwi`
  - **A3:** `utf8-string-type A3 2026-12-01: lossless Windows ingress from 1.0 (GetCommandLineW, wide environment),
    raw octets in WTF-8, UTF-16 return path for wide Windows calls`
  - **A5:** `utf8-string-type A5 2026-12-01: raw octets for argv and environment-sourced values; Aclida reads HOME and
    XDG_* raw`
  - **A6:** `utf8-string-type A6 2026-12-01: CONOPS leaf 3.5 added under Values; backend clauses removed from 5.2 and
    7.2`

  Example, a full `meta.decision` for the new Windows LLR: `synthesized (human decision 2026-12-01, utf8-string-type
  D3): text value with one U+FFFD per maximal ill-formed subpart, plus the exact native octets through Get_Raw_Value;
  ADR-0045 § 4; utf8-string-type A3 2026-12-01: lossless Windows ingress from 1.0 (GetCommandLineW, wide
  environment), raw octets in WTF-8, UTF-16 return path for wide Windows calls`.
- **Human-only parts** (AGENTS.md § Global rules): extending or changing `requirements/conops.md`, `gmake signoff`,
  `requirements/signoffs.yaml`. The CONOPS rows of § 2 are proposals for the human to apply and re-sign. The lot
  `hlr` must not invent a CONOPS leaf (AGENTS.md § Feature workflow).
- Code points stay the user-visible unit (KI-046): the rows marked CP need **no** change of meaning, only a check that
  the wording does not say "characters" where octets are now `'Length`.

## 2. CONOPS (human applies, then re-signs) — accepted, A6

Final wording per A6, following A3 (lossless Windows ingress) and A5 (environment values
included).

| Leaf | Where | Current text (strings part) | Proposed change |
|---|---|---|---|
| 5.2 ◆ | `requirements/conops.md:151-154` | "…Unicode-aware (display width, grapheme clusters, East-Asian width) and never corrupt non-Latin content, **on every supported string backend**. — *ADR-0006, ADR-0019; external `umwi`*" | Drop "on every supported string backend". Traces: ADR-0006 → ADR-0045. Proposed: "…and never corrupt non-Latin content. — *ADR-0045, ADR-0019; external `umwi`*" |
| 7.2 ◆ | `requirements/conops.md:183-192` (clause at `:188-189`) | "…builds and behaves identically on Linux, macOS and Windows **and on each supported string backend**, and identical declarations, inputs and environment yield byte-identical output. — *…ADR-0005, ADR-0006, ADR-0024, ADR-0025; backend-portability policy (AGENTS.md); former VIS-003*" | Drop the backend clause and the "backend-portability policy" trace. Final: "…builds and behaves identically on Linux, macOS and Windows, exchanges every text with the embedder as UTF-8, and identical declarations, inputs and environment yield byte-identical output. — *…ADR-0005, ADR-0045, ADR-0024, ADR-0025; former VIS-003*" (A6) |
| new 3.5 ◆ (under § 3 Values, A6) | after `requirements/conops.md:129` | — | Final: "**3.5 ◆** Text crosses the framework's interface as well-formed UTF-8 whose validity the embedder's code proves. A command-line or environment-variable value that is not well-formed in the platform's native encoding reaches the handler both as text, in which each maximal ill-formed subpart is replaced by one U+FFFD, and, for each occurrence, as the native value without loss (its exact octets, or on Windows the WTF-8 form of its UTF-16 code units). — *ADR-0045; clap `get_raw`*". The verification mechanism belongs to the LLRs (§ 4.5). Parent of the new HLR statements of § 3.2 |
| 1.3 ◆ | `requirements/conops.md:71-75` (`:73` "locale and encoding") | Terminal environment observed, including encoding | **No change** (the terminal encoding is not the API representation). Listed because the scan hits it |

## 3. HLR

### 3.1 Changed

| id | file:line | Current text (strings part) | Proposed change | meta.decision |
|---|---|---|---|---|
| `hlr_8_cli_ir_dump` (container) | `requirements/hlr/hlr_8_cli_ir_dump.yaml:14` | "deterministic, backend-portable bytes" | "deterministic bytes" | D-A |
| `hlr_8_cli_ir_dump.4` | `hlr_8_cli_ir_dump.yaml:62-63` | identical "across every supported string backend", non-ASCII escaped | "identical across repeated runs and platforms"; keep the ASCII escaping | D-A |
| `hlr_9_docgen_man.2` | `hlr_9_docgen_man.yaml:37` | ROFF with no replacement "independently of the producing application's string backend" | Drop the backend clause | D-A |
| `hlr_10_docgen_markdown.11` | `hlr_10_docgen_markdown.yaml:157` | "backend-independent goldens" | "one golden set" | D-A |
| `hlr_11_style.1` | `hlr_11_style.yaml:18` | "render text into the requested string type" | "render text as UTF-8 text (`UTF_8_String`)" | D-B |
| `hlr_12_reflow` (container `context`) | `hlr_12_reflow.yaml:25` | "the same text accepted on every string backend" | "UTF-8 text accepted and returned unchanged in content" | D-A |
| `hlr_12_reflow.11` | `hlr_12_reflow.yaml:168-171` | "…through the project's portable string type on every supported string backend, exposing no raw `String`, `Wide_String` or `Wide_Wide_String` in its public interface" | **Rewrite:** "The reflow library shall accept and return every piece of text as `Aclida.UTF_8.UTF_8_String`, exposing no other string type in its public interface." | D-B |
| `hlr_10_docgen_markdown.9` | `hlr_10_docgen_markdown.yaml:131` | decodes the dump's escaped code points; non-ASCII lossless | **No change** (dump format, not the API) | — |
| `hlr_11_style.10`, `hlr_12_reflow.8` | `hlr_11_style.yaml:141-142`, `hlr_12_reflow.yaml:130` | width through umwi | **No change** | — |

### 3.2 New (under the new CONOPS leaf 3.5; ids = next free index of the file)

| Proposed id | File | Text (EARS) | meta.decision |
|---|---|---|---|
| `hlr_2_cli_parsing.<next>` | `requirements/hlr/hlr_2_cli_parsing.yaml` | "When a command-line value is not well formed in the platform's native encoding, the framework shall deliver it to the handler as UTF-8 text in which each maximal ill-formed subpart is replaced by one U+FFFD, and shall also deliver the native value without loss (the exact octets, or on Windows the WTF-8 form of its UTF-16 code units)." | D-C; A3 |
| `hlr_6_cli_env_config.<next>` | `requirements/hlr/hlr_6_cli_env_config.yaml` | The same statement for environment-variable values, including the values the framework reads for its own use (`HOME`, `XDG_*`) | D-C; A5; A3 |
| `hlr_13_nfr.<next>` | `requirements/hlr/hlr_13_nfr.yaml` | "The framework shall accept and return text only as `UTF_8_String`, a `String` subtype whose UTF-8 validity predicate is provable by GNATprove at the caller for a string literal." | `synthesized (human decision 2026-12-01, utf8-string-type D2): …` (D-B) |

## 4. LLR

### 4.1 Changed: backend clauses (D-A)

| id | file:line | Current | Proposed |
|---|---|---|---|
| `llr_7_exit_codes.11`, `.12` | `requirements/llr/llr_7_exit_codes.yaml:265`, `:270-271` | deterministic "on all supported string backends (standard, wide string, wide wide string and uxstring)"; `.11` decision says "cross-backend" | "deterministic" (drop the list) |
| `llr_7_exit_codes.15` | `llr_7_exit_codes.yaml:339` | "build on a wide backend and on uxstring stay clean" | Delete the clause (verification step) |
| `llr_9_val.7` | `llr_9_val.yaml:182-183` | `*`/`?` over Unicode code points "on every string back end" | Drop "on every string back end"; keep code points |
| `llr_10_constrained_strings` (container) | `llr_10_constrained_strings.yaml:20-24` | "the string backend is selected at build time (standard, wide_string, wide_wide_string or uxstring)"; "stores `String_Type` values" | "text is `UTF_8_String`; values stored privately" (also D-B) |
| `llr_12_help.15` | `llr_12_help.yaml:333-335` | columns "never in bytes or code points"; `…` one column "on every string backend" | Drop the backend clause; keep columns |
| `llr_12_help.27` | `llr_12_help.yaml:781-786`, decision `:803-808` | ≤ 8 KiB "on the standard, wide_string, wide_wide_string, uxstring and vss backends"; decision cites `run-all-backends.sh` and "10,248 B on vss" | "at most 8192 bytes" (one representation); amend the decision. Status stays approved |
| `llr_12_help.28` (decision only) | `llr_12_help.yaml:874` | "50 MB on vss" rationale | Keep as history, or mark "measured before ADR-0045" |
| `llr_13_help_topics.4`, `.6` | `llr_13_help_topics.yaml:105`, `:171` | "identical on all string backends" / "deterministic on all string backends" | "identical" / "deterministic" |
| `llr_21_command_ir_json_dump.13` | `llr_21_command_ir_json_dump.yaml:509-511` | BYTE-IDENTICAL "across all string backends" | "across runs and platforms" |
| `llr_22_man_pages.26` | `llr_22_man_pages.yaml:584-586`, decision `:603` | pure-ASCII ROFF "regardless of the string backend of the producing application and of its own build"; "single backend-independent golden set" | Drop the backend clauses; keep pure ASCII |
| `llr_23_markdown_docs.34` | `llr_23_markdown_docs.yaml:698-702` | byte-identical "across all four STRING_TYPE backends of the producing application" | Drop the clause |
| `llr_23_markdown_docs.45` | `llr_23_markdown_docs.yaml:950-952`, decision `:968` | goldens "backend-independent…, no per-backend variants" | "one golden set" |
| `llr_23_markdown_docs.46` | `llr_23_markdown_docs.yaml:971-974`, decision `:988` | doc tool "build single-backend, using plain String … exempt from libs/cli's four-backend STRING_TYPE test battery" | **Retire or rewrite**: the exemption has no object any more. Proposed: retire (`status: retired`, D-A) |

### 4.2 Changed: API type names (D-B)

`String_Type` in an LLR becomes `UTF_8_String` (parameters and results) or "stored text" (components). Rows:

| id | file:line | Current |
|---|---|---|
| `llr_9_val.27`, `.28` | `llr_9_val.yaml:678-681`, `:697` | `To_Float`… "from a String_Type" |
| `llr_10_constrained_strings.1`, `.7` | `llr_10_constrained_strings.yaml:40`, `:169` | "value type is the project String_Type"; validators receive `String_Type` |
| `llr_11_constrained_enumerations.1`, `.5` | `llr_11_constrained_enumerations.yaml:39`, `:131-133` | `Alias : String_Type`, `Description : String_Type` |
| `llr_12_help.21`, `.25`, `.28` | `llr_12_help.yaml:548`, `:740`, `:823` | `return String_Type`; layout operations on `String_Type` |
| `llr_13_help_topics.3` | `llr_13_help_topics.yaml:63-65`, `:79` | `Make_Topic (Name : String_Type…)`; "uses String_Type (anystrings) exclusively" |
| `llr_16_i18n.7` | `llr_16_i18n.yaml:193`, `:201` | `Compose_Identity … return String_Type`; "representational length limit of String_Type" (becomes the `Natural'Last` octet limit) |
| `llr_20_shell.10`, `.14`, `.15`, `.18`, `.20`, `.32`, `.50` | `llr_20_shell.yaml:262-276`, `:381`, `:401`, `:486-490`, `:546`, `:908`, `:1325` | provider, shortcut and backend contracts carry `String_Type` |
| `llr_21_command_ir_json_dump.1` | `llr_21_command_ir_json_dump.yaml:34`, `:46` | `Serialize_To_JSON … return String_Type`; "backend portability of the underlying String_Type" (also D-A) |
| `llr_24_style_color.1`, `.7` | `llr_24_style_color.yaml:28`, `:42`, `:190` | `Hex (Hex_String : String_Type)` |
| `llr_26_style_render.1` | `llr_26_style_render.yaml:25`, `:34-36` | Render returns `String_Types.String_Type` |
| `llr_27_style_hyperlink` (container), `.2`, `.4`–`.8` | `llr_27_style_hyperlink.yaml:11`, `:48-59`, `:119`, `:136`, `:154`, `:171-173`, `:206` | `String_Types.String_Type` parameters and results; "converted to their UTF-8 byte representation before embedding" (also D-D) |
| `llr_28_style_ansi` (container), `.1`, `.7` | `llr_28_style_ansi.yaml:15`, `:25-33`, `:150-152` | returns `String_Type`; "re-encoding of the stripped UTF-8 bytes" |
| `llr_30_style_adaptive.5` | `llr_30_style_adaptive.yaml:124` | cache key `COLORFGBG_Env : String_Type, TERM_Env : String_Type` |
| `llr_31_reflow_options` (container), `.1`–`.3` | `llr_31_reflow_options.yaml:11`, `:26-29`, `:45-60`, `:77-82` | "portable string type from the anystrings library"; `Initial_Indent : String_Type`; no raw `String`/`Wide_String`/`Wide_Wide_String` (also D-A) |
| `llr_32_reflow_wrap.1` | `llr_32_reflow_wrap.yaml:26` | `Wrap (Text : String_Types.String_Type…)` |
| `llr_33_reflow_fill.1` | `llr_33_reflow_fill.yaml:27` | `Fill (Text : String_Types.String_Type…)` |
| `llr_34_reflow_indent_dedent.1`, `.2` | `llr_34_reflow_indent_dedent.yaml:27-35`, `:51` | `Indent`/`Dedent` on `String_Types.String_Type` |
| `llr_35_reflow_truncate` (container), `.1` | `llr_35_reflow_truncate.yaml:15`, `:26-31` | `Ellipsis … := To_String_Type ("…")` |
| `llr_1_cmd.51` (decision only) | `llr_1_cmd.yaml:1160` | "MAX_FAILURE_TEXT_LENGTH = 65 536 characters of String_Type" → "octets of UTF-8" (check the bound's unit with the code: CP or octets) |
| `llr_6_execution_context_narrow.2`–`.5` | `llr_6_execution_context_narrow.yaml:32`, `:50`, `:68`, `:84` | removed `Get_Argument/…(Name : String_Type)` signatures (history): **no change**, or a note "type renamed by ADR-0045" |
| `llr_1_cmd_backlog.1` (backlog) | `requirements/backlog/llr/llr_1_cmd_backlog.yaml:18` | `Initialize (Root…; Name : String_Type; …)` → `UTF_8_String` (KI-051 K3 moves it) |

### 4.3 Changed: encoding and conversion (D-D, D-C)

| id | file:line | Current | Proposed |
|---|---|---|---|
| `llr_7_exit_codes.17` | `llr_7_exit_codes.yaml:406-410`, decision `:429` | a message that is not valid UTF-8 is written "with one U+FFFD per ill-formed sequence (EF BF BD)"; decision: "decoded by the anystrings replacement decoder" | Text unchanged in behaviour. Exception messages are plain `String` from Ada, so the replacement stays. Decision: "Aclida.UTF_8 replacement decoder (moved from anystrings)" |
| `llr_21_command_ir_json_dump.12` | `llr_21_command_ir_json_dump.yaml:460-481`, decision `:493` | byte-UTF-8 "regardless of the underlying STRING_TYPE backend (standard / wide_string / wide_wide_string / uxstring / vss)"; normalization "at the anystrings ingress or at … Wide_Wide_String (Conversion_Boundary.To_Wide)"; `Character_Type` `'Val`/`'Pos`; validation on a wide backend and on uxstring; decision "P7e-1c … (pin 914f551)" | **Heaviest rewrite.** "The framework shall emit the document as UTF-8. The text it serializes is `UTF_8_String`, so no normalization step exists; escaping decodes code points with the `Aclida.UTF_8` decoder." Drop the `Character_Type` and backend-validation clauses. New decision (D-D) |
| `llr_29_style_width` (container), `.1`–`.3` | `llr_29_style_width.yaml:10-17`, `:27-42`, `:57-62`, `:80-83` | `Umwi.Count (To_UTF_8 (Strip_Ansi …))`; "To_UTF_8 converts a String_Types.String_Type to its UTF-8 byte…"; "anystrings String_Types.String_Type boundary" | `Umwi.Count (Umwi.UTF8_String (Strip_Ansi (Input_Text)), …)`; drop `To_UTF_8` (D-D). The East Asian Ambiguous default is unchanged |
| `llr_37_reflow_width` (container), `.1` | `llr_37_reflow_width.yaml:9-17`, `:27-31`, `:47-50` | `Umwi.Count (Umwi.UTF8_String (raw_bytes), config)` | The "raw_bytes" come from the `UTF_8_String` directly (D-D); add: measured text is well formed (fixes the `To_Latin_1` path, study § 2.7) |
| `llr_8_parse` (container `preconditions`) | `llr_8_parse.yaml:15-16` | "the command line is available as decoded argv elements" | "…available as argv elements; ingress per `llr_8_parse.<new 1>`" |
| `llr_15_diagnostics.3` | `llr_15_diagnostics.yaml:67-74` | argv tokens echoed; a control character "(code point below 32, or 127)" as `\xNN` | **No change**: diagnostics echo the text value (already U+FFFD-replaced). Listed because the scan hits it |
| `llr_31_reflow_options`, `llr_32_reflow_wrap.6`, `llr_35_reflow_truncate.2` | `llr_32_reflow_wrap.yaml:151-154`, `llr_35_reflow_truncate.yaml:52` | never split a multi-byte UTF-8 code point | **No change** (still true, now on the representation itself) |
| `llr_21_command_ir_json_dump.14`, `llr_22_man_pages.14`, `llr_23_markdown_docs.32`, `.33` | `llr_21…:556-558`; `llr_22…:322-325`; `llr_23…:658-661`, `:678-679` | escaping, lossless non-ASCII | **No change** |

### 4.4 CP rows: code points stay the unit (check the wording only)

`llr_9_val.5` (`llr_9_val.yaml:134`), `llr_10_constrained_strings.5`, `.8`, `.9` (`:127`, `:193`, `:216`; decisions
`:138`, `:202`, `:225` "KI-046 H … count code points"), `llr_19_config.15` (`llr_19_config.yaml:361-362`). No change of
meaning; the implementation counts with `Aclida.UTF_8` (or SPARKlib `Code_Point_Length`) instead of
`Code_Point_Length (String_Type)`.

### 4.5 New LLR (parents: the new HLR of § 3.2; `meta.decision` D-C unless stated)

| Proposed id | File | Statement (summary) | Verification |
|---|---|---|---|
| `llr_8_parse.<n1>` | `llr_8_parse.yaml` | Argv ingress (POSIX): each process argument is replaced by Algorithm R (Unicode Standard § 3.9, one U+FFFD per maximal ill-formed subpart) before tokenization. An injected `Run (Root, Argv)` vector takes the same path | test: invalid octets `C3 28`, `E0 80 80`, `F4 90 80 80`, `ED A0 80`, truncated `E2 82` → expected U+FFFD counts (the Unicode Standard Table 3-8 example) |
| `llr_8_parse.<n2>` | `llr_8_parse.yaml` | Raw octets: for each value the framework retains the octets received; `Get_Raw_Value` / `Get_Raw_Value_At` return them with `'First = 1`; a value whose octets were valid returns the same octets as the text getter | test: `caf\xE9.txt` → text `63 61 66 EF BF BD 2E 74 78 74`, raw `63 61 66 E9 2E 74 78 74`; e2e: opening a Latin-1 file name passed on argv |
| `llr_8_parse.<n3>` | `llr_8_parse.yaml` | Windows argv: the framework reads the command line with `GetCommandLineW` and splits it with the Microsoft C run-time rules (backslashes literal except before `"`; 2n backslashes + `"` → n backslashes and a delimiter, 2n+1 → n backslashes and a literal `"`; quotes group; program-name rule). For every well-formed command line, the split equals the one `Ada.Command_Line` gives with the same GNAT run-time (D-C; A3) | Windows: differential test over a fixed vector set (quotes, backslashes, `""`, empty arguments, non-BMP, `*.txt`) against `Ada.Command_Line`; the splitter is proved (pure SPARK) |
| `llr_8_parse.<n4>` | `llr_8_parse.yaml` | Windows raw and text: the raw value is the WTF-8 form of the argument's UTF-16 code units (an unpaired surrogate `D800` → `ED A0 80`); the text is the UTF-16 value decoded with one U+FFFD per unpaired surrogate (D-C; A3) | AUnit on every host (pure functions); Windows e2e: a child started with `CreateProcessW` and an unpaired surrogate gets raw `ED A0 80` and text `EF BF BD` |
| `llr_8_parse.<n5>` | `llr_8_parse.yaml` | Return path: `Aclida.UTF_8.WTF_8.To_UTF_16 (Raw)` (pre `Is_WTF_8 (Raw)`) returns the UTF-16 code units the raw value came from; `To_UTF_16` composed with the ingress encoder is the identity (D-C; A3) | proof of the round-trip postcondition; AUnit |
| `llr_17_env.<n>` | `llr_17_env.yaml` | Environment values: same text and raw treatment as argv on every platform (POSIX: exact octets; Windows: `GetEnvironmentVariableW` / `GetEnvironmentStringsW`, WTF-8); the framework's own reads of `HOME` and `XDG_*` build paths from the raw octets (D-C; A5; A3) | test with `ACLIDA_X=$'\xff'` (POSIX) and an unpaired surrogate value (Windows); completion install under a non-UTF-8 `HOME` (POSIX) |
| `llr_39_nfr.<n1>` | `llr_39_nfr.yaml` | `Aclida.UTF_8.Is_Well_Formed` is an expression function visible in the spec, equal to SPARKlib's `Is_Valid_UTF_8` (proved lemma); a client call with an ASCII literal, a non-ASCII literal and a 200-octet literal proves with 0 unproved check at `--level=2` (D-B) | `gmake prove-unit` on a client example unit |
| `llr_39_nfr.<n2>` | `llr_39_nfr.yaml` | Stored text satisfies a type invariant of well-formedness; every getter returning `UTF_8_String` has `Result'First = 1` (D-B) | proof (flow + prove-diff) |
| `llr_39_nfr.<n3>` | `llr_39_nfr.yaml` | The Unicode data used by the framework (case mapping tables in `libs/common`, width and grapheme tables of umwi) come from the same UCD version, 18.0.0, recorded in `Aclida.UTF_8.UNICODE_VERSION` (A2) | test comparing the constant with the version recorded for the umwi pin; review of the generator inputs |
| `llr_39_nfr.2` (no text change) | `llr_39_nfr.yaml:39-50` | "admitting a third-party crate only when a recorded architecture decision requires it" (names no crate) | No change to the text. ADR-0045 is the recorded decision that drops anystrings and admits the vendored SPARKlib units (A1); the review evidence (per-crate manifests) changes |

## 5. CI, gates, tooling (changes, with locations)

Inventory of 2026-12-01 (explorer scan, spot-checked: `ci.yml:703-710`, `:982-991`, `:1160-1163`,
`tools/remote_gate.sh:78-79`, `:129`, `:152-153`, `tools/run_e2e.sh:13-20`, `tools/prove_lib.sh:25`,
`tools/pre_review.sh:49-55`).

| Area | Location | Change |
|---|---|---|
| CI job `backend-gates` ("all five backends + probes") | `.github/workflows/ci.yml:703-960` (caches `:789-960`, run `:881-882`) | Delete the job; remove it from `FULL_JOBS` (`tools/ci/ci_plan.sh:52`, `:60`) |
| CI job `e2e` | `ci.yml:982-1163` (non-standard library restores `:1058-1159`, `--all-backends` `:1160-1163`) | One backend: `tools/run_e2e.sh` (keep the `TERM` matrix `:990-991`) |
| CI header and cache policy | `ci.yml:3-12`, `:21`, `:53`; `.github/actions/cache-build/action.yml:5-28`, `:59-64`, `:259-281` | Drop the `backend` input/label (or keep a constant) and the anystring/vss_text sibling text |
| CI text-io gate | `ci.yml:277-278`, `scripts/check-string-types-text-io.sh` | Rewrite for the new rule (no `Ada.Text_IO` outside `Aclida.Terminal`), or delete if ADR-0019's rule is enforced elsewhere |
| Proof cache path | `ci.yml:1474-1477`, `tools/prove_diff.sh:23`, `:64-67`, `tools/prove_proof_dir.sh:3-4` | Drop the `<STRING_TYPE>` level (invalidates the cache once) |
| Siblings | `tools/ci/siblings.txt:30` (anystring), `:36` (vss_text) | Delete both lines (after Q2 of the study). `Makefile:156` `doctor` sibling list |
| Makefile | `Makefile:97-101` (`STRING_TYPE ?= standard`), `:198-202`, `:223-229` (`bin/$(STRING_TYPE)/`), `:233-234`, `:274`, `:287`, `:326`, `:460`, `:468`, `:512`, `:534` | Remove the variable; fixed paths `bin/`, `obj/`; `ci-local-full` text |
| Backend scripts | `libs/cli/tests/scripts/run-all-backends.sh`; probes `check_{help_surface,string_regex,execution_context,framework_only,conversion_boundary}.sh` | Delete `run-all-backends.sh`. Keep the useful probes as single-run compile probes (help surface size, framework-only) or delete the string-backend ones (`check_string_regex`, `check_conversion_boundary`) |
| e2e runner | `tools/run_e2e.sh:13-20`, `:44`, `:53`, `:58`, `:113-158`, `:188-206` | Remove `ALL_BACKENDS`, `--all-backends`, `pinned_backend()`, the `bin/.string_type` relink marker |
| Remote gate | `tools/remote_gate.sh:78-79`, `:93`, `:129` (`CLOSING_STEPS`), `:152-153`; self-test `tools/test_remote_gate.sh:513` | Remove steps `all-backends` and `e2e-all` (or alias `e2e-all` → `e2e`); `closing` = build-dev, build-release, test-std, e2e, prove, prove-diff, flow, coverage, reqs, pot, dco, pre-review |
| Pre-review | `tools/pre_review.sh:49-55`, `:448-457`; goldens `tools/test_pre_review.sh:452-474` | Delete the BACKENDS check (or turn it into "string change → UTF-8 tests present") |
| Proof tools | `tools/prove_lib.sh:3-25` (`PROVE_BACKENDS`), `:35-43`, `:71-76`, `:102-135`; `tools/prove.sh:8`, `:42-50`, `:205-207`, `:537-600`, `:710-718`; fixtures `tools/test_prove_tools.sh:61-81` | One proof directory; delete the backend loop and fixtures |
| Stack limit | `tools/stack_limit.sh:11-16`, `:85` (KI-037 vss) | Re-measure on the single representation; keep or delete |
| Client check | `tools/check_client_no_ada2022.sh:153-166` | The generated client uses `UTF_8_String`, not `String_Types` |
| Build script | `tools/ci/build_all_crates.sh:23`, `:36`, `:46-55` | Drop `STRING_TYPE` |
| Project files | 52 of 74 `.gpr` (`grep -rlE 'String_Type_Choice\|"STRING_TYPE"' --include='*.gpr'`): typed `String_Type_Choice` in `libs/cli/aclida_cli.gpr:39-65`, `libs/style/aclida_style.gpr:13-39`, `libs/layout/aclida_layout.gpr:13-37`, `libs/reflow/aclida_reflow.gpr:13`, `libs/aclida_terminal/aclida_terminal.gpr:17-43`, `libs/cli/tests/aclida_cli_tests.gpr:11-22`; 46 untyped `external ("STRING_TYPE", "standard")` (common, docgen, 28 CLI examples, 7 test probes, reflow and style examples, 3 spikes) | Remove the scenario variable and the per-backend `obj/`/`lib/`/`bin/` levels |
| Manifests | `anystrings` dependency and path pin in `libs/{aclida_terminal,cli,style,layout,reflow,common}/alire.toml` and the two KI-051 spikes; `STRING_TYPE.append` in `libs/reflow/examples/paragraph_demo/alire.toml:36-37` and `libs/reflow/tests/alire.toml:19-21`; comment in `libs/cli/examples/showcase_app/alire.toml:93` | Remove (and the version split `~0.1` / `~0.3`) |
| Baselines | `tools/proof_baseline/*.txt` (no backend names; implicitly `standard`), `tools/coverage_baseline.json` | Unchanged by the matrix removal. They move with the migration lots (human decision at lot closure). `cli.txt:52` quotes `To_String_Type (")`, so that entry changes |
| Test dirs | `libs/cli/tests/{obj,bin}/<backend>[/<enc>]`, `libs/*/{obj,lib}/<backend>`, examples `obj/<backend>` (generated, not in git) | Disappear with the `.gpr` change |
| e2e scenario | `libs/cli/examples/env_mapping/tests/env_mapping.md:172` ("16 bytes on standard, 8 UTF-16 units on wide_string") | Rewrite to the octet count only |
| Project docs | `AGENTS.md:25-27`, `:36`, `:56`, `:86`, `:114`, `:119`, `:126-133` (§ Backend portability), `:169-171`, `:249`; `docs/AGENTS.md:20`; `CONTRIBUTING.md:48-50`, `:73-74`, `:82-83`, `:103`, `:128-130`, `:161`, `:204`; `README.md:242`; `.opencode/ada-lessons-learned.md:18-97` (§ String Types) and `:159-165`, `:199-216`, `:286`, `:313-318`, `:339-347`, `:373-376`; `engine/workflow/README.md:43` and `tasks/{implementation,validate,architecture,test-generation,ads,llr}.md`; `.claude/commands/dev.md:123`, `:158`, `.claude/agents/implementation.md:11`, `.opencode/commands/dev.md:122`, `:157`, `.opencode/agents/implementation.md:26`; `.github/pull_request_template.md:25-26`, `.github/ISSUE_TEMPLATE/bug_report.md:32`; `docs/guide/how-to/run-ci-locally.md:4`, `:156-182`, `docs/guide/reference/ci-caching.md` | Replace the backend rules by the UTF-8 rules (ADR-0045). The guide pages are Diátaxis how-to/reference (lot U7) |
| Windows job (new, A3) | `.github/workflows/ci.yml` (new job) or a new `windows.yml` | GitHub-hosted `windows-latest` job for the ingress tests and the `CreateProcessW` e2e; every pull request to `main`, every push to `main`, weekly and dispatch; a required check from U3w on (A-W1) |
| Known issues | `docs/known-issues.md`: KI-001 (`:35`, vss ICE), KI-004 (`:286`, wide backends), KI-037 (`:336`, vss stack), KI-046 (`:928`, uxstring quadratic), KI-051 (`:1206`, vss heap clause) | Close KI-001, KI-004, KI-037 and KI-046 as "obsolete: backend removed (ADR-0045)"; amend the KI-051 vss clause |

## 6. 1.0.0 criterion (road plan) — proposed wording

Current (`docs/plans/2026-11-22-road-to-1.0.0.md:9-28`): "1.0.0 ships when `libs/cli` is formally proved **on the
`standard` string backend**: … Every backend builds and passes the CLI suite and the e2e scenarios. Proof on the other
backends is not a release criterion … A `wide_wide_string` and a `vss` proof run of `libs/cli` is published with
1.0.0 (human decision 2026-11-28, Q2-bis)", the five-row backend table, and the reserve at `:27-28`.

Proposed replacement (the orchestrator edits the plan at merge; AGENTS.md says the plan is edited only by the
orchestrator):

> There is no 0.1.0. **1.0.0** ships when `libs/cli` is formally proved: 0 unproved check on all `SPARK_Mode => On`
> code, and `Off` boundaries reduced to the unavoidable (I/O, calls into user code, the run-time `Unbounded_String`
> contracts behind the private text storage, umwi), each justified in `docs/proof/boundaries.md`. The CLI suite and
> the e2e scenarios pass, and the Windows ingress tests pass on a Windows host (A3). Text is one UTF-8 representation (`UTF_8_String`, ADR-0045); a client call of the public
> API with string literals proves with 0 unproved check. (Human decision 2026-12-01, utf8-string-type D1, replacing
> the backend table and the Q2-bis proof runs; the reserve of 2026-11-28 was exercised.)

Also: delete the backend table (`:19-25`) and the reserve (`:27-28`). In § Open points, delete "Decision for the T3
lots" (`:109-112`, vss legality) and mark the "anystring pin bump" item (`:102-108`) obsolete (migration plan § 4).
`STATUS.md:6-8` repeats the criterion and changes the same way.

## 7. Scan commands (run from the worktree root)

- `P='backend|STRING_TYPE|String_Type|Character_Type|anystring|uxstring|\bvss\b|wide_string|Wide_Wide|To_String_Type|encod|UTF-?8|U\+FFFD|replacement char|ill-formed|invalid byte|Latin-1|Latin_1|argv|command.line ingress|Ada\.Command_Line|code point|codepoint|display width|umwi|East Asian|East-Asian|Text_IO|Conversion_Boundary|To_Wide'`;
  `grep -rniE "$P" requirements | wc -l` → 285 (317 with `|identical`).
- `grep -rnE 'String_Type' requirements | wc -l` → 68 lines in 23 files (none in an HLR or CONOPS file; none in
  `implemented_by`).
- `grep -rniE 'Latin-1|Latin_1|Text_IO|Ada\.Command_Line|Character_Type|Conversion_Boundary|To_Wide|U\+FFFD|ill-formed' requirements | wc -l`
  → 6 (all in `llr_7_exit_codes.17` and `llr_21_command_ir_json_dump.12`).
- No requirement specifies argv or environment octet decoding today (`grep -rniE 'Argument_Count|Command_Line|Run_With_Argv|raw bytes|native|Get_Env|Ada\.Environment' requirements`
  → no ingress statement). § 3.2 and § 4.5 fill that gap.
- Judged not affected: "shell backend" hits (`hlr_7_cli_shell`, most of `llr_20_shell`, `llr_1_cmd_backlog.5`),
  plain "byte-identical" statements, `llr_16_i18n.2` (`fr_FR.UTF-8` locale suffix).

## 8. Answers recorded 2026-12-01

- **Q-R1** (CONOPS changes of § 2): answered **A6** — "Q-R1 = (a) apply CONOPS changes as proposed (leaf 3.5 under
  Values; backend clauses removed from 5.2/7.2); wording follows Q3=(b) (no Windows exception needed) and Q5=(a)."
  § 2 holds the final wording.
- **Q-R2** (environment raw octets; same question as ADR-0045 Q5): answered **A5** — "Q5 = (a) raw octets for argv
  AND environment-sourced values; Aclida reads HOME/XDG_* raw." § 3.2 and § 4.5 apply it.

Verbatim record: `workflow/utf8-string-type/questions.md`. No requirement question is open.
