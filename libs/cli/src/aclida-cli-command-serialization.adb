-------------------------------------------------------------------------------
--  Aclida.CLI.Command.Serialization - Command Registry to JSON emitter (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Implementation of the Command IR -> JSON emitter (roadmap ID
--  COMMAND-IR-JSON-DUMP; REQ-IRJSON-001..010, tech spec
--  docs/tech-specs/command-ir-json-dump.md).
--
--  Design decisions honored here (see the spec's Design Notes and the
--  tech spec's D-decisions):
--
--    * D1 (handles, not snapshots): the supplemental feed carries
--      captured handles; every rich facet is read through the public
--      Aclida.CLI.Arguments API — @relation(REQ-IRJSON-001).
--    * D3 (merge discipline): the registry's Option_Vector is the
--      backbone of each command's options[] array; feed entries merge
--      by normalized long/short name and unmatched entries of either
--      side still emit — nothing is silently dropped.
--    * D4 (env names): effective env names use the pure
--      Aclida.CLI.Environment.Resolve_Effective_Name at emit time
--      (verified signature (Long_Name, Prefix, Env_Name,
--      Env_Is_Explicit)) — @relation(REQ-IRJSON-006).
--    * D5/D6 (shape): fixed envelope and member order, byte-pinned by
--      the AUnit golden test — envelope: opencli, schema, info,
--      command; command nodes: name, description, longDescription,
--      aliases, hidden, deprecated, deprecationMessage, parsingMode,
--      options[], arguments[], subcommands[], exitCodes[], examples[],
--      x-aclida-category, x-aclida-categories[], x-aclida-envNames[],
--      x-aclida-environments[] (owning node only), x-aclida-topic,
--      x-aclida-prerequisites[], x-aclida-unknown-params.
--    * D7 (uniform \uXXXX): To_Json_String normalizes every non-ASCII
--      code point to a lowercase \uXXXX escape (surrogate pairs above
--      0xFFFF, \uFFFD for invalid points): the output is pure-ASCII
--      UTF-8, byte-identical on all four STRING_TYPE backends.
--    * D8 (self-exclusion): excluded command Ids are skip-those-ids;
--      the walker never name-matches — @relation(REQ-IRJSON-008).
--
--  Backend portability (see .opencode/ada-lessons-learned.md,
--  Backend-Agnostic Code checklist):
--    * Character_Type is opaque — only 'Val/'Pos and character
--      literals are used (no Character'Val, no ASCII.* constants).
--    * String_Type is built exclusively with Empty_String,
--      String_Types."&", To_String_Type and From_Character; no
--      Ada.Strings.Unbounded anywhere.
--    * Latin-1 implementation text stays in String parameters (keys,
--      braces, escape sequences); every String/String_Type value flow
--      goes through the disambiguated App_T / App_S pair.
--
--  SPARK Status: Not Applicable (SPARK_Mode Off — verification level
--  NONE per REQ-IRJSON-001; no proof obligations).

pragma SPARK_Mode (Off);

with Ada.Characters.Handling;
with Aclida.CLI.Arity;
with Aclida.CLI.Completion;
with Aclida.CLI.Environment;
with Aclida.CLI.Prerequisites;

package body Aclida.CLI.Command.Serialization is

   package Args renames Aclida.CLI.Arguments;
   package Arit renames Aclida.CLI.Arity;
   package Comp renames Aclida.CLI.Completion;

   use type Comp.Value_Hint_Kind;
   use type Comp.Completion_Provider_Access;
   use type Aclida.CLI.Occurrences.Occurrence_Policy;
   package Env renames Aclida.CLI.Environment;
   package Prep renames Aclida.CLI.Prerequisites;

   ---------------------------------------------------------------------------
   --  One-Pass Emitter State
   --
   --  The emitter is a fixed-order walk that appends to a single buffer.
   --  The state below is owned by one Serialize_To_JSON invocation: it
   --  is initialized before the walk and returned at the end.
   ---------------------------------------------------------------------------

   --  Characters appended so far (REQ-IRJSON-010: deterministic output).
   Doc_Buffer : String_Type := Empty_String;

   --  True until the enclosing container receives its first line; used
   --  to place the separating comma before members 2..N and elements
   --  2..N.  Reset when a container opens.
   Current_First : Boolean := False;

   --  Dump request currently being serialized (D1 feed + identity +
   --  exclusions; the registry snapshot the walk reads).
   Walk_Input : Dump_Input;

   --  Cycle-defence set over Command_Id (tech spec §4.2): registries are
   --  trees by construction, but the dumper terminates regardless.
   Visited : array (1 .. Cmd.Max_Commands) of Boolean := [others => False];

   --  Lowercase hex digits for \uXXXX escapes and minimal-decimal
   --  rendering (D7: lowercase required).
   Hex_Digits : constant String (1 .. 16) := "0123456789abcdef";

   --  Worked-example convention for the unbounded end of a value
   --  holder's / positional's {minimum, maximum} arity pair.
   Variadic_Maximum : constant Natural := 1024;

   --  JSON string delimiter as a one-character String (ued in bodies
   --  where Ada's doubled-quote inside literal would be too noisy).
   Quote_Char : constant String (1 .. 1) := (1 => '"');

   ---------------------------------------------------------------------------
   --  Option Naming Helpers (tech spec §3.2, §8 risk 6)
   ---------------------------------------------------------------------------

   --  A String_Type of Count '-' characters ("--" long / "-" short
   --  spelling), built with backend-agnostic operators only.
   function Dash_Run (Count : Natural) return String_Type is
      Result : String_Type := Empty_String;
   begin
      for I in 1 .. Count loop
         Result := String_Types."&" (Result, '-');
      end loop;
      return Result;
   end Dash_Run;

   --  "-" & Short for a short-only option name / alias.
   function Short_Spelling (Short : Character_Type) return String_Type is
   begin
      return String_Types."&" (Dash_Run (1), Short);
   end Short_Spelling;

   --  Spelling with leading dashes of the stored name normalized away
   --  (registry Option_Def and captured handles store dashless names;
   --  emitting normalizes defensively both ways).
   function Strip_Leading_Dashes (Name : String_Type) return String_Type is
      Stored_Length : constant Natural := String_Types.Length (Name);
      First         : Positive := 1;
      Result        : String_Type := Empty_String;
   begin
      while First <= Stored_Length and then String_Types.Element (Name, First) = '-' loop
         First := First + 1;
      end loop;
      for I in First .. Stored_Length loop
         Result := String_Types."&" (Result, String_Types.Element (Name, I));
      end loop;
      return Result;
   end Strip_Leading_Dashes;

   --  "--" & Long (dashes added if missing; existing ones normalized).
   function Dashed_Long_Name (Long_Name : String_Type) return String_Type is
   begin
      return String_Types."&" (Dash_Run (2), Strip_Leading_Dashes (Long_Name));
   end Dashed_Long_Name;

   --  Value-holder placeholder for a long-named option: the option's
   --  long name upper-cased with inner dashes folded to underscores —
   --  the same spelling pipeline the help renderer shows as <NAME>.
   --  (2026-09-24 amendment, REQ-IRJSON-012: replaced the constant
   --  VALUE placeholder so the dump carries the real display hint.)
   function Holder_Placeholder (Long_Name : String_Type) return String_Type is
      Stored_Length : constant Natural := String_Types.Length (Long_Name);
      Upper_Name    : constant String_Type := String_Types.To_Upper (Long_Name);
      First         : Positive := 1;
      Result        : String_Type := Empty_String;
   begin
      while First <= Stored_Length and then String_Types.Element (Upper_Name, First) = '-' loop
         First := First + 1;
      end loop;
      for I in First .. Stored_Length loop
         declare
            C : constant Character_Type := String_Types.Element (Upper_Name, I);
         begin
            if C = '-' then
               Result := String_Types."&" (Result, '_');
            else
               Result := String_Types."&" (Result, C);
            end if;
         end;
      end loop;
      return Result;
   end Holder_Placeholder;

   ---------------------------------------------------------------------------
   --  Feed Classification (D1, D3, D8)
   ---------------------------------------------------------------------------

   --  Owning command of a feed entry: No_Command entries are
   --  root-scoped metadata (REQ-IRJSON-001) and attach to the root.
   function Feed_Owner (E : Dump_Arg_Entry) return Cmd.Command_Id_Extended
   is (if E.Command_Id = Cmd.No_Command then Cmd.Command_Id_Extended (Walk_Input.Root_Id) else E.Command_Id);

   function Belongs_To (E : Dump_Arg_Entry; Id : Cmd.Command_Id) return Boolean
   is (Feed_Owner (E) = Cmd.Command_Id_Extended (Id));

   --  True when command Id declares the standalone environment entity E
   --  (REQ-IRJSON-013, FUNC-ENV-014); No_Command entries attach to the
   --  root, like Feed_Owner.
   function Owns_Environment (Id : Cmd.Command_Id; E : Environment_Entry) return Boolean
   is ((if E.Command_Id = Cmd.No_Command then Cmd.Command_Id_Extended (Walk_Input.Root_Id) else E.Command_Id)
       = Cmd.Command_Id_Extended (Id));

   --  D8: captured-Id exclusion only — no name matching (ADR-0015).
   --  @relation(REQ-IRJSON-008)
   function Is_Excluded (Id : Cmd.Command_Id) return Boolean is
   begin
      for I in 1 .. Walk_Input.Excluded_Count loop
         if Walk_Input.Excluded_Commands (I).Id = Id then
            return True;
         end if;
      end loop;
      return False;
   end Is_Excluded;

   --  D3: a registry Option_Def and a captured handle name the same
   --  option when their normalized long names match, or (short-only)
   --  when the short characters match.
   function Same_Option_Key (Def_Rec : Par.Option_Def; Handle : Args.Argument_Access) return Boolean is
      None     : constant Character_Type := Character_Type'Val (0);
      Def_Long : constant String_Type := Strip_Leading_Dashes (Def_Rec.Long_Name);
      Arg_Long : constant String_Type := Strip_Leading_Dashes (Args.Get_Long_Name (Handle));
   begin
      if String_Types.Length (Def_Long) > 0 and then String_Types.Length (Arg_Long) > 0 then
         return Def_Long = Arg_Long;
      end if;
      return Def_Rec.Short_Name /= None and then Def_Rec.Short_Name = Args.Get_Short_Name (Handle);
   end Same_Option_Key;

   --  D4: the effective (explicit or derived) env name of a feed entry;
   --  "" for a handle the runtime never reads from the environment.
   --  @relation(REQ-IRJSON-006)
   function Feed_Env_Name (Handle : Args.Argument_Access; Env_Bound : Boolean) return String_Type is
   begin
      if not Env_Bound then
         return Empty_String;
      end if;
      return
        Env.Resolve_Effective_Name
          (Long_Name       => Args.Get_Long_Name (Handle),
           Prefix          => Walk_Input.Env_Prefix,
           Env_Name        => Args.Get_Env_Name (Handle),
           Env_Is_Explicit => Args.Is_Env_Explicit (Handle));
   end Feed_Env_Name;

   ---------------------------------------------------------------------------
   --  Fixed Images (REQ-IRJSON-003, REQ-IRJSON-007)
   ---------------------------------------------------------------------------

   --  Command_Mode -> parsingMode image ("normal"|"direct"|"hybrid"|
   --  "topic"), mapped explicitly (Command_Mode'Image is "MODE_NORMAL").
   function Parsing_Mode_Image (Mode : Cmd.Command_Mode) return String_Type
   is (case Mode is
         when Mode_Normal => To_String_Type ("normal"),
         when Mode_Direct => To_String_Type ("direct"),
         when Mode_Hybrid => To_String_Type ("hybrid"),
         when Mode_Topic  => To_String_Type ("topic"));

   --  Unknown_Parameter_Mode -> image ("strict"|"permissive"|
   --  "collector"), emitted only under an explicit override.
   function Unknown_Params_Image (Mode : Par.Unknown_Parameter_Mode) return String_Type
   is (case Mode is
         when Par.Mode_Strict     => To_String_Type ("strict"),
         when Par.Mode_Permissive => To_String_Type ("permissive"),
         when Par.Mode_Collector  => To_String_Type ("collector"));

   --  Lowercased identifier image (prerequisite kinds, value hints) —
   --  ASCII text handled on the local Latin-1 image only.
   function Lowered_Image (Text : String) return String is
      Out_Buf : String := Text;
   begin
      for I in Out_Buf'Range loop
         Out_Buf (I) := Ada.Characters.Handling.To_Lower (Out_Buf (I));
      end loop;
      return Out_Buf;
   end Lowered_Image;

   --  Maximum of the {minimum, maximum} arity pair: a bounded maximum is
   --  emitted as declared (the parser enforces it); only an unbounded
   --  arity (Maximum_Allowed = Natural'Last) takes the worked example's
   --  1024 ceiling (REQ-IRJSON-010: deterministic output, no Natural'Last
   --  flicker).
   function Arity_Maximum (Raw_Max : Natural) return Natural
   is (if Raw_Max = Natural'Last then Variadic_Maximum else Raw_Max);

   ---------------------------------------------------------------------------
   --  Buffer Primitives
   ---------------------------------------------------------------------------

   --  Append Latin-1 implementation text (indentation, keys, braces,
   --  pre-composed escape sequences).  Named distinctly from App_S so
   --  call sites never face a String/String_Type resolution.
   procedure App_T (Text : String) is
   begin
      Doc_Buffer := Doc_Buffer & Text;
   end App_T;

   --  Append String_Type content.  Prefixed operator call per the
   --  anystrings portability rules.
   procedure App_S (Value : String_Type) is
   begin
      Doc_Buffer := String_Types."&" (Doc_Buffer, Value);
   end App_S;

   --  Append a non-negative decimal number with minimal digits — no
   --  Integer'Image leading space, no locale (REQ-IRJSON-010).
   procedure App_Num (N : Natural) is
      Tmp      : Natural := N;
      Reversed : String (1 .. 10) := [others => ' '];
      Len      : Natural := 0;
   begin
      if Tmp = 0 then
         App_T ("0");
         return;
      end if;
      while Tmp > 0 loop
         Len := Len + 1;
         Reversed (Len) := Hex_Digits (Tmp mod 10 + 1);
         Tmp := Tmp / 10;
      end loop;
      declare
         Text : String (1 .. Len);
      begin
         for J in 1 .. Len loop
            Text (J) := Reversed (Len - J + 1);
         end loop;
         App_T (Text);
      end;
   end App_Num;

   --  Two-space indentation per nesting level (golden-pinned layout).
   procedure App_Indent (Level : Natural) is
   begin
      App_T (String'(1 .. 2 * Level => ' '));
   end App_Indent;

   procedure App_Newline is
   begin
      App_T (String'(1 => ASCII.LF));
   end App_Newline;

   ---------------------------------------------------------------------------
   --  Structural Primitives
   ---------------------------------------------------------------------------

   --  Member/array-element separator: comma before every line after the
   --  container's first, then newline + indent.  Opened containers reset
   --  Current_First, so the same primitive serves object members and
   --  array elements.
   procedure Begin_Line (Level : Natural) is
   begin
      if Current_First then
         Current_First := False;
      else
         App_T (",");
      end if;
      App_Newline;
      App_Indent (Level);
   end Begin_Line;

   --  Open an object/array member: separator line + `"key": {` (or `[`).
   --  The opened container starts its own fresh member sequence.
   procedure Emit_Open (Level : Natural; Key : String; Bracket : String) is
   begin
      Begin_Line (Level);
      App_T ('"' & Key & """: " & Bracket);
      Current_First := True;
   end Emit_Open;

   --  Close a container opened by Emit_Open (or by a command-object
   --  opener): newline + the opening key's indentation level.
   procedure Emit_Close (Level : Natural; Bracket : String) is
   begin
      App_Newline;
      App_Indent (Level);
      App_T (Bracket);
   end Emit_Close;

   --  Scalar member separator: just the key on a fresh line.
   procedure Emit_Key (Level : Natural; Key : String) is
   begin
      Begin_Line (Level);
      App_T ('"' & Key & """: ");
   end Emit_Key;

   --  One escaped, double-quoted string body (D7 normalization applies).
   procedure Emit_Quoted (Value : String_Type) is
   begin
      App_T (Quote_Char);
      App_S (To_Json_String (Value));
      App_T (Quote_Char);
   end Emit_Quoted;

   procedure Emit_Str (Level : Natural; Key : String; Value : String_Type) is
   begin
      Emit_Key (Level, Key);
      Emit_Quoted (Value);
   end Emit_Str;

   procedure Emit_Bool (Level : Natural; Key : String; Flag : Boolean) is
   begin
      Emit_Key (Level, Key);
      if Flag then
         App_T ("true");
      else
         App_T ("false");
      end if;
   end Emit_Bool;

   procedure Emit_Num (Level : Natural; Key : String; N : Natural) is
   begin
      Emit_Key (Level, Key);
      App_Num (N);
   end Emit_Num;

   --  Signed variant (exit codes may be negative, REQ-IRJSON-004): a '-'
   --  then the magnitude.  The digits are taken from the negative value
   --  itself, so Integer'First needs no out-of-range negation.
   procedure Emit_Int (Level : Natural; Key : String; N : Integer) is
      Tmp      : Integer := N;
      Reversed : String (1 .. 11) := [others => ' '];
      Len      : Natural := 0;
   begin
      Emit_Key (Level, Key);
      if N >= 0 then
         App_Num (N);
         return;
      end if;
      App_T ("-");
      while Tmp /= 0 and then Len < Reversed'Last loop
         Len := Len + 1;
         Reversed (Len) := Hex_Digits (abs (Tmp rem 10) + 1);
         Tmp := Tmp / 10;
      end loop;
      for J in reverse 1 .. Len loop
         App_T (Reversed (J .. J));
      end loop;
   end Emit_Int;

   --  One object/element node opener inside an array: separator line +
   --  opening brace; the node starts its own fresh member sequence.
   procedure Open_Node_Line (Level : Natural) is
   begin
      Begin_Line (Level);
      App_T ("{");
      Current_First := True;
   end Open_Node_Line;

   ---------------------------------------------------------------------------
   --  D7 — Uniform \uXXXX Normalization (REQ-IRJSON-009)
   ---------------------------------------------------------------------------

   --  @relation(REQ-IRJSON-009) @relation(REQ-IRJSON-010)
   function To_Json_String (Value : String_Type) return String_Type is
      Out_Buf : String_Type := Empty_String;

      Quote_Escape : constant String (1 .. 2) := ('\', '"');
      Slash_Escape : constant String (1 .. 2) := ('\', '\');
      B_Escape     : constant String (1 .. 2) := ('\', 'b');
      F_Escape     : constant String (1 .. 2) := ('\', 'f');
      N_Escape     : constant String (1 .. 2) := ('\', 'n');
      R_Escape     : constant String (1 .. 2) := ('\', 'r');
      T_Escape     : constant String (1 .. 2) := ('\', 't');
      U_Prefix     : constant String (1 .. 2) := ('\', 'u');

      procedure Put (Text : String) is
      begin
         Out_Buf := Out_Buf & Text;
      end Put;

      --  One lowercase \uXXXX escape (D7).
      procedure Put_U (Code_Point : Natural) is
         Hex : String (1 .. 4);
         Tmp : Natural := Code_Point;
      begin
         for J in reverse 1 .. 4 loop
            Hex (J) := Hex_Digits (Tmp mod 16 + 1);
            Tmp := Tmp / 16;
         end loop;
         Put (U_Prefix & Hex);
      end Put_U;

      --  Code points on every backend: Element walks the UTF-8 bytes of the
      --  standard backend, which escaped each byte of a non-ASCII character
      --  (an em dash came out as three escapes, one per byte) instead of its code point.
      Code_Points : constant Wide_Wide_String := To_Wide_Wide_String (Value);

   begin
      for Code_Point of Code_Points loop
         declare
            Cp : constant Natural := Wide_Wide_Character'Pos (Code_Point);
         begin
            if Cp = 16#22# then
               Put (Quote_Escape);
            elsif Cp = 16#5C# then
               Put (Slash_Escape);
            elsif Cp = 16#08# then
               Put (B_Escape);
            elsif Cp = 16#0C# then
               Put (F_Escape);
            elsif Cp = 16#0A# then
               Put (N_Escape);
            elsif Cp = 16#0D# then
               Put (R_Escape);
            elsif Cp = 16#09# then
               Put (T_Escape);
            elsif Cp < 16#20# then
               Put_U (Cp);
            elsif Cp <= 16#7E# then
               Put (String'(1 => Character'Val (Cp)));
            elsif Cp <= 16#FFFF# then
               Put_U (Cp);
            elsif Cp <= 16#10FFFF# then
               declare
                  Offset : constant Natural := Cp - 16#10000#;
               begin
                  Put_U (16#D800# + Offset / 16#400#);
                  Put_U (16#DC00# + Offset mod 16#400#);
               end;
            else
               Put_U (16#FFFD#);
            end if;
         end;
      end loop;
      return Out_Buf;
   end To_Json_String;

   ---------------------------------------------------------------------------
   --  Command Node Emission (REQ-IRJSON-003)
   ---------------------------------------------------------------------------

   --  The caller opened the node's object inline; this procedure emits
   --  the members in the fixed order and the closing brace line.  Level
   --  is the member-line level (2 for the root); Depth is 1 at the root.
   procedure Emit_Command (Id : Cmd.Command_Id; Level : Natural; Depth : Natural) is
      C : constant Cmd.Command := Cmd.Get_Command (Walk_Input.Registry.Constant_Reference, Id);

      --  Feed-merge bookkeeping (D3): one consumed flag per feed slot.
      Used : array (1 .. Max_Registry_Args) of Boolean := [others => False];

      --  Per-command facet roll-ups (REQ-IRJSON-005 / -006), collected
      --  before emission so the all-or-none rule applies per command.
      Cat_Names : array (1 .. Max_Registry_Args + 1) of String_Type := [others => Empty_String];
      Cat_Descs : array (1 .. Max_Registry_Args + 1) of String_Type := [others => Empty_String];
      Cat_Count : Natural := 0;
      Env_Names : array (1 .. Max_Registry_Args) of String_Type := [others => Empty_String];
      Env_Count : Natural := 0;

      function Category_Known (Name : String_Type) return Boolean is
      begin
         for I in 1 .. Cat_Count loop
            if Cat_Names (I) = Name then
               return True;
            end if;
         end loop;
         return False;
      end Category_Known;

      procedure Collect_Category (Cat : Args.Category_Access) is
      begin
         if Cat /= null and then not Category_Known (Cat.Name) then
            Cat_Count := Cat_Count + 1;
            Cat_Names (Cat_Count) := Cat.Name;
            Cat_Descs (Cat_Count) := Cat.Description;
         end if;
      end Collect_Category;

      procedure Collect_Env_Name (Name : String_Type) is
         Known : Boolean := False;
      begin
         if String_Types.Length (Name) > 0 then
            for I in 1 .. Env_Count loop
               if Env_Names (I) = Name then
                  Known := True;
               end if;
            end loop;
            if not Known then
               Env_Count := Env_Count + 1;
               Env_Names (Env_Count) := Name;
            end if;
         end if;
      end Collect_Env_Name;

      --  Option value holder ($defs/Argument): name/required/arity, the
      --  maximum being 1024 when variadic (worked-example convention), then
      --  the value surface facets (REQ-IRJSON-018): x-aclida-delimiter
      --  (canonical, first character), x-aclida-delimiter-alternatives (the
      --  others, only with more than one character), x-aclida-word-capture
      --  ("variadic" only) and x-aclida-implicit-value ("" = not an
      --  optional-value option).  Required is False for an optional value.
      --  @relation(REQ-IRJSON-012) @relation(REQ-IRJSON-018)
      procedure Emit_Value_Holder
        (H_Level      : Natural;
         Required     : Boolean;
         Placeholder  : String_Type;
         Min          : Natural;
         Max          : Natural;
         Delimiters   : String_Type := Empty_String;
         Word_Capture : Arit.Word_Capture_Mode := Arit.One_Word;
         Implicit     : String_Type := Empty_String)
      is
         use type Arit.Word_Capture_Mode;
         Wide : constant Wide_Wide_String := To_Wide_Wide_String (Delimiters);
      begin
         Emit_Open (H_Level, "arguments", "[");
         Begin_Line (H_Level + 1);
         App_T ("{");
         Current_First := True;
         Emit_Str (H_Level + 2, "name", Placeholder);
         Emit_Bool (H_Level + 2, "required", Required);
         Emit_Open (H_Level + 2, "arity", "{");
         Emit_Num (H_Level + 3, "minimum", Min);
         Emit_Num (H_Level + 3, "maximum", Max);
         Emit_Close (H_Level + 2, "}");
         if Wide'Length > 0 then
            Emit_Str (H_Level + 2, "x-aclida-delimiter", From_Wide_Wide_String (Wide (Wide'First .. Wide'First)));
            if Wide'Length > 1 then
               Emit_Open (H_Level + 2, "x-aclida-delimiter-alternatives", "[");
               for K in Wide'First + 1 .. Wide'Last loop
                  Begin_Line (H_Level + 3);
                  Emit_Quoted (From_Wide_Wide_String (Wide (K .. K)));
               end loop;
               Emit_Close (H_Level + 2, "]");
            end if;
            if Word_Capture = Arit.Variadic then
               Emit_Str (H_Level + 2, "x-aclida-word-capture", To_String_Type ("variadic"));
            end if;
         end if;
         if String_Types.Length (Implicit) > 0 then
            Emit_Str (H_Level + 2, "x-aclida-implicit-value", Implicit);
         end if;
         Emit_Close (H_Level + 1, "}");
         Emit_Close (H_Level, "]");
      end Emit_Value_Holder;

      --  One option/flag object from a captured handle: every rich facet
      --  is read through the public Arguments API (D1).  The caller
      --  opened the node; the caller also closes it.
      --  "x-aclida-occurrences" member: "repeatable" / "last-wins", omitted
      --  when the effective policy is Single.  @relation(REQ-IRJSON-014)
      procedure Emit_Occurrences (O_Level : Natural; Policy : Aclida.CLI.Occurrences.Occurrence_Policy) is
      begin
         case Policy is
            when Aclida.CLI.Occurrences.Single     =>
               null;

            when Aclida.CLI.Occurrences.Repeatable =>
               Emit_Str (O_Level, "x-aclida-occurrences", To_String_Type ("repeatable"));

            when Aclida.CLI.Occurrences.Last_Wins  =>
               Emit_Str (O_Level, "x-aclida-occurrences", To_String_Type ("last-wins"));
         end case;
      end Emit_Occurrences;

      procedure Emit_Feed_Option (O_Level : Natural; Handle : Args.Argument_Access; Env_Bound : Boolean) is
         Long            : constant String_Type := Args.Get_Long_Name (Handle);
         Short           : constant Character_Type := Args.Get_Short_Name (Handle);
         None            : constant Character_Type := Character_Type'Val (0);
         Ar              : constant Arit.Arity := Args.Get_Arity (Handle);
         Min             : constant Natural := Arit.Minimum_Required (Ar);
         --  The real per-occurrence bounds (REQ-IRJSON-018): a bounded
         --  maximum is emitted as declared, an unbounded one as 1024.
         Max             : constant Natural := Arity_Maximum (Arit.Maximum_Allowed (Ar));
         --  2026-09-24 amendment (REQ-IRJSON-012): the holder must be
         --  emitted whenever the option CONSUMES values (Maximum_Allowed
         --  > 0), NOT only when the option itself is mandatory — the
         --  previous Needs_Value (Minimum_Required > 0) test suppressed
         --  the holder for every optional value-taking option.
         Consumes_Values : constant Boolean := Max > 0;
         Hint            : constant Comp.Value_Hint_Kind := Args.Get_Value_Hint (Handle);
         Eff_Env         : constant String_Type := Feed_Env_Name (Handle, Env_Bound);
      begin
         --  name (--long, or -x for short-only entries)
         if String_Types.Length (Long) > 0 then
            Emit_Str (O_Level, "name", Dashed_Long_Name (Long));
         else
            Emit_Key (O_Level, "name");
            Emit_Quoted (Short_Spelling (Short));
         end if;

         --  aliases: a long-named option's short char is its sole alias
         if String_Types.Length (Long) > 0 and then Short /= None then
            Emit_Open (O_Level, "aliases", "[");
            Begin_Line (O_Level + 1);
            App_T ("""-");
            App_S (To_Json_String (From_Character (Short)));
            App_T ("""");
            Emit_Close (O_Level, "]");
         end if;

         if Args.Is_Required (Handle) then
            Emit_Bool (O_Level, "required", True);
         end if;

         if not String_Types.Is_Empty (Args.Get_Description (Handle)) then
            Emit_Str (O_Level, "description", Args.Get_Description (Handle));
         end if;

         if not String_Types.Is_Empty (Args.Get_Group_ID (Handle)) then
            Emit_Str (O_Level, "group", Args.Get_Group_ID (Handle));
         end if;

         --  @relation(REQ-IRJSON-012) (holder + env/allowed annotation parity)
         if Consumes_Values then
            --  Real per-occurrence minimum (always >= 1 for an option) and
            --  the value surface facets (REQ-IRJSON-018)
            Emit_Value_Holder
              (O_Level,
               Required     => not Args.Is_Optional_Value (Handle),
               Placeholder  =>
                 (if String_Types.Length (Long) > 0 then Holder_Placeholder (Long) else Short_Spelling (Short)),
               Min          => Natural'Max (1, Min),
               Max          => Max,
               Delimiters   => Args.Get_Delimiters (Handle),
               Word_Capture => Args.Get_Word_Capture (Handle),
               Implicit     => Args.Get_Implicit_Value_As_String (Handle));
         end if;

         if Args.Is_Hidden (Handle) then
            Emit_Bool (O_Level, "hidden", True);
         end if;

         --  Per-option category reference (REQ-IRJSON-005).
         if Args.Get_Category (Handle) /= null then
            declare
               Opt_Cat : constant Args.Category_Access := Args.Get_Category (Handle);
            begin
               Emit_Open (O_Level, "x-aclida-category", "{");
               Emit_Str (O_Level + 1, "name", Opt_Cat.Name);
               if not String_Types.Is_Empty (Opt_Cat.Description) then
                  Emit_Str (O_Level + 1, "description", Opt_Cat.Description);
               end if;
               Emit_Close (O_Level, "}");
            end;
         end if;

         --  Effective env binding and its allow-empty toggle
         --  (REQ-IRJSON-006); emitted only when a binding exists.
         if not String_Types.Is_Empty (Eff_Env) then
            Emit_Str (O_Level, "x-aclida-env", Eff_Env);
            if Args.Has_Allow_Empty_Env (Handle) then
               Emit_Bool (O_Level, "x-aclida-env-allow-empty", True);
            end if;
         end if;

         if Args.Is_Sensitive (Handle) then
            Emit_Bool (O_Level, "x-aclida-sensitive", True);
         end if;

         --  Effective occurrence policy, omitted for Single (REQ-IRJSON-014)
         Emit_Occurrences (O_Level, Args.Effective_Occurrences (Handle, Walk_Input.Default_Occurrences));

         if Hint /= Comp.No_Hint then
            Emit_Str (O_Level, "x-aclida-type", To_String_Type (Lowered_Image (Comp.Value_Hint_Kind'Image (Hint))));
         end if;

         if Args.Get_Completion_Provider (Handle) /= null then
            Emit_Bool (O_Level, "x-aclida-completion-provider", True);
         end if;

         --  The default annotation follows the help pipeline: a flag
         --  declared Hide_Default_Value, or a counter (Repeatable flag),
         --  shows no default (REQ-IRJSON-015, FUNC-HELP-017).  A flag
         --  always has a "true"/"false" default, so the display-only hint
         --  is never shown for a flag, as in the help (FUNC-HELP-020).
         if Args.Is_Flag (Handle)
           and then (Args.Has_Default_Value_Hidden (Handle)
                     or else Args.Effective_Occurrences (Handle, Walk_Input.Default_Occurrences)
                             = Aclida.CLI.Occurrences.Repeatable)
         then
            null;
         elsif not String_Types.Is_Empty (Args.Get_Default_Value_As_String (Handle)) then
            Emit_Str (O_Level, "x-aclida-default", Args.Get_Default_Value_As_String (Handle));
         elsif not String_Types.Is_Empty (Args.Get_Default_Hint (Handle)) then
            --  Display-only default text, at the default's place; never
            --  together with x-aclida-default (REQ-IRJSON-018 AC3)
            Emit_Str (O_Level, "x-aclida-default-hint", Args.Get_Default_Hint (Handle));
         end if;

         --  Allowed values (2026-09-24 amendment, REQ-IRJSON-012): the
         --  single-line description (the help pipeline's legacy "Allowed:"
         --  form) whenever the entity carries a constraint, plus the
         --  structured per-value form (constrained enumerations) when
         --  registered.  Both are omitted when there is no constraint.
         declare
            Allowed_S : constant String_Type := Args.Get_Allowed_Values_Description (Handle.all);
            Details   : constant Args.Allowed_Value_Details := Args.Get_Allowed_Values_Detailed (Handle.all);
         begin
            if not String_Types.Is_Empty (Allowed_S) then
               Emit_Str (O_Level, "x-aclida-allowed", Allowed_S);
            end if;
            if Natural (Args.Allowed_Value_Detail_Vectors.Length (Details)) > 0 then
               Emit_Open (O_Level, "x-aclida-allowed-details", "[");
               for D of Details loop
                  Open_Node_Line (O_Level + 1);
                  Emit_Str (O_Level + 2, "value", D.Label);
                  if not String_Types.Is_Empty (D.Description) then
                     Emit_Str (O_Level + 2, "description", D.Description);
                  end if;
                  Emit_Close (O_Level + 1, "}");
               end loop;
               Emit_Close (O_Level, "]");
            end if;
         end;

         if Args.Has_Negation_Suppressed (Handle) then
            Emit_Bool (O_Level, "x-aclida-no-negation", True);
         end if;

         if Args.Is_Deprecated (Handle) then
            Emit_Bool (O_Level, "x-aclida-deprecated", True);
         end if;
         if not String_Types.Is_Empty (Args.Get_Deprecation_Message (Handle)) then
            Emit_Str (O_Level, "x-aclida-deprecation-message", Args.Get_Deprecation_Message (Handle));
         end if;

         --  @relation(REQ-IRJSON-017) emitted only when non-inheritable
         if not Args.Is_Inheritable (Handle) then
            Emit_Bool (O_Level, "x-aclida-inheritable", False);
         end if;
      end Emit_Feed_Option;

      --  Option object from an unmatched registry Option_Def (D3:
      --  registry facets only, still emitted — nothing dropped).
      procedure Emit_Def_Option (O_Level : Natural; Def_Rec : Par.Option_Def) is
         Long  : constant String_Type := Def_Rec.Long_Name;
         Short : constant Character_Type := Def_Rec.Short_Name;
         None  : constant Character_Type := Character_Type'Val (0);
         --  The declared per-occurrence maximum (Positive'Last = unbounded)
         Max   : constant Natural := (if Def_Rec.Requires_Value then Arity_Maximum (Def_Rec.Max_Values) else 0);
      begin
         if String_Types.Length (Long) > 0 then
            Emit_Str (O_Level, "name", Dashed_Long_Name (Long));
         else
            Emit_Key (O_Level, "name");
            Emit_Quoted (Short_Spelling (Short));
         end if;

         if String_Types.Length (Long) > 0 and then Short /= None then
            Emit_Open (O_Level, "aliases", "[");
            Begin_Line (O_Level + 1);
            App_T ("""-");
            App_S (To_Json_String (From_Character (Short)));
            App_T ("""");
            Emit_Close (O_Level, "]");
         end if;

         if not String_Types.Is_Empty (Def_Rec.Description) then
            Emit_Str (O_Level, "description", Def_Rec.Description);
         end if;

         if Def_Rec.Requires_Value then
            Emit_Value_Holder
              (O_Level,
               Required    => True,
               Placeholder =>
                 (if String_Types.Length (Long) > 0 then Holder_Placeholder (Long) else Short_Spelling (Short)),
               Min         => 1,
               Max         => Max);
         end if;

         --  Registry-only definitions carry no explicit policy: the root
         --  default applies (REQ-IRJSON-014)
         Emit_Occurrences (O_Level, Walk_Input.Default_Occurrences);

         --  The parser offers no --no- form for a registry-only flag (the
         --  built-in --help) (REQ-IRJSON-015).
         if not Def_Rec.Requires_Value then
            Emit_Bool (O_Level, "x-aclida-no-negation", True);
         end if;
      end Emit_Def_Option;

      --  One positional Argument object (feed, registration order).
      --  The arity maximum is the declared one (the parser assigns at most
      --  that many words); 1024 only for an unbounded positional.
      procedure Emit_Feed_Positional (A_Level : Natural; Handle : Args.Argument_Access; Env_Bound : Boolean) is
         Ar  : constant Arit.Arity := Args.Get_Arity (Handle);
         Max : constant Natural := Arity_Maximum (Arit.Maximum_Allowed (Ar));
      begin
         Emit_Str (A_Level, "name", Args.Get_Name (Handle));
         if Args.Is_Required (Handle) then
            Emit_Bool (A_Level, "required", True);
         end if;
         if not String_Types.Is_Empty (Args.Get_Description (Handle)) then
            Emit_Str (A_Level, "description", Args.Get_Description (Handle));
         end if;
         Emit_Open (A_Level, "arity", "{");
         Emit_Num (A_Level + 1, "minimum", Arit.Minimum_Required (Ar));
         Emit_Num (A_Level + 1, "maximum", Max);
         Emit_Close (A_Level, "}");
         --  2026-09-24 amendment (REQ-IRJSON-012): environment fallback
         --  annotation parity with the help pipeline's positional rows.
         declare
            Arg_Eff_Env : constant String_Type := Feed_Env_Name (Handle, Env_Bound);
         begin
            if not String_Types.Is_Empty (Arg_Eff_Env) then
               Emit_Str (A_Level, "x-aclida-env", Arg_Eff_Env);
            end if;
         end;
         if Args.Is_Hidden (Handle) then
            Emit_Bool (A_Level, "hidden", True);
         end if;
      end Emit_Feed_Positional;

   begin
      --  Facet roll-ups: the command's own category first, then every
      --  feed entry bound to this command (options and positionals feed
      --  categories and env bindings: the runtime reads the environment
      --  fallback of both, REQ-IRJSON-006).
      if C.Category /= null then
         Collect_Category (C.Category);
      end if;
      for F in 1 .. Walk_Input.Count loop
         declare
            E : constant Dump_Arg_Entry := Walk_Input.Args (F);
         begin
            if Belongs_To (E, Id) then
               Collect_Category (Args.Get_Category (E.Handle));
               Collect_Env_Name (Feed_Env_Name (E.Handle, E.Env_Bound));
            end if;
         end;
      end loop;

      --  name / description / longDescription
      Emit_Str (Level, "name", Cmd.Get_Name (C));
      if not String_Types.Is_Empty (Cmd.Get_Description (C)) then
         Emit_Str (Level, "description", Cmd.Get_Description (C));
      end if;
      if Cmd.Has_Long_Description (C) then
         Emit_Str (Level, "longDescription", Cmd.Get_Long_Description (C));
      end if;

      --  aliases[] in registration order (REQ-IRJSON-003)
      if Cmd.Alias_Count (C) > 0 then
         Emit_Open (Level, "aliases", "[");
         for I in 1 .. Cmd.Alias_Count (C) loop
            Begin_Line (Level + 1);
            App_T ("""");
            App_S (To_Json_String (Cmd.Get_Alias (C, I)));
            App_T ("""");
         end loop;
         Emit_Close (Level, "]");
      end if;

      --  hidden / deprecated / deprecationMessage (unset facets omitted)
      if Cmd.Is_Hidden (C) then
         Emit_Bool (Level, "hidden", True);
      end if;
      if Cmd.Is_Deprecated (C) then
         Emit_Bool (Level, "deprecated", True);
      end if;
      if not String_Types.Is_Empty (Cmd.Get_Deprecation_Message (C)) then
         Emit_Str (Level, "deprecationMessage", Cmd.Get_Deprecation_Message (C));
      end if;

      --  parsingMode (explicit image mapping)
      Emit_Str (Level, "parsingMode", Parsing_Mode_Image (Cmd.Get_Mode (C)));

      --  options[]: the registry backbone in registration order merged
      --  with the feed (D3); unmatched entries of either side emit.
      declare
         Backbone    : constant Natural := Par.Option_Length (C.Options);
         Has_Options : Boolean := Backbone > 0;
      begin
         if not Has_Options then
            for F in 1 .. Walk_Input.Count loop
               if Belongs_To (Walk_Input.Args (F), Id) and then not Args.Is_Argument (Walk_Input.Args (F).Handle) then
                  Has_Options := True;
               end if;
            end loop;
         end if;

         if Has_Options then
            Emit_Open (Level, "options", "[");

            for O in 1 .. Backbone loop
               declare
                  Def_Rec : constant Par.Option_Def := Par.Option_Vectors.Element (C.Options, O);
                  Match   : Natural := 0;
               begin
                  for F in 1 .. Walk_Input.Count loop
                     if Match = 0
                       and then not Used (F)
                       and then Belongs_To (Walk_Input.Args (F), Id)
                       and then not Args.Is_Argument (Walk_Input.Args (F).Handle)
                       and then Same_Option_Key (Def_Rec, Walk_Input.Args (F).Handle)
                     then
                        Match := F;
                     end if;
                  end loop;

                  Open_Node_Line (Level + 1);
                  if Match > 0 then
                     Used (Match) := True;
                     Emit_Feed_Option (Level + 2, Walk_Input.Args (Match).Handle, Walk_Input.Args (Match).Env_Bound);
                  else
                     Emit_Def_Option (Level + 2, Def_Rec);
                  end if;
                  Emit_Close (Level + 1, "}");
               end;
            end loop;

            --  Unmatched feed options still emit (D3: nothing dropped).
            for F in 1 .. Walk_Input.Count loop
               if not Used (F)
                 and then Belongs_To (Walk_Input.Args (F), Id)
                 and then not Args.Is_Argument (Walk_Input.Args (F).Handle)
               then
                  Used (F) := True;
                  Open_Node_Line (Level + 1);
                  Emit_Feed_Option (Level + 2, Walk_Input.Args (F).Handle, Walk_Input.Args (F).Env_Bound);
                  Emit_Close (Level + 1, "}");
               end if;
            end loop;

            Emit_Close (Level, "]");
         end if;
      end;

      --  arguments[]: feed positionals in registration order
      declare
         Has_Positionals : Boolean := False;
      begin
         for F in 1 .. Walk_Input.Count loop
            if Belongs_To (Walk_Input.Args (F), Id) and then Args.Is_Argument (Walk_Input.Args (F).Handle) then
               Has_Positionals := True;
            end if;
         end loop;

         if Has_Positionals then
            Emit_Open (Level, "arguments", "[");
            for F in 1 .. Walk_Input.Count loop
               if Belongs_To (Walk_Input.Args (F), Id) and then Args.Is_Argument (Walk_Input.Args (F).Handle) then
                  Open_Node_Line (Level + 1);
                  Emit_Feed_Positional (Level + 2, Walk_Input.Args (F).Handle, Walk_Input.Args (F).Env_Bound);
                  Emit_Close (Level + 1, "}");
               end if;
            end loop;
            Emit_Close (Level, "]");
         end if;
      end;

      --  subcommands[] in registration order; guard order is excluded
      --  id (D8) -> visited -> depth cap (REQ-IRJSON-003, §4.2).
      if Cmd.Subcommand_Count (C) > 0 then
         Emit_Open (Level, "subcommands", "[");
         for S in 1 .. Cmd.Subcommand_Count (C) loop
            declare
               Child : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (C, S);
            begin
               if not Is_Excluded (Child) and then not Visited (Child) and then Depth + 1 <= Cmd.Max_Path_Depth then
                  Visited (Child) := True;
                  Open_Node_Line (Level + 1);
                  --  Emit_Command closes the child object itself at Level+1.
                  Emit_Command (Child, Level + 2, Depth + 1);
               end if;
            end;
         end loop;
         Emit_Close (Level, "]");
      end if;

      --  exitCodes[] in declaration order (REQ-IRJSON-004)
      if Cmd.Get_Exit_Code_Count (C) > 0 then
         Emit_Open (Level, "exitCodes", "[");
         for I in 1 .. Cmd.Get_Exit_Code_Count (C) loop
            declare
               Code_Entry : constant Cmd.Exit_Code_Entry := Cmd.Get_Exit_Code_Entry (C, I);
            begin
               Open_Node_Line (Level + 1);
               Emit_Int (Level + 2, "code", Integer (Code_Entry.Code));
               Emit_Str (Level + 2, "description", Code_Entry.Description);
               Emit_Close (Level + 1, "}");
            end;
         end loop;
         Emit_Close (Level, "]");
      end if;

      --  examples[] in declaration order, omitted when none (REQ-IRJSON-016)
      declare
         Opened : Boolean := False;
      begin
         for Ex of Walk_Input.Examples loop
            if Ex.Command_Id = Id then
               if not Opened then
                  Emit_Open (Level, "examples", "[");
                  Opened := True;
               end if;
               Open_Node_Line (Level + 1);
               Emit_Str (Level + 2, "command", Ex.Command);
               if not String_Types.Is_Empty (Ex.Description) then
                  Emit_Str (Level + 2, "description", Ex.Description);
               end if;
               Emit_Close (Level + 1, "}");
            end if;
         end loop;
         if Opened then
            Emit_Close (Level, "]");
         end if;
      end;

      --  x-aclida-category: the command's OWN category, same shape as the
      --  option member, so a consumer grouping the command listings
      --  (FUNC-MKDN-010) never has to guess it from the roll-up below,
      --  which mixes it with option/positional categories (REQ-IRJSON-005).
      if C.Category /= null then
         Emit_Open (Level, "x-aclida-category", "{");
         Emit_Str (Level + 1, "name", C.Category.Name);
         if not String_Types.Is_Empty (C.Category.Description) then
            Emit_Str (Level + 1, "description", C.Category.Description);
         end if;
         Emit_Close (Level, "}");
      end if;

      --  x-aclida-categories[] — all-or-none (REQ-IRJSON-005)
      if Cat_Count > 0 then
         Emit_Open (Level, "x-aclida-categories", "[");
         for I in 1 .. Cat_Count loop
            Open_Node_Line (Level + 1);
            Emit_Str (Level + 2, "name", Cat_Names (I));
            if not String_Types.Is_Empty (Cat_Descs (I)) then
               Emit_Str (Level + 2, "description", Cat_Descs (I));
            end if;
            Emit_Close (Level + 1, "}");
         end loop;
         Emit_Close (Level, "]");
      end if;

      --  x-aclida-envNames[] per-command roll-up (REQ-IRJSON-006)
      if Env_Count > 0 then
         Emit_Open (Level, "x-aclida-envNames", "[");
         for I in 1 .. Env_Count loop
            Begin_Line (Level + 1);
            App_T ("""");
            App_S (To_Json_String (Env_Names (I)));
            App_T ("""");
         end loop;
         Emit_Close (Level, "]");
      end if;

      --  x-aclida-environments[] — 2026-09-24 amendment (REQ-IRJSON-013):
      --  the standalone environment entities declared on THIS node
      --  (FUNC-ENV-014: any command may declare some), registration
      --  order, omitted-when-empty; a non-inheritable entity carries
      --  "x-aclida-inheritable": false (REQ-IRJSON-017).
      if (for some E of Walk_Input.Environments => Owns_Environment (Id, E)) then
         Emit_Open (Level, "x-aclida-environments", "[");
         for E of Walk_Input.Environments loop
            if Owns_Environment (Id, E) then
               Open_Node_Line (Level + 1);
               Emit_Str (Level + 2, "name", E.Name);
               if not String_Types.Is_Empty (E.Description) then
                  Emit_Str (Level + 2, "description", E.Description);
               end if;
               if not String_Types.Is_Empty (E.Default) then
                  Emit_Str (Level + 2, "x-aclida-default", E.Default);
               elsif not String_Types.Is_Empty (E.Default_Hint) then
                  --  @relation(REQ-IRJSON-018)
                  Emit_Str (Level + 2, "x-aclida-default-hint", E.Default_Hint);
               end if;
               if not String_Types.Is_Empty (E.Allowed) then
                  Emit_Str (Level + 2, "x-aclida-allowed", E.Allowed);
               end if;
               if not E.Inheritable then
                  --  @relation(REQ-IRJSON-017) @relation(FUNC-ENV-014)
                  Emit_Bool (Level + 2, "x-aclida-inheritable", False);
               end if;
               Emit_Close (Level + 1, "}");
            end if;
         end loop;
         Emit_Close (Level, "]");
      end if;

      --  x-aclida-topic: only a Mode_Topic command carries the facet
      if Cmd.Get_Mode (C) = Cmd.Mode_Topic then
         Emit_Bool (Level, "x-aclida-topic", True);
      end if;

      --  x-aclida-prerequisites[] (structured serialization of the real
      --  keyed-condition IR, per the tech spec §3.2 divergence note).
      if Cmd.Prerequisite_Count (C) > 0 then
         Emit_Open (Level, "x-aclida-prerequisites", "[");
         for I in 1 .. Cmd.Prerequisite_Count (C) loop
            declare
               P : constant Prep.Prerequisite_Definition := Cmd.Get_Prerequisite (C, I);
            begin
               Open_Node_Line (Level + 1);
               Emit_Str (Level + 2, "kind", To_String_Type (Lowered_Image (Prep.Prerequisite_Kind'Image (P.Kind))));
               case P.Kind is
                  when Prep.Metadata_Key_Present                =>
                     Emit_Str (Level + 2, "key", P.Metadata_Presence_Key);

                  when Prep.Metadata_Key_Equals                 =>
                     Emit_Str (Level + 2, "key", P.Metadata_Equals_Key);
                     Emit_Str (Level + 2, "value", P.Metadata_Equals_Value);

                  when Prep.File_Exists | Prep.Directory_Exists =>
                     Emit_Str (Level + 2, "path", P.Path);

                  when Prep.Environment_Variable_Present        =>
                     Emit_Str (Level + 2, "variable", P.Environment_Presence_Name);

                  when Prep.Environment_Variable_Equals         =>
                     Emit_Str (Level + 2, "variable", P.Environment_Equals_Name);
                     Emit_Str (Level + 2, "value", P.Environment_Equals_Value);

                  when Prep.Custom_Predicate                    =>
                     Emit_Str (Level + 2, "predicate", P.Predicate_Name);
               end case;
               if not String_Types.Is_Empty (P.Failure_Message) then
                  Emit_Str (Level + 2, "failureMessage", P.Failure_Message);
               end if;
               Emit_Close (Level + 1, "}");
            end;
         end loop;
         Emit_Close (Level, "]");
      end if;

      --  x-aclida-unknown-params: explicit override only (REQ-IRJSON-007)
      if C.Unknown_Mode_Override then
         Emit_Str (Level, "x-aclida-unknown-params", Unknown_Params_Image (C.Unknown_Mode));
      end if;

      --  Close this node's object (the caller opened it inline).
      Emit_Close (Level - 1, "}");
   end Emit_Command;

   ---------------------------------------------------------------------------
   --  Feed Construction (REQ-IRJSON-001, REQ-IRJSON-008)
   ---------------------------------------------------------------------------

   --  @relation(REQ-IRJSON-001) @relation(REQ-IRJSON-014)
   function Make_Dump_Input
     (Registry            : Cmd.Command_Registry;
      Root_Id             : Cmd.Command_Id;
      App_Version         : String_Type;
      Env_Prefix          : String_Type;
      Default_Occurrences : Aclida.CLI.Occurrences.Occurrence_Policy := Aclida.CLI.Occurrences.Single) return Dump_Input
   is
   begin
      return
        (Registry            => Registry_Holders.To_Holder (Registry),
         Root_Id             => Root_Id,
         App_Version         => App_Version,
         Env_Prefix          => Env_Prefix,
         Default_Occurrences => Default_Occurrences,
         others              => <>);
   end Make_Dump_Input;

   --  @relation(REQ-IRJSON-001)
   function Make_Dump_Input (Registry : Cmd.Command_Registry; Root_Id : Cmd.Command_Id) return Dump_Input is
   begin
      return
        Make_Dump_Input
          (Registry => Registry, Root_Id => Root_Id, App_Version => Empty_String, Env_Prefix => Empty_String);
   end Make_Dump_Input;

   --  @relation(REQ-IRJSON-001)
   procedure Add_Dump_Arg
     (Input      : in out Dump_Input;
      Command_Id : Cmd.Command_Id_Extended;
      Arg        : Args.Argument_Access;
      Env_Bound  : Boolean := True) is
   begin
      Input.Count := Input.Count + 1;
      Input.Args (Input.Count) := (Command_Id => Command_Id, Handle => Arg, Env_Bound => Env_Bound);
   end Add_Dump_Arg;

   --  @relation(REQ-IRJSON-016)
   procedure Add_Dump_Example
     (Input : in out Dump_Input; Command_Id : Cmd.Command_Id; Command : String_Type; Description : String_Type) is
   begin
      Example_Feed_Vectors.Append
        (Input.Examples, Example_Feed_Entry'(Command_Id => Command_Id, Command => Command, Description => Description));
   end Add_Dump_Example;

   --  @relation(REQ-IRJSON-008)
   procedure Add_Excluded_Command (Input : in out Dump_Input; Id : Cmd.Command_Id; Name : String_Type) is
   begin
      Input.Excluded_Count := Input.Excluded_Count + 1;
      Input.Excluded_Commands (Input.Excluded_Count) := (Id => Id, Name => Name);
   end Add_Excluded_Command;

   --  @relation(REQ-IRJSON-011)
   procedure Set_Authors (Input : in out Dump_Input; Authors : Aclida.CLI.Arguments.String_Type_Array) is
   begin
      Input.Authors_Count := 0;
      for I in Authors'Range loop
         Input.Authors_Count := Input.Authors_Count + 1;
         Input.Authors (Input.Authors_Count) := Authors (I);
      end loop;
   end Set_Authors;

   --  @relation(REQ-IRJSON-013)
   procedure Set_Environment_Entities (Input : in out Dump_Input; Envs : Environment_Array) is
   begin
      Environment_Feed_Vectors.Clear (Input.Environments);
      for E of Envs loop
         Environment_Feed_Vectors.Append (Input.Environments, E);
      end loop;
   end Set_Environment_Entities;

   --  @relation(REQ-IRJSON-013) @relation(FUNC-ENV-014)
   procedure Add_Environment_Entity (Input : in out Dump_Input; Env : Environment_Entry) is
   begin
      Environment_Feed_Vectors.Append (Input.Environments, Env);
   end Add_Environment_Entity;

   ---------------------------------------------------------------------------
   --  JSON Emission Entry Points (REQ-IRJSON-001, REQ-IRJSON-002)
   ---------------------------------------------------------------------------

   --  @relation(REQ-IRJSON-001) @relation(REQ-IRJSON-002) @relation(REQ-IRJSON-003)
   --  @relation(REQ-IRJSON-004) @relation(REQ-IRJSON-005) @relation(REQ-IRJSON-006)
   --  @relation(REQ-IRJSON-007) @relation(REQ-IRJSON-008) @relation(REQ-IRJSON-009)
   --  @relation(REQ-IRJSON-010)
   function Serialize_To_JSON (Input : Dump_Input) return String_Type is
      Root_C : Cmd.Command;
   begin
      Walk_Input := Input;
      Doc_Buffer := Empty_String;
      Current_First := False;
      for J in Visited'Range loop
         Visited (J) := False;
      end loop;

      App_T ("{");
      Current_First := True;

      --  Envelope: opencli / schema under their pinned marker constants.
      Emit_Str (1, "opencli", To_String_Type (Opencli_Version_Marker));
      Emit_Str (1, "schema", To_String_Type (Schema_Version_Marker));

      --  info identity block taken from the root at dump time; nothing
      --  fabricated (REQ-IRJSON-002).
      Root_C := Cmd.Get_Command (Walk_Input.Registry.Constant_Reference, Walk_Input.Root_Id);
      Emit_Open (1, "info", "{");
      Emit_Str (2, "title", Cmd.Get_Name (Root_C));
      if not String_Types.Is_Empty (Cmd.Get_Description (Root_C)) then
         Emit_Str (2, "summary", Cmd.Get_Description (Root_C));
      end if;
      if not String_Types.Is_Empty (Walk_Input.App_Version) then
         Emit_Str (2, "version", Walk_Input.App_Version);
      end if;
      if not String_Types.Is_Empty (Walk_Input.Env_Prefix) then
         Emit_Str (2, "x-aclida-env-prefix", Walk_Input.Env_Prefix);
      end if;

      --  Root-only authors facet (REQ-IRJSON-011): emitted after the
      --  existing info members, in registration order, and omitted
      --  entirely when the feed is empty (byte-stability of authorless
      --  golden dumps).
      if Walk_Input.Authors_Count > 0 then
         Emit_Open (2, "x-aclida-authors", "[");
         for I in 1 .. Walk_Input.Authors_Count loop
            Begin_Line (3);
            App_T (Quote_Char);
            App_S (To_Json_String (Walk_Input.Authors (I)));
            App_T (Quote_Char);
         end loop;
         Emit_Close (2, "]");
      end if;
      Emit_Close (1, "}");

      --  command node: Is_Root encoded by position (REQ-IRJSON-002).
      Emit_Open (1, "command", "{");
      Visited (Walk_Input.Root_Id) := True;
      Emit_Command (Walk_Input.Root_Id, 2, 1);

      --  Envelope close, then exactly one trailing newline.
      Emit_Close (0, "}");
      App_Newline;

      return Doc_Buffer;
   end Serialize_To_JSON;

   --  Registry-only convenience overload (thin wrapper; no feed, no
   --  identity strings, no exclusions).
   --  @relation(REQ-IRJSON-001)
   function Serialize_To_JSON (Registry : Cmd.Command_Registry; Root_Id : Cmd.Command_Id) return String_Type is
   begin
      return
        Serialize_To_JSON
          (Make_Dump_Input
             (Registry => Registry, Root_Id => Root_Id, App_Version => Empty_String, Env_Prefix => Empty_String));
   end Serialize_To_JSON;

end Aclida.CLI.Command.Serialization;
