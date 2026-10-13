-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells.Registry - Per-Root Shell Backend Registry (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--  Requirements Implementation:
--    @relation(FUNC-SHELL-009)

with Aclida.CLI.I18n.Call_Sites;
with String_Types; use String_Types;

package body Aclida.CLI.Completion.Shells.Registry is

   overriding
   function "=" (Left, Right : Shell_Backend_Handle) return Boolean is
   begin
      --  Structural-coverage exemption.  The formal vector requires a visible
      --  "=" over its element type, but no public registry operation compares
      --  two handles (Append / Length / Element never invoke it), so this body
      --  cannot be reached through the API and no test can exercise it.
      pragma
        Annotate
          (Xcov,
           Exempt_On,
           "private shell-backend handle equality: required by the SPARK formal "
             & "vector's element-equality contract, but no public operation compares "
             & "handles");
      return Left.Ptr = Right.Ptr;
      pragma Annotate (Xcov, Exempt_Off);
   end "=";

   package Args renames Aclida.CLI.Arguments;
   package Info_Vectors renames Aclida.CLI.Arguments.Enumeration_Value_Info_Vectors;
   package Value_Vectors renames Aclida.CLI.Arguments.String_Type_Vectors;
   package Detail_Vectors renames Aclida.CLI.Arguments.Allowed_Value_Detail_Vectors;
   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

   ---------------------------------------------------------------------------
   --  Registry-aware selector argument
   --
   --  The argument stores only a non-owning handle to the registry; every
   --  query reads the live registry, so a backend registered before the
   --  first Run appears in the listing, the accepted values, the IR
   --  acceptedValues and the rejection message with no extra work
   --  (llr_20_shell.46, .47).  Rejection is non-raising (A68): the parser
   --  consults Rejection_Message and never Add_Value_From_String for a
   --  value it rejects, and the conversion itself is total.
   ---------------------------------------------------------------------------

   type Shell_Selector_Argument is new Args.Argument with record
      Registry_Handle : Shell_Backend_Registry_Access;
   end record;

   type Shell_Selector_Argument_Access is access all Shell_Selector_Argument;

   overriding
   function Rejection_Message (Argument_Instance : Shell_Selector_Argument; Value : String_Type) return String_Type;

   overriding
   procedure Add_Value_From_String (Arg : in out Shell_Selector_Argument; Value : String_Type);

   overriding
   function Get_Allowed_Values_Description (Arg : Shell_Selector_Argument) return String_Type;

   overriding
   function Get_Allowed_Values_Detailed (Arg : Shell_Selector_Argument) return Args.Allowed_Value_Details;

   overriding
   function Get_Completion_Values (Arg : Shell_Selector_Argument) return Value_Vectors.Vector;

   overriding
   function Get_Accepted_Values (Arg : Shell_Selector_Argument) return Value_Vectors.Vector;

   overriding
   function Get_Type_Info (Arg : Shell_Selector_Argument) return Args.Type_Info;

   ---------------------------------------------------------------------------
   --  Listing helpers
   ---------------------------------------------------------------------------

   --  The comma-separated registered listing, "name/alias1/alias2, ...".
   --  With Quoted, every name and alias is wrapped in single quotes, exactly
   --  as the enumeration diagnostics do (FUNC-DIAG-010), so the rejection
   --  message is byte-identical to the catalog channel (A68).
   function Allowed_Description (Arg : Shell_Selector_Argument; Quoted : Boolean) return String_Type is
      function Q (S : String_Type) return String_Type
      is (if Quoted then To_String_Type ("'") & S & To_String_Type ("'") else S);

      Result : String_Type := Empty_String;
      First  : Boolean := True;
   begin
      for I in 1 .. Length (Arg.Registry_Handle.all) loop
         declare
            B : constant Shell_Backend_Access := Element (Arg.Registry_Handle.all, I);
         begin
            if not First then
               Result := Result & To_String_Type (", ");
            end if;
            Result := Result & Q (B.Name);
            for Alias of B.Aliases loop
               Result := Result & To_String_Type ("/") & Q (Alias);
            end loop;
            First := False;
         end;
      end loop;
      return Result;
   end Allowed_Description;

   ---------------------------------------------------------------------------
   --  Registry storage
   ---------------------------------------------------------------------------

   procedure Register
     (Registry : in out Shell_Backend_Registry; Backend : Shell_Backend_Access; Result : out Result_Type)
   with SPARK_Mode => On
   is
      Candidate_Name    : constant String_Type := Backend.Name;
      Candidate_Aliases : constant Shell_Name_Array := Backend.Aliases;
   begin
      --  Fail-fast, case-insensitive collision walk over canonical names and
      --  aliases in one namespace (llr_20_shell.43); the registry is left
      --  unchanged and the failure names the colliding value.
      for I in 1 .. Length (Registry) loop
         declare
            Existing : constant Shell_Backend_Access := Element (Registry, I);
         begin
            if Existing.Matches_Name (Candidate_Name) then
               Result :=
                 Registry_Results.Failure
                   (Aclida.Errors.Make_Error
                      (To_String_Type ("shell backend name '")
                       & To_Lower (Candidate_Name)
                       & To_String_Type ("' is already registered")));
               return;
            end if;

            for Alias of Candidate_Aliases loop
               if Existing.Matches_Name (Alias) then
                  Result :=
                    Registry_Results.Failure
                      (Aclida.Errors.Make_Error
                         (To_String_Type ("shell backend name '")
                          & To_Lower (Alias)
                          & To_String_Type ("' is already registered")));
                  return;
               end if;
            end loop;
         end;
      end loop;

      Shell_Backend_Vectors.Append (Registry.Backends, (Ptr => Backend));
      Result := Registry_Results.Success (True);
   end Register;

   ---------------------------------------------------------------------------
   --  Lookup and listing
   ---------------------------------------------------------------------------

   function Find (Registry : Shell_Backend_Registry; Name : String_Type) return Nullable_Shell_Backend_Access
   with SPARK_Mode => On
   is
   begin
      for I in 1 .. Length (Registry) loop
         declare
            B : constant Shell_Backend_Access := Element (Registry, I);
         begin
            if B.Matches_Name (Name) then
               return B;
            end if;
         end;
      end loop;
      return null;
   end Find;

   function Length (Registry : Shell_Backend_Registry) return Natural with SPARK_Mode => On is
   begin
      return Natural (Shell_Backend_Vectors.Length (Registry.Backends));
   end Length;

   function Element (Registry : Shell_Backend_Registry; Index : Positive) return Shell_Backend_Access
   with SPARK_Mode => On
   is
   begin
      return Shell_Backend_Vectors.Element (Registry.Backends, Index).Ptr;
   end Element;

   ---------------------------------------------------------------------------
   --  Selector
   ---------------------------------------------------------------------------

   function Create_Selector
     (Registry    : not null Shell_Backend_Registry_Access;
      Name        : String_Type;
      Description : String_Type;
      Arity_In    : Aclida.CLI.Arity.Arity) return Args.Argument_Access
   is
      Result : constant Shell_Selector_Argument_Access := new Shell_Selector_Argument;
   begin
      Args.Set_Name (Result.all, Name);
      Args.Set_Description (Result.all, Description);
      Args.Set_Arity (Result.all, Arity_In);
      Result.Registry_Handle := Registry;
      return Args.Argument_Access (Result);
   end Create_Selector;

   overriding
   function Rejection_Message (Argument_Instance : Shell_Selector_Argument; Value : String_Type) return String_Type is
   begin
      if Find (Argument_Instance.Registry_Handle.all, Value) /= null then
         return Empty_String;
      end if;

      return
        I18n_Calls.Tr_Template
          (Msgid   => "value '{0}' is not one of the allowed values: {1}",
           Ctxt    => "error",
           Params  => [1 => Value, 2 => Allowed_Description (Argument_Instance, Quoted => True)],
           Default =>
             To_String_Type ("value '")
             & Value
             & To_String_Type ("' is not one of the allowed values: ")
             & Allowed_Description (Argument_Instance, Quoted => True));
   end Rejection_Message;

   overriding
   procedure Add_Value_From_String (Arg : in out Shell_Selector_Argument; Value : String_Type) is
   begin
      --  Total conversion (A68): store an accepted value, ignore a rejected
      --  one; the parser has already emitted the diagnostic.
      if Find (Arg.Registry_Handle.all, Value) /= null then
         Args.Add_Value_From_String (Args.Argument (Arg), Value);
      end if;
   end Add_Value_From_String;

   overriding
   function Get_Allowed_Values_Description (Arg : Shell_Selector_Argument) return String_Type is
   begin
      return Allowed_Description (Arg, Quoted => False);
   end Get_Allowed_Values_Description;

   overriding
   function Get_Allowed_Values_Detailed (Arg : Shell_Selector_Argument) return Args.Allowed_Value_Details is
      Details : Args.Allowed_Value_Details := Detail_Vectors.Empty_Vector;
      Any     : Boolean := False;
   begin
      for I in 1 .. Length (Arg.Registry_Handle.all) loop
         if Length (Element (Arg.Registry_Handle.all, I).Description) > 0 then
            Any := True;
         end if;
      end loop;

      if not Any then
         return Details;
      end if;

      for I in 1 .. Length (Arg.Registry_Handle.all) loop
         declare
            B : constant Shell_Backend_Access := Element (Arg.Registry_Handle.all, I);
         begin
            Detail_Vectors.Append (Details, (Label => B.Name, Description => B.Description));
         end;
      end loop;
      return Details;
   end Get_Allowed_Values_Detailed;

   overriding
   function Get_Completion_Values (Arg : Shell_Selector_Argument) return Value_Vectors.Vector is
      Values : Value_Vectors.Vector;
   begin
      for I in 1 .. Length (Arg.Registry_Handle.all) loop
         Value_Vectors.Append (Values, Element (Arg.Registry_Handle.all, I).Name);
      end loop;
      return Values;
   end Get_Completion_Values;

   overriding
   function Get_Accepted_Values (Arg : Shell_Selector_Argument) return Value_Vectors.Vector is
      Values : Value_Vectors.Vector := Get_Completion_Values (Arg);
   begin
      for I in 1 .. Length (Arg.Registry_Handle.all) loop
         for Alias of Element (Arg.Registry_Handle.all, I).Aliases loop
            Value_Vectors.Append (Values, Alias);
         end loop;
      end loop;
      return Values;
   end Get_Accepted_Values;

   overriding
   function Get_Type_Info (Arg : Shell_Selector_Argument) return Args.Type_Info is
      Info : Args.Type_Info := (Kind => Args.Kind_Enumeration, Case_Insensitive => True, others => <>);
   begin
      for I in 1 .. Length (Arg.Registry_Handle.all) loop
         declare
            B    : constant Shell_Backend_Access := Element (Arg.Registry_Handle.all, I);
            Item : Args.Enumeration_Value_Info :=
              (Value => B.Name, Image => To_Upper (B.Name), Description => B.Description, others => <>);
         begin
            for Alias of B.Aliases loop
               Value_Vectors.Append (Item.Aliases, Alias);
            end loop;
            Info_Vectors.Append (Info.Values, Item);
         end;
      end loop;
      return Info;
   end Get_Type_Info;

end Aclida.CLI.Completion.Shells.Registry;
