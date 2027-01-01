-------------------------------------------------------------------------------
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Aclida.CLI.Shortcuts - Body
--
--  Static_Shortcut_Provider and File_Shortcut_Provider bodies live in this
--  same package body per the ADR-0020 §1 single-package convention.
--  Mutation semantics: Static.Add replaces an existing entry for the same
--  Token; File.Add / File.Remove snapshot the Cache before mutation,
--  invoke Save, and roll back the Cache to the snapshot on Save failure.
--  No collision is checked here: seeds are checked by
--  Aclida.CLI.Commands.Root_Command.Register_Shortcut_Provider, later additions
--  by Aclida.CLI.Commands.Root_Command.Add_Shortcut.

with Aclida.CLI.Text_Seam;
with Aclida.CLI.I18n.Call_Sites;

package body Aclida.CLI.Shortcuts is

   --  I18N-LOCALIZATION (§4.6.AA, ctxt "error", D4 identity): provider
   --  mutation diagnostics route through the seam (ADR-0027).
   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

   --  Token_Vector

   function Empty_Tokens return Token_Vector is
   begin
      return (Items => Token_Vectors.Empty_Vector);
   end Empty_Tokens;

   function Length (V : Token_Vector) return Natural is
   begin
      return Natural (Token_Vectors.Length (V.Items));
   end Length;

   function Element (V : Token_Vector; I : Positive) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8_Storage.Value (Token_Vectors.Element (V.Items, I));
   end Element;

   procedure Append (V : in out Token_Vector; T : Aclida.UTF_8.UTF_8_String) is
   begin
      Token_Vectors.Append (V.Items, Aclida.UTF_8_Storage.To_Stored (T));
   end Append;

   --  Entries

   function Empty_Entries return Entries is
   begin
      return (Pairs => Entry_Pair_Vectors.Empty_Vector);
   end Empty_Entries;

   function Length (E : Entries) return Natural is
   begin
      return Natural (Entry_Pair_Vectors.Length (E.Pairs));
   end Length;

   function Token (E : Entries; I : Positive) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8_Storage.Value (Entry_Pair_Vectors.Element (E.Pairs, I).Pair_Token);
   end Token;

   function Expansion (E : Entries; I : Positive) return Token_Vector is
   begin
      return (Items => Entry_Pair_Vectors.Element (E.Pairs, I).Pair_Expansion);
   end Expansion;

   procedure Append (E : in out Entries; T : Aclida.UTF_8.UTF_8_String; X : Token_Vector) is
   begin
      Entry_Pair_Vectors.Append
        (E.Pairs, (Pair_Token => Aclida.UTF_8_Storage.To_Stored (T), Pair_Expansion => X.Items));
   end Append;

   --  Lookup_Result

   function Make_Found (Tokens : Token_Vector) return Lookup_Result is
   begin
      return (Status => Found, Found_Tokens => Tokens);
   end Make_Found;

   function Make_Absent return Lookup_Result is
   begin
      return (Status => Absent);
   end Make_Absent;

   function Make_Failed (Error : Aclida.Errors.String_Error) return Lookup_Result is
   begin
      return (Status => Failed, Lookup_Error => Error);
   end Make_Failed;

   function Status (R : Lookup_Result) return Lookup_Status is
   begin
      return R.Status;
   end Status;

   function Is_Found (R : Lookup_Result) return Boolean is
   begin
      return R.Status = Found;
   end Is_Found;

   function Is_Absent (R : Lookup_Result) return Boolean is
   begin
      return R.Status = Absent;
   end Is_Absent;

   function Is_Failed (R : Lookup_Result) return Boolean is
   begin
      return R.Status = Failed;
   end Is_Failed;

   function Tokens (R : Lookup_Result) return Token_Vector is
   begin
      return R.Found_Tokens;
   end Tokens;

   function Error (R : Lookup_Result) return Aclida.Errors.String_Error is
   begin
      return R.Lookup_Error;
   end Error;

   --  Result_Type

   function Make_Success return Result_Type is
   begin
      return (Status => Success);
   end Make_Success;

   function Make_Failure (Error : Aclida.Errors.String_Error) return Result_Type is
   begin
      return (Status => Failure, Mutation_Error => Error);
   end Make_Failure;

   function Is_Success (R : Result_Type) return Boolean is
   begin
      return R.Status = Success;
   end Is_Success;

   function Is_Failure (R : Result_Type) return Boolean is
   begin
      return R.Status = Failure;
   end Is_Failure;

   function Get_Error (R : Result_Type) return Aclida.Errors.String_Error is
   begin
      return R.Mutation_Error;
   end Get_Error;

   --  Shortcut_Provider

   function Shortcut_Count (Self : Shortcut_Provider) return Natural is
   begin
      return Length (List (Shortcut_Provider'Class (Self)));
   end Shortcut_Count;

   function Shortcut_Count (Self : Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String) return Natural is
      Pairs : constant Entries := List (Shortcut_Provider'Class (Self));
   begin
      for I in 1 .. Length (Pairs) loop
         if Aclida.CLI.Shortcuts.Token (Pairs, I) = Token then
            return 1;
         end if;
      end loop;
      return 0;
   end Shortcut_Count;

   --  Static_Shortcut_Provider

   function Make (Name : Aclida.UTF_8.UTF_8_String) return Static_Shortcut_Provider is
   begin
      return P : Static_Shortcut_Provider do
         P.Provider_Name := Aclida.UTF_8_Storage.To_Stored (Name);
      end return;
   end Make;

   overriding
   function Name (Self : Static_Shortcut_Provider) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8_Storage.Value (Self.Provider_Name);
   end Name;

   overriding
   function Lookup (Self : Static_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String) return Lookup_Result is
      Count : constant Natural := Length (Self.Data);
   begin
      for I in 1 .. Count loop
         if Aclida.CLI.Shortcuts.Token (Self.Data, I) = Token then
            return Make_Found (Expansion (Self.Data, I));
         end if;
      end loop;
      return Make_Absent;
   end Lookup;

   overriding
   function List (Self : Static_Shortcut_Provider) return Entries is
   begin
      return Self.Data;
   end List;

   overriding
   function Shortcut_Count (Self : Static_Shortcut_Provider) return Natural is
   begin
      return Length (Self.Data);
   end Shortcut_Count;

   overriding
   function Shortcut_Count (Self : Static_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String) return Natural is
   begin
      for I in 1 .. Length (Self.Data) loop
         if Aclida.CLI.Shortcuts.Token (Self.Data, I) = Token then
            return 1;
         end if;
      end loop;
      return 0;
   end Shortcut_Count;

   overriding
   procedure Add
     (Self      : in out Static_Shortcut_Provider;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : Token_Vector;
      Result    : out Result_Type) is
   begin
      if Token'Length = 0 then
         Result :=
           Make_Failure (Aclida.CLI.Text_Seam.Make_Error (I18n_Calls.Tr ("the shortcut token is empty", "error")));
         return;
      end if;
      if Length (Expansion) = 0 then
         Result :=
           Make_Failure (Aclida.CLI.Text_Seam.Make_Error (I18n_Calls.Tr ("the shortcut expansion is empty", "error")));
         return;
      end if;

      --  Duplicate policy: if Token already registered, delete the
      --  existing entry so the later Expansion wins.  This matches the
      --  user expectation that Add is a set-mapping operation, not
      --  silently duplicating registrations.
      declare
         Count : constant Natural := Length (Self.Data);
      begin
         for I in 1 .. Count loop
            if Aclida.CLI.Shortcuts.Token (Self.Data, I) = Token then
               Entry_Pair_Vectors.Delete (Self.Data.Pairs, I);
               exit;
            end if;
         end loop;
      end;
      Append (Self.Data, Token, Expansion);
      Result := Make_Success;
   end Add;

   overriding
   procedure Remove
     (Self : in out Static_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String; Result : out Result_Type)
   is
      Count : constant Natural := Length (Self.Data);
   begin
      for I in 1 .. Count loop
         if Aclida.CLI.Shortcuts.Token (Self.Data, I) = Token then
            Entry_Pair_Vectors.Delete (Self.Data.Pairs, I);
            Result := Make_Success;
            return;
         end if;
      end loop;
      Result :=
        Make_Failure
          (Aclida.CLI.Text_Seam.Make_Error (I18n_Calls.Tr ("the shortcut token is not registered", "error")));
   end Remove;

   procedure Clear (Self : in out Static_Shortcut_Provider) is
   begin
      Self.Data := Empty_Entries;
   end Clear;

   --  File_Shortcut_Provider

   function Create
     (Path : Aclida.UTF_8.UTF_8_String; Load : Load_Callback; Save : Save_Callback) return File_Shortcut_Provider is
   begin
      return FP : File_Shortcut_Provider do
         FP.File_Path := Aclida.UTF_8_Storage.To_Stored (Path);
         FP.Load := Load;
         FP.Save := Save;
         declare
            Loaded  : Entries;
            Ignored : constant Result_Type := Load (Path, Loaded);
            pragma Unreferenced (Ignored);
         begin
            --  A token that Load supplied more than once keeps its first entry (A-U5e-27), so
            --  the cache holds each token once from here on.  Load returns at most
            --  Max_Shortcut_Entries entries, duplicates included.
            for I in 1 .. Length (Loaded) loop
               declare
                  Loaded_Token : constant Aclida.UTF_8.UTF_8_String := Aclida.CLI.Shortcuts.Token (Loaded, I);
                  Seen         : Boolean := False;
               begin
                  for J in 1 .. Length (FP.Cache) loop
                     if Aclida.CLI.Shortcuts.Token (FP.Cache, J) = Loaded_Token then
                        Seen := True;
                        exit;
                     end if;
                  end loop;
                  if not Seen then
                     Append (FP.Cache, Loaded_Token, Expansion (Loaded, I));
                  end if;
               end;
            end loop;
         end;
      end return;
   end Create;

   overriding
   function Name (Self : File_Shortcut_Provider) return Aclida.UTF_8.UTF_8_String is
   begin
      return "file:" & Aclida.UTF_8_Storage.Value (Self.File_Path);
   end Name;

   overriding
   function Lookup (Self : File_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String) return Lookup_Result is
      Count : constant Natural := Length (Self.Cache);
   begin
      --  The cache holds each token once (Create drops the later duplicates of Load).
      for I in 1 .. Count loop
         if Aclida.CLI.Shortcuts.Token (Self.Cache, I) = Token then
            return Make_Found (Expansion (Self.Cache, I));
         end if;
      end loop;
      return Make_Absent;
   end Lookup;

   overriding
   function List (Self : File_Shortcut_Provider) return Entries is
   begin
      return Self.Cache;
   end List;

   overriding
   function Shortcut_Count (Self : File_Shortcut_Provider) return Natural is
   begin
      return Length (Self.Cache);
   end Shortcut_Count;

   overriding
   function Shortcut_Count (Self : File_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String) return Natural is
   begin
      for I in 1 .. Length (Self.Cache) loop
         if Aclida.CLI.Shortcuts.Token (Self.Cache, I) = Token then
            return 1;
         end if;
      end loop;
      return 0;
   end Shortcut_Count;

   overriding
   procedure Add
     (Self      : in out File_Shortcut_Provider;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : Token_Vector;
      Result    : out Result_Type) is
   begin
      if Token'Length = 0 then
         Result :=
           Make_Failure (Aclida.CLI.Text_Seam.Make_Error (I18n_Calls.Tr ("the shortcut token is empty", "error")));
         return;
      end if;
      if Length (Expansion) = 0 then
         Result :=
           Make_Failure (Aclida.CLI.Text_Seam.Make_Error (I18n_Calls.Tr ("the shortcut expansion is empty", "error")));
         return;
      end if;

      declare
         Snapshot : constant Entries := Self.Cache;
      begin
         --  Duplicate policy mirrors Static.Add.
         declare
            Count : constant Natural := Length (Self.Cache);
         begin
            for I in 1 .. Count loop
               if Aclida.CLI.Shortcuts.Token (Self.Cache, I) = Token then
                  Entry_Pair_Vectors.Delete (Self.Cache.Pairs, I);
                  exit;
               end if;
            end loop;
         end;
         Append (Self.Cache, Token, Expansion);

         declare
            Save_Result : Result_Type;
         begin
            Self.Save.all (Aclida.UTF_8_Storage.Value (Self.File_Path), Self.Cache, Save_Result);
            if Is_Failure (Save_Result) then
               --  Roll back the in-memory mutation so the observable
               --  state remains consistent with the persisted store.
               Self.Cache := Snapshot;
               Result := Save_Result;
            else
               Result := Make_Success;
            end if;
         end;
      end;
   end Add;

   overriding
   procedure Remove (Self : in out File_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String; Result : out Result_Type)
   is
      Snapshot : constant Entries := Self.Cache;
      Found    : Boolean := False;
   begin
      --  The cache holds each token once (Create drops the later duplicates of Load).
      for I in 1 .. Length (Self.Cache) loop
         if Aclida.CLI.Shortcuts.Token (Self.Cache, I) = Token then
            Entry_Pair_Vectors.Delete (Self.Cache.Pairs, I);
            Found := True;
            exit;
         end if;
      end loop;
      if Found then
         declare
            Save_Result : Result_Type;
         begin
            Self.Save.all (Aclida.UTF_8_Storage.Value (Self.File_Path), Self.Cache, Save_Result);
            if Is_Failure (Save_Result) then
               Self.Cache := Snapshot;
               Result := Save_Result;
            else
               Result := Make_Success;
            end if;
         end;
         return;
      end if;
      Result :=
        Make_Failure
          (Aclida.CLI.Text_Seam.Make_Error (I18n_Calls.Tr ("the shortcut token is not registered", "error")));
   end Remove;

end Aclida.CLI.Shortcuts;
