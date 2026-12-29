# Help API Reference

The help of a command is built in two steps: the builder turns the command
tree into a help document, and the renderer turns the document into text.
An application controls the result through settings on the root command and,
when it needs more, through a per-section renderer that reads the document.

| Package | File | Role |
|---------|------|------|
| `Aclida.CLI.Commands.Root_Command` | `libs/cli/src/aclida-cli-commands-root_command.ads` | `Generate_Help` and every help setting |
| `Aclida.CLI.Help` | `libs/cli/src/aclida-cli-help.ads` | `Section_Kind`, the `Help_Document` handle, the query facade, `Renderer_Func`, `Example_Entry`, layout and palette |
| `Aclida.CLI.Help.Renderer` | `libs/cli/src/aclida-cli-help-renderer.ads` | `Render`, `Render_Section` |
| `Aclida.CLI.Help.Builder` | `libs/cli/src/aclida-cli-help-builder.ads` | `Build_Help_Document` |

Design: [ADR-0036](../../adr/0036-help-extension-pull-facade.md),
[help extension contract v2](../../tech-specs/help-extension-contract-v2.md).

## Generating Help

```ada
function Generate_Help
  (Root_Cmd : Root_Command_Access; Width : Positive := Aclida.Defaults.Resolved_Terminal_Width)
   return Aclida.UTF_8.UTF_8_String;
function Generate_Help
  (Root_Cmd   : Root_Command_Access;
   Command_Id : Aclida.CLI.Command.Command_Id;
   Width      : Positive := Aclida.Defaults.Resolved_Terminal_Width) return Aclida.UTF_8.UTF_8_String;
function Generate_Help
  (Root_Cmd   : Root_Command_Access;
   Command_Id : Aclida.CLI.Command.Command_Id;
   Path       : Aclida.CLI.Command.Command_Path;
   Width      : Positive := Aclida.Defaults.Resolved_Terminal_Width) return Aclida.UTF_8.UTF_8_String;
```

The legacy help surface (`Help_Template`, `Help_Config`, `Help.Format`,
`Format_Argument`, `Format_Option_Or_Flag` and the registry-based
`Generate_Help` overloads) was deleted in Track 2 (W2-RL, A20).

## Sections

```ada
type Section_Kind is
  (Section_Header, Section_Usage, Section_Description, Section_Positional_Arguments,
   Section_Options, Section_Inherited_Options, Section_Subcommands, Section_Topics,
   Section_Environment_Variables, Section_Exit_Codes, Section_Examples,
   Section_See_Also, Section_Epilogue, Section_Custom);
```

```ada
type Section_Order_Array is array (Positive range <>) of Aclida.CLI.Help.Section_Kind;

procedure Set_Section_Order (Root : Root_Command_Access; Order : Section_Order_Array);
procedure Hide_Section (Root : Root_Command_Access; Kind : Aclida.CLI.Help.Section_Kind);
procedure Show_Section (Root : Root_Command_Access; Kind : Aclida.CLI.Help.Section_Kind);
function Is_Section_Hidden (Root : Root_Command_Access; Kind : Aclida.CLI.Help.Section_Kind) return Boolean;
```

`Section_Usage` and, on the root, `Section_Header` cannot be hidden. The
order given to `Set_Section_Order` must not repeat a kind and must contain
every visible kind. Worked scenarios: `libs/cli/examples/help_demo`.

Other text sections: `Set_Long_Description` (the description section),
`Set_Epilogue` (bottom of the root help), `Set_Env_Section_In_Help`
(environment variables, off by default).

### Usage Examples

```ada
--  Aclida.CLI.Help
type Example_Entry is private;
function Description_Of (Item : Example_Entry) return Aclida.UTF_8.UTF_8_String;
function Command_Of (Item : Example_Entry) return Aclida.UTF_8.UTF_8_String;
function Make_Example
  (Description : Aclida.UTF_8.UTF_8_String; Command : Aclida.UTF_8.UTF_8_String) return Example_Entry;

--  Aclida.CLI.Commands.Root_Command
procedure Add_Example (Root : Root_Command_Access; Example : Aclida.CLI.Help.Example_Entry);
procedure Add_Example
  (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id; Example : Aclida.CLI.Help.Example_Entry);
function Example_Count (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id) return Natural;
function Example_At
  (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id; Position : Positive)
   return Aclida.CLI.Help.Example_Entry
with Pre => Root /= null and then Position <= Example_Count (Root, Id);
```

