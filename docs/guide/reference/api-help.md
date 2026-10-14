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
  (Root_Cmd : Root_Command_Access; Width : Positive := Aclida.Defaults.Resolved_Terminal_Width) return String_Type;
function Generate_Help
  (Root_Cmd   : Root_Command_Access;
   Command_Id : Aclida.CLI.Command.Command_Id;
   Width      : Positive := Aclida.Defaults.Resolved_Terminal_Width) return String_Type;
function Generate_Help
  (Root_Cmd   : Root_Command_Access;
   Command_Id : Aclida.CLI.Command.Command_Id;
   Path       : Aclida.CLI.Command.Command_Path;
   Width      : Positive := Aclida.Defaults.Resolved_Terminal_Width) return String_Type;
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
type Example_Entry is record
   Description : String_Type;
   Command     : String_Type;
end record;
function Make_Example (Description : String_Type; Command : String_Type) return Example_Entry;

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
`Set_Category` for a command.

```ada
--  Aclida.CLI.Arguments
type Category_Description is record
   Name        : String_Type;
   Description : String_Type := Empty_String;
end record;
type Category_Access is access constant Category_Description;
```

Display order of the category groups (lower first; the uncategorised group
is always first):

```ada
procedure Set_Command_Category_Display_Priority (Root : Root_Command_Access; Category : String_Type; Priority : Integer);
procedure Set_Option_Category_Display_Priority (Root : Root_Command_Access; Category : String_Type; Priority : Integer);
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

This complete program shows the three states. `src/help_categories_args.ads`:

```ada
with Aclida.CLI.Arguments;
with Aclida.CLI.Types.Constrained.Strings;
with String_Types; use String_Types;

package Help_Categories_Args is

   package Args renames Aclida.CLI.Arguments;
   package Strings is new Aclida.CLI.Types.Constrained.Strings;

   --  A category is a long-lived aliased constant, referenced by access.
   Network_Cat_Storage : aliased constant Args.Category_Description :=
     (Name        => To_String_Type ("Network"),
      Description => To_String_Type ("Where the server listens."));
   Network_Cat : constant Args.Category_Access :=
     Network_Cat_Storage'Access;

   --  An option in the Network category; its environment name is derived
   --  from the root prefix (DEMO_HOST).
   Host_Opt : constant Args.Argument_Access :=
     Strings.Create_Option
       (Long_Name   => To_String_Type ("host"),
        Description => To_String_Type ("Address to bind"),
        Category    => Network_Cat);

   --  A standalone environment variable, not bound to an option.
   Token_Var : constant Args.Argument_Access :=
     Strings.Create_Environment_Variable
       (Name        => To_String_Type ("DEMO_TOKEN"),
        Description => To_String_Type ("API token"),
        Category    => Network_Cat);

end Help_Categories_Args;
```

`src/help_categories.adb`:

```ada
with Ada.Text_IO;

with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Help;
with Help_Categories_Args;
with String_Types; use String_Types;

procedure Help_Categories is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Args renames Help_Categories_Args;

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("demo"),
        Description => To_String_Type ("Help categories demo"));

   procedure Show (Title : String) is
   begin
      Ada.Text_IO.Put_Line ("=== " & Title);
      Ada.Text_IO.Put_Line
        (To_Latin_1 (Root.Generate_Help (App, Width => 80)));
   end Show;

begin
   Root.Set_Env_Prefix (App, To_String_Type ("DEMO"));
   Root.Add_Option (App, Args.Host_Opt);
   Root.Add_Environment_Variable (App, Args.Token_Var);
   Root.Add_Example
     (App,
      Aclida.CLI.Help.Make_Example
        (Description => To_String_Type ("Listen on all interfaces"),
         Command     => To_String_Type ("demo --host 0.0.0.0")));

   --  The Environment variables section, with the option-bound names
   --  repeated in it under the reserved category.
   Root.Set_Env_Section_In_Help (App, True);
   Root.Set_Show_Option_Env_In_Env_Section (App, True);
   Show ("reserved category pinned first (default)");

   --  Unpin it: the (priority, title) order applies.
   Root.Set_Option_Env_Category_Pinned_First (App, False);
   Root.Set_Option_Env_Category_Display_Priority (App, 10);
   Show ("unpinned, priority 10");

   --  Hide it; the inline [env: NAME] annotation stays.
   Root.Set_Option_Env_Category_Hidden (App, True);
   Show ("hidden");
end Help_Categories;
```

The crate is set up as in the [tutorial](../tutorials/01-getting-started.md)
(path pin on `aclida_cli`, `-gnat2022`). Output of `./bin/help_categories`,
first state in full:

```text
=== reserved category pinned first (default)
demo: Help categories demo

Usage: demo [OPTIONS]

Options:
  -h, --help     Display this help message and exit
  -V, --version  Display version information and exit

  Network
  Where the server listens.

    --host <HOST>  Address to bind  [env: DEMO_HOST]

Environment variables:
  Options
    DEMO_HOST [STRING]  --host

  Network
  Where the server listens.

    DEMO_TOKEN [STRING]  API token  (optional)

Examples:
  demo --host 0.0.0.0  Listen on all interfaces
```

The Environment variables section of the second state (unpinned, priority 10):

```text
Environment variables:
  Network
  Where the server listens.

    DEMO_TOKEN [STRING]  API token  (optional)

  Options
    DEMO_HOST [STRING]  --host
```

and of the third (hidden):

```text
Environment variables:
  Network
  Where the server listens.

    DEMO_TOKEN [STRING]  API token  (optional)
```

The Options section is the same in the three states.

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
procedure Set_Options_Format_Config (Root : Root_Command_Access; Config : Options_Format_Config)
with Pre => Is_Valid_Options_Format_Config (Config);
```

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

Fragment from `libs/cli/examples/help_demo/src/help_demo_scenarios.adb`
(`Hlp` is `Aclida.CLI.Help`, `Term` is `Aclida.Terminal`):

```ada
function Ascii_Box_Description_Renderer
  (Document : Hlp.Help_Document; Section : Hlp.Section_Index) return Term.Terminal_Buffer
is
   Width : constant Positive := Hlp.Document_Width (Document);
   ...
begin
   if Hlp.Content_Kind_Of (Document, Section) = Hlp.Content_Free_Text then
      return Term.Plain (To_String_Type (... Hlp.Text_Of (Document, Section) ...));
   else
      return Hlp.Renderer.Render_Section (Document, Section);
   end if;
end Ascii_Box_Description_Renderer;
...
Root.Set_Section_Renderer (App, Section_Description, Ascii_Box_Description_Renderer'Access);
```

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
