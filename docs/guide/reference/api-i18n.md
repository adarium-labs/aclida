# Internationalization (i18n) Reference

Aclida does not ship translations and does not depend on a translation
library. It exposes one **seam**: the application installs a translation
callback on the root command, and the framework passes every text it renders
(help and error messages alike) through that callback. Without a callback the
output is byte-identical to the English source.

Design: [ADR-0027](../../adr/0027-i18n-framework-agnostic-translation-seam.md),
[i18n tech spec](../../tech-specs/i18n.md); requirements
[`llr_16_i18n`](../../../requirements/llr/llr_16_i18n.yaml).

## The Callback

```ada
--  Aclida.CLI.I18n (libs/cli/src/aclida-cli-i18n.ads)
type Translation_Kind is (Message_Simple, Message_Contextual, Message_Plural);

Max_Translation_Params : constant := 8;
subtype Translation_Param_Count is Natural range 0 .. Max_Translation_Params;
type Translation_Request is record
   Kind   : Translation_Kind := Message_Simple;
   N      : Natural := 0;     --  count for Message_Plural
   Texts  : Request_Texts;    --  private: Msgid, Msgctxt, Msgid_Plural (UTF-8)
   Params : Param_Collection; --  private: ordered parameters (UTF-8)
end record;

--  Readers of the private parts (the lower bound of each result is 1).
function Msgid (Request : Translation_Request) return Aclida.UTF_8.UTF_8_String;
function Msgctxt (Request : Translation_Request) return Aclida.UTF_8.UTF_8_String;  --  "" unless contextual
function Msgid_Plural (Request : Translation_Request) return Aclida.UTF_8.UTF_8_String;  --  "" unless plural
function Param_Count (Request : Translation_Request) return Translation_Param_Count;
function Param (Request : Translation_Request; Index : Positive) return Aclida.UTF_8.UTF_8_String
with Pre => Index <= Param_Count (Request);

type Translation_Func is access function (Request : Translation_Request) return Aclida.UTF_8.UTF_8_String;

function Compose_Identity (Request : Translation_Request) return Aclida.UTF_8.UTF_8_String;
```

- `Kind` maps onto the gettext primitives: `Message_Simple` is
  `gettext (Msgid)`, `Message_Contextual` is `pgettext (Msgctxt, Msgid)`,
  `Message_Plural` is `ngettext (Msgid, Msgid_Plural, N)`.
- `Msgid (Request)` is the English source text itself, never an invented key. A
  parameterized message carries `{0}`, `{1}`, ... placeholders, and the values
  arrive unformatted, read one at a time:

  ```ada
  for Index in 1 .. Param_Count (Request) loop
     declare
        Value : constant Aclida.UTF_8.UTF_8_String := Param (Request, Index);
     begin
        ...
     end;
  end loop;
  ```
- The framework renders the callback's result verbatim. It does not
  substitute the placeholders and does not pick a plural form: the callback
  does both. `Compose_Identity` is the English behaviour (plural pick by
  `N = 1`, then `{k}` substitution); a callback that overrides only some
  messages returns `Compose_Identity (Request)` for the others.
- An empty result (`""`) is not a translation: the framework renders the
  default text of that message instead, as it does when the callback raises.
- The request has no locale field: the callback never receives the locale.

## Root Command API

```ada
procedure Set_Translation_Function (Root : Root_Command_Access; Translator : Aclida.CLI.I18n.Translation_Func);
procedure Clear_Translation_Function (Root : Root_Command_Access);
function Get_Translation_Function (Root : Root_Command_Access) return Aclida.CLI.I18n.Translation_Func;

procedure Set_Locale (Root : Root_Command_Access; Locale : Aclida.UTF_8.UTF_8_String);
function Get_Locale (Root : Root_Command_Access) return Aclida.UTF_8.UTF_8_String;
```

- Passing `null` to `Set_Translation_Function` is the same as
  `Clear_Translation_Function`. The callback takes effect at the next `Run`
  or `Generate_Help`.
- The framework stores the access value: declare the callback at library
  level.
- The locale is metadata for the application. `Get_Locale` returns the
  override set by `Set_Locale`, else the locale detected from `LC_ALL`, then
  `LC_MESSAGES`, then `LANG`, reduced to the primary language subtag; empty
  when none is set. `Set_Locale` with an empty string restores detection.

## Message Catalog and Contexts

The framework messages are listed in
[`libs/cli/po/aclida_cli.pot`](../../../libs/cli/po/aclida_cli.pot), which a
gettext workflow (`msginit`, `msgmerge`) can start from. Every framework
message has a context; the catalog uses `section-title` (help section
titles), `header-label`, `usage-prefix`, `usage-tag`, `builtin-description`,
`annotation`, `app-text` (application text copied into the help: descriptions,
category names, epilogue, exit-code descriptions), `error`, `warning`,
`help`, `note`, `info`, `label`, `severity` and `suggestion`. The per-message
parameter order is the
[published message inventory](../../tech-specs/i18n.md) (tech spec,
section 4.6). The wording rules for framework messages are in the
[diagnostic message style guide](../../contributing/diagnostic-messages.md).

## Example

Fragment from `libs/cli/examples/defaults_demo`: the callback renames the
`Options:` section title and delegates every other request.

`src/defaults_demo_i18n.adb`:

```ada
function Rename_Options (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
begin
   if Request.Kind = Aclida.CLI.I18n.Message_Contextual
     and then Aclida.CLI.I18n.Msgctxt (Request) = "section-title"
     and then Aclida.CLI.I18n.Msgid (Request) = "Options:"
   then
      return "Flags:";
   end if;

   return Aclida.CLI.I18n.Compose_Identity (Request);
end Rename_Options;
```

`src/defaults_demo.adb`:

```ada
Root.Set_Translation_Function (App, Defaults_Demo_I18n.Rename_Options'Access);
```

A fuller callback (French) is in `libs/cli/examples/showcase_app`
(`showcase_app_i18n.ads`, with `Root.Set_Locale (App, "fr")`).

## See Also

- [Command API](api-command.md)
- [Help API](api-help.md)