At most `Aclida.CLI.Help.Max_Examples` examples per command (the
`Max_Examples` crate configuration variable, default 16); `Add_Example` has
that bound as a precondition. Examples are read back one at a time with
`Example_Count` / `Example_At`; there is no collection accessor. The command
line is shown verbatim; the description is application text and goes through
the translation seam.

## Categories

A category is a long-lived aliased `Category_Description` constant, referenced
by a `Category_Access`; the access value (or the same `Name`) groups the
entries. Pass it as `Category =>` to an argument factory, or to
`Set_Category` for a command. Build the constant with `Make_Category`: the
texts are UTF-8 and held in private storage (ADR-0045), so read them with the
accessors.

```ada
--  Aclida.CLI.Arguments
type Category_Description is record
   Texts : Category_Text.Texts;   --  private: the header and the description, UTF-8
end record;
function Make_Category
  (Name : Aclida.UTF_8.UTF_8_String; Description : Aclida.UTF_8.UTF_8_String := "") return Category_Description;
function Name_Of (Category : Category_Description) return Aclida.UTF_8.UTF_8_String;
function Description_Of (Category : Category_Description) return Aclida.UTF_8.UTF_8_String;
type Category_Access is access constant Category_Description;

Network_Cat_Storage : aliased constant Args.Category_Description :=
  Args.Make_Category (Name => "Network Options:", Description => "Where the server listens.");
Network_Cat         : constant Args.Category_Access := Network_Cat_Storage'Access;
```

Display order of the category groups (lower first; the uncategorised group
is always first):

```ada
procedure Set_Command_Category_Display_Priority
  (Root : Root_Command_Access; Category : Aclida.UTF_8.UTF_8_String; Priority : Integer);
procedure Set_Option_Category_Display_Priority
  (Root : Root_Command_Access; Category : Aclida.UTF_8.UTF_8_String; Priority : Integer);
```

### The Reserved Option-Bound Category

With `Set_Show_Option_Env_In_Env_Section (Root, True)`, the Environment
variables section also lists the environment names bound to options, in a
reserved group titled `Options` (llr_17_env.22). Four root settings control
that group:

```ada
procedure Set_Option_Env_Category_Display_Priority (Root : Root_Command_Access; Priority : Integer);
function Get_Option_Env_Category_Display_Priority (Root : Root_Command_Access) return Integer;      --  0 by default
procedure Set_Option_Env_Category_Pinned_First (Root : Root_Command_Access; Pinned : Boolean := True);
function Is_Option_Env_Category_Pinned_First (Root : Root_Command_Access) return Boolean;            --  True by default
procedure Set_Option_Env_Category_Hidden (Root : Root_Command_Access; Hidden : Boolean := True);
function Is_Option_Env_Category_Hidden (Root : Root_Command_Access) return Boolean;                 --  False by default
```

- Pinned first (the default), the group comes before every other group.
- Unpinned, the group is ordered by `(priority, title)` with the option
  categories, using the priority set by
  `Set_Option_Env_Category_Display_Priority`.
- Hidden, the group and its entries are left out; the inline `[env: NAME]`
  annotation of the option is unchanged.

A complete program that shows the three states, with its output, is in
[How To: Customize Help Output](../how-to/customize-help.md).

## Layout and Palette

```ada
--  Aclida.CLI.Help
subtype Help_Indent is Natural range 0 .. 16;
subtype Help_Column_Gap is Positive range 1 .. 8;
subtype Help_Cap_Percent is Positive range 10 .. 90;

type Help_Layout is record
   Indent                  : Help_Indent;
   Column_Gap              : Help_Column_Gap;
   Left_Column_Cap_Percent : Help_Cap_Percent;
end record;
Default_Help_Layout : constant Help_Layout;   --  indent 2, gap 2, cap 40 %

type Help_Styles is record   --  13 roles, each an Aclida.Style.Style_Type
   Section_Header, Usage_Prefix, Literal, Placeholder, Placeholder_Delimiter, Command_Name,
   Required_Marker, Default_Annotation, Allowed_Annotation, Env_Annotation,
   Deprecated_Annotation, Number_Value, String_Value : Aclida.Style.Style_Type;
end record;
function Default_Help_Styles return Help_Styles;

--  Aclida.CLI.Commands.Root_Command
procedure Set_Help_Layout (Root : Root_Command_Access; Layout : Aclida.CLI.Help.Help_Layout);
procedure Set_Help_Styles (Root : Root_Command_Access; Styles : Aclida.CLI.Help.Help_Styles);
function Set_Options_Format_Config
  (Root : Root_Command_Access; Config : Options_Format_Config) return Aclida.CLI.Types.Validation_Result;
```

