-------------------------------------------------------------------------------
--  Aclida.CLI.Command.Serialization - Command Registry to JSON emitter (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Implementation of the Command IR -> JSON emitter (roadmap ID
--  COMMAND-IR-JSON-DUMP; REQ-IRJSON-001..021, tech spec
--  docs/tech-specs/command-ir-json-dump.md), dialect "aclida-2"
--  (ADR-0033).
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
--      command; command nodes: name, description,
--      x-aclida-long-description, aliases, hidden, x-aclida-deprecated,
--      x-aclida-deprecation-message, x-aclida-parsing-mode,
--      x-aclida-builtin, options[], arguments[], commands[], exitCodes[],
--      x-aclida-examples[], metadata[] (root), x-aclida-category,
--      x-aclida-environments[] (owning node only),
--      x-aclida-prerequisites[], x-aclida-unknown-params,
--      x-aclida-collected-argument-warning, x-aclida-constraints[] (owning
--      node only).
--    * Dialect rule (ADR-0033 §1, REQ-IRJSON-007): a key is unprefixed only
--      with its OpenCLI 0.1 meaning; every other key of an OpenCLI object
--      is x-aclida-<kebab-case>; keys inside an x-aclida-* value are
--      camelCase.
--    * D7 (uniform \uXXXX): To_Json_String escapes every non-ASCII
--      code point to a lowercase \uXXXX escape (surrogate pairs above
--      0xFFFF): the output is pure-ASCII UTF-8, byte-identical on every
--      platform (REQ-IRJSON-009, ADR-0045).
--    * D8 (self-exclusion): excluded command Ids are skip-those-ids;
--      the walker never name-matches — @relation(REQ-IRJSON-008).
--
--  Text model (ADR-0045, single UTF-8 representation):
--    * Every text value is an Aclida.UTF_8.UTF_8_String; the document is
--      accumulated in an Aclida.UTF_8_Storage.Stored_String.  No global bound
--      is promised on the document: its capacity is the backlog item KI-045.
--    * Character is converted only through 'Val/'Pos and character literals.
--    * Implementation text (keys, braces, escape sequences) is ASCII; no
--      Ada.Strings.Unbounded is used anywhere.
--
--  AoRTE: the document is accumulated in a Stored_String; every feed table
--  read here is either bounded by its own Count (checked by the builders'
--  preconditions) or an unbounded container; recursion follows the registry
--  tree (depth-capped) and the described rule trees (finite, children before
--  parents).
--
--  SPARK Status: Not Applicable (SPARK_Mode Off — verification level
--  NONE per REQ-IRJSON-001; no proof obligations).

with Ada.Characters.Handling;
with Aclida.CLI.Arity;
with Aclida.CLI.Text_Seam;
with Aclida.CLI.Completion;
with Aclida.CLI.Environment;
with Aclida.CLI.Prerequisites;
with Aclida.CLI.Shortcuts.Handle;
with Aclida.CLI.Shortcuts.Handle.Callbacks;
with Aclida.CLI.Validation.Condition_Interface;
with Aclida.CLI.Validation.Descriptions;
with Aclida.CLI.Value_Providers.Handle;
with Aclida.CLI.Value_Providers.Handle.Callbacks;
with Aclida.CLI.Value_Source;
with Aclida.UTF_8.Case_Mapping;
with Aclida.UTF_8.Simple_Case;

package body Aclida.CLI.Command.Serialization
  with SPARK_Mode => Off
is

   package Seam renames Aclida.CLI.Text_Seam;

   package Args renames Aclida.CLI.Arguments;
   package Arit renames Aclida.CLI.Arity;
   package Comp renames Aclida.CLI.Completion;
   package Cond renames Aclida.CLI.Validation.Condition_Interface;
   package Dsc renames Aclida.CLI.Validation.Descriptions;
   package Rules renames Aclida.CLI.Validation.Typed_Rules;
   package Shr renames Aclida.CLI.Shortcuts;
   package SPH renames Aclida.CLI.Shortcuts.Handle;
   package SPC renames Aclida.CLI.Shortcuts.Handle.Callbacks;
   package VPH renames Aclida.CLI.Value_Providers.Handle;
   package VPC renames Aclida.CLI.Value_Providers.Handle.Callbacks;
   package CO renames Aclida.CLI.Callback_Outcome;

   use type Args.Value_Type_Kind;
   use type Comp.Value_Hint_Kind;
   use type Comp.Completion_Provider_Access;
   use type Aclida.CLI.Occurrences.Occurrence_Policy;
   package Env renames Aclida.CLI.Environment;
   package Prep renames Aclida.CLI.Prerequisites;
   package Type_Text renames Aclida.CLI.Arguments.Type_Info_Text;

   ---------------------------------------------------------------------------
   --  UTF-8 Text Helpers (ADR-0045)
   --
   --  Lengths and indexes count octets.  Every delimiter, name and separator
   --  tested here is ASCII, and an ASCII octet never occurs inside a
   --  multi-octet sequence, so the octet tests are exact.
   ---------------------------------------------------------------------------

   function Octets (Text : Aclida.UTF_8.UTF_8_String) return Natural
   is (Text'Length);

   function Is_Empty (Text : Aclida.UTF_8.UTF_8_String) return Boolean
   is (Text'Length = 0);

   function Text_Of (Item : Aclida.UTF_8_Storage.Stored_String) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item));

   --  ASCII letters upper-cased; every other octet (including the continuation
   --  octets of multi-octet sequences) is kept.
   function Upper_Ascii (Text : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
      Result : Aclida.UTF_8.UTF_8_String := Text;
   begin
      for I in Result'Range loop
         if Result (I) in 'a' .. 'z' then
            Result (I) := Character'Val (Character'Pos (Result (I)) - 32);
         end if;
      end loop;
      return Result;
   end Upper_Ascii;

   ---------------------------------------------------------------------------
   --  One-Pass Emitter State
   --
   --  The emitter is a fixed-order walk that appends to a single buffer.
   --  The state below is owned by one Serialize_To_JSON invocation: it
   --  is initialized before the walk and returned at the end.
   ---------------------------------------------------------------------------

   --  Lowercase hex digits for \uXXXX escapes and minimal-decimal
   --  rendering (D7: lowercase required).
   Hex_Digits : constant String (1 .. 16) := "0123456789abcdef";

   --  JSON string delimiter as a one-character String (ued in bodies
   --  where Ada's doubled-quote inside literal would be too noisy).
   Quote_Char : constant String (1 .. 1) := (1 => '"');

   --  Never raises within the precondition of the spec (Value'Length <=
   --  Natural'Last / 6): the escaped text is at most six times Value'Length octets.
   --  @relation(REQ-IRJSON-009) @relation(REQ-IRJSON-010)
   function To_Json_String (Value : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
      Out_Buf : Aclida.UTF_8_Storage.Stored_String;

      Quote_Escape : constant String (1 .. 2) := ('\', '"');
      Slash_Escape : constant String (1 .. 2) := ('\', '\');
      B_Escape     : constant String (1 .. 2) := ('\', 'b');
      F_Escape     : constant String (1 .. 2) := ('\', 'f');
      N_Escape     : constant String (1 .. 2) := ('\', 'n');
      R_Escape     : constant String (1 .. 2) := ('\', 'r');
      T_Escape     : constant String (1 .. 2) := ('\', 't');
      U_Prefix     : constant String (1 .. 2) := ('\', 'u');

      procedure Put (Text : Aclida.UTF_8.UTF_8_String) is
      begin
         Aclida.UTF_8_Storage.Append (Out_Buf, Text);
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

      --  Position of the next sequence of Value: each sequence is decoded
      --  to its code point, one at a time, with no buffer proportional to Value.
      Position : Positive := Value'First;

   begin
      while Position <= Value'Last loop
         declare
            Point : constant Aclida.UTF_8.Case_Mapping.Decoded := Aclida.UTF_8.Case_Mapping.Decode (Value, Position);
            Cp    : constant Natural := Point.Code_Point;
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
            else
               --  Above the BMP: Value is well-formed UTF-8 (its type), so Cp is a
               --  scalar in 16#10000# .. 16#10FFFF#; the surrogate pair follows.
               declare
                  Offset : constant Natural := Cp - 16#10000#;
               begin
                  Put_U (16#D800# + Offset / 16#400#);
                  Put_U (16#DC00# + Offset mod 16#400#);
               end;
            end if;
            --  Step <= Value'Last - Position + 1 (Decode): testing it against
            --  Value'Last - Position leaves the loop on the last sequence without
            --  forming Position + Step, which overflows when Value'Last is
            --  Natural'Last.
            exit when Point.Step > Value'Last - Position;
            Position := Position + Point.Step;
         end;
      end loop;
      return Aclida.UTF_8_Storage.Value (Out_Buf);
   end To_Json_String;

   ---------------------------------------------------------------------------
   --  Feed Construction (REQ-IRJSON-001, REQ-IRJSON-008)
   ---------------------------------------------------------------------------

   --  @relation(REQ-IRJSON-001) @relation(REQ-IRJSON-014) @relation(REQ-IRJSON-020)
   function Make_Dump_Input
     (Registry : Cmd.Command_Registry; Root_Id : Cmd.Command_Id; Options : Dump_Options := (others => <>))
      return Dump_Input
   is
      --  The captured feed is copied entry by entry: Args is the bounded
      --  array the emitter reads, Count its valid prefix.
      Input : Dump_Input :=
        (Registry            => Registry_Holders.To_Holder (Registry),
         Root_Id             => Root_Id,
         App_Version         => Options.Texts.App_Version,
         Env_Prefix          => Options.Texts.Env_Prefix,
         Default_Occurrences => Options.Default_Occurrences,
         Help_Long_Name      => Options.Texts.Help_Long_Name,
         Version_Short_Name  => Options.Version_Short_Name,
         Info_Docs           => Options.Info_Docs,
         Epilogue            => Options.Texts.Epilogue,
         Unknown_Mode        => Options.Unknown_Mode,
         Collected_Warning   => Options.Collected_Warning,
         Conflict            => Options.Conflict,
         Shortcuts_Enabled   => Options.Shortcuts_Enabled,
         Hooks               => Options.Hooks,
         others              => <>);
   begin
      for Captured of Options.Captured_Args loop
         Input.Count := Input.Count + 1;
         Input.Args (Input.Count) := Captured;
      end loop;
      return Input;
   end Make_Dump_Input;

   function Arg_Count (Input : Dump_Input) return Natural
   is (Input.Count);

   function Excluded_Count (Input : Dump_Input) return Natural
   is (Input.Excluded_Count);

   function Example_Count (Input : Dump_Input) return Natural
   is (Natural (Example_Feed_Vectors.Length (Input.Examples)));

   function Metadata_Count (Input : Dump_Input) return Natural
   is (Natural (Metadata_Feed_Vectors.Length (Input.Metadata)));

   function Hook_Count (Input : Dump_Input) return Natural
   is (Natural (Hook_Feed_Vectors.Length (Input.Hooks)));

   function Value_Provider_Count (Input : Dump_Input) return Natural
   is (Natural (Value_Provider_Feed_Vectors.Length (Input.Value_Providers)));

   function Shortcut_Provider_Count (Input : Dump_Input) return Natural
   is (Natural (Shortcut_Feed_Vectors.Length (Input.Shortcuts)));

   function Constraint_Count (Input : Dump_Input) return Natural
   is (Natural (Constraint_Feed_Vectors.Length (Input.Constraints)));

   function Doc_Fact_Count (Input : Dump_Input) return Natural
   is (Natural (Doc_Fact_Store_Vectors.Length (Input.Doc_Facts)));

   function Author_Count (Input : Dump_Input) return Natural
   is (Input.Authors_Count);

   function Environment_Entity_Count (Input : Dump_Input) return Natural
   is (Natural (Environment_Feed_Vectors.Length (Input.Environments)));

   function Builtin_Command_Count (Input : Dump_Input) return Natural
   is (Natural (Command_Id_Feed_Vectors.Length (Input.Builtin_Commands)));

   function Builtin_Role_Count (Input : Dump_Input) return Natural
   is (Natural (Builtin_Role_Feed_Vectors.Length (Input.Builtin_Roles)));

   --  The owner rule of a dump (llr_21.27, llr_21.29; the public declaration
   --  states it): No_Command, or Root_Id or one of its descendants.
   function Is_Dump_Owner
     (Registry : Cmd.Command_Registry; Root_Id : Cmd.Command_Id; Id : Cmd.Command_Id_Extended) return Boolean is
   begin
      if Id = Cmd.No_Command then
         return True;
      end if;
      if Natural (Id) > Cmd.Command_Count (Registry) then
         return False;
      end if;
      declare
         Current : Cmd.Command_Id_Extended := Id;
      begin
         while Current /= Cmd.No_Command and then Current /= Cmd.Command_Id_Extended (Root_Id) loop
            Current := Cmd.Get_Parent_Command (Registry, Cmd.Command_Id (Current));
         end loop;
         return Current /= Cmd.No_Command;
      end;
   end Is_Dump_Owner;

   --  The failure of an owner outside the dump tree, naming it (llr_21.27,
   --  llr_21.28).  Kind is the entry kind named in the message.
   function Owner_Refusal (Kind : String; Command_Id : Cmd.Command_Id_Extended) return Feed_Result is
      Image : constant String := Natural'Image (Natural (Command_Id));
   begin
      return
        Feed_Results.Err
          (Seam.Make_Error
             (Aclida.UTF_8.UTF_8_String
                ("dump feed: "
                 & Kind
                 & " owner "
                 & Image (Image'First + 1 .. Image'Last)
                 & " is not a command of the tree the dump walks")));
   end Owner_Refusal;

   --  @relation(REQ-IRJSON-001)
   procedure Add_Dump_Arg
     (Input      : in out Dump_Input;
      Command_Id : Cmd.Command_Id_Extended;
      Arg        : Args.Argument_Access;
      Status     : out Feed_Result;
      Env_Bound  : Boolean := True;
      Builtin    : Boolean := False) is
   begin
      --  The owner is looked up in the feed's registry when the document is
      --  walked (Command_Path, which stops at the dump's root), so an owner
      --  that is not in the walked tree is refused here, naming it.
      if not Is_Dump_Owner (Input.Registry.Constant_Reference, Input.Root_Id, Command_Id) then
         Status := Owner_Refusal ("argument", Command_Id);
         return;
      end if;
      Input.Count := Input.Count + 1;
      Input.Args (Input.Count) := (Command_Id => Command_Id, Handle => Arg, Env_Bound => Env_Bound, Builtin => Builtin);
      Status := Feed_Results.Ok (True);
   end Add_Dump_Arg;

   --  @relation(REQ-IRJSON-016)
   procedure Add_Dump_Example
     (Input       : in out Dump_Input;
      Command_Id  : Cmd.Command_Id;
      Command     : Aclida.UTF_8.UTF_8_String;
      Description : Aclida.UTF_8.UTF_8_String) is
   begin
      Example_Feed_Vectors.Append
        (Input.Examples,
         Example_Feed_Entry'
           (Command_Id  => Command_Id,
            Command     => Aclida.UTF_8_Storage.To_Stored (Command),
            Description => Aclida.UTF_8_Storage.To_Stored (Description)));
   end Add_Dump_Example;

   --  @relation(REQ-IRJSON-020)
   procedure Add_Dump_Metadata
     (Input : in out Dump_Input; Name : Aclida.UTF_8.UTF_8_String; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Metadata_Feed_Vectors.Append
        (Input.Metadata,
         Metadata_Feed_Entry'
           (Name => Aclida.UTF_8_Storage.To_Stored (Name), Value => Aclida.UTF_8_Storage.To_Stored (Value)));
   end Add_Dump_Metadata;

   --  @relation(REQ-IRJSON-020)
   procedure Add_Dump_Hook
     (Input      : in out Dump_Input;
      Point      : Aclida.CLI.Hooks.Hook_Point_Name;
      Priority   : Natural;
      Command_Id : Cmd.Command_Id_Extended;
      Status     : out Feed_Result) is
   begin
      --  Same owner rule as Add_Dump_Arg (llr_21.28): a hook owned by a command
      --  outside the walked tree would be emitted without its path.
      if not Is_Dump_Owner (Input.Registry.Constant_Reference, Input.Root_Id, Command_Id) then
         Status := Owner_Refusal ("hook", Command_Id);
         return;
      end if;
      Hook_Feed_Vectors.Append
        (Input.Hooks, Hook_Feed_Entry'(Point => Point, Priority => Priority, Command_Id => Command_Id));
      Status := Feed_Results.Ok (True);
   end Add_Dump_Hook;

   --  @relation(REQ-IRJSON-020)
   procedure Add_Dump_Value_Provider
     (Input : in out Dump_Input; Provider : Aclida.CLI.Value_Providers.Value_Provider_Access) is
   begin
      Value_Provider_Feed_Vectors.Append (Input.Value_Providers, Value_Provider_Feed_Entry'(Provider => Provider));
   end Add_Dump_Value_Provider;

   --  @relation(REQ-IRJSON-020)
   procedure Add_Dump_Shortcut_Provider
     (Input : in out Dump_Input; Provider : Aclida.CLI.Shortcuts.Shortcut_Provider_Access) is
   begin
      Shortcut_Feed_Vectors.Append (Input.Shortcuts, Shortcut_Feed_Entry'(Provider => Provider));
   end Add_Dump_Shortcut_Provider;

   --  @relation(REQ-IRJSON-021)
   procedure Add_Dump_Constraint
     (Input       : in out Dump_Input;
      Rule        : Aclida.CLI.Validation.Typed_Rules.Typed_Rule;
      Command_Id  : Cmd.Command_Id_Extended := Cmd.No_Command;
      Inheritable : Boolean := True) is
   begin
      Constraint_Feed_Vectors.Append
        (Input.Constraints, Constraint_Entry'(Rule => Rule, Command_Id => Command_Id, Inheritable => Inheritable));
   end Add_Dump_Constraint;

   --  @relation(REQ-IRJSON-020)
   procedure Add_Builtin_Command (Input : in out Dump_Input; Id : Cmd.Command_Id; Role : Builtin_Role := No_Role) is
   begin
      Command_Id_Feed_Vectors.Append (Input.Builtin_Commands, Id);
      if Role /= No_Role then
         Builtin_Role_Feed_Vectors.Append (Input.Builtin_Roles, Builtin_Role_Entry'(Id => Id, Role => Role));
      end if;
   end Add_Builtin_Command;

   --  @relation(REQ-IRJSON-022)
   procedure Add_Doc_Fact (Input : in out Dump_Input; Fact : Doc_Fact_Entry) is
   begin
      Doc_Fact_Store_Vectors.Append (Input.Doc_Facts, Fact);
   end Add_Doc_Fact;

   --  @relation(REQ-IRJSON-008)
   procedure Add_Excluded_Command (Input : in out Dump_Input; Id : Cmd.Command_Id; Name : Aclida.UTF_8.UTF_8_String) is
   begin
      Input.Excluded_Count := Input.Excluded_Count + 1;
      Input.Excluded_Commands (Input.Excluded_Count) := (Id => Id, Name => Aclida.UTF_8_Storage.To_Stored (Name));
   end Add_Excluded_Command;

   --  @relation(REQ-IRJSON-011)
   procedure Set_Authors (Input : in out Dump_Input; Authors : Aclida.Containers.String_Vectors.Vector) is
   begin
      Input.Authors_Count := 0;
      for I in 1 .. Natural (Aclida.Containers.String_Vectors.Length (Authors)) loop
         Input.Authors_Count := Input.Authors_Count + 1;
         Input.Authors (Input.Authors_Count) :=
           Aclida.UTF_8_Storage.To_Stored (Aclida.Containers.String_Vectors.Element (Authors, I));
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

   --  Readers and writers of the public records' texts (ADR-0045, A9).
   function App_Version (Item : Dump_Options) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Texts.App_Version));

   procedure Set_App_Version (Item : in out Dump_Options; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Item.Texts.App_Version := Aclida.UTF_8_Storage.To_Stored (Value);
   end Set_App_Version;

   function Env_Prefix (Item : Dump_Options) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Texts.Env_Prefix));

   procedure Set_Env_Prefix (Item : in out Dump_Options; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Item.Texts.Env_Prefix := Aclida.UTF_8_Storage.To_Stored (Value);
   end Set_Env_Prefix;

   function Help_Long_Name (Item : Dump_Options) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Texts.Help_Long_Name));

   procedure Set_Help_Long_Name (Item : in out Dump_Options; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Item.Texts.Help_Long_Name := Aclida.UTF_8_Storage.To_Stored (Value);
   end Set_Help_Long_Name;

   function Epilogue (Item : Dump_Options) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Texts.Epilogue));

   procedure Set_Epilogue (Item : in out Dump_Options; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Item.Texts.Epilogue := Aclida.UTF_8_Storage.To_Stored (Value);
   end Set_Epilogue;

   function Name (Item : Environment_Entry) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Texts.Name));

   procedure Set_Name (Item : in out Environment_Entry; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Item.Texts.Name := Aclida.UTF_8_Storage.To_Stored (Value);
   end Set_Name;

   function Description (Item : Environment_Entry) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Texts.Description));

   procedure Set_Description (Item : in out Environment_Entry; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Item.Texts.Description := Aclida.UTF_8_Storage.To_Stored (Value);
   end Set_Description;

   function Default (Item : Environment_Entry) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Texts.Default));

   procedure Set_Default (Item : in out Environment_Entry; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Item.Texts.Default := Aclida.UTF_8_Storage.To_Stored (Value);
   end Set_Default;

   function Allowed (Item : Environment_Entry) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Texts.Allowed));

   procedure Set_Allowed (Item : in out Environment_Entry; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Item.Texts.Allowed := Aclida.UTF_8_Storage.To_Stored (Value);
   end Set_Allowed;

   function Default_Hint (Item : Environment_Entry) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Texts.Default_Hint));

   procedure Set_Default_Hint (Item : in out Environment_Entry; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Item.Texts.Default_Hint := Aclida.UTF_8_Storage.To_Stored (Value);
   end Set_Default_Hint;

   function Text (Item : Doc_Fact_Entry) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Texts.Text));

   procedure Set_Text (Item : in out Doc_Fact_Entry; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Item.Texts.Text := Aclida.UTF_8_Storage.To_Stored (Value);
   end Set_Text;

   function Detail (Item : Doc_Fact_Entry) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Texts.Detail));

   procedure Set_Detail (Item : in out Doc_Fact_Entry; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Item.Texts.Detail := Aclida.UTF_8_Storage.To_Stored (Value);
   end Set_Detail;

   function License_Name (Item : Info_Doc_Facts) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Texts.License_Name));

   procedure Set_License_Name (Item : in out Info_Doc_Facts; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Item.Texts.License_Name := Aclida.UTF_8_Storage.To_Stored (Value);
   end Set_License_Name;

   function License_Identifier (Item : Info_Doc_Facts) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Texts.License_Identifier));

   procedure Set_License_Identifier (Item : in out Info_Doc_Facts; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Item.Texts.License_Identifier := Aclida.UTF_8_Storage.To_Stored (Value);
   end Set_License_Identifier;

   function License_Url (Item : Info_Doc_Facts) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Texts.License_Url));

   procedure Set_License_Url (Item : in out Info_Doc_Facts; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Item.Texts.License_Url := Aclida.UTF_8_Storage.To_Stored (Value);
   end Set_License_Url;

   function Contact_Name (Item : Info_Doc_Facts) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Texts.Contact_Name));

   procedure Set_Contact_Name (Item : in out Info_Doc_Facts; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Item.Texts.Contact_Name := Aclida.UTF_8_Storage.To_Stored (Value);
   end Set_Contact_Name;

   function Contact_Url (Item : Info_Doc_Facts) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Texts.Contact_Url));

   procedure Set_Contact_Url (Item : in out Info_Doc_Facts; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Item.Texts.Contact_Url := Aclida.UTF_8_Storage.To_Stored (Value);
   end Set_Contact_Url;

   function Contact_Email (Item : Info_Doc_Facts) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Texts.Contact_Email));

   procedure Set_Contact_Email (Item : in out Info_Doc_Facts; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Item.Texts.Contact_Email := Aclida.UTF_8_Storage.To_Stored (Value);
   end Set_Contact_Email;

   function Man_Title (Item : Info_Doc_Facts) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Texts.Man_Title));

   procedure Set_Man_Title (Item : in out Info_Doc_Facts; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Item.Texts.Man_Title := Aclida.UTF_8_Storage.To_Stored (Value);
   end Set_Man_Title;

   function Man_Source (Item : Info_Doc_Facts) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Texts.Man_Source));

   procedure Set_Man_Source (Item : in out Info_Doc_Facts; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Item.Texts.Man_Source := Aclida.UTF_8_Storage.To_Stored (Value);
   end Set_Man_Source;

   function Man_Manual (Item : Info_Doc_Facts) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Texts.Man_Manual));

   procedure Set_Man_Manual (Item : in out Info_Doc_Facts; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Item.Texts.Man_Manual := Aclida.UTF_8_Storage.To_Stored (Value);
   end Set_Man_Manual;

   ---------------------------------------------------------------------------
   --  JSON Emission Entry Points (REQ-IRJSON-001, REQ-IRJSON-002)
   ---------------------------------------------------------------------------

   --  The outcome is Callback_Raised when a provider raised during the walk:
   --  the walk ends with the document discarded (ADR-0042 layer 7).
   --  @relation(REQ-IRJSON-001) @relation(REQ-IRJSON-002) @relation(REQ-IRJSON-003)
   --  @relation(REQ-IRJSON-004) @relation(REQ-IRJSON-005) @relation(REQ-IRJSON-006)
   --  @relation(REQ-IRJSON-007) @relation(REQ-IRJSON-008) @relation(REQ-IRJSON-009)
   --  @relation(REQ-IRJSON-010)
   procedure Serialize_To_JSON (Input : Dump_Input; Document : out Dump_Document; Outcome : out CO.Outcome) is
      --  Every emitter subprogram and every buffer is declared here, so each call has
      --  its own state: no package-level variable is shared between calls or nested
      --  calls (ADR-0042 P-CB; human decision 2026-11-07).
      --  Characters appended so far (REQ-IRJSON-010: deterministic output).
      Doc_Buffer : Aclida.UTF_8_Storage.Stored_String;

      --  True until the enclosing container receives its first line; used
      --  to place the separating comma before members 2..N and elements
      --  2..N.  Reset when a container opens.
      Current_First : Boolean := False;

      --  Dump request currently being serialized (D1 feed + identity +
      --  exclusions; the registry snapshot the walk reads).
      Walk_Input : Dump_Input;

      --  The first provider raise of the serialization in progress (ADR-0042
      --  layer 7; human decision 2026-11-06). Once set, no further provider is
      --  called and the document is discarded. Reset by Serialize_To_JSON.
      Provider_Raised      : Boolean := False;
      Provider_Exc_Name    : Aclida.UTF_8_Storage.Stored_String;
      Provider_Exc_Message : Aclida.UTF_8_Storage.Stored_String;

      --  Keep the first raise of the serialization (name and message).
      procedure Note_Raise (Exception_Name : Aclida.UTF_8.UTF_8_String; Exception_Message : Aclida.UTF_8.UTF_8_String)
      is
      begin
         --  Every caller tests Provider_Raised before its provider call and
         --  returns early after a raise, so no raise is recorded yet here: the
         --  first raise is the only one stored (llr_21.26, r3 of KI-048 P7e).
         Provider_Raised := True;
         Provider_Exc_Name := Aclida.UTF_8_Storage.To_Stored (Exception_Name);
         Provider_Exc_Message := Aclida.UTF_8_Storage.To_Stored (Exception_Message);
      end Note_Raise;

      --  Name of a value provider, read through the Callbacks dispatch (B-CB-1).
      --  Empty once a provider has raised. The caller checks that Provider is not
      --  null.
      function Value_Name_Of
        (Provider : Aclida.CLI.Value_Providers.Nullable_Value_Provider_Access) return Aclida.UTF_8.UTF_8_String
      is
         --  The callback dispatch carries Callback_Text.
         Name        : VPC.Callback_Text;
         Name_Raised : Boolean;
         Exc_Name    : VPC.Callback_Text;
         Exc_Message : VPC.Callback_Text;
      begin
         if Provider_Raised then
            return "";
         end if;

         VPC.Try_Name
           (VPH.To_Handle (Aclida.CLI.Value_Providers.Value_Provider_Access (Provider)),
            Name,
            Name_Raised,
            Exc_Name,
            Exc_Message);
         if Name_Raised then
            Note_Raise (VPC.Value (Exc_Name), VPC.Value (Exc_Message));
            return "";
         end if;

         return VPC.Value (Name);
      end Value_Name_Of;

      --  Name of a shortcut provider, through the Callbacks dispatch (B-CB-1).
      --  The caller checks that Provider is not null.
      function Shortcut_Name_Of
        (Provider : Aclida.CLI.Shortcuts.Nullable_Shortcut_Provider_Access) return Aclida.UTF_8.UTF_8_String
      is
         Name_Text   : SPC.Callback_Text;
         Name_Raised : Boolean;
         Exc_Name    : SPC.Callback_Text;
         Exc_Message : SPC.Callback_Text;
      begin
         if Provider_Raised then
            return "";
         end if;

         SPC.Try_Name
           (SPH.To_Handle (Aclida.CLI.Shortcuts.Shortcut_Provider_Access (Provider)),
            Name_Text,
            Name_Raised,
            Exc_Name,
            Exc_Message);
         if Name_Raised then
            Note_Raise ((SPC.Value (Exc_Name)), (SPC.Value (Exc_Message)));
            return "";
         end if;

         return (SPC.Value (Name_Text));
      end Shortcut_Name_Of;

      --  Token list of a shortcut provider, through the Callbacks dispatch (B-CB-1).
      --  The caller checks that Provider is not null.
      function Shortcut_List_Of (Provider : Aclida.CLI.Shortcuts.Nullable_Shortcut_Provider_Access) return Shr.Entries
      is
         Listed      : Shr.Entries := Shr.Empty_Entries;
         List_Raised : Boolean;
         Exc_Name    : SPC.Callback_Text;
         Exc_Message : SPC.Callback_Text;
      begin
         if Provider_Raised then
            return Shr.Empty_Entries;
         end if;

         SPC.Try_List
           (SPH.To_Handle (Aclida.CLI.Shortcuts.Shortcut_Provider_Access (Provider)),
            Listed,
            List_Raised,
            Exc_Name,
            Exc_Message);
         if List_Raised then
            Note_Raise ((SPC.Value (Exc_Name)), (SPC.Value (Exc_Message)));
            return Shr.Empty_Entries;
         end if;

         return Listed;
      end Shortcut_List_Of;

      ---------------------------------------------------------------------------
      --  Option Naming Helpers (tech spec §3.2, §8 risk 6)
      ---------------------------------------------------------------------------

      --  A UTF-8 text of Count '-' characters ("--" long / "-" short
      --  spelling), built with UTF-8 operators only.
      function Dash_Run (Count : Natural) return Aclida.UTF_8.UTF_8_String is
         Result : Aclida.UTF_8_Storage.Stored_String;
      begin
         for I in 1 .. Count loop
            Aclida.UTF_8_Storage.Append (Result, "-");
         end loop;
         return Text_Of (Result);
      end Dash_Run;

      --  "-" & Short for a short-only option name / alias.
      --  The short name is one code point: its text is the UTF-8 of that
      --  code point, never a Character'Val of it (which would corrupt U+0080 and up).
      function Short_Spelling (Short : Aclida.CLI.Short_Names.Optional_Short_Name) return Aclida.UTF_8.UTF_8_String is
      begin
         return "&" (Dash_Run (1), (Aclida.UTF_8.Simple_Case.UTF_8_Of (Wide_Wide_Character'Pos (Short))));
      end Short_Spelling;

      --  Spelling with leading dashes of the stored name normalized away
      --  (registry Option_Def and captured handles store dashless names;
      --  emitting normalizes defensively both ways).
      --  A dash is one octet and never occurs inside a multi-octet sequence,
      --  so the slice from the first other octet keeps every sequence whole.
      function Strip_Leading_Dashes (Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
         First : Natural := Name'First;
      begin
         while First <= Name'Last and then Name (First) = '-' loop
            First := First + 1;
         end loop;
         return Name (First .. Name'Last);
      end Strip_Leading_Dashes;

      --  "--" & Long (dashes added if missing; existing ones normalized).
      function Dashed_Long_Name (Long_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
      begin
         return "&" (Dash_Run (2), Strip_Leading_Dashes (Long_Name));
      end Dashed_Long_Name;

      --  Value-holder placeholder for a long-named option: the option's
      --  long name upper-cased with inner dashes folded to underscores —
      --  the same spelling pipeline the help renderer shows as <NAME>.
      --  (2026-09-24 amendment, REQ-IRJSON-012: replaced the constant
      --  VALUE placeholder so the dump carries the real display hint.)
      --  Callers pass a non-empty stored long name. Such a name holds a
      --  character other than '-' (Set_Name takes Declarable_Name), so the
      --  leading-dash scan stops inside the name.
      function Holder_Placeholder (Long_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
         Upper_Name : constant Aclida.UTF_8.UTF_8_String := Upper_Ascii (Long_Name);
         First      : Natural := Upper_Name'First;
      begin
         for I in Upper_Name'Range loop
            if Upper_Name (I) /= '-' then
               First := I;
               exit;
            end if;
         end loop;
         declare
            --  Inner dashes fold to underscores, one octet each (ADR-0045).
            Result : Aclida.UTF_8.UTF_8_String := Upper_Name (First .. Upper_Name'Last);
         begin
            for I in Result'Range loop
               if Result (I) = '-' then
                  Result (I) := '_';
               end if;
            end loop;
            return Result;
         end;
      end Holder_Placeholder;

      --  The spelling the help prints for an argument (ADR-0033 §10.5):
      --  "--long" (or "-s" for a short-only option) for an option or a
      --  flag, the name for a positional.
      function Display_Name (Handle : Args.Argument_Access) return Aclida.UTF_8.UTF_8_String is
         Long : constant Aclida.UTF_8.UTF_8_String := (Args.Get_Long_Name (Handle));
      begin
         if Args.Is_Argument (Handle) then
            return (Args.Get_Name (Handle));
         elsif Octets (Long) > 0 then
            return Dashed_Long_Name (Long);
         else
            return Short_Spelling (Args.Get_Short_Name (Handle));
         end if;
      end Display_Name;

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

      --  True when command Id declares the constraint E (REQ-IRJSON-021,
      --  ADR-0034); No_Command entries attach to the root.
      function Owns_Constraint (Id : Cmd.Command_Id; E : Constraint_Entry) return Boolean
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

      --  ADR-0033 §3: the command is framework-generated.
      --  @relation(REQ-IRJSON-020)
      function Is_Builtin_Command (Id : Cmd.Command_Id) return Boolean is
      begin
         for B of Walk_Input.Builtin_Commands loop
            if B = Id then
               return True;
            end if;
         end loop;
         return False;
      end Is_Builtin_Command;

      --  ADR-0033 §10.12: the registry-only definition of the built-in help
      --  flag (Dump_Input.Help_Long_Name; "" = no built-in help).
      function Is_Builtin_Help (Def_Rec : Par.Option_Def) return Boolean is
         Help : constant Aclida.UTF_8.UTF_8_String := Strip_Leading_Dashes (Text_Of (Walk_Input.Help_Long_Name));
      begin
         return
           Octets (Help) > 0
           and then not Def_Rec.Requires_Value
           and then Strip_Leading_Dashes ((Par.Long_Name (Def_Rec))) = Help;
      end Is_Builtin_Help;

      --  D3: a registry Option_Def and a captured handle name the same
      --  option when their normalized long names match, or (short-only)
      --  when the short characters match.
      function Same_Option_Key (Def_Rec : Par.Option_Def; Handle : Args.Argument_Access) return Boolean is
         None     : constant Aclida.CLI.Short_Names.Optional_Short_Name := Aclida.CLI.Short_Names.No_Short;
         Def_Long : constant Aclida.UTF_8.UTF_8_String := Strip_Leading_Dashes ((Par.Long_Name (Def_Rec)));
         Arg_Long : constant Aclida.UTF_8.UTF_8_String := Strip_Leading_Dashes ((Args.Get_Long_Name (Handle)));
      begin
         if Octets (Def_Long) > 0 and then Octets (Arg_Long) > 0 then
            return Def_Long = Arg_Long;
         end if;
         return Def_Rec.Short_Name /= None and then Def_Rec.Short_Name = Args.Get_Short_Name (Handle);
      end Same_Option_Key;

      --  D4: the effective (explicit or derived) env name of a feed entry;
      --  "" for a handle the runtime never reads from the environment.
      --  @relation(REQ-IRJSON-006)
      function Feed_Env_Name (Handle : Args.Argument_Access; Env_Bound : Boolean) return Aclida.UTF_8.UTF_8_String is
      begin
         if not Env_Bound then
            return "";
         end if;
         --  Environment resolution takes the UTF-8 text.
         return
           Env.Resolve_Effective_Name
             (Long_Name       => Args.Get_Long_Name (Handle),
              Prefix          => Text_Of (Walk_Input.Env_Prefix),
              Env_Name        => Args.Get_Env_Name (Handle),
              Env_Is_Explicit => Args.Is_Env_Explicit (Handle));
      end Feed_Env_Name;

      --  The space-separated path of command Id below the dump's root
      --  (Walk_Input.Root_Id; "" for the root itself), ADR-0033 §10.5.
      --  Complete at any depth (no step cap).  Id is a command of the walked
      --  tree: Add_Dump_Arg and Add_Dump_Hook check their owner on entry
      --  (Is_Dump_Owner), and the precondition of Make_Dump_Input checks the
      --  owners of the request it is given (llr_21.29), so the climb meets
      --  Root_Id and never leaves the registry.
      function Command_Path (Id : Cmd.Command_Id) return Aclida.UTF_8.UTF_8_String is
         Path    : Aclida.UTF_8_Storage.Stored_String;
         Current : Cmd.Command_Id := Id;
      begin
         while Current /= Walk_Input.Root_Id loop
            declare
               C      : constant Cmd.Command := Cmd.Get_Command (Walk_Input.Registry.Constant_Reference, Current);
               Joined : Aclida.UTF_8_Storage.Stored_String := Aclida.UTF_8_Storage.To_Stored (Cmd.Get_Name (C));
            begin
               if not Is_Empty (Text_Of (Path)) then
                  Aclida.UTF_8_Storage.Append (Joined, " ");
                  Aclida.UTF_8_Storage.Append (Joined, Text_Of (Path));
               end if;
               Path := Joined;
               Current := Cmd.Command_Id (Cmd.Get_Parent_Command (Walk_Input.Registry.Constant_Reference, Current));
            end;
         end loop;
         return Text_Of (Path);
      end Command_Path;

      ---------------------------------------------------------------------------
      --  Fixed Images (REQ-IRJSON-003, REQ-IRJSON-007)
      ---------------------------------------------------------------------------

      --  Command_Mode -> x-aclida-parsing-mode image ("direct"|"hybrid"|
      --  "topic"; "normal" is never emitted), mapped explicitly.
      function Parsing_Mode_Image (Mode : Cmd.Command_Mode) return Aclida.UTF_8.UTF_8_String
      is (case Mode is
            when Mode_Normal => ("normal"),
            when Mode_Direct => ("direct"),
            when Mode_Hybrid => ("hybrid"),
            when Mode_Topic  => ("topic"));

      --  Unknown_Parameter_Mode -> image ("strict"|"permissive"|
      --  "collector").
      function Unknown_Params_Image (Mode : Par.Unknown_Parameter_Mode) return Aclida.UTF_8.UTF_8_String
      is (case Mode is
            when Par.Mode_Strict     => ("strict"),
            when Par.Mode_Permissive => ("permissive"),
            when Par.Mode_Collector  => ("collector"));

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

      --  Kebab-case image of an API identifier image ("ON_POST_HANDLER" ->
      --  "on-post-handler"), ADR-0033 §7 / §10.7.
      function Kebab_Image (Text : String) return String is
         Out_Buf : String := Lowered_Image (Text);
      begin
         for I in Out_Buf'Range loop
            if Out_Buf (I) = '_' then
               Out_Buf (I) := '-';
            end if;
         end loop;
         return Out_Buf;
      end Kebab_Image;

      --  The x-aclida-type kind image (ADR-0033 §5); Kind_Text is "string".
      function Kind_Image (Kind : Args.Value_Type_Kind) return String
      is (case Kind is
            when Args.Kind_Untyped          => "untyped",
            when Args.Kind_Flag             => "flag",
            when Args.Kind_Integer          => "integer",
            when Args.Kind_Modular          => "modular",
            when Args.Kind_Float            => "float",
            when Args.Kind_Fixed_Point      => "fixed_point",
            when Args.Kind_Enumeration      => "enumeration",
            when Args.Kind_Text             => "string",
            when Args.Kind_Boolean          => "boolean",
            when Args.Kind_Boolean_Presence => "boolean_presence");

      --  Constraint kind of a rule by its origin (ADR-0033 §9).
      function Constraint_Kind_Image (Origin : Rules.Rule_Origin) return String
      is (case Origin is
            when Rules.Origin_Custom             => "rule",
            when Rules.Origin_Mutually_Exclusive => "mutually-exclusive",
            when Rules.Origin_At_Least_One       => "at-least-one",
            when Rules.Origin_Exactly_One        => "exactly-one",
            when Rules.Origin_Co_Occurring       => "co-occurring",
            when Rules.Origin_Requires           => "requires",
            when Rules.Origin_Implies            => "implies",
            when Rules.Origin_Conflicts          => "conflicts",
            when Rules.Origin_Value_Driven       => "value");

      --  Operator image of a described node: the kebab-case of the API name
      --  without its "Op_" prefix (Op_Length_In_Range -> "length-in-range",
      --  Op_Unknown -> "unknown"), ADR-0033 §9 / §10.6.
      function Op_Image (Op : Dsc.Rule_Op) return String is
         Img : constant String := Dsc.Rule_Op'Image (Op);
      begin
         return Kebab_Image (Img (Img'First + 3 .. Img'Last));
      end Op_Image;

      ---------------------------------------------------------------------------
      --  Buffer Primitives
      ---------------------------------------------------------------------------

      --  Append ASCII implementation text (indentation, keys, braces,
      --  pre-composed escape sequences), converted to UTF-8.  Named apart
      --  from App_S, which takes UTF-8 values.
      procedure App_T (Text : String) is
      begin
         Aclida.UTF_8_Storage.Append (Doc_Buffer, Aclida.UTF_8.UTF_8_String (Text));
      end App_T;

      --  Append UTF-8 text content (ADR-0045).
      procedure App_S (Value : Aclida.UTF_8.UTF_8_String) is
      begin
         Aclida.UTF_8_Storage.Append (Doc_Buffer, Value);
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
      --  opener): newline + the opening key's indentation level.  The
      --  enclosing container now holds at least the closed one, so its next
      --  member takes a separating comma.
      procedure Emit_Close (Level : Natural; Bracket : String) is
      begin
         App_Newline;
         App_Indent (Level);
         App_T (Bracket);
         Current_First := False;
      end Emit_Close;

      --  Scalar member separator: just the key on a fresh line.
      procedure Emit_Key (Level : Natural; Key : String) is
      begin
         Begin_Line (Level);
         App_T ('"' & Key & """: ");
      end Emit_Key;

      --  One escaped, double-quoted string body (D7 normalization applies).
      procedure Emit_Quoted (Value : Aclida.UTF_8.UTF_8_String) is
      begin
         App_T (Quote_Char);
         App_S (To_Json_String (Value));
         App_T (Quote_Char);
      end Emit_Quoted;

      procedure Emit_Str (Level : Natural; Key : String; Value : Aclida.UTF_8.UTF_8_String) is
      begin
         Emit_Key (Level, Key);
         Emit_Quoted (Value);
      end Emit_Str;

      --  A string member from Latin-1 implementation text (fixed images).
      procedure Emit_Image (Level : Natural; Key : String; Image : String) is
      begin
         Emit_Str (Level, Key, (Image));
      end Emit_Image;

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
         Reversed : String (1 .. Integer'Width) := [others => ' '];
         Len      : Natural := 0;
      begin
         Emit_Key (Level, Key);
         if N >= 0 then
            App_Num (N);
            return;
         end if;
         App_T ("-");
         while Tmp /= 0 loop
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

      --  One quoted string element of an array.
      procedure Emit_Element (Level : Natural; Value : Aclida.UTF_8.UTF_8_String) is
      begin
         Begin_Line (Level);
         Emit_Quoted (Value);
      end Emit_Element;

      --  A string-array member (omitted by the callers when empty).
      procedure Emit_Str_Array (Level : Natural; Key : String; Values : Aclida.Containers.String_Vectors.Vector) is
      begin
         Emit_Open (Level, Key, "[");
         for I in 1 .. Natural (Aclida.Containers.String_Vectors.Length (Values)) loop
            Emit_Element (Level + 1, (Aclida.Containers.String_Vectors.Element (Values, I)));
         end loop;
         Emit_Close (Level, "]");
      end Emit_Str_Array;

      ---------------------------------------------------------------------------
      --  D7 — Uniform \uXXXX Normalization (REQ-IRJSON-009)
      ---------------------------------------------------------------------------

      ---------------------------------------------------------------------------
      --  Value Facets (ADR-0033 §4..§6)
      ---------------------------------------------------------------------------

      --  An object member holding a category ({name, description?}).
      --  @relation(REQ-IRJSON-005)
      procedure Emit_Category (Level : Natural; Key : String; Cat : Args.Category_Access) is
      begin
         if Cat = null then
            return;
         end if;
         Emit_Open (Level, Key, "{");
         Emit_Str (Level + 1, "name", (Args.Name_Of (Cat.all)));
         if not Is_Empty ((Args.Description_Of (Cat.all))) then
            Emit_Str (Level + 1, "description", (Args.Description_Of (Cat.all)));
         end if;
         Emit_Close (Level, "}");
      end Emit_Category;

      --  The canonical input spellings of a finite value set (ADR-0033
      --  §10.3): the enumeration representations, the allowed values of a
      --  string, the Boolean spellings in effect; empty otherwise.
      --  @relation(REQ-IRJSON-019)
      function Accepted_Values (Info : Args.Type_Info) return Aclida.Containers.String_Vectors.Vector is
         Result : Args.Text_Lists.List := Args.Text_Lists.Empty_List;

         procedure Pair (T, F : Aclida.UTF_8.UTF_8_String) is
         begin
            Args.Text_Lists.Append (Result, T);
            Args.Text_Lists.Append (Result, F);
         end Pair;
      begin
         case Info.Kind is
            when Args.Kind_Enumeration =>
               for V of Info.Values loop
                  Args.Text_Lists.Append (Result, Args.Value_Of (V));
               end loop;

            when Args.Kind_Text        =>
               if Info.Has_Allowed_Values then
                  for I in 1 .. Natural (Args.Text_Lists.Length (Info.Allowed_Values)) loop
                     Args.Text_Lists.Append (Result, Args.Text_Lists.Element (Info.Allowed_Values, I));
                  end loop;
               end if;

            when Args.Kind_Boolean     =>
               Pair ("true", "false");
               if Info.Yes_No_Form then
                  Pair ("yes", "no");
               end if;
               if Info.Numeric_Form then
                  Pair ("1", "0");
               end if;
               if Info.On_Off_Form then
                  Pair ("on", "off");
               end if;

            when others                =>
               null;
         end case;
         return Args.Text_Lists.To_Vector (Result);
      end Accepted_Values;

      --  The typed-value object (ADR-0033 §5) under Key; nothing for an
      --  untyped entity or a flag.  Members that do not apply are omitted.
      --  @relation(REQ-IRJSON-019)
      procedure Emit_Type_Info (Level : Natural; Key : String; Info : Args.Type_Info) is
      begin
         if Info.Kind = Args.Kind_Untyped or else Info.Kind = Args.Kind_Flag then
            return;
         end if;
         Emit_Open (Level, Key, "{");
         Emit_Image (Level + 1, "kind", Kind_Image (Info.Kind));
         if not Is_Empty (Type_Text.Text (Info.Texts, Type_Text.Minimum)) then
            Emit_Str (Level + 1, "minimum", Type_Text.Text (Info.Texts, Type_Text.Minimum));
         end if;
         if not Is_Empty (Type_Text.Text (Info.Texts, Type_Text.Maximum)) then
            Emit_Str (Level + 1, "maximum", Type_Text.Text (Info.Texts, Type_Text.Maximum));
         end if;
         if not Is_Empty (Type_Text.Text (Info.Texts, Type_Text.Modulus)) then
            Emit_Str (Level + 1, "modulus", Type_Text.Text (Info.Texts, Type_Text.Modulus));
         end if;
         if Info.Kind = Args.Kind_Float then
            Emit_Num (Level + 1, "digits", Info.Float_Digits);
         end if;
         if not Is_Empty (Type_Text.Text (Info.Texts, Type_Text.Delta_Image)) then
            Emit_Str (Level + 1, "delta", Type_Text.Text (Info.Texts, Type_Text.Delta_Image));
         end if;
         if Info.Accepts_Radix then
            Emit_Bool (Level + 1, "acceptsRadix", True);
         end if;
         --  A typed Boolean carries its registered aliases in Values (the
         --  Boolean_Forms child); the env-var Boolean clears Values, so its
         --  output is unchanged (llr_21_command_ir_json_dump.22).
         if Info.Kind = Args.Kind_Enumeration
           or else (Info.Kind = Args.Kind_Boolean and then Args.Enumeration_Value_Info_Vectors.Length (Info.Values) > 0)
         then
            Emit_Open (Level + 1, "values", "[");
            for V of Info.Values loop
               Open_Node_Line (Level + 2);
               Emit_Str (Level + 3, "value", (Args.Value_Of (V)));
               Emit_Str (Level + 3, "image", (Args.Image_Of (V)));
               if Aclida.Containers.String_Vectors.Length (Args.Aliases_Of (V)) > 0 then
                  Emit_Str_Array (Level + 3, "aliases", Args.Aliases_Of (V));
               end if;
               if not Is_Empty ((Args.Description_Of (V))) then
                  Emit_Str (Level + 3, "description", (Args.Description_Of (V)));
               end if;
               Emit_Close (Level + 2, "}");
            end loop;
            Emit_Close (Level + 1, "]");
         end if;
         if Info.Case_Insensitive then
            Emit_Bool (Level + 1, "caseInsensitive", True);
         end if;
         if Info.Has_Min_Length or else Info.Has_Max_Length then
            Emit_Open (Level + 1, "length", "{");
            if Info.Has_Min_Length then
               Emit_Num (Level + 2, "minimum", Info.Min_Length);
            end if;
            if Info.Has_Max_Length then
               Emit_Num (Level + 2, "maximum", Info.Max_Length);
            end if;
            Emit_Close (Level + 1, "}");
         end if;
         if Info.Non_Empty then
            Emit_Bool (Level + 1, "nonEmpty", True);
         end if;
         if Info.Has_Charset then
            Emit_Str (Level + 1, "charset", Type_Text.Text (Info.Texts, Type_Text.Charset));
         end if;
         if Info.Has_Forbidden_Charset then
            Emit_Str (Level + 1, "forbiddenCharset", Type_Text.Text (Info.Texts, Type_Text.Forbidden_Charset));
         end if;
         if Info.Has_Prefix then
            Emit_Str (Level + 1, "prefix", Type_Text.Text (Info.Texts, Type_Text.Prefix));
         end if;
         if Info.Has_Suffix then
            Emit_Str (Level + 1, "suffix", Type_Text.Text (Info.Texts, Type_Text.Suffix));
         end if;
         if Info.Has_Contains then
            Emit_Str (Level + 1, "contains", Type_Text.Text (Info.Texts, Type_Text.Contains));
         end if;
         if Info.Has_Allowed_Values then
            Emit_Str_Array (Level + 1, "allowedValues", Args.Text_Lists.To_Vector (Info.Allowed_Values));
         end if;
         if Info.Has_Forbidden_Values then
            Emit_Str_Array (Level + 1, "forbiddenValues", Args.Text_Lists.To_Vector (Info.Forbidden_Values));
         end if;
         if Info.Kind = Args.Kind_Boolean then
            Emit_Open (Level + 1, "booleanForms", "{");
            Emit_Bool (Level + 2, "yesNo", Info.Yes_No_Form);
            Emit_Bool (Level + 2, "numeric", Info.Numeric_Form);
            Emit_Bool (Level + 2, "onOff", Info.On_Off_Form);
            Emit_Close (Level + 1, "}");
         end if;
         if Info.Kind = Args.Kind_Boolean_Presence then
            Emit_Bool (Level + 1, "presenceMeans", Info.Presence_Means);
         end if;
         if Info.Validator_Count > 0 or else Info.Has_Type_Validator then
            Emit_Open (Level + 1, "validators", "{");
            Emit_Num (Level + 2, "count", Info.Validator_Count);
            Emit_Bool (Level + 2, "typeValidator", Info.Has_Type_Validator);
            Emit_Close (Level + 1, "}");
         end if;
         Emit_Close (Level, "}");
      end Emit_Type_Info;

      --  The declared default(s) of a valued entity (not a flag) under
      --  Default_Key — a string for one value, an array of strings for
      --  several, "" kept as an explicit empty default — or, without a
      --  default, its display-only hint under Hint_Key (never both,
      --  REQ-IRJSON-018 AC3).  @relation(REQ-IRJSON-019)
      procedure Emit_Defaults (Level : Natural; Default_Key : String; Hint_Key : String; Handle : Args.Argument_Access)
      is
         Count : constant Natural := Args.Default_Count (Handle);
         Hint  : constant Aclida.UTF_8.UTF_8_String := (Args.Get_Default_Hint (Handle));
      begin
         if Count = 1 then
            Emit_Str (Level, Default_Key, (Args.Get_Default_Value (Handle, 1)));
         elsif Count > 1 then
            Emit_Open (Level, Default_Key, "[");
            for I in 1 .. Count loop
               Emit_Element (Level + 1, (Args.Get_Default_Value (Handle, I)));
            end loop;
            Emit_Close (Level, "]");
         elsif not Is_Empty (Hint) then
            Emit_Str (Level, Hint_Key, Hint);
         end if;
      end Emit_Defaults;

      --  The arity object: minimum always, maximum only when bounded
      --  (ADR-0033 §8; Natural'Last = unbounded).  @relation(REQ-IRJSON-019)
      procedure Emit_Arity (Level : Natural; Min : Natural; Max : Natural) is
      begin
         Emit_Open (Level, "arity", "{");
         Emit_Num (Level + 1, "minimum", Min);
         if Max /= Natural'Last then
            Emit_Num (Level + 1, "maximum", Max);
         end if;
         Emit_Close (Level, "}");
      end Emit_Arity;

      --  The completion facets (ADR-0033 §4): the lowercase value-hint name
      --  and the provider marker.
      procedure Emit_Completion (Level : Natural; Handle : Args.Argument_Access) is
         Hint : constant Comp.Value_Hint_Kind := Args.Get_Value_Hint (Handle);
      begin
         if Hint /= Comp.No_Hint then
            Emit_Image (Level, "x-aclida-completion-hint", Lowered_Image (Comp.Value_Hint_Kind'Image (Hint)));
         end if;
         if Args.Get_Completion_Provider (Handle) /= null then
            Emit_Bool (Level, "x-aclida-completion-provider", True);
         end if;
      end Emit_Completion;

      --  The deprecation facets of an option or a positional.
      procedure Emit_Deprecation (Level : Natural; Handle : Args.Argument_Access) is
      begin
         if Args.Is_Deprecated (Handle) then
            Emit_Bool (Level, "x-aclida-deprecated", True);
         end if;
         if not Is_Empty ((Args.Get_Deprecation_Message (Handle))) then
            Emit_Str (Level, "x-aclida-deprecation-message", (Args.Get_Deprecation_Message (Handle)));
         end if;
      end Emit_Deprecation;

      ---------------------------------------------------------------------------
      --  Option Objects (REQ-IRJSON-003, REQ-IRJSON-012, REQ-IRJSON-018)
      ---------------------------------------------------------------------------

      --  Option value holder ($defs/Argument): name/required/arity, the
      --  maximum omitted when unbounded (ADR-0033 §8), acceptedValues and
      --  x-aclida-type (§5, §10.2), then the value surface facets
      --  (REQ-IRJSON-018): x-aclida-delimiter (canonical, first character),
      --  x-aclida-delimiter-alternatives (the others, only with more than one
      --  character), x-aclida-word-capture ("variadic" only) and
      --  x-aclida-implicit-value (present whenever at least one implicit value
      --  is declared, even ""; absent when none is, ADR-0043 D16d).
      --  Required is False for an optional value.
      --  @relation(REQ-IRJSON-012) @relation(REQ-IRJSON-018) @relation(REQ-IRJSON-019)
      procedure Emit_Value_Holder
        (H_Level      : Natural;
         Required     : Boolean;
         Placeholder  : Aclida.UTF_8.UTF_8_String;
         Min          : Natural;
         Max          : Natural;
         Info         : Args.Type_Info;
         Delimiters   : Aclida.UTF_8.UTF_8_String := "";
         Word_Capture : Arit.Word_Capture_Mode := Arit.One_Word;
         Implicit     : Aclida.UTF_8.UTF_8_String := "";
         Has_Implicit : Boolean := False)
      is
         use type Arit.Word_Capture_Mode;
         Accepted : constant Aclida.Containers.String_Vectors.Vector := Accepted_Values (Info);

         --  Octets of the UTF-8 sequence starting at Position (one code point).
         function Sequence_Length (Position : Positive) return Positive
         is (Aclida.UTF_8.Case_Mapping.Decode (Delimiters, Position).Step);

         --  The delimiters are one code point each: the first is the delimiter,
         --  the following ones are its alternatives, in order (ADR-0045).
         First_Length : constant Natural := (if Is_Empty (Delimiters) then 0 else Sequence_Length (Delimiters'First));
      begin
         Emit_Open (H_Level, "arguments", "[");
         Open_Node_Line (H_Level + 1);
         Emit_Str (H_Level + 2, "name", Placeholder);
         Emit_Bool (H_Level + 2, "required", Required);
         Emit_Arity (H_Level + 2, Min, Max);
         if Aclida.Containers.String_Vectors.Length (Accepted) > 0 then
            Emit_Str_Array (H_Level + 2, "acceptedValues", Accepted);
         end if;
         Emit_Type_Info (H_Level + 2, "x-aclida-type", Info);
         if First_Length > 0 then
            Emit_Str
              (H_Level + 2,
               "x-aclida-delimiter",
               Delimiters (Delimiters'First .. Delimiters'First + (First_Length - 1)));
            if Delimiters'Length > First_Length then
               Emit_Open (H_Level + 2, "x-aclida-delimiter-alternatives", "[");
               declare
                  Position : Positive := Delimiters'First + First_Length;
               begin
                  loop
                     declare
                        Length     : constant Positive := Sequence_Length (Position);
                        Last_Octet : constant Positive := Position + (Length - 1);
                     begin
                        Emit_Element (H_Level + 3, Delimiters (Position .. Last_Octet));
                        exit when Last_Octet = Delimiters'Last;
                        Position := Last_Octet + 1;
                     end;
                  end loop;
               end;
               Emit_Close (H_Level + 2, "]");
            end if;
            if Word_Capture = Arit.Variadic then
               Emit_Image (H_Level + 2, "x-aclida-word-capture", "variadic");
            end if;
         end if;
         if Has_Implicit then
            Emit_Str (H_Level + 2, "x-aclida-implicit-value", Implicit);
         end if;
         Emit_Close (H_Level + 1, "}");
         Emit_Close (H_Level, "]");
      end Emit_Value_Holder;

      --  "x-aclida-occurrences" member: "repeatable" / "last-wins", omitted
      --  when the effective policy is Single.  @relation(REQ-IRJSON-014)
      procedure Emit_Occurrences (O_Level : Natural; Policy : Aclida.CLI.Occurrences.Occurrence_Policy) is
      begin
         case Policy is
            when Aclida.CLI.Occurrences.Single     =>
               null;

            when Aclida.CLI.Occurrences.Repeatable =>
               Emit_Image (O_Level, "x-aclida-occurrences", "repeatable");

            when Aclida.CLI.Occurrences.Last_Wins  =>
               Emit_Image (O_Level, "x-aclida-occurrences", "last-wins");
         end case;
      end Emit_Occurrences;

      --  The "aliases" member of an option: a long-named option's short
      --  character is its sole alias.
      procedure Emit_Short_Alias
        (O_Level : Natural; Long : Aclida.UTF_8.UTF_8_String; Short : Aclida.CLI.Short_Names.Optional_Short_Name)
      is
         None : constant Aclida.CLI.Short_Names.Optional_Short_Name := Aclida.CLI.Short_Names.No_Short;
      begin
         if Octets (Long) > 0 and then Short /= None then
            Emit_Open (O_Level, "aliases", "[");
            Emit_Element (O_Level + 1, Short_Spelling (Short));
            Emit_Close (O_Level, "]");
         end if;
      end Emit_Short_Alias;

      --  One option/flag object from a captured handle: every rich facet
      --  is read through the public Arguments API (D1).  The caller
      --  opened the node; the caller also closes it.
      procedure Emit_Feed_Option
        (O_Level : Natural; Handle : Args.Argument_Access; Env_Bound : Boolean; Builtin : Boolean)
      is
         Long            : constant Aclida.UTF_8.UTF_8_String := (Args.Get_Long_Name (Handle));
         --  The only Builtin feed entry is the root version flag: its object
         --  keeps the stable default 'V', so emit the run-time resolved spelling
         --  (follow-up D review).
         Short           : constant Aclida.CLI.Short_Names.Optional_Short_Name :=
           (if Builtin then Walk_Input.Version_Short_Name else Args.Get_Short_Name (Handle));
         Ar              : constant Arit.Arity := Args.Get_Arity (Handle);
         Min             : constant Natural := Arit.Minimum_Required (Ar);
         --  The real per-occurrence bounds (REQ-IRJSON-018); Natural'Last =
         --  unbounded (no maximum emitted, ADR-0033 §8).
         Max             : constant Natural := Arit.Maximum_Allowed (Ar);
         --  2026-09-24 amendment (REQ-IRJSON-012): the holder is emitted
         --  whenever the option CONSUMES values (Maximum_Allowed > 0).
         Consumes_Values : constant Boolean := Max > 0;
         Eff_Env         : constant Aclida.UTF_8.UTF_8_String := Feed_Env_Name (Handle, Env_Bound);
         Policy          : constant Aclida.CLI.Occurrences.Occurrence_Policy :=
           Args.Effective_Occurrences (Handle, Walk_Input.Default_Occurrences);
      begin
         --  name (--long, or -x for short-only entries)
         if Octets (Long) > 0 then
            Emit_Str (O_Level, "name", Dashed_Long_Name (Long));
         else
            Emit_Str (O_Level, "name", Short_Spelling (Short));
         end if;
         Emit_Short_Alias (O_Level, Long, Short);

         if Args.Is_Required (Handle) then
            Emit_Bool (O_Level, "required", True);
         end if;

         if not Is_Empty ((Args.Get_Description (Handle))) then
            Emit_Str (O_Level, "description", (Args.Get_Description (Handle)));
         end if;

         if not Is_Empty ((Args.Get_Group_ID (Handle))) then
            Emit_Str (O_Level, "group", (Args.Get_Group_ID (Handle)));
         end if;

         --  @relation(REQ-IRJSON-012) (holder + typed value on the holder)
         if Consumes_Values then
            --  Real per-occurrence minimum (always >= 1 for an option) and
            --  the value surface facets (REQ-IRJSON-018)
            Emit_Value_Holder
              (O_Level,
               Required     => not Args.Is_Optional_Value (Handle),
               Placeholder  => (if Octets (Long) > 0 then Holder_Placeholder (Long) else Short_Spelling (Short)),
               Min          => Natural'Max (1, Min),
               Max          => Max,
               Info         => Args.Get_Type_Info (Handle.all),
               Delimiters   => (Args.Get_Delimiters (Handle)),
               Word_Capture => Args.Get_Word_Capture (Handle),
               Implicit     => Args.Get_Implicit_Value_As_String (Handle),
               Has_Implicit => Args.Implicit_Count (Handle) > 0);
         end if;

         if Args.Is_Hidden (Handle) then
            Emit_Bool (O_Level, "hidden", True);
         end if;

         --  @relation(REQ-IRJSON-017) base "recursive" only when inheritable
         if Args.Is_Inheritable (Handle) then
            Emit_Bool (O_Level, "recursive", True);
         end if;

         --  Per-option category reference (REQ-IRJSON-005).
         Emit_Category (O_Level, "x-aclida-category", Args.Get_Category (Handle));

         --  Effective env binding and its allow-empty toggle (REQ-IRJSON-006),
         --  both emitted only when a binding exists; the toggle is explicit
         --  either way (the annex form).
         if not Is_Empty (Eff_Env) then
            Emit_Str (O_Level, "x-aclida-env", Eff_Env);
            Emit_Bool (O_Level, "x-aclida-env-allow-empty", Args.Has_Allow_Empty_Env (Handle));
         end if;

         if Args.Is_Sensitive (Handle) then
            Emit_Bool (O_Level, "x-aclida-sensitive", True);
         end if;

         --  Effective occurrence policy, omitted for Single (REQ-IRJSON-014)
         Emit_Occurrences (O_Level, Policy);

         Emit_Completion (O_Level, Handle);

         --  The default annotation follows the help pipeline: a flag
         --  declared Hide_Default_Value, or a counter (Repeatable flag),
         --  shows no default (REQ-IRJSON-015, FUNC-HELP-017); a flag's
         --  default is "true"/"false" and never a hint (ADR-0033 §10.10,
         --  FUNC-HELP-020).  A valued option carries its default(s) or its
         --  hint (ADR-0033 §4).
         if Args.Is_Flag (Handle) then
            if not Args.Has_Default_Value_Hidden (Handle) and then Policy /= Aclida.CLI.Occurrences.Repeatable then
               Emit_Image (O_Level, "x-aclida-default", (if Args.Get_Flag_Default (Handle) then "true" else "false"));
            end if;
         else
            Emit_Defaults (O_Level, "x-aclida-default", "x-aclida-default-hint", Handle);
         end if;

         --  Allowed values: exactly the help's "Allowed:" text whenever the
         --  entity is constrained (ADR-0033 §10.11; the per-value details
         --  live in x-aclida-type.values).
         declare
            Allowed_S : constant Aclida.UTF_8.UTF_8_String := (Args.Get_Allowed_Values_Description (Handle.all));
         begin
            if not Is_Empty (Allowed_S) then
               Emit_Str (O_Level, "x-aclida-allowed", Allowed_S);
            end if;
         end;

         if Args.Has_Negation_Suppressed (Handle) then
            Emit_Bool (O_Level, "x-aclida-no-negation", True);
         end if;

         Emit_Deprecation (O_Level, Handle);

         if Builtin then
            --  @relation(REQ-IRJSON-020)
            Emit_Bool (O_Level, "x-aclida-builtin", True);
         end if;
      end Emit_Feed_Option;

      --  Option object from an unmatched registry Option_Def (D3:
      --  registry facets only, still emitted — nothing dropped).  The
      --  built-in help definition carries "x-aclida-builtin" (ADR-0033
      --  §10.12).
      procedure Emit_Def_Option (O_Level : Natural; Def_Rec : Par.Option_Def; Builtin : Boolean) is
         Long  : constant Aclida.UTF_8.UTF_8_String := (Par.Long_Name (Def_Rec));
         Short : constant Aclida.CLI.Short_Names.Optional_Short_Name := Def_Rec.Short_Name;
         --  The declared per-occurrence maximum (Positive'Last = unbounded)
         Max   : constant Natural := (if Def_Rec.Requires_Value then Def_Rec.Max_Values else 0);
      begin
         if Octets (Long) > 0 then
            Emit_Str (O_Level, "name", Dashed_Long_Name (Long));
         else
            Emit_Str (O_Level, "name", Short_Spelling (Short));
         end if;
         Emit_Short_Alias (O_Level, Long, Short);

         if not Is_Empty ((Par.Description (Def_Rec))) then
            Emit_Str (O_Level, "description", (Par.Description (Def_Rec)));
         end if;

         if Def_Rec.Requires_Value then
            Emit_Value_Holder
              (O_Level,
               Required    => True,
               Placeholder => (if Octets (Long) > 0 then Holder_Placeholder (Long) else Short_Spelling (Short)),
               Min         => 1,
               Max         => Max,
               Info        => (others => <>));
         end if;

         --  The definition's own inheritance flag (FUNC-PARSE-027)
         --  @relation(REQ-IRJSON-017)
         if Def_Rec.Inherited then
            Emit_Bool (O_Level, "recursive", True);
         end if;

         --  Registry-only definitions carry no explicit policy: the root
         --  default applies (REQ-IRJSON-014)
         Emit_Occurrences (O_Level, Walk_Input.Default_Occurrences);

         --  The parser offers no --no- form for a registry-only flag (the
         --  built-in --help) (REQ-IRJSON-015).
         if not Def_Rec.Requires_Value then
            Emit_Bool (O_Level, "x-aclida-no-negation", True);
         end if;

         if Builtin then
            Emit_Bool (O_Level, "x-aclida-builtin", True);
         end if;
      end Emit_Def_Option;

      --  One positional Argument object (feed, registration order), with the
      --  value facets of an option's value holder (ADR-0033 §6).  The arity
      --  maximum is the declared one, omitted when unbounded.
      --  @relation(REQ-IRJSON-019)
      procedure Emit_Feed_Positional (A_Level : Natural; Handle : Args.Argument_Access; Env_Bound : Boolean) is
         Ar          : constant Arit.Arity := Args.Get_Arity (Handle);
         Info        : constant Args.Type_Info := Args.Get_Type_Info (Handle.all);
         Accepted    : constant Aclida.Containers.String_Vectors.Vector := Accepted_Values (Info);
         Arg_Eff_Env : constant Aclida.UTF_8.UTF_8_String := Feed_Env_Name (Handle, Env_Bound);
         Allowed_S   : constant Aclida.UTF_8.UTF_8_String := (Args.Get_Allowed_Values_Description (Handle.all));
      begin
         Emit_Str (A_Level, "name", (Args.Get_Name (Handle)));
         if Args.Is_Required (Handle) then
            Emit_Bool (A_Level, "required", True);
         end if;
         if not Is_Empty ((Args.Get_Description (Handle))) then
            Emit_Str (A_Level, "description", (Args.Get_Description (Handle)));
         end if;
         Emit_Arity (A_Level, Arit.Minimum_Required (Ar), Arit.Maximum_Allowed (Ar));
         if Aclida.Containers.String_Vectors.Length (Accepted) > 0 then
            Emit_Str_Array (A_Level, "acceptedValues", Accepted);
         end if;
         Emit_Type_Info (A_Level, "x-aclida-type", Info);
         --  2026-09-24 amendment (REQ-IRJSON-012): environment fallback
         --  annotation parity with the help pipeline's positional rows, with
         --  its allow-empty toggle, explicit either way like an option's
         --  (REQ-IRJSON-006).
         if not Is_Empty (Arg_Eff_Env) then
            Emit_Str (A_Level, "x-aclida-env", Arg_Eff_Env);
            Emit_Bool (A_Level, "x-aclida-env-allow-empty", Args.Has_Allow_Empty_Env (Handle));
         end if;
         if Args.Is_Hidden (Handle) then
            Emit_Bool (A_Level, "hidden", True);
         end if;
         --  Base display tag, as on options (ADR-0033 §11).
         if not Is_Empty ((Args.Get_Group_ID (Handle))) then
            Emit_Str (A_Level, "group", (Args.Get_Group_ID (Handle)));
         end if;
         Emit_Category (A_Level, "x-aclida-category", Args.Get_Category (Handle));
         if Args.Is_Sensitive (Handle) then
            Emit_Bool (A_Level, "x-aclida-sensitive", True);
         end if;
         Emit_Completion (A_Level, Handle);
         Emit_Defaults (A_Level, "x-aclida-default", "x-aclida-default-hint", Handle);
         if not Is_Empty (Allowed_S) then
            Emit_Str (A_Level, "x-aclida-allowed", Allowed_S);
         end if;
         Emit_Deprecation (A_Level, Handle);
      end Emit_Feed_Positional;

      --  One x-aclida-environments entry (ADR-0033 §6; keys camelCase inside
      --  the x-aclida-* value).  The caller opened the entry object.
      --  @relation(REQ-IRJSON-013) @relation(REQ-IRJSON-017)
      procedure Emit_Environment_Entry (E_Level : Natural; E : Environment_Entry) is
      begin
         Emit_Str (E_Level, "name", Name (E));
         if not Is_Empty (Description (E)) then
            Emit_Str (E_Level, "description", Description (E));
         end if;
         if E.Handle /= null then
            declare
               Handle    : constant Args.Argument_Access := E.Handle;
               Allowed_S : constant Aclida.UTF_8.UTF_8_String := (Args.Get_Allowed_Values_Description (Handle.all));
            begin
               Emit_Defaults (E_Level, "default", "defaultHint", Handle);
               if not Is_Empty (Allowed_S) then
                  Emit_Str (E_Level, "allowed", Allowed_S);
               end if;
               Emit_Type_Info (E_Level, "type", Args.Get_Type_Info (Handle.all));
               if Args.Is_Sensitive (Handle) then
                  Emit_Bool (E_Level, "sensitive", True);
               end if;
               if Args.Has_Allow_Empty_Env (Handle) then
                  Emit_Bool (E_Level, "allowEmpty", True);
               end if;
               if Args.Is_Required (Handle) then
                  Emit_Bool (E_Level, "required", True);
               end if;
               if Args.Is_Hidden (Handle) then
                  Emit_Bool (E_Level, "hidden", True);
               end if;
               Emit_Category (E_Level, "category", Args.Get_Category (Handle));
            end;
         else
            if not Is_Empty (Default (E)) then
               Emit_Str (E_Level, "default", Default (E));
            elsif not Is_Empty (Default_Hint (E)) then
               --  @relation(REQ-IRJSON-018)
               Emit_Str (E_Level, "defaultHint", Default_Hint (E));
            end if;
            if not Is_Empty (Allowed (E)) then
               Emit_Str (E_Level, "allowed", Allowed (E));
            end if;
         end if;
         if E.Inheritable then
            --  @relation(REQ-IRJSON-017) @relation(FUNC-ENV-014)
            Emit_Bool (E_Level, "recursive", True);
         end if;
      end Emit_Environment_Entry;

      ---------------------------------------------------------------------------
      --  Constraints (ADR-0033 §9, §10.5, §10.6; REQ-IRJSON-021)
      ---------------------------------------------------------------------------

      --  The members of an argument reference {name, command?}: the help
      --  spelling and the path of the owning command below the root
      --  (omitted for the root).  A handle absent from the feed has no known
      --  owner: only its name is emitted.  The caller opened the object.
      procedure Emit_Reference_Members (Level : Natural; Handle : Args.Argument_Access) is
         Owner : Cmd.Command_Id_Extended := Cmd.No_Command;
      begin
         Emit_Str (Level, "name", Display_Name (Handle));
         for F in 1 .. Walk_Input.Count loop
            if Owner = Cmd.No_Command and then Walk_Input.Args (F).Handle = Handle then
               Owner := Feed_Owner (Walk_Input.Args (F));
            end if;
         end loop;
         if Owner /= Cmd.No_Command then
            declare
               Path : constant Aclida.UTF_8.UTF_8_String := Command_Path (Cmd.Command_Id (Owner));
            begin
               if Octets (Path) > 0 then
                  Emit_Str (Level, "command", Path);
               end if;
            end;
         end if;
      end Emit_Reference_Members;

      --  An array member of argument references.
      procedure Emit_Reference_Array (Level : Natural; Key : String; Handles : Cond.Handle_Vectors.Vector) is
      begin
         Emit_Open (Level, Key, "[");
         for H of Handles loop
            Open_Node_Line (Level + 1);
            Emit_Reference_Members (Level + 2, H);
            Emit_Close (Level + 1, "}");
         end loop;
         Emit_Close (Level, "]");
      end Emit_Reference_Array;

      --  Emit a described condition or effect as the value of a "when" or
      --  "then" object (the caller opened and closes that object at Level).
      --  The tree is walked once; every family of node writes its own
      --  members.  The members of a node at tree depth D sit at
      --  Level + 1 + 2 * D; a child object opens at Level + 2 * D.
      procedure Emit_Description (Level : Natural; Item : Dsc.Description) is

         function At_Level (Depth : Natural) return Natural
         is (Level + 1 + 2 * Depth);

         procedure Rule_Constant (Op : Dsc.Rule_Op; Depth : Natural) is
         begin
            Emit_Image (At_Level (Depth), "op", Op_Image (Op));
         end Rule_Constant;

         procedure Rule_Argument (Op : Dsc.Rule_Op; Arg : Args.Argument_Access; Depth : Natural) is
         begin
            Emit_Image (At_Level (Depth), "op", Op_Image (Op));
            Emit_Open (At_Level (Depth), "arg", "{");
            Emit_Reference_Members (At_Level (Depth) + 1, Arg);
            Emit_Close (At_Level (Depth), "}");
         end Rule_Argument;

         procedure Rule_Compared
           (Op : Dsc.Rule_Op; Arg : Args.Argument_Access; Value : Aclida.UTF_8.UTF_8_String; Depth : Natural) is
         begin
            Rule_Argument (Op, Arg, Depth);
            Emit_Str (At_Level (Depth), "value", (Value));
         end Rule_Compared;

         procedure Rule_Bounded
           (Op      : Dsc.Rule_Op;
            Arg     : Args.Argument_Access;
            Minimum : Aclida.UTF_8.UTF_8_String;
            Maximum : Aclida.UTF_8.UTF_8_String;
            Depth   : Natural) is
         begin
            Rule_Argument (Op, Arg, Depth);
            Emit_Str (At_Level (Depth), "minimum", (Minimum));
            Emit_Str (At_Level (Depth), "maximum", (Maximum));
         end Rule_Bounded;

         procedure Rule_Listed
           (Op : Dsc.Rule_Op; Arg : Args.Argument_Access; Values : Dsc.Value_Vectors.Vector; Depth : Natural) is
         begin
            Rule_Argument (Op, Arg, Depth);
            Emit_Open (At_Level (Depth), "values", "[");
            for I in 1 .. Natural (Dsc.Value_Vectors.Length (Values)) loop
               Emit_Element (At_Level (Depth) + 1, (Dsc.Value_Vectors.Element (Values, I)));
            end loop;
            Emit_Close (At_Level (Depth), "]");
         end Rule_Listed;

         procedure Rule_Handles (Op : Dsc.Rule_Op; Handles : Dsc.Handle_Vectors.Vector; Depth : Natural) is
         begin
            Emit_Image (At_Level (Depth), "op", Op_Image (Op));
            Emit_Reference_Array (At_Level (Depth), "args", Handles);
         end Rule_Handles;

         procedure Rule_Fail (Message : Aclida.UTF_8.UTF_8_String; Depth : Natural) is
         begin
            Emit_Image (At_Level (Depth), "op", Op_Image (Dsc.Op_Fail));
            if Message'Length > 0 then
               Emit_Str (At_Level (Depth), "message", (Message));
            end if;
         end Rule_Fail;

         procedure Rule_Enter (Op : Dsc.Rule_Op; Depth : Natural) is
         begin
            Emit_Image (At_Level (Depth), "op", Op_Image (Op));
            Emit_Open (At_Level (Depth), "of", "[");
         end Rule_Enter;

         procedure Rule_Enter_Child (Depth : Natural) is
         begin
            Open_Node_Line (Level + 2 * Depth);
         end Rule_Enter_Child;

         procedure Rule_Leave_Child (Depth : Natural) is
         begin
            Emit_Close (Level + 2 * Depth, "}");
         end Rule_Leave_Child;

         procedure Rule_Leave (Op : Dsc.Rule_Op; Depth : Natural) is
            pragma Unreferenced (Op);
         begin
            Emit_Close (At_Level (Depth), "]");
         end Rule_Leave;

         procedure Walk_Item is new
           Dsc.Walk
             (On_Constant     => Rule_Constant,
              On_Argument     => Rule_Argument,
              On_Compared     => Rule_Compared,
              On_Bounded      => Rule_Bounded,
              On_Listed       => Rule_Listed,
              On_Handles      => Rule_Handles,
              On_Fail         => Rule_Fail,
              Enter_Composite => Rule_Enter,
              Enter_Child     => Rule_Enter_Child,
              Leave_Child     => Rule_Leave_Child,
              Leave_Composite => Rule_Leave);
      begin
         Walk_Item (Item, 0);
      end Emit_Description;

      --  One x-aclida-constraints entry: kind, id, severity, message, then
      --  members (relationship and value kinds) and the when/then trees
      --  (value and rule kinds).  The caller opened the entry object.
      --  @relation(REQ-IRJSON-021)
      procedure Emit_Constraint (Level : Natural; R : Rules.Typed_Rule) is
         use type Rules.Rule_Origin;
         use type Rules.Severity_Level;
         Trees : constant Boolean := R.Origin = Rules.Origin_Custom or else R.Origin = Rules.Origin_Value_Driven;
      begin
         Emit_Image (Level, "kind", Constraint_Kind_Image (R.Origin));
         if Rules.Id_Of (R)'Length > 0 then
            Emit_Str (Level, "id", (Rules.Id_Of (R)));
         end if;
         Emit_Image
           (Level,
            "severity",
            (case R.Severity is
               when Rules.Warning => "warning",
               when Rules.Error   => "error",
               when Rules.Fatal   => "fatal"));
         if Rules.Message_Of (R)'Length > 0 then
            Emit_Str (Level, "message", (Rules.Message_Of (R)));
         end if;
         if R.Origin /= Rules.Origin_Custom then
            Emit_Reference_Array (Level, "members", R.Members);
         end if;
         if Trees then
            Emit_Open (Level, "when", "{");
            Emit_Description (Level, Rules.Describe_Condition (R));
            Emit_Close (Level, "}");
            Emit_Open (Level, "then", "{");
            Emit_Description (Level, Rules.Describe_Effect (R));
            Emit_Close (Level, "}");
         end if;
      end Emit_Constraint;

      ---------------------------------------------------------------------------
      --  Documentation Facts (ADR-0035, REQ-IRJSON-022)
      ---------------------------------------------------------------------------

      --  The "x-aclida-builtin-role" image of a framework-generated command.
      function Builtin_Role_Image (Role : Builtin_Role) return String
      is (case Role is
            when No_Role         => "",
            when Role_Help       => "help",
            when Role_Version    => "version",
            when Role_Completion => "completion",
            when Role_Complete   => "complete",
            when Role_Shortcut   => "shortcut");

      --  The documentation facts of command Id, registration order, each
      --  member omitted when the command declares none.
      --  @relation(REQ-IRJSON-022)
      procedure Emit_Command_Doc_Facts (Id : Cmd.Command_Id; Level : Natural) is

         function Declares (Kind : Doc_Fact_Kind) return Boolean
         is (for some F of Walk_Input.Doc_Facts => F.Command_Id = Id and then F.Kind = Kind);

         --  "name(section)", or "name" without a section.
         function Reference (F : Doc_Fact_Entry) return Aclida.UTF_8.UTF_8_String
         is (if F.Section = 0
             then Text (F)
             else "&" (Text (F), String'("(" & Character'Val (Character'Pos ('0') + F.Section) & ")")));

         --  An array of the strings of Kind (see-also, standards).
         procedure Emit_Strings (Key : String; Kind : Doc_Fact_Kind) is
         begin
            if Declares (Kind) then
               Emit_Open (Level, Key, "[");
               for F of Walk_Input.Doc_Facts loop
                  if F.Command_Id = Id and then F.Kind = Kind then
                     Emit_Element (Level + 1, (if Kind = Fact_See_Also then Reference (F) else Text (F)));
                  end if;
               end loop;
               Emit_Close (Level, "]");
            end if;
         end Emit_Strings;

         --  An array of {Text_Key, Detail_Key?} objects of Kind (files,
         --  custom sections).
         procedure Emit_Objects (Key : String; Kind : Doc_Fact_Kind; Text_Key, Detail_Key : String) is
         begin
            if Declares (Kind) then
               Emit_Open (Level, Key, "[");
               for F of Walk_Input.Doc_Facts loop
                  if F.Command_Id = Id and then F.Kind = Kind then
                     Open_Node_Line (Level + 1);
                     Emit_Str (Level + 2, Text_Key, Text (F));
                     if not Is_Empty (Detail (F)) then
                        Emit_Str (Level + 2, Detail_Key, Detail (F));
                     end if;
                     Emit_Close (Level + 1, "}");
                  end if;
               end loop;
               Emit_Close (Level, "]");
            end if;
         end Emit_Objects;

         --  The text of a single-valued Kind (bugs, history): the one stored.
         procedure Emit_Text (Key : String; Kind : Doc_Fact_Kind) is
         begin
            for F of Walk_Input.Doc_Facts loop
               if F.Command_Id = Id and then F.Kind = Kind then
                  Emit_Str (Level, Key, Text (F));
               end if;
            end loop;
         end Emit_Text;
      begin
         Emit_Strings ("x-aclida-see-also", Fact_See_Also);
         Emit_Objects ("x-aclida-files", Fact_File, "path", "description");
         Emit_Strings ("x-aclida-standards", Fact_Standard);
         Emit_Text ("x-aclida-bugs", Fact_Bugs);
         Emit_Text ("x-aclida-history", Fact_History);
         Emit_Objects ("x-aclida-custom-sections", Fact_Custom_Section, "title", "content");
      end Emit_Command_Doc_Facts;

      --  The application-wide documentation facts of info (ADR-0035): the
      --  base license and contact objects, then x-aclida-man; declared
      --  members only.  @relation(REQ-IRJSON-022)
      procedure Emit_Info_Doc_Facts is
         D : Info_Doc_Facts renames Walk_Input.Info_Docs;

         procedure Optional (Level : Natural; Key : String; Value : Aclida.UTF_8.UTF_8_String) is
         begin
            if not Is_Empty (Value) then
               Emit_Str (Level, Key, Value);
            end if;
         end Optional;
      begin
         if not Is_Empty (License_Name (D)) then
            Emit_Open (2, "license", "{");
            Emit_Str (3, "name", License_Name (D));
            Optional (3, "identifier", License_Identifier (D));
            Optional (3, "url", License_Url (D));
            Emit_Close (2, "}");
         end if;
         if not (Is_Empty (Contact_Name (D)) and then Is_Empty (Contact_Url (D)) and then Is_Empty (Contact_Email (D)))
         then
            Emit_Open (2, "contact", "{");
            Optional (3, "name", Contact_Name (D));
            Optional (3, "url", Contact_Url (D));
            Optional (3, "email", Contact_Email (D));
            Emit_Close (2, "}");
         end if;
         if D.Man_Section /= 0
           or else not (Is_Empty (Man_Title (D)) and then Is_Empty (Man_Source (D)) and then Is_Empty (Man_Manual (D)))
         then
            Emit_Open (2, "x-aclida-man", "{");
            if D.Man_Section /= 0 then
               Emit_Num (3, "section", D.Man_Section);
            end if;
            Optional (3, "title", Man_Title (D));
            Optional (3, "source", Man_Source (D));
            Optional (3, "manual", Man_Manual (D));
            Emit_Close (2, "}");
         end if;
      end Emit_Info_Doc_Facts;

      ---------------------------------------------------------------------------
      --  Command Node Emission (REQ-IRJSON-003)
      ---------------------------------------------------------------------------

      --  The caller opened the node's object inline; this procedure emits
      --  the members in the fixed order and the closing brace line.  Level
      --  is the member-line level (2 for the root); Depth is 1 at the root.
      procedure Emit_Command (Id : Cmd.Command_Id; Level : Natural; Depth : Natural) is
         C       : constant Cmd.Command := Cmd.Get_Command (Walk_Input.Registry.Constant_Reference, Id);
         Is_Root : constant Boolean := Id = Walk_Input.Root_Id;

         --  Feed-merge bookkeeping (D3): one consumed flag per feed slot.
         Used : array (1 .. Max_Registry_Args) of Boolean := [others => False];
      begin
         --  name / description / x-aclida-long-description
         Emit_Str (Level, "name", (Cmd.Get_Name (C)));
         if not Is_Empty ((Cmd.Get_Description (C))) then
            Emit_Str (Level, "description", (Cmd.Get_Description (C)));
         end if;
         if Cmd.Has_Long_Description (C) then
            Emit_Str (Level, "x-aclida-long-description", (Cmd.Get_Long_Description (C)));
         end if;

         --  aliases[] in registration order (REQ-IRJSON-003)
         if Cmd.Alias_Count (C) > 0 then
            Emit_Open (Level, "aliases", "[");
            for I in 1 .. Cmd.Alias_Count (C) loop
               Emit_Element (Level + 1, (Cmd.Get_Alias (C, I)));
            end loop;
            Emit_Close (Level, "]");
         end if;

         --  hidden / deprecation (unset facets omitted)
         if Cmd.Is_Hidden (C) then
            Emit_Bool (Level, "hidden", True);
         end if;
         if Cmd.Is_Deprecated (C) then
            Emit_Bool (Level, "x-aclida-deprecated", True);
         end if;
         if not Is_Empty ((Cmd.Get_Deprecation_Message (C))) then
            Emit_Str (Level, "x-aclida-deprecation-message", (Cmd.Get_Deprecation_Message (C)));
         end if;

         --  x-aclida-parsing-mode, omitted for normal (ADR-0033 §3)
         if Cmd.Get_Mode (C) /= Cmd.Mode_Normal then
            Emit_Str (Level, "x-aclida-parsing-mode", Parsing_Mode_Image (Cmd.Get_Mode (C)));
         end if;

         --  @relation(REQ-IRJSON-020)
         if Is_Builtin_Command (Id) then
            Emit_Bool (Level, "x-aclida-builtin", True);
            --  The entry point it is (ADR-0035)  @relation(REQ-IRJSON-022)
            for R of Walk_Input.Builtin_Roles loop
               if R.Id = Id then
                  Emit_Image (Level, "x-aclida-builtin-role", Builtin_Role_Image (R.Role));
               end if;
            end loop;
         end if;

         --  options[]: the registry backbone in registration order merged
         --  with the feed (D3); unmatched entries of either side emit.  The
         --  built-in help definition is emitted on the root only (ADR-0033
         --  §10.12).
         declare
            Backbone    : constant Natural := Cmd.Option_Definition_Count (C);
            Has_Options : Boolean := False;

            --  The feed entry merged with backbone definition O (0 = none).
            function Match_Of (Def_Rec : Par.Option_Def) return Natural is
            begin
               for F in 1 .. Walk_Input.Count loop
                  if not Used (F)
                    and then Belongs_To (Walk_Input.Args (F), Id)
                    and then not Args.Is_Argument (Walk_Input.Args (F).Handle)
                    and then Same_Option_Key (Def_Rec, Walk_Input.Args (F).Handle)
                  then
                     return F;
                  end if;
               end loop;
               return 0;
            end Match_Of;

            --  True when backbone definition O is emitted on this node.
            function Def_Is_Emitted (Def_Rec : Par.Option_Def) return Boolean
            is (Is_Root or else not Is_Builtin_Help (Def_Rec) or else Match_Of (Def_Rec) > 0);
         begin
            for O in 1 .. Backbone loop
               if Def_Is_Emitted (Cmd.Get_Option_Definition (C, O)) then
                  Has_Options := True;
               end if;
            end loop;
            for F in 1 .. Walk_Input.Count loop
               if Belongs_To (Walk_Input.Args (F), Id) and then not Args.Is_Argument (Walk_Input.Args (F).Handle) then
                  Has_Options := True;
               end if;
            end loop;

            if Has_Options then
               Emit_Open (Level, "options", "[");

               for O in 1 .. Backbone loop
                  declare
                     Def_Rec : constant Par.Option_Def := Cmd.Get_Option_Definition (C, O);
                     Match   : constant Natural := Match_Of (Def_Rec);
                  begin
                     if Match > 0 then
                        Used (Match) := True;
                        Open_Node_Line (Level + 1);
                        Emit_Feed_Option
                          (Level + 2,
                           Walk_Input.Args (Match).Handle,
                           Walk_Input.Args (Match).Env_Bound,
                           Walk_Input.Args (Match).Builtin);
                        Emit_Close (Level + 1, "}");
                     elsif Def_Is_Emitted (Def_Rec) then
                        Open_Node_Line (Level + 1);
                        Emit_Def_Option (Level + 2, Def_Rec, Builtin => Is_Builtin_Help (Def_Rec));
                        Emit_Close (Level + 1, "}");
                     end if;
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
                     Emit_Feed_Option
                       (Level + 2,
                        Walk_Input.Args (F).Handle,
                        Walk_Input.Args (F).Env_Bound,
                        Walk_Input.Args (F).Builtin);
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

         --  commands[] in registration order; guard order is excluded id
         --  (D8) -> depth cap (REQ-IRJSON-003, §4.2).  Omitted
         --  when no child is emitted.
         declare
            function Is_Walked (Child : Cmd.Command_Id) return Boolean
            is (not Is_Excluded (Child) and then Depth + 1 <= Cmd.Max_Path_Depth);

            Opened : Boolean := False;
         begin
            for S in 1 .. Cmd.Subcommand_Count (C) loop
               declare
                  Child : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (C, S);
               begin
                  if Is_Walked (Child) then
                     if not Opened then
                        Emit_Open (Level, "commands", "[");
                        Opened := True;
                     end if;
                     Open_Node_Line (Level + 1);
                     --  Emit_Command closes the child object itself at Level+1.
                     Emit_Command (Child, Level + 2, Depth + 1);
                  end if;
               end;
            end loop;
            if Opened then
               Emit_Close (Level, "]");
            end if;
         end;

         --  exitCodes[] in declaration order (REQ-IRJSON-004)
         if Cmd.Get_Exit_Code_Count (C) > 0 then
            Emit_Open (Level, "exitCodes", "[");
            for I in 1 .. Cmd.Get_Exit_Code_Count (C) loop
               declare
                  Code_Entry : constant Cmd.Exit_Code_Entry := Cmd.Get_Exit_Code_Entry (C, I);
               begin
                  Open_Node_Line (Level + 1);
                  Emit_Int (Level + 2, "code", Integer (Code_Entry.Code));
                  Emit_Str (Level + 2, "description", (Entry_Description (Code_Entry)));
                  Emit_Close (Level + 1, "}");
               end;
            end loop;
            Emit_Close (Level, "]");
         end if;

         --  x-aclida-examples[] in declaration order, omitted when none
         --  (REQ-IRJSON-016)
         declare
            Opened : Boolean := False;
         begin
            for Ex of Walk_Input.Examples loop
               if Ex.Command_Id = Id then
                  if not Opened then
                     Emit_Open (Level, "x-aclida-examples", "[");
                     Opened := True;
                  end if;
                  Open_Node_Line (Level + 1);
                  Emit_Str (Level + 2, "command", Text_Of (Ex.Command));
                  if not Is_Empty (Text_Of (Ex.Description)) then
                     Emit_Str (Level + 2, "description", Text_Of (Ex.Description));
                  end if;
                  Emit_Close (Level + 1, "}");
               end if;
            end loop;
            if Opened then
               Emit_Close (Level, "]");
            end if;
         end;

         --  metadata[] — base OpenCLI member, root only (ADR-0033 §3)
         --  @relation(REQ-IRJSON-020)
         if Is_Root and then not Metadata_Feed_Vectors.Is_Empty (Walk_Input.Metadata) then
            Emit_Open (Level, "metadata", "[");
            for M of Walk_Input.Metadata loop
               Open_Node_Line (Level + 1);
               Emit_Str (Level + 2, "name", Text_Of (M.Name));
               Emit_Str (Level + 2, "value", Text_Of (M.Value));
               Emit_Close (Level + 1, "}");
            end loop;
            Emit_Close (Level, "]");
         end if;

         --  x-aclida-category: the command's OWN category, same shape as the
         --  option member (REQ-IRJSON-005; no roll-up, ADR-0033 §3).
         Emit_Category (Level, "x-aclida-category", C.Category);

         --  x-aclida-environments[] — the standalone environment entities
         --  declared on THIS node (FUNC-ENV-014), registration order,
         --  omitted-when-empty (REQ-IRJSON-013, ADR-0033 §6).
         if (for some E of Walk_Input.Environments => Owns_Environment (Id, E)) then
            Emit_Open (Level, "x-aclida-environments", "[");
            for E of Walk_Input.Environments loop
               if Owns_Environment (Id, E) then
                  Open_Node_Line (Level + 1);
                  Emit_Environment_Entry (Level + 2, E);
                  Emit_Close (Level + 1, "}");
               end if;
            end loop;
            Emit_Close (Level, "]");
         end if;

         --  x-aclida-prerequisites[] (structured serialization of the real
         --  keyed-condition IR; entries {kind, key?, value?, path?, variable?,
         --  predicate?, message?}, ADR-0033 §3).
         if Cmd.Prerequisite_Count (C) > 0 then
            Emit_Open (Level, "x-aclida-prerequisites", "[");
            for I in 1 .. Cmd.Prerequisite_Count (C) loop
               declare
                  P : constant Prep.Prerequisite_Definition := Cmd.Get_Prerequisite (C, I);
               begin
                  Open_Node_Line (Level + 1);
                  Emit_Image (Level + 2, "kind", Lowered_Image (Prep.Prerequisite_Kind'Image (P.Kind)));
                  case P.Kind is
                     when Prep.Metadata_Key_Present                =>
                        Emit_Str (Level + 2, "key", (Prep.Metadata_Presence_Key_Of (P)));

                     when Prep.Metadata_Key_Equals                 =>
                        Emit_Str (Level + 2, "key", (Prep.Metadata_Equals_Key_Of (P)));
                        Emit_Str (Level + 2, "value", (Prep.Metadata_Equals_Value_Of (P)));

                     when Prep.File_Exists | Prep.Directory_Exists =>
                        Emit_Str (Level + 2, "path", (Prep.Path_Of (P)));

                     when Prep.Environment_Variable_Present        =>
                        Emit_Str (Level + 2, "variable", (Prep.Environment_Presence_Name_Of (P)));

                     when Prep.Environment_Variable_Equals         =>
                        Emit_Str (Level + 2, "variable", (Prep.Environment_Equals_Name_Of (P)));
                        Emit_Str (Level + 2, "value", (Prep.Environment_Equals_Value_Of (P)));

                     when Prep.Custom_Predicate                    =>
                        --  Omitted when unnamed, like the other optional texts
                        if not Is_Empty ((Prep.Predicate_Name_Of (P))) then
                           Emit_Str (Level + 2, "predicate", (Prep.Predicate_Name_Of (P)));
                        end if;
                  end case;
                  if not Is_Empty ((Prep.Failure_Message_Of (P))) then
                     Emit_Str (Level + 2, "message", (Prep.Failure_Message_Of (P)));
                  end if;
                  Emit_Close (Level + 1, "}");
               end;
            end loop;
            Emit_Close (Level, "]");
         end if;

         --  Per-command overrides of the application-wide parser settings
         --  (ADR-0033 §3, §7).
         if C.Unknown_Mode_Override then
            Emit_Str (Level, "x-aclida-unknown-params", Unknown_Params_Image (C.Unknown_Mode));
         end if;
         if C.Collected_Warning_Override then
            Emit_Bool (Level, "x-aclida-collected-argument-warning", C.Collected_Warning);
         end if;

         --  Documentation facts declared on THIS node (ADR-0035)
         Emit_Command_Doc_Facts (Id, Level);

         --  x-aclida-constraints[] — the constraints declared on THIS node,
         --  registration order, omitted-when-empty (ADR-0033 §9, ADR-0034)
         --  @relation(REQ-IRJSON-021)
         if (for some E of Walk_Input.Constraints => Owns_Constraint (Id, E)) then
            Emit_Open (Level, "x-aclida-constraints", "[");
            for E of Walk_Input.Constraints loop
               if Owns_Constraint (Id, E) then
                  Open_Node_Line (Level + 1);
                  Emit_Constraint (Level + 2, E.Rule);
                  if E.Inheritable then
                     Emit_Bool (Level + 2, "recursive", True);
                  end if;
                  Emit_Close (Level + 1, "}");
               end if;
            end loop;
            Emit_Close (Level, "]");
         end if;

         --  Close this node's object (the caller opened it inline).
         Emit_Close (Level - 1, "}");
      end Emit_Command;

      ---------------------------------------------------------------------------
      --  Info Object (REQ-IRJSON-002, REQ-IRJSON-011, REQ-IRJSON-020)
      ---------------------------------------------------------------------------

      procedure Emit_Info (Root_C : Cmd.Command) is
      begin
         Emit_Open (1, "info", "{");
         Emit_Str (2, "title", (Cmd.Get_Name (Root_C)));
         if not Is_Empty ((Cmd.Get_Description (Root_C))) then
            Emit_Str (2, "summary", (Cmd.Get_Description (Root_C)));
         end if;
         --  Base description: the root's long description (ADR-0035)
         --  @relation(REQ-IRJSON-022)
         if Cmd.Has_Long_Description (Root_C) then
            Emit_Str (2, "description", (Cmd.Get_Long_Description (Root_C)));
         end if;
         --  Required by OpenCLI: always emitted, "" when undeclared.
         Emit_Str (2, "version", Text_Of (Walk_Input.App_Version));
         Emit_Info_Doc_Facts;
         if not Is_Empty (Text_Of (Walk_Input.Env_Prefix)) then
            Emit_Str (2, "x-aclida-env-prefix", Text_Of (Walk_Input.Env_Prefix));
         end if;

         --  Root-only authors facet (REQ-IRJSON-011), registration order,
         --  omitted when the feed is empty.
         if Walk_Input.Authors_Count > 0 then
            Emit_Open (2, "x-aclida-authors", "[");
            for I in 1 .. Walk_Input.Authors_Count loop
               Emit_Element (3, Text_Of (Walk_Input.Authors (I)));
            end loop;
            Emit_Close (2, "]");
         end if;

         --  Application-wide settings (ADR-0033 §7)  @relation(REQ-IRJSON-020)
         if not Is_Empty (Text_Of (Walk_Input.Epilogue)) then
            Emit_Str (2, "x-aclida-epilogue", Text_Of (Walk_Input.Epilogue));
         end if;
         Emit_Str (2, "x-aclida-unknown-params", Unknown_Params_Image (Walk_Input.Unknown_Mode));
         Emit_Bool (2, "x-aclida-collected-argument-warning", Walk_Input.Collected_Warning);
         Emit_Image
           (2,
            "x-aclida-conflict-strategy",
            Kebab_Image (Aclida.CLI.Command.Options.Conflict_Strategy'Image (Walk_Input.Conflict)));
         Emit_Image (2, "x-aclida-variadic-terminator", Variadic_Terminator);

         --  The value-source precedence chain, highest first: the fixed order
         --  of Aclida.CLI.Value_Source (Unset excluded), in kebab-case.
         --  @relation(REQ-IRJSON-020)
         Emit_Open (2, "x-aclida-value-source-precedence", "[");
         for Source in Aclida.CLI.Value_Source.CLI .. Aclida.CLI.Value_Source.Default loop
            Emit_Element (3, (Kebab_Image (Aclida.CLI.Value_Source.Value_Source'Image (Source))));
         end loop;
         Emit_Close (2, "]");

         if not Value_Provider_Feed_Vectors.Is_Empty (Walk_Input.Value_Providers) then
            Emit_Open (2, "x-aclida-value-providers", "[");
            for P of Walk_Input.Value_Providers loop
               Emit_Element (3, Value_Name_Of (P.Provider));
            end loop;
            Emit_Close (2, "]");
         end if;

         --  Shortcut providers in chain order; a static provider lists its
         --  entries (ADR-0033 §10.8).
         if Walk_Input.Shortcuts_Enabled then
            Emit_Open (2, "x-aclida-shortcuts", "{");
            Emit_Open (3, "providers", "[");
            for S of Walk_Input.Shortcuts loop
               Open_Node_Line (4);
               Emit_Str (5, "name", Shortcut_Name_Of (S.Provider));
               if S.Provider.all in Shr.Static_Shortcut_Provider'Class then
                  declare
                     Listed : constant Shr.Entries := Shortcut_List_Of (S.Provider);
                  begin
                     Emit_Open (5, "entries", "[");
                     for I in 1 .. Shr.Length (Listed) loop
                        declare
                           Expansion : constant Shr.Token_Vector := Shr.Expansion (Listed, I);
                        begin
                           Open_Node_Line (6);
                           Emit_Str (7, "alias", (Shr.Token (Listed, I)));
                           Emit_Open (7, "expansion", "[");
                           for K in 1 .. Shr.Length (Expansion) loop
                              Emit_Element (8, (Shr.Element (Expansion, K)));
                           end loop;
                           Emit_Close (7, "]");
                           Emit_Close (6, "}");
                        end;
                     end loop;
                     Emit_Close (5, "]");
                  end;
               end if;
               Emit_Close (4, "}");
            end loop;
            Emit_Close (3, "]");
            Emit_Close (2, "}");
         end if;

         --  Registered hooks in execution order: priority ascending, global
         --  before per-command at equal priority, then registration order
         --  (the order Aclida.CLI.Hooks keeps; ADR-0033 §10.7).  A global hook
         --  carries "global": true; a per-command hook its "command" path,
         --  omitted for the root (an argument-reference path).
         if not Hook_Feed_Vectors.Is_Empty (Walk_Input.Hooks) then
            Emit_Open (2, "x-aclida-hooks", "[");
            for H of Walk_Input.Hooks loop
               Open_Node_Line (3);
               Emit_Image (4, "point", Kebab_Image (Aclida.CLI.Hooks.Hook_Point_Name'Image (H.Point)));
               Emit_Num (4, "priority", H.Priority);
               --  A per-command hook carries its path: its owner is in the walked
               --  tree (Add_Dump_Hook checks it, llr_21.28; the hooks of the
               --  registry-built request come from the dumped root, llr_21.29).
               if H.Command_Id = Cmd.No_Command then
                  Emit_Bool (4, "global", True);
               else
                  declare
                     Path : constant Aclida.UTF_8.UTF_8_String := Command_Path (Cmd.Command_Id (H.Command_Id));
                  begin
                     if Octets (Path) > 0 then
                        Emit_Str (4, "command", Path);
                     end if;
                  end;
               end if;
               Emit_Close (3, "}");
            end loop;
            Emit_Close (2, "]");
         end if;
         Emit_Close (1, "}");
      end Emit_Info;
      --  @relation(REQ-IRJSON-001) @relation(REQ-IRJSON-002) @relation(REQ-IRJSON-003)
      --  @relation(REQ-IRJSON-004) @relation(REQ-IRJSON-005) @relation(REQ-IRJSON-006)
      --  @relation(REQ-IRJSON-007) @relation(REQ-IRJSON-008) @relation(REQ-IRJSON-009)
      --  @relation(REQ-IRJSON-010)
      function Emit_Document (Input : Dump_Input) return Aclida.UTF_8.UTF_8_String is
      begin
         Walk_Input := Input;
         Doc_Buffer := Aclida.UTF_8_Storage.To_Stored ("");
         Current_First := False;

         App_T ("{");
         Current_First := True;

         --  Envelope: opencli / schema under their pinned marker constants.
         Emit_Image (1, "opencli", Opencli_Version_Marker);
         Emit_Image (1, "schema", Schema_Version_Marker);

         --  info identity block and application-wide settings taken from the
         --  root at dump time; nothing fabricated (REQ-IRJSON-002).
         Emit_Info (Cmd.Get_Command (Walk_Input.Registry.Constant_Reference, Walk_Input.Root_Id));

         --  Parsing conventions (OpenCLI base object, fixed in Aclida): short
         --  options group (-vf), a value follows its option as the next word,
         --  or attached with '=' (--output=file, -o=value).
         --  @relation(REQ-IRJSON-002)
         Emit_Open (1, "conventions", "{");
         Emit_Bool (2, "groupOptions", True);
         Emit_Image (2, "optionSeparator", " ");
         Emit_Image (2, "x-aclida-attached-separator", "=");
         Emit_Close (1, "}");

         --  command node: Is_Root encoded by position (REQ-IRJSON-002).
         Emit_Open (1, "command", "{");
         Emit_Command (Walk_Input.Root_Id, 2, 1);

         --  Envelope close, then exactly one trailing newline.
         Emit_Close (0, "}");
         App_Newline;

         return Aclida.UTF_8_Storage.Value (Doc_Buffer);
      end Emit_Document;
   begin
      Document := (Text => Aclida.UTF_8_Storage.To_Stored (Emit_Document (Input)));
      if Provider_Raised then
         Document := (Text => Aclida.UTF_8_Storage.To_Stored (""));
         Outcome := CO.Raised_Outcome (Text_Of (Provider_Exc_Name), Text_Of (Provider_Exc_Message));
      else
         Outcome := CO.Success;
      end if;
   end Serialize_To_JSON;

   --  Registry-only convenience overload (thin wrapper; no feed, no
   --  identity strings, no exclusions; no provider, so the outcome is Ok).
   --  @relation(REQ-IRJSON-001)
   procedure Serialize_To_JSON
     (Registry : Cmd.Command_Registry; Root_Id : Cmd.Command_Id; Document : out Dump_Document; Outcome : out CO.Outcome)
   is
   begin
      Serialize_To_JSON (Make_Dump_Input (Registry => Registry, Root_Id => Root_Id), Document, Outcome);
   end Serialize_To_JSON;

   function Value (Document : Dump_Document) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Document.Text));

end Aclida.CLI.Command.Serialization;
