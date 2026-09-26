-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells.Detect - Automatic Shell Detection (Body)
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--  Requirements Implementation:
--    @relation(FUNC-SHELL-016)
--    @relation(FUNC-SHELL-001)
with String_Types.Environment;

package body Aclida.CLI.Completion.Shells.Detect is

   --  Bound on the number of distinct catalog variables collected in
   --  Detect_Shell; generous head-room, silently caps pathological
   --  registrations (drops excess probes rather than raising).
   Max_Probe_Names : constant := 32;

   --  Executable-suffix ending stripped before $SHELL suffix matching.
   Exe_Suffix : constant String_Type := To_String_Type (".exe");

   type Name_Buffer is array (1 .. Max_Probe_Names) of String_Type;

   ---------------------------------------------------------------------------
   --  Detection Core (pure, bindings-injected)
   ---------------------------------------------------------------------------

   function Detect_Shell_From_Env
     (Env            : Env_Binding_Array;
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

      --  Apply the Shells.Minimum_Version gate to a raw identification.
      function Qualified (Kind : Shell_Kind; Version : String_Type) return Shell_Detection is
      begin
         if Is_Version_Supported (Kind, Version) then
            return
              (Status     => Detected,
               Kind       => Kind,
               Version    => Version,
               Shell_Name => Empty_String);
         else
            return
              (Status     => Unsupported_Version,
               Kind       => Kind,
               Version    => Version,
               Shell_Name => Empty_String);
         end if;
      end Qualified;

      --  File name component of a path, after the last '/' or '\'.
      function Basename_Of (Path : String_Type) return String_Type is
         Len            : constant Natural := Length (Path);
         Last_Separator : Natural          := 0;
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
   begin
      --  1: version variables, shells walked in Probe_Priority order; each
      --  shell may listen to several variables (first non-empty wins).
      for K of Probe_Priority loop
         for V of Version_Env_Vars (K) loop
            if Length (Read (V)) > 0 then
               return Qualified (K, Read (V));
            end if;
         end loop;
      end loop;

      --  2: edition markers identify a shell outright and outrank a stale
      --  $SHELL inherited from the login environment.
      for K in Shell_Kind loop
         for V of Edition_Env_Vars (K) loop
            if Length (Read (V)) > 0 then
               return Qualified (K, Empty_String);
            end if;
         end loop;
      end loop;

      --  3: $SHELL basename ending, case-insensitive, ".exe" stripped;
      --  suffixes come from the catalog, first match in enumeration order.
      if Length (Trim (Shell_Var)) > 0 then
         declare
            Base     : constant String_Type := Basename_Of (Trim (Shell_Var));
            Lower    : constant String_Type := To_Lower (Base);
            Stripped : constant String_Type :=
              (if Length (Lower) > Length (Exe_Suffix) and then Ends_With (Lower, Exe_Suffix)
               then Slice (Lower, 1, Length (Lower) - Length (Exe_Suffix))
               else Lower);
         begin
            for K in Shell_Kind loop
               for S of Shell_Name_Suffixes (K) loop
                  if Ends_With (Stripped, To_Lower (S)) then
                     return Qualified (K, Empty_String);
                  end if;
               end loop;
            end loop;

            return
              (Status     => Unrecognized_Shell,
               Kind       => Shell_Kind'First,
               Version    => Empty_String,
               Shell_Name => Base);
         end;
      end if;

      --  4: weak hints (e.g. Windows command processor) as a last resort.
      for K in Shell_Kind loop
         for V of Hint_Env_Vars (K) loop
            if Length (Read (V)) > 0 then
               return Qualified (K, Empty_String);
            end if;
         end loop;
      end loop;

      --  5: nothing usable in the environment.
      return
        (Status     => Not_Detected,
         Kind       => Shell_Kind'First,
         Version    => Empty_String,
         Shell_Name => Empty_String);
   end Detect_Shell_From_Env;

   function Detect_Shell return Shell_Detection is
      Shell_Var_Name : constant String_Type := To_String_Type ("SHELL");
      Names          : Name_Buffer;
      Count          : Natural := 0;

      --  Collect a probe name once (deduplicated, bounded).
      procedure Add_Name (Name : String_Type) is
      begin
         if Count >= Max_Probe_Names then
            return;
         end if;
         for I in 1 .. Count loop
            if Names (I) = Name then
               return;
            end if;
         end loop;
         Count := Count + 1;
         Names (Count) := Name;
      end Add_Name;

      --  Read one environment variable through the project-standard
      --  anystrings bridge; empty means "unset".
      function Read (Name : String_Type) return String_Type is
      begin
         if String_Types.Environment.Env_Exists (Name) then
            return String_Types.Environment.Get_Env (Name);
         end if;
         return Empty_String;
      end Read;
   begin
      Add_Name (Shell_Var_Name);
      for K in Shell_Kind loop
         for V of Version_Env_Vars (K) loop
            Add_Name (V);
         end loop;
         for V of Edition_Env_Vars (K) loop
            Add_Name (V);
         end loop;
         for V of Hint_Env_Vars (K) loop
            Add_Name (V);
         end loop;
      end loop;

      declare
         Bindings : Env_Binding_Array (1 .. Count);
      begin
         for I in 1 .. Count loop
            Bindings (I) := (Name => Names (I), Value => Read (Names (I)));
         end loop;
         return Detect_Shell_From_Env (Bindings, Shell_Var_Name);
      end;
   end Detect_Shell;

end Aclida.CLI.Completion.Shells.Detect;
