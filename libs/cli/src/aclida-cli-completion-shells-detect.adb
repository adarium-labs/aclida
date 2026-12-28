-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells.Detect - Automatic Shell Detection (Body)
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--  Requirements Implementation:
--    @relation(FUNC-SHELL-016)
--    @relation(FUNC-SHELL-001)
--    @relation(FUNC-SHELL-009)

with Aclida.CLI.Completion.Shells.Builtins;
with Aclida.CLI.Completion.Shells.Ascii_Text;
with Aclida.Containers.String_Vectors;
with SPARK.Containers.Formal.Unbounded_Vectors;
with Aclida.CLI.Env_Text;
with Aclida.OS_Ingress;
with Aclida.CLI.Ingress;

package body Aclida.CLI.Completion.Shells.Detect
  with SPARK_Mode => Off
is

   package Ascii_Text renames Aclida.CLI.Completion.Shells.Ascii_Text;
   package Backend renames Aclida.CLI.Completion.Shells.Backend;
   package Builtins renames Aclida.CLI.Completion.Shells.Builtins;
   package Registry renames Aclida.CLI.Completion.Shells.Registry;

   use Backend;
   use type Registry.Shell_Backend_Registry_Access;
   use type Aclida.CLI.Env_Text.Env_Class;

   --  Executable-suffix ending stripped before $SHELL suffix matching.
   EXE_SUFFIX : constant String := ".exe";

   --  The octets of one binding component: none or one element of a raw-octet vector (an empty vector is the empty
   --  text).
   function Octets_Of (Item : Aclida.CLI.Native_Vectors.Vector) return String is
   begin
      if Aclida.CLI.Native_Vectors.Length (Item) = 0 then
         return "";
      end if;
      return Aclida.CLI.Native_Vectors.Element (Item, 1);
   end Octets_Of;

   function Vector_Of (Octets : String) return Aclida.CLI.Native_Vectors.Vector is
      Result : Aclida.CLI.Native_Vectors.Vector := Aclida.CLI.Native_Vectors.Empty_Vector;
   begin
      if Octets'Length > 0 then
         Aclida.CLI.Native_Vectors.Append (Result, Octets);
      end if;
      return Result;
   end Vector_Of;

   function Make_Env_Binding (Name : Aclida.UTF_8.UTF_8_String; Value : String) return Env_Binding
   is (Name => Aclida.UTF_8_Storage.To_Stored (Name), Value => Vector_Of (Value));

   function Name_Of (Binding : Env_Binding) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Binding.Name));

   function Value_Of (Binding : Env_Binding) return String
   is (Octets_Of (Binding.Value));

   function Status_Of (Detection : Shell_Detection) return Detection_Status
   is (Detection.Status);

   function Backend_Of
     (Detection : Shell_Detection) return Aclida.CLI.Completion.Shells.Backend.Nullable_Shell_Backend_Access
   is (Detection.Backend);

   function Version_Of (Detection : Shell_Detection) return String
   is (Octets_Of (Detection.Version));

   function Shell_Name_Of (Detection : Shell_Detection) return String
   is (Octets_Of (Detection.Shell_Name));

   --  True when Text ends with Suffix.
   function Ends_With (Text : String; Suffix : String) return Boolean
   is (Text'Length >= Suffix'Length and then Text (Text'Last - Suffix'Length + 1 .. Text'Last) = Suffix);

   --  A wrapper is required because access-to-class-wide types lack a
   --  visible "=" for generic element matching (the registry's
   --  Shell_Backend_Handle rationale); null is never stored.
   type Backend_Handle is record
      Ptr : Nullable_Shell_Backend_Access;
   end record;

   package Backend_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => Backend_Handle);

   --  The probe names a live detection collects.
   package Name_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors
       (Index_Type   => Positive,
        Element_Type => Aclida.UTF_8_Storage.Stored_String,
        "="          => Aclida.UTF_8_Storage."=");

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
      Shell_Var_Name : Aclida.UTF_8.UTF_8_String := "SHELL") return Shell_Detection
   is
      --  Observed value of Var among the injected bindings (empty when
      --  absent); the first binding of a name wins.
      function Read (Var : String) return String is
      begin
         for B of Env loop
            if Name_Of (B) = Var then
               return Value_Of (B);
            end if;
         end loop;
         return "";
      end Read;

      --  The first non-empty value among the variables of Names ("" when none is set).
      function First_Value (Names : Shell_Name_Array) return String is
      begin
         for Position in 1 .. Natural (Aclida.Containers.String_Vectors.Length (Names)) loop
            declare
               Value : constant String := Read (Aclida.Containers.String_Vectors.Element (Names, Position));
            begin
               if Value'Length > 0 then
                  return Value;
               end if;
            end;
         end loop;
         return "";
      end First_Value;

      --  Apply the backend's own version gate to a raw identification.
      function Qualified (B : Shell_Backend_Access; Version : String) return Shell_Detection is
         Supported : Boolean;
      begin
         B.Is_Version_Supported (Version, Supported);
         return
           (Status     => (if Supported then Detected else Unsupported_Version),
            Backend    => B,
            Version    => Vector_Of (Version),
            Shell_Name => Aclida.CLI.Native_Vectors.Empty_Vector);
      end Qualified;

      --  File name component of a path, after the last '/' or '\'.
      function Basename_Of (Path : String) return String is
         Last_Separator : Natural := 0;
      begin
         for I in Path'Range loop
            if Path (I) = '/' or else Path (I) = '\' then
               Last_Separator := I;
            end if;
         end loop;

         if Last_Separator = 0 then
            return Path;
         end if;
         return Path (Last_Separator + 1 .. Path'Last);
      end Basename_Of;

      Shell_Var : constant String := Ascii_Text.Trim (Read (Shell_Var_Name));
      Ordered   : Backend_Vectors.Vector;
   begin
      if Registry = null then
         return (Status => Not_Detected, Backend => null, others => <>);
      end if;

      Ordered := Ordered_Backends (Registry);

      --  1: version variables, backends walked in detection order; each
      --  backend may listen to several variables (first non-empty wins).
      for I in 1 .. Natural (Backend_Vectors.Length (Ordered)) loop
         declare
            B       : constant Shell_Backend_Access := Backend_Vectors.Element (Ordered, I).Ptr;
            Version : constant String := First_Value (B.Version_Env_Vars);
         begin
            if Version'Length > 0 then
               return Qualified (B, Version);
            end if;
         end;
      end loop;

      --  2: edition markers identify a backend outright and outrank a stale
      --  $SHELL inherited from the login environment.
      for I in 1 .. Natural (Backend_Vectors.Length (Ordered)) loop
         declare
            B : constant Shell_Backend_Access := Backend_Vectors.Element (Ordered, I).Ptr;
         begin
            if First_Value (B.Edition_Env_Vars)'Length > 0 then
               return Qualified (B, "");
            end if;
         end;
      end loop;

      --  3: $SHELL basename ending, case-insensitive, ".exe" stripped;
      --  suffixes come from each backend, first match in detection order.
      if Shell_Var'Length > 0 then
         declare
            Base     : constant String := Basename_Of (Shell_Var);
            Lower    : constant String := Ascii_Text.Lower (Base);
            Stripped : constant String :=
              (if Lower'Length > EXE_SUFFIX'Length and then Ends_With (Lower, EXE_SUFFIX)
               then Lower (Lower'First .. Lower'Last - EXE_SUFFIX'Length)
               else Lower);
         begin
            for I in 1 .. Natural (Backend_Vectors.Length (Ordered)) loop
               declare
                  B        : constant Shell_Backend_Access := Backend_Vectors.Element (Ordered, I).Ptr;
                  Suffixes : constant Shell_Name_Array := B.Shell_Name_Suffixes;
               begin
                  for Position in 1 .. Natural (Aclida.Containers.String_Vectors.Length (Suffixes)) loop
                     if Ends_With
                          (Stripped, Ascii_Text.Lower (Aclida.Containers.String_Vectors.Element (Suffixes, Position)))
                     then
                        return Qualified (B, "");
                     end if;
                  end loop;
               end;
            end loop;

            return (Status => Unrecognized_Shell, Backend => null, Shell_Name => Vector_Of (Base), others => <>);
         end;
      end if;

      --  4: weak hints (e.g. Windows command processor) as a last resort.
      for I in 1 .. Natural (Backend_Vectors.Length (Ordered)) loop
         declare
            B : constant Shell_Backend_Access := Backend_Vectors.Element (Ordered, I).Ptr;
         begin
            if First_Value (B.Hint_Env_Vars)'Length > 0 then
               return Qualified (B, "");
            end if;
         end;
      end loop;

      --  5: nothing usable in the environment.
      return (Status => Not_Detected, Backend => null, others => <>);
   end Detect_Shell_From_Env;

   ---------------------------------------------------------------------------
   --  Live-environment wrapper
   ---------------------------------------------------------------------------

   function Detect_Shell
     (Registry : Aclida.CLI.Completion.Shells.Registry.Shell_Backend_Registry_Access) return Shell_Detection
   is
      SHELL_VARIABLE : constant Aclida.UTF_8.UTF_8_String := "SHELL";
      Names          : Name_Vectors.Vector;

      --  Collect a probe name once.
      procedure Add_Name (Name : Aclida.UTF_8.UTF_8_String) is
      begin
         for I in 1 .. Natural (Name_Vectors.Length (Names)) loop
            if Aclida.UTF_8_Storage.Value (Name_Vectors.Element (Names, I)) = Name then
               return;
            end if;
         end loop;
         Name_Vectors.Append (Names, Aclida.UTF_8_Storage.To_Stored (Name));
      end Add_Name;

      procedure Add_Names (List : Shell_Name_Array) is
      begin
         for Position in 1 .. Natural (Aclida.Containers.String_Vectors.Length (List)) loop
            Add_Name (Aclida.Containers.String_Vectors.Element (List, Position));
         end loop;
      end Add_Names;

      --  One read of the variable Key, then its octets as received (A5 of U3; one read per lookup); an oversized
      --  value reads as empty (Q-U3-3, A3): the candidate is ignored and the next one is tried.
      function Read_Value (Key : Aclida.UTF_8.UTF_8_String) return String is
         Outcome : Aclida.OS_Ingress.Environment_Results.Result;
      begin
         --  An OS failure of the read (Windows only) is read as "absent": the probe name is ignored like an unset one
         --  (Aclida.CLI.Env_Text.Item_Of, A-U3w-10).
         Aclida.OS_Ingress.Read_Environment (Key, Outcome);
         if Aclida.CLI.Env_Text.Classify_Item (Aclida.CLI.Env_Text.Item_Of (Outcome), Aclida.CLI.Ingress.Argv_Limit)
           = Aclida.CLI.Env_Text.Present
         then
            return Aclida.CLI.Env_Text.Raw_Outcome (Outcome);
         end if;
         return "";
      end Read_Value;
   begin
      if Registry = null then
         return (Status => Not_Detected, Backend => null, others => <>);
      end if;

      Add_Name (SHELL_VARIABLE);
      for I in 1 .. Aclida.CLI.Completion.Shells.Registry.Length (Registry.all) loop
         declare
            B : constant Shell_Backend_Access := Aclida.CLI.Completion.Shells.Registry.Element (Registry.all, I);
         begin
            Add_Names (B.Version_Env_Vars);
            Add_Names (B.Edition_Env_Vars);
            Add_Names (B.Hint_Env_Vars);
         end;
      end loop;

      declare
         Bindings : Env_Binding_Array (1 .. Natural (Name_Vectors.Length (Names)));
      begin
         for I in Bindings'Range loop
            declare
               Name : constant Aclida.UTF_8.UTF_8_String :=
                 Aclida.UTF_8_Storage.Value (Name_Vectors.Element (Names, I));
            begin
               Bindings (I) := Make_Env_Binding (Name, Read_Value (Name));
            end;
         end loop;
         return Detect_Shell_From_Env (Registry, Bindings, SHELL_VARIABLE);
      end;
   end Detect_Shell;

end Aclida.CLI.Completion.Shells.Detect;
