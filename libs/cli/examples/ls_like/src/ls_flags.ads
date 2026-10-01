-------------------------------------------------------------------------------
--  Ls_Flags - Captured Flag Handles for ls_like Example
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Package: Ls_Flags
--
--  Purpose: Holds the captured Flag_Access handles shared between ls_like.adb
--    (registration site) and ls_handler.adb (handler body).
--
--  Responsibilities:
--    * Declare All_Flag and List_Flag as library-level Flag_Access constants
--      so both the main procedure and the handler body can reference the same
--      registered instances without a by-name lookup in the context.
--    * Declare the optional-value --color[=WHEN] option (GNU ls style).
--
--  Design Notes:
--    Per FUNC-HCAA-001..005 and ADR-0015, argument / flag values are read
--    through the captured handle, not through Ctx.Get_Flag (Name).  This
--    package is the shared registration site for the two flags, the
--    --color option and the variadic Directories_Arg positional; ls_like.adb
--    registers these same handles with Root.Add_Flag / Root.Add_Option /
--    Root.Add_Argument.
--
--    --color is an optional-value option (FUNC-PARSE-029, ADR-0031): only an
--    attached value is a value (--color=never); a bare --color binds the
--    implicit value Always and never consumes the next word, so in
--    "ls_like --color never" the word "never" is a directory operand.  When
--    the option is absent, the default Auto applies.
--
--  External Effects: None
--  Thread Safety:    Not applicable
--  SPARK Status:     Compatible
--
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Types.Constrained.Strings;
with String_Types; use String_Types;

package Ls_Flags is

   package Args renames Aclida.CLI.Arguments;
   package Strings is new Aclida.CLI.Types.Constrained.Strings;

   --  When to colorize directory names (GNU ls --color[=WHEN]).  The CLI
   --  values are the lowercase literal names: always, auto, never.
   type Color_When is (Always, Auto, Never);

   package Colors is new Aclida.CLI.Types.Constrained.Enumerations (T => Color_When);

   --  Captured handle for the -a / --all flag.
   --  @relation(FUNC-HCAA-001)
   All_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("all"),
        Short_Name  => 'a',
        Description => To_String_Type ("Include directory entries whose names begin with a dot (`.`)"));

   --  Captured handle for the -1 / --one-per-line flag.
   --  @relation(FUNC-HCAA-001)
   List_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("one-per-line"),
        Short_Name  => '1',
        Description => To_String_Type ("Force output to be one entry per line"));

   --  Captured handle for the optional-value --color[=WHEN] option
   --  (overload B: one implicit value plus a default).
   --    ls_like            -> Auto   (the default: no occurrence)
   --    ls_like --color    -> Always (the implicit value: bare occurrence)
   --    ls_like --color=no -> usage error (not an allowed value)
   --  Help shows "--color[=<COLOR>]" and "[default: auto]".
   --  @relation(FUNC-HCAA-001) @relation(FUNC-PARSE-029)
   Color_Option : constant Args.Argument_Access :=
     Colors.Create_Optional_Value_Option
       (Long_Name      => To_String_Type ("color"),
        Description    => To_String_Type ("Colorize directory names (a bare --color means always)"),
        Implicit_Value => Always,
        Default        => Auto);

   --  Captured handle for the variadic <directories> positional (zero or
   --  more; none means the current directory).
   --  @relation(FUNC-HCAA-001)
   Directories_Arg : constant Args.Argument_Access :=
     Strings.Create_Argument
       (Name        => To_String_Type ("directories"),
        Description => To_String_Type ("Directories to list (default: the current directory)"),
        Arity_In    => Aclida.CLI.Arity.Any_Count);

end Ls_Flags;
