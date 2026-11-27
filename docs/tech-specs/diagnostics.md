# Tech Spec — Diagnostics (session S4)

Status: Draft (2026-09-30). Requirements FUNC-DIAG-001..012 (Draft) and the
S4 amendments (FUNC-PARSE-023/027/028, FUNC-CMD-006, FUNC-HOOK-006,
FUNC-ENV-004/008, REQ-EXIT-004, FUNC-VAL-003/004). ADR-0030. Style guide
`docs/contributing/diagnostic-messages.md`.

## Maintainer decisions (2026-09-30)

| Point | Decision |
|---|---|
| Re-quoting | minimal POSIX quoting, `\xNN` for controls |
| Long lines | elide gaps with `…`, then window centred on primary, far secondaries as notes |
| No token | insertion point (after command path for options, end for positionals); no span for env/provider/default, note names the source |
| Aggregation | one block per validation error, sorted by argv position, blank line between, no summary; parse stops at first |
| Constraints | primary on the faulty occurrence (last for exclusion; requiring option for requires; value for value conditions) |
| Labels | severity words and labels translated through Tr (ctxt `severity`, `label`) |
| API | `Diagnostics` value + `Ctx.Report` / `Ctx.Report_Error` |
| KI-026 | sub-command words resolved before positional binding, also in direct mode |
| KI-024 | classification by level (lexer + parser read each element with the options of its level) |
| Code | kebab-case, stored, not shown |
| Surplus positional in Collector | collected (positional marker), Permissive ignores, Strict errors |

## 1. Units

### 1.1 `Aclida.CLI.I18n` (spec)

`Translated_Text` record: `Msgid`, `Msgctxt` (String_Type), `Params`
(`Message_Param_Array`), `Param_Count`, `Text` (the rendered, translated
text). `No_Text` constant.

### 1.2 `Aclida.CLI.I18n.Call_Sites`

* `Tr_Text (Msgid : String; Ctxt : String; Params : Param_Array; Default :
  String_Type) return Translated_Text` — Text = `Tr_Template (...)`; keeps
  msgid / ctxt / params.
* `Tr_Text_Plural (Msgid, Msgid_Plural, Ctxt, N, Params, Default)`.
* `App_Text (Text : String_Type) return Translated_Text` — application text
  (With_Message, validator messages): no framework msgid.
* `tools/i18n_extract` recognises `Tr_Text` (Tr_Template formals) and
  `Tr_Text_Plural` (Tr_Plural formals).

### 1.3 `Aclida.CLI.Diagnostics` (new, SPARK_Mode Off: seam + handles)

```ada
type Severity_Level is (Error, Warning);
type Span_Kind is (Primary, Secondary);
type Span is record
   Kind      : Span_Kind := Primary;
   Token     : Natural := 0;     --  argv index, 0 = program name
   First     : Natural := 0;     --  code-point range inside the token, 0 = whole token
   Last      : Natural := 0;
   Insertion : Boolean := False; --  a point after the token
   Label     : Translated_Text := No_Text;
end record;
type Diagnostic is private;   --  vectors: Ada.Containers.Vectors
function Error (Code : String; Message : Translated_Text) return Diagnostic;
function Warning (Code : String; Message : Translated_Text) return Diagnostic;
procedure Add_Span / Add_Help / Add_Note;
procedure Point_At (D; Handle : Argument_Access; Label := No_Text; Primary := True);  --  pending, resolved by Run
procedure Set_Exit_Code (D; Code : Integer);  --  explicit
--  accessors, Diagnostic_List with Sort_By_Position
```

### 1.4 `Aclida.CLI.Diagnostics.Rendering` (new)

* `Render (D; Width : Positive) return Terminal_Buffer` — one block.
* `Render_All (List; Width) return Terminal_Buffer` — blocks separated by
  one empty line.
* `Quote_Token (S) return String_Type` (FUNC-DIAG-003).
* Styles: error word red + bold, warning yellow + bold, message bold,
  primary red + bold, secondary dim, help/note words bold.

### 1.5 Tokens / lexer / parser

* `Tokens.Source_Loc` `(Arg : Natural := 0; First, Last : Natural := 0)`;
  `Token` gains `Loc` and `Level` (defaults 0).
* Lexer defs gain `Level`, `Inherited`; a level-aware tokenizer sets `Loc`
  and `Level` per element; short clusters use the nearest visible def.
* Parser `Option_Def` gains `Level`, `Inherited`; matching picks the
  visible def with the greatest level `<=` token level.
* AST: option name / value locs, flag loc, argument loc, unknown parameter
  loc and positional marker.

### 1.6 Root_Command run

* **Level scan**: iterate lex + parse with the defs of the known path
  until the first positional of the current level is not a sub-command
  word.
* **Locations**: per-run table from handle to token locations.
* **Diagnostics list** replaces the validation strings; rendered on the
  active stderr sink, width = Capture ? DEFAULT_COLUMNS :
  Resolved_Terminal_Width.
* **Exit code**: 64 under `Style_Sysexits`, else 2.
* **Hooks**: On_Pre_Parse, On_Parse_Error, On_Command_Not_Found,
  On_Post_Parse, On_Finalize wrapper.
* **Deprecation** warnings; **presence** excludes defaults;
  **constraints** through `Explain` (conditions) and `Collect_Involved` (effects).

### 1.7 Context

`Report (Ctx, D)`, `Report_Error (Ctx, Handle, Message)`,
`Diagnostic_Count`, `Diagnostic_At`. `Set_Error` messages become
span-less diagnostics (code `handler-error`).

## 2. Increments

1. Translated_Text + Tr_Text + extractor; Diagnostics + Rendering + tests.
2. Source locations + classification by level (KI-024, KI-026).
3. Parse diagnostics (KI-007, KI-029, KI-035.3), parse hooks.
4. Validation diagnostics (KI-023, KI-028.2, constraints, KI-032).
5. Application API, exit style (KI-033), deprecation (KI-034), hooks
   (KI-025), FORCE_COLOR (KI-028.3).
6. msgids rewritten everywhere, `.pot` regenerated, lint.
7. Tests, bbt scenarios, docgen goldens, validation.
