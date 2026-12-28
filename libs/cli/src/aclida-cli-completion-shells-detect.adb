-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells.Detect - Automatic Shell Detection (Body)
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--  Requirements Implementation:
--    @relation(FUNC-SHELL-016)
--    @relation(FUNC-SHELL-001)
--    @relation(FUNC-SHELL-009)

with String_Types; use String_Types;

with Aclida.CLI.Completion.Shells.Builtins;
with Aclida.Containers.String_Vectors;
with SPARK.Containers.Formal.Unbounded_Vectors;
with Aclida.CLI.Env_Text;
with Aclida.OS_Ingress;
with Aclida.UTF_8;
with Aclida.CLI.Ingress;

package body Aclida.CLI.Completion.Shells.Detect
  with SPARK_Mode => Off
is

   package Backend renames Aclida.CLI.Completion.Shells.Backend;
   package Builtins renames Aclida.CLI.Completion.Shells.Builtins;
   package Registry renames Aclida.CLI.Completion.Shells.Registry;

   use Backend;
   use type Registry.Shell_Backend_Registry_Access;

   --  Executable-suffix ending stripped before $SHELL suffix matching.
   Exe_Suffix : constant String_Type := To_String_Type (".exe");

   --  The shell-name lists of a backend as String_Type names, for the
   --  environment probes (a name is an environment variable name, ASCII).
   type Name_Array is array (Positive range <>) of String_Type;

   function As_Names (Names : Shell_Name_Array) return Name_Array is
      Result : Name_Array (1 .. Natural (Aclida.Containers.String_Vectors.Length (Names)));
   begin
      for Position in Result'Range loop
         Result (Position) := To_String_Type (Aclida.Containers.String_Vectors.Element (Names, Position));
      end loop;
      return Result;
   end As_Names;

   --  A wrapper is required because access-to-class-wide types lack a
   --  visible "=" for generic element matching (the registry's
   --  Shell_Backend_Handle rationale); null is never stored.
   type Backend_Handle is record
      Ptr : Nullable_Shell_Backend_Access;
   end record;

   package Backend_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => Backend_Handle);

   package Name_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => String_Type);

   ---------------------------------------------------------------------------
   --  Ordered backend list
   --
   --  The four built-ins first, in their fixed Probe_Priority order
   --  (Zsh, Bash, Fish, PowerShell), then every additional backend in
   --  registration order (llr_20_shell.49).  Built-ins are resolved by
   --  canonical name so the list is stable even when a registry was
   --  populated in a different order.
   ---------------------------------------------------------------------------

   function Is_Builtin (B : Nullable_Shell_Backend_Access) return Boolean is
   begin
      if B = null then
         return False;
      end if;

      for K in Shell_Kind loop
         if B = Builtins.Backend (K) then
            return True;
         end if;
      end loop;

      return False;
   end Is_Builtin;

   function Ordered_Backends
     (Registry : Aclida.CLI.Completion.Shells.Registry.Shell_Backend_Registry_Access) return Backend_Vectors.Vector
   is
      Result : Backend_Vectors.Vector;
   begin
      for K of Probe_Priority loop
         declare
            B : Nullable_Shell_Backend_Access;
         begin
            Aclida.CLI.Completion.Shells.Registry.Find (Registry.all, Kind_Name (K), B);
            if B /= null then
               Backend_Vectors.Append (Result, (Ptr => B));
            end if;
         end;
      end loop;

      for I in 1 .. Aclida.CLI.Completion.Shells.Registry.Length (Registry.all) loop
         declare
            B : constant Nullable_Shell_Backend_Access :=
              Aclida.CLI.Completion.Shells.Registry.Element (Registry.all, I);
         begin
            if not Is_Builtin (B) then
               Backend_Vectors.Append (Result, (Ptr => B));
            end if;
         end;
      end loop;

      return Result;
   end Ordered_Backends;

   ---------------------------------------------------------------------------
   --  Detection Core (pure, bindings-injected)
   ---------------------------------------------------------------------------

   function Detect_Shell_From_Env
     (Registry       : Aclida.CLI.Completion.Shells.Registry.Shell_Backend_Registry_Access;
      Env            : Env_Binding_Array;
      Shell_Var_Name : String_Type := To_String_Type ("SHELL")) return Shell_Detection
   is
      --  Observed value of Var among the injected bindings (empty when
      --  absent); the first binding of a name wins.
      function Read (Var : String_Type) return String_Type is
      begin
         for B of Env loop
            if B.Name = Var then
               return B.Value;
            end if;
         end loop;
         return Empty_String;
      end Read;

      --  Apply the backend's own version gate to a raw identification.
      function Qualified (B : Shell_Backend_Access; Version : String_Type) return Shell_Detection is
         Supported : Boolean;
      begin
         B.Is_Version_Supported (String_Types.To_UTF_8 (Version), Supported);
         if Supported then
            return (Status => Detected, Backend => B, Version => Version, Shell_Name => Empty_String);
         else
            return (Status => Unsupported_Version, Backend => B, Version => Version, Shell_Name => Empty_String);
         end if;
      end Qualified;

      --  File name component of a path, after the last '/' or '\'.
      function Basename_Of (Path : String_Type) return String_Type is
         Len            : constant Natural := Length (Path);
         Last_Separator : Natural := 0;
      begin
         for I in 1 .. Len loop
            declare
               C : constant Character_Type := Element (Path, I);
            begin
               if C = '/' or else C = '\' then
                  Last_Separator := I;
               end if;
            end;
         end loop;

         if Last_Separator = 0 then
            return Path;
         end if;
         return Slice (Path, Last_Separator + 1, Len);
      end Basename_Of;

      Shell_Var : constant String_Type := Read (Shell_Var_Name);
      Ordered   : Backend_Vectors.Vector;
   begin
      if Registry = null then
         return (Status => Not_Detected, Backend => null, Version => Empty_String, Shell_Name => Empty_String);
      end if;

      Ordered := Ordered_Backends (Registry);

      --  1: version variables, backends walked in detection order; each
      --  backend may listen to several variables (first non-empty wins).
      for I in 1 .. Natural (Backend_Vectors.Length (Ordered)) loop
         declare
            B : constant Shell_Backend_Access := Backend_Vectors.Element (Ordered, I).Ptr;
         begin
            for V of As_Names (B.Version_Env_Vars) loop
               if Length (Read (V)) > 0 then
                  return Qualified (B, Read (V));
               end if;
            end loop;
         end;
      end loop;

      --  2: edition markers identify a backend outright and outrank a stale
      --  $SHELL inherited from the login environment.
      for I in 1 .. Natural (Backend_Vectors.Length (Ordered)) loop
         declare
            B : constant Shell_Backend_Access := Backend_Vectors.Element (Ordered, I).Ptr;
         begin
            for V of As_Names (B.Edition_Env_Vars) loop
               if Length (Read (V)) > 0 then
                  return Qualified (B, Empty_String);
               end if;
            end loop;
         end;
      end loop;

      --  3: $SHELL basename ending, case-insensitive, ".exe" stripped;
      --  suffixes come from each backend, first match in detection order.
      if Length (Trim (Shell_Var)) > 0 then
         declare
            Base     : constant String_Type := Basename_Of (Trim (Shell_Var));
            Lower    : constant String_Type := Simple_To_Lower (Base);
            Stripped : constant String_Type :=
              (if Length (Lower) > Length (Exe_Suffix) and then Ends_With (Lower, Exe_Suffix)
               then Slice (Lower, 1, Length (Lower) - Length (Exe_Suffix))
               else Lower);
         begin
            for I in 1 .. Natural (Backend_Vectors.Length (Ordered)) loop
               declare
                  B : constant Shell_Backend_Access := Backend_Vectors.Element (Ordered, I).Ptr;
               begin
                  for S of As_Names (B.Shell_Name_Suffixes) loop
                     if Ends_With (Stripped, Simple_To_Lower (S)) then
                        return Qualified (B, Empty_String);
                     end if;
                  end loop;
               end;
            end loop;

            return (Status => Unrecognized_Shell, Backend => null, Version => Empty_String, Shell_Name => Base);
         end;
      end if;

      --  4: weak hints (e.g. Windows command processor) as a last resort.
      for I in 1 .. Natural (Backend_Vectors.Length (Ordered)) loop
         declare
            B : constant Shell_Backend_Access := Backend_Vectors.Element (Ordered, I).Ptr;
         begin
            for V of As_Names (B.Hint_Env_Vars) loop
               if Length (Read (V)) > 0 then
                  return Qualified (B, Empty_String);
               end if;
            end loop;
         end;
      end loop;

      --  5: nothing usable in the environment.
      return (Status => Not_Detected, Backend => null, Version => Empty_String, Shell_Name => Empty_String);
   end Detect_Shell_From_Env;

   ---------------------------------------------------------------------------
   --  Live-environment wrapper
   ---------------------------------------------------------------------------

   function Detect_Shell
     (Registry : Aclida.CLI.Completion.Shells.Registry.Shell_Backend_Registry_Access) return Shell_Detection
   is
      Shell_Var_Name : constant String_Type := To_String_Type ("SHELL");
      Names          : Name_Vectors.Vector;

      --  Collect a probe name once.
      procedure Add_Name (Name : String_Type) is
      begin
         for I in 1 .. Natural (Name_Vectors.Length (Names)) loop
            if Name_Vectors.Element (Names, I) = Name then
               return;
            end if;
         end loop;
         Name_Vectors.Append (Names, Name);
      end Add_Name;

      --  Read one environment variable through the project-standard
      --  anystrings bridge; empty means "unset".
      --  One read of the variable Key, then its text (one read per lookup).
      function Read_Value (Key : String) return Aclida.UTF_8.UTF_8_String is
         Outcome : Aclida.OS_Ingress.Environment_Results.Result;
      begin
         --  An OS failure of the read (Windows only) is read as "absent": the probe name is ignored like an unset one
         --  (Aclida.CLI.Env_Text.Value_Outcome, A-U3w-10).
         Aclida.OS_Ingress.Read_Environment (Key, Outcome);
         return Aclida.CLI.Env_Text.Value_Outcome (Outcome, Aclida.CLI.Ingress.Argv_Limit);
      end Read_Value;

      --  An oversized value reads as empty (Q-U3-3, A3): the candidate is ignored and the
      --  next one is tried.
      function Read (Name : String_Type) return String_Type is
      begin
         return To_String_Type (Read_Value (String_Types.To_UTF_8 (Name)));
      end Read;
   begin
      if Registry = null then
         return (Status => Not_Detected, Backend => null, Version => Empty_String, Shell_Name => Empty_String);
      end if;

      Add_Name (Shell_Var_Name);
      for I in 1 .. Aclida.CLI.Completion.Shells.Registry.Length (Registry.all) loop
         declare
            B : constant Shell_Backend_Access := Aclida.CLI.Completion.Shells.Registry.Element (Registry.all, I);
         begin
            for V of As_Names (B.Version_Env_Vars) loop
               Add_Name (V);
            end loop;
            for V of As_Names (B.Edition_Env_Vars) loop
               Add_Name (V);
            end loop;
            for V of As_Names (B.Hint_Env_Vars) loop
               Add_Name (V);
            end loop;
         end;
      end loop;

      declare
         Bindings : Env_Binding_Array (1 .. Natural (Name_Vectors.Length (Names)));
      begin
         for I in 1 .. Natural (Name_Vectors.Length (Names)) loop
            Bindings (I) := (Name => Name_Vectors.Element (Names, I), Value => Read (Name_Vectors.Element (Names, I)));
         end loop;
         return Detect_Shell_From_Env (Registry, Bindings, Shell_Var_Name);
      end;
   end Detect_Shell;

end Aclida.CLI.Completion.Shells.Detect;