`Set_Options_Format_Config` stores the configuration when
`Is_Valid_Options_Format_Config` accepts it. Otherwise it returns an error and
keeps the configuration stored before the call.

(Condensed: the specification declares one `Help_Styles` component per line
and gives the `Help_Layout` defaults.) The document copies the layout and the
palette when it is built. Example: `libs/cli/examples/help_styles_demo`.

## Custom Section Renderers (Contract v2)

A per-section renderer replaces the default rendering of one section kind.

```ada
--  Aclida.CLI.Help
type Renderer_Func is
  access function (Document : Help_Document; Section : Section_Index) return Aclida.Terminal.Terminal_Buffer;

--  Aclida.CLI.Commands.Root_Command
procedure Set_Section_Renderer
  (Root : Root_Command_Access; Kind : Aclida.CLI.Help.Section_Kind; Renderer : Aclida.CLI.Help.Renderer_Func);
procedure Clear_Section_Renderer (Root : Root_Command_Access; Kind : Aclida.CLI.Help.Section_Kind);
```

The contract (ADR-0036):

- The renderer receives the **owning `Help_Document` handle** and the
  position of its section. `Help_Document` is `limited private`: the
  renderer cannot copy it, free it or keep it, and the handle is valid for the
  call only.
- It **pulls** the content through the query functions of
  `Aclida.CLI.Help`, all total under their preconditions (`Is_Built`,
  positions in range):
  - document: `Section_Count`, `Document_Width`, `Application_Name`,
    `Layout_Of`, `Styles_Of`, `Find_Section`, `Has_Section`;
  - section: `Kind_Of`, `Title_Of`, `Description_Of`, `Is_Visible`,
    `Content_Kind_Of` (`Content_Free_Text`, `Content_Definition_List`,
    `Content_Group_List`), `Text_Of`, `Is_Wrapped_On_Render`,
    `Group_Count`;
  - group: `Group_Title`, `Group_Description`, `Group_Display_Priority`,
    `Group_Overflow_Count`, `Is_Overflow_Group`, `Entry_Count`;
  - entry: `Entry_At` returns a `Definition_Entry` (`Left_Column`,
    `Right_Column`, `Annotations`, `Is_Deprecated`, `Is_Hidden`).
- It returns an `Aclida.Terminal.Terminal_Buffer` whose text holds no ANSI
  escape; the pipeline applies the styles for the terminal.
- `Aclida.CLI.Help.Renderer.Render_Section (Doc, Section)` returns the
  default rendering of a section as a buffer, so a renderer can decorate it.

A worked renderer (an ASCII box around the description, from
`libs/cli/examples/help_demo`) is in
[How To: Customize Help Output](../how-to/customize-help.md).

### Building a Document Yourself

`Aclida.CLI.Help.Builder.Build_Help_Document` fills a `Help_Document`, and
`Aclida.CLI.Help.Renderer.Render` renders it; `Generate_Help` does both. The
handle owns its heap storage: call `Aclida.CLI.Help.Free (Document)` once you
are done (it is idempotent).

```ada
procedure Build_Help_Document
  (Root_Cmd   : not null Aclida.CLI.Commands.Root_Command.Root_Command_Access;
   Command_Id : Cmd.Command_Id;
   Path       : Cmd.Command_Path;
   Use_Path   : Boolean;
   Width      : Positive := Aclida.Defaults.Resolved_Terminal_Width;
   Document   : in out Aclida.CLI.Help.Help_Document)
with Post => Aclida.CLI.Help.Is_Built (Document);
```

## See Also

- [Command API](api-command.md)
- [Exit codes](api-exit-codes.md): the `Exit status:` section
- [Internationalization](api-i18n.md): translated section titles and
  messages
- [Category descriptions tech spec](../../tech-specs/category-descriptions.md)
