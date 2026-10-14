# How To: Customize Help Output

This guide shows how to shape the `--help` of a command: categories, the
environment-variable section, usage examples and a custom renderer for one
section. Every setting is listed in the [Help API reference](../reference/api-help.md).

## Problem

You want the help to group options under titled categories, list the
environment variables (including the names bound to options), show usage
examples, and draw one section your own way.

## Steps

1. Declare each category once, as a long-lived aliased
   `Aclida.CLI.Arguments.Category_Description` constant, and pass its access
   value as `Category =>` to the argument factories.
2. Add usage examples with `Root.Add_Example (App, Aclida.CLI.Help.Make_Example
   (Description, Command))`.
3. Turn on the environment-variable section with
   `Root.Set_Env_Section_In_Help (App, True)`, and repeat the option-bound
   names in it with `Root.Set_Show_Option_Env_In_Env_Section (App, True)`.
4. Place the reserved `Options` group of that section:
   `Set_Option_Env_Category_Pinned_First (App, False)` plus
   `Set_Option_Env_Category_Display_Priority` to order it, or
   `Set_Option_Env_Category_Hidden (App, True)` to leave it out.
5. Reorder or hide whole sections with `Root.Set_Section_Order`,
   `Root.Hide_Section` and `Root.Show_Section`.
6. Replace the rendering of one section with
   `Root.Set_Section_Renderer (App, Kind, My_Renderer'Access)` (see below).
7. Check the result with `Root.Generate_Help (App, Width => 80)` or
   `--help`.

## Example: Categories and the Environment Section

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

The crate is set up as in [Use Aclida in an Alire Crate](use-aclida-in-a-crate.md)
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


## Example: A Custom Section Renderer

The renderer receives the document handle and the position of its section,
reads the section through the query functions of `Aclida.CLI.Help`, and
returns a `Terminal_Buffer`; for other content it can fall back to the
default rendering with `Render_Section`.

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


## See Also

- [Help API reference](../reference/api-help.md)
- [`libs/cli/examples/help_demo`](../../../libs/cli/examples/help_demo/): section order, hidden sections, renderers, priorities
- [`libs/cli/examples/help_styles_demo`](../../../libs/cli/examples/help_styles_demo/): help and error palettes
