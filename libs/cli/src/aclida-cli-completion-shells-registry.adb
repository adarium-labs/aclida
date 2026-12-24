-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells.Registry - Per-Root Shell Backend Registry (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--  Requirements Implementation:
--    @relation(FUNC-SHELL-009)

with Aclida.UTF_8.Substitution;
with Aclida.CLI.Text_Seam;
with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Types;
with Aclida.Containers.String_Vectors;
with String_Types; use String_Types;

package body Aclida.CLI.Completion.Shells.Registry is

   package Args renames Aclida.CLI.Arguments;
   package Info_Vectors renames Aclida.CLI.Arguments.Enumeration_Value_Info_Vectors;
   package Value_Vectors renames Aclida.Containers.String_Vectors;

   --  A backend text (String_Type) as UTF-8: the total path (ADR-0045).
   function Backend_Text (Item : String_Type) return Aclida.UTF_8.UTF_8_String
   is (Aclida.CLI.Text_Seam.Message_Text (String_Types.To_UTF_8 (Item), Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH));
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
   function Rejection_Message
     (Argument_Instance : Shell_Selector_Argument; Value : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

   overriding
   procedure Add_Value_From_String
     (Arg     : in out Shell_Selector_Argument;
      Value   : Aclida.UTF_8.UTF_8_String;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   function Get_Allowed_Values_Description (Arg : Shell_Selector_Argument) return Aclida.UTF_8.UTF_8_String;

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

   --  Working bound of the join helper below: far above any bounded developer
   --  string yet far below Natural'Last.
   Max_Joined_Length : constant := 1_000_000;

   --  Simple case folding of a developer-provided name: one code point to one, so
   --  the length is kept (the contract of Simple_To_Lower).
   function Lowered (Source : String_Type) return String_Type
   with SPARK_Mode => On, Pre => Length (Source) <= Max_Name_Length, Post => Length (Lowered'Result) = Length (Source)
   is
   begin
      return Simple_To_Lower (Source);
   end Lowered;

   --  Concatenation whose result length is stated exactly, so the collision
   --  message is a chain of small linear-arithmetic obligations.
   function Join (Left, Right : String_Type) return String_Type
   is (Left & Right)
   with
     SPARK_Mode => On,
     Pre        => Length (Left) <= Max_Joined_Length and then Length (Right) <= Max_Joined_Length,
     Post       => Length (Join'Result) = Length (Left) + Length (Right);

   --  The "already registered" failure naming a developer-provided value.
   function Collision_Error (Value : String_Type) return Aclida.Errors.String_Error
   with SPARK_Mode => On, Pre => Length (Value) <= Max_Name_Length
   is
      Prefix : constant String_Type := To_String_Type ("shell backend name '");
      Suffix : constant String_Type := To_String_Type ("' is already registered");
   begin
      return Aclida.CLI.Text_Seam.Make_Error (Join (Join (Prefix, Lowered (Value)), Suffix));
   end Collision_Error;

   --  Why a candidate backend is refused, if it is.
   type Rejection_Reason is (Accepted, Registry_Full, Empty_Name, Empty_Alias, Name_Collision);

   --  Read-only admission walk (llr_20_shell.43, .52, .53): Reason is
   --  Registry_Full at the capacity, Empty_Name or
   --  Empty_Alias when Candidate_Name or one of Candidate_Aliases is empty,
   --  Name_Collision when one matches, case-insensitively, a registered
   --  backend (Colliding then holds the first such value), else Accepted.
   procedure Find_Collision
     (Registry          : Shell_Backend_Registry;
      Candidate_Name    : String_Type;
      Candidate_Aliases : Shell_Name_Array;
      Reason            : out Rejection_Reason;
      Colliding         : out String_Type)
   with
     SPARK_Mode => On,
     Pre        =>
       Is_Valid (Registry)
       and then Length (Registry) <= Max_Registered_Backends
       and then Length (Candidate_Name) <= Max_Name_Length
       and then (for all Index in Candidate_Aliases'Range => Length (Candidate_Aliases (Index)) <= Max_Name_Length),
     Post       =>
       Length (Colliding) <= Max_Name_Length
       and then (if Reason = Accepted then Length (Registry) < Max_Registered_Backends)
   is
      Matched : Boolean;
   begin
      Colliding := To_String_Type ("");
      if Length (Registry) >= Max_Registered_Backends then
         Reason := Registry_Full;
         return;
      end if;
      if Length (Candidate_Name) = 0 then
         Reason := Empty_Name;
         return;
      end if;
      for Index in Candidate_Aliases'Range loop
         if Length (Candidate_Aliases (Index)) = 0 then
            Reason := Empty_Alias;
            return;
         end if;
      end loop;

      Reason := Name_Collision;
      for I in 1 .. Length (Registry) loop
         declare
            Existing  : constant Shell_Backend_Access := Element (Registry, I);
            --  Local copies: a formal cannot be the actual of Matches_Name (Extensions_Visible, uxstring).
            Name_Copy : constant String_Type := Candidate_Name;
         begin
            Existing.Matches_Name (Name_Copy, Matched);
            if Matched then
               Colliding := Candidate_Name;
               return;
            end if;

            for Index in Candidate_Aliases'Range loop
               declare
                  Alias_Copy : constant String_Type := Candidate_Aliases (Index);
               begin
                  Existing.Matches_Name (Alias_Copy, Matched);
                  if Matched then
                     Colliding := Alias_Copy;
                     return;
                  end if;
               end;
            end loop;
         end;
      end loop;
      Reason := Accepted;
   end Find_Collision;

   pragma Unevaluated_Use_Of_Old (Allow);

   --  The only mutation of the store: the appended handle is non-null (it is
   --  a Shell_Backend_Access), which is what keeps Is_Valid.
   procedure Append_Handle (Registry : in out Shell_Backend_Registry; Backend : Shell_Backend_Access)
   with
     SPARK_Mode => On,
     Pre        => Is_Valid (Registry) and then Length (Registry) < Max_Registered_Backends,
     Post       => Is_Valid (Registry) and then Length (Registry) = Length (Registry)'Old + 1
   is
   begin
      Shell_Backend_Vectors.Append
        (Registry.Backends, (Ptr => Backend, Slot => Natural (Shell_Backend_Vectors.Length (Registry.Backends)) + 1));
   end Append_Handle;

   --  The failure reported for a refused candidate.
   function Rejection_Error (Reason : Rejection_Reason; Colliding : String_Type) return Aclida.Errors.String_Error
   with SPARK_Mode => On, Pre => Length (Colliding) <= Max_Name_Length
   is
   begin
      case Reason is
         when Registry_Full             =>
            return Aclida.CLI.Text_Seam.Make_Error ("shell backend registry is full");

         when Empty_Name                =>
            return Aclida.CLI.Text_Seam.Make_Error ("shell backend name must not be empty");

         when Empty_Alias               =>
            return Aclida.CLI.Text_Seam.Make_Error ("shell backend alias must not be empty");

         when Name_Collision | Accepted =>
            return Collision_Error (Colliding);
      end case;
   end Rejection_Error;

   procedure Register
     (Registry : in out Shell_Backend_Registry; Backend : Shell_Backend_Access; Result : out Result_Type)
   with SPARK_Mode => On
   is
      Candidate_Name    : constant String_Type := Backend.Name;
      Candidate_Aliases : constant Shell_Name_Array := Backend.Aliases;
      Reason            : Rejection_Reason;
      Colliding         : String_Type;
   begin
      --  Fail-fast: the registry is left unchanged and the failure names the
      --  colliding value (llr_20_shell.43), the full registry (.52), or the
      --  empty name or alias, which would match the empty selector value and
      --  list an empty candidate (.53).
      Find_Collision (Registry, Candidate_Name, Candidate_Aliases, Reason, Colliding);
      --  Built as aggregates: the discriminant is then known to the proof of
      --  the postcondition, which the renamed constructors do not expose.
      if Reason = Accepted then
         Append_Handle (Registry, Backend);
         Result := (Is_Ok => True, Ok_Value => True);
      else
         Result := (Is_Ok => False, Error_Value => Rejection_Error (Reason, Colliding));
      end if;
   end Register;

   ---------------------------------------------------------------------------
   --  Lookup and listing
   ---------------------------------------------------------------------------

   procedure Find (Registry : Shell_Backend_Registry; Name : String_Type; Backend : out Nullable_Shell_Backend_Access)
   with SPARK_Mode => On
   is
      --  A local copy: a formal cannot be the actual of Matches_Name (Extensions_Visible, uxstring).
      Name_Copy : constant String_Type := Name;
      Matched   : Boolean;
   begin
      for I in 1 .. Length (Registry) loop
         declare
            B : constant Shell_Backend_Access := Element (Registry, I);
         begin
            B.Matches_Name (Name_Copy, Matched);
            if Matched then
               Backend := B;
               return;
            end if;
         end;
      end loop;
      Backend := null;
   end Find;

   function Is_Registered (Registry : Shell_Backend_Registry; Name : String_Type) return Boolean is
      Found : Nullable_Shell_Backend_Access;
   begin
      Find (Registry, Name, Found);
      return Found /= null;
   end Is_Registered;

   function Length (Registry : Shell_Backend_Registry) return Natural
   is (Natural (Shell_Backend_Vectors.Length (Registry.Backends)))
   with SPARK_Mode => On;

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
      Name        : Aclida.UTF_8.UTF_8_String;
      Description : Aclida.UTF_8.UTF_8_String;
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
   function Rejection_Message
     (Argument_Instance : Shell_Selector_Argument; Value : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is
      Name : constant String_Type := To_String_Type (Value);
   begin
      if Is_Registered (Argument_Instance.Registry_Handle.all, Name) then
         return "";
      end if;

      return
        To_UTF_8
          (String_Types.To_String_Type
             (I18n_Calls.Tr_Template
                (Msgid   => "value '{0}' is not one of the allowed values: {1}",
                 Ctxt    => "error",
                 Params  =>
                   [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Name)),
                    2 =>
                      I18n_Calls.To_Param
                        (Aclida.CLI.Text_Seam.Message_Text_Of
                           (Allowed_Description (Argument_Instance, Quoted => True)))],
                 Default =>
                   Aclida.CLI.Text_Seam.Message_Text_Of
                     (To_String_Type ("value '")
                      & Name
                      & To_String_Type ("' is not one of the allowed values: ")
                      & Allowed_Description (Argument_Instance, Quoted => True)))));
   end Rejection_Message;

   overriding
   procedure Add_Value_From_String
     (Arg     : in out Shell_Selector_Argument;
      Value   : Aclida.UTF_8.UTF_8_String;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      --  A rejected value leaves Arg unchanged and returns the registry's
      --  rejection (ADR-0041); the source boundary appends it.
      if Is_Registered (Arg.Registry_Handle.all, To_String_Type (Value)) then
         Args.Add_Value_From_String (Args.Argument (Arg), Value, Outcome);
      else
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Rejection_Message (Arg, Value)));
      end if;
   end Add_Value_From_String;

   overriding
   function Get_Allowed_Values_Description (Arg : Shell_Selector_Argument) return Aclida.UTF_8.UTF_8_String is
   begin
      return To_UTF_8 (Allowed_Description (Arg, Quoted => False));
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
            Detail_Vectors.Append
              (Details,
               Args.Make_Allowed_Value_Detail
                 (Label       =>
                    Aclida.CLI.Text_Seam.Message_Text
                      (String_Types.To_UTF_8 (B.Name), Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH),
                  Description =>
                    Aclida.CLI.Text_Seam.Message_Text
                      (String_Types.To_UTF_8 (B.Description), Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH)));
         end;
      end loop;
      return Details;
   end Get_Allowed_Values_Detailed;

   overriding
   function Get_Completion_Values (Arg : Shell_Selector_Argument) return Value_Vectors.Vector is
      Values : Args.Text_Lists.List := Args.Text_Lists.Empty_List;
   begin
      for I in 1 .. Length (Arg.Registry_Handle.all) loop
         Args.Text_Lists.Append (Values, Backend_Text (Element (Arg.Registry_Handle.all, I).Name));
      end loop;
      return Args.Text_Lists.To_Vector (Values);
   end Get_Completion_Values;

   overriding
   function Get_Accepted_Values (Arg : Shell_Selector_Argument) return Value_Vectors.Vector is
      Values : Args.Text_Lists.List := Args.Text_Lists.Empty_List;
   begin
      for I in 1 .. Length (Arg.Registry_Handle.all) loop
         Args.Text_Lists.Append (Values, Backend_Text (Element (Arg.Registry_Handle.all, I).Name));
      end loop;
      for I in 1 .. Length (Arg.Registry_Handle.all) loop
         for Alias of Element (Arg.Registry_Handle.all, I).Aliases loop
            Args.Text_Lists.Append (Values, Backend_Text (Alias));
         end loop;
      end loop;
      return Args.Text_Lists.To_Vector (Values);
   end Get_Accepted_Values;

   overriding
   function Get_Type_Info (Arg : Shell_Selector_Argument) return Args.Type_Info is
      Info : Args.Type_Info := (Kind => Args.Kind_Enumeration, Case_Insensitive => True, others => <>);
   begin
      for I in 1 .. Length (Arg.Registry_Handle.all) loop
         declare
            B       : constant Shell_Backend_Access := Element (Arg.Registry_Handle.all, I);
            Aliases : Args.Text_Lists.List := Args.Text_Lists.Empty_List;
         begin
            for Alias of B.Aliases loop
               Args.Text_Lists.Append (Aliases, Backend_Text (Alias));
            end loop;
            Info_Vectors.Append
              (Info.Values,
               Args.Make_Enumeration_Value_Info
                 (Value       =>
                    Aclida.CLI.Text_Seam.Message_Text
                      (String_Types.To_UTF_8 (B.Name), Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH),
                  Image       =>
                    Aclida.CLI.Text_Seam.Message_Text
                      (String_Types.To_UTF_8 (To_Upper (B.Name)), Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH),
                  Aliases     => Args.Text_Lists.To_Vector (Aliases),
                  Description =>
                    Aclida.CLI.Text_Seam.Message_Text
                      (String_Types.To_UTF_8 (B.Description), Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH)));
         end;
      end loop;
      return Info;
   end Get_Type_Info;

end Aclida.CLI.Completion.Shells.Registry;
