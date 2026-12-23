-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells.Registry - Per-Root Shell Backend Registry (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--  Requirements Implementation:
--    @relation(FUNC-SHELL-009)

with Aclida.CLI.Completion.Shells.Ascii_Text;
with Aclida.CLI.Text_Seam;
with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Types;
with Aclida.Containers.String_Vectors;
with String_Types;

with Aclida.UTF_8_Storage;

package body Aclida.CLI.Completion.Shells.Registry is
   package Storage renames Aclida.UTF_8_Storage;

   package Args renames Aclida.CLI.Arguments;
   package Info_Vectors renames Aclida.CLI.Arguments.Enumeration_Value_Info_Vectors;
   package Value_Vectors renames Aclida.Containers.String_Vectors;
   package Detail_Vectors renames Aclida.CLI.Arguments.Allowed_Value_Detail_Vectors;
   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;
   package Ascii_Text renames Aclida.CLI.Completion.Shells.Ascii_Text;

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
   function Allowed_Description (Arg : Shell_Selector_Argument; Quoted : Boolean) return Aclida.UTF_8.UTF_8_String is
      function Q (S : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
      is (if Quoted then "'" & S & "'" else S);

      Result : Storage.Stored_String;
      First  : Boolean := True;
   begin
      for I in 1 .. Length (Arg.Registry_Handle.all) loop
         declare
            B       : constant Shell_Backend_Access := Element (Arg.Registry_Handle.all, I);
            Aliases : constant Shell_Name_Array := B.Aliases;
         begin
            if not First then
               Storage.Append (Result, ", ");
            end if;
            Storage.Append (Result, Q (B.Name));
            for Position in 1 .. Natural (Value_Vectors.Length (Aliases)) loop
               Storage.Append (Result, "/" & Q (Value_Vectors.Element (Aliases, Position)));
            end loop;
            First := False;
         end;
      end loop;
      return Storage.Value (Result);
   end Allowed_Description;

   ---------------------------------------------------------------------------
   --  Registry storage
   ---------------------------------------------------------------------------

   --  Simple case folding of a developer-provided name, ASCII letters only:
   --  one octet to one octet, so the length is kept and no UTF-8 sequence is
   --  altered.
   function Lowered (Source : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   with SPARK_Mode => On, Pre => Source'Length <= Max_Name_Length, Post => Lowered'Result'Length = Source'Length;

   function Lowered (Source : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
   begin
      Ascii_Text.Lemma_Lower_Well_Formed (Source);
      return Ascii_Text.Lower (Source);
   end Lowered;

   --  The "already registered" failure naming a developer-provided value.
   --  Aclida.UTF_8.Lemma_Concatenation, as a statically ghost wrapper that the
   --  compiler never emits (the library lemma is not linked into clients).
   procedure Lemma_Concat (Left, Right : Aclida.UTF_8.UTF_8_String)
   with
     Ghost             => Static,
     Global            => null,
     Always_Terminates => True,
     Pre               => (if Left'Length > 0 then Right'Length <= Positive'Last - Left'Last),
     Post              => Aclida.UTF_8.Is_Well_Formed (Left & Right)
   is
   begin
      Aclida.UTF_8.Lemma_Concatenation (Left, Right);
   end Lemma_Concat;

   function Collision_Error (Value : Aclida.UTF_8.UTF_8_String) return Aclida.Errors.String_Error
   with SPARK_Mode => On, Pre => Value'Length <= Max_Name_Length
   is
      Prefix : constant Aclida.UTF_8.UTF_8_String (1 .. 20) := "shell backend name '";
      Suffix : constant Aclida.UTF_8.UTF_8_String (1 .. 23) := "' is already registered";
      Name   : constant Aclida.UTF_8.UTF_8_String := Lowered (Value);
   begin
      Lemma_Concat (Prefix, Name);
      declare
         Head : constant Aclida.UTF_8.UTF_8_String := Prefix & Name;
      begin
         pragma Assert (Head'Last = 20 + Name'Length);
         Lemma_Concat (Head, Suffix);
         declare
            Full : constant Aclida.UTF_8.UTF_8_String := Head & Suffix;
         begin
            return Aclida.CLI.Text_Seam.Make_Error (Full);
         end;
      end;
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
      Candidate_Name    : Aclida.UTF_8.UTF_8_String;
      Candidate_Aliases : Shell_Name_Array;
      Reason            : out Rejection_Reason;
      Colliding         : out Storage.Stored_String)
   with
     SPARK_Mode => On,
     Pre        =>
       Is_Valid (Registry)
       and then Length (Registry) <= Max_Registered_Backends
       and then Candidate_Name'Length <= Max_Name_Length
       and then (for all Index in 1 .. Natural (Value_Vectors.Length (Candidate_Aliases)) =>
                   Value_Vectors.Element (Candidate_Aliases, Index)'Length <= Max_Name_Length),
     Post       =>
       Storage.Length (Colliding) <= Max_Name_Length
       and then (if Reason = Accepted then Length (Registry) < Max_Registered_Backends)
   is
      Matched : Boolean;
   begin
      Colliding := Storage.To_Stored ("");
      pragma Assert (Storage.Length (Colliding) = 0);
      if Length (Registry) >= Max_Registered_Backends then
         Reason := Registry_Full;
         return;
      end if;
      if Candidate_Name'Length = 0 then
         Reason := Empty_Name;
         return;
      end if;
      for Index in 1 .. Natural (Value_Vectors.Length (Candidate_Aliases)) loop
         pragma Loop_Invariant (Storage.Length (Colliding) <= Max_Name_Length);
         declare
            Alias : constant Aclida.UTF_8.UTF_8_String := Value_Vectors.Element (Candidate_Aliases, Index);
         begin
            if Alias'Length = 0 then
               Reason := Empty_Alias;
               return;
            end if;
         end;
      end loop;

      Reason := Name_Collision;
      for I in 1 .. Length (Registry) loop
         pragma Loop_Invariant (Storage.Length (Colliding) <= Max_Name_Length);
         declare
            Existing : constant Shell_Backend_Access := Element (Registry, I);
         begin
            Existing.Matches_Name (Candidate_Name, Matched);
            if Matched then
               Colliding := Storage.To_Stored (Candidate_Name);
               return;
            end if;

            for Index in 1 .. Natural (Value_Vectors.Length (Candidate_Aliases)) loop
               pragma Loop_Invariant (Storage.Length (Colliding) <= Max_Name_Length);
               declare
                  Alias : constant Aclida.UTF_8.UTF_8_String := Value_Vectors.Element (Candidate_Aliases, Index);
               begin
                  pragma Assert (Alias'Length <= Max_Name_Length);
                  Existing.Matches_Name (Alias, Matched);
                  if Matched then
                     Colliding := Storage.To_Stored (Alias);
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
   function Rejection_Error
     (Reason : Rejection_Reason; Colliding : Storage.Stored_String) return Aclida.Errors.String_Error
   with SPARK_Mode => On, Pre => Storage.Length (Colliding) <= Max_Name_Length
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
            return Collision_Error (Storage.Value (Colliding));
      end case;
   end Rejection_Error;

   procedure Register
     (Registry : in out Shell_Backend_Registry; Backend : Shell_Backend_Access; Result : out Result_Type)
   with SPARK_Mode => On
   is
      Candidate_Name    : constant Aclida.UTF_8.UTF_8_String := Backend.Name;
      Candidate_Aliases : constant Shell_Name_Array := Backend.Aliases;
      Reason            : Rejection_Reason;
      Colliding         : Storage.Stored_String;
   begin
      --  Fail-fast: the registry is left unchanged and the failure names the
      --  colliding value (llr_20_shell.43), the full registry (.52), or the
      --  empty name or alias, which would match the empty selector value and
      --  list an empty candidate (.53).
      pragma
        Assert
          (for all Index in 1 .. Natural (Value_Vectors.Length (Candidate_Aliases)) =>
             Value_Vectors.Element (Candidate_Aliases, Index)'Length <= Max_Name_Length);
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

   procedure Find
     (Registry : Shell_Backend_Registry; Name : Aclida.UTF_8.UTF_8_String; Backend : out Nullable_Shell_Backend_Access)
   with SPARK_Mode => On
   is
      Matched : Boolean;
   begin
      for I in 1 .. Length (Registry) loop
         declare
            B : constant Shell_Backend_Access := Element (Registry, I);
         begin
            B.Matches_Name (Name, Matched);
            if Matched then
               Backend := B;
               return;
            end if;
         end;
      end loop;
      Backend := null;
   end Find;

   function Is_Registered (Registry : Shell_Backend_Registry; Name : Aclida.UTF_8.UTF_8_String) return Boolean is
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
      Allowed : constant Aclida.UTF_8.UTF_8_String := Allowed_Description (Argument_Instance, Quoted => True);
   begin
      if Is_Registered (Argument_Instance.Registry_Handle.all, Value) then
         return "";
      end if;

      return
        I18n_Calls.Tr_Template
          (Msgid   => "value '{0}' is not one of the allowed values: {1}",
           Ctxt    => "error",
           Params  => [1 => I18n_Calls.To_Param (Value), 2 => I18n_Calls.To_Param (Allowed)],
           Default => "value '" & Value & "' is not one of the allowed values: " & Allowed);
   end Rejection_Message;

   overriding
   procedure Add_Value_From_String
     (Arg     : in out Shell_Selector_Argument;
      Value   : Aclida.UTF_8.UTF_8_String;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      --  A rejected value leaves Arg unchanged and returns the registry's
      --  rejection (ADR-0041); the source boundary appends it.
      if Is_Registered (Arg.Registry_Handle.all, Value) then
         Args.Add_Value_From_String (Args.Argument (Arg), Value, Outcome);
      else
         Outcome := Aclida.CLI.Types.Validation_Failure (Rejection_Message (Arg, Value));
      end if;
   end Add_Value_From_String;

   overriding
   function Get_Allowed_Values_Description (Arg : Shell_Selector_Argument) return Aclida.UTF_8.UTF_8_String is
   begin
      return Allowed_Description (Arg, Quoted => False);
   end Get_Allowed_Values_Description;

   overriding
   function Get_Allowed_Values_Detailed (Arg : Shell_Selector_Argument) return Args.Allowed_Value_Details is
      Details : Args.Allowed_Value_Details := Detail_Vectors.Empty_Vector;
      Any     : Boolean := False;
   begin
      for I in 1 .. Length (Arg.Registry_Handle.all) loop
         declare
            Description : constant Aclida.UTF_8.UTF_8_String := Element (Arg.Registry_Handle.all, I).Description;
         begin
            if Description'Length > 0 then
               Any := True;
            end if;
         end;
      end loop;

      if not Any then
         return Details;
      end if;

      for I in 1 .. Length (Arg.Registry_Handle.all) loop
         declare
            B : constant Shell_Backend_Access := Element (Arg.Registry_Handle.all, I);
         begin
            Detail_Vectors.Append
              (Details, Args.Make_Allowed_Value_Detail (Label => B.Name, Description => B.Description));
         end;
      end loop;
      return Details;
   end Get_Allowed_Values_Detailed;

   overriding
   function Get_Completion_Values (Arg : Shell_Selector_Argument) return Value_Vectors.Vector is
      Values : Args.Text_Lists.List := Args.Text_Lists.Empty_List;
   begin
      for I in 1 .. Length (Arg.Registry_Handle.all) loop
         Args.Text_Lists.Append (Values, Element (Arg.Registry_Handle.all, I).Name);
      end loop;
      return Args.Text_Lists.To_Vector (Values);
   end Get_Completion_Values;

   overriding
   function Get_Accepted_Values (Arg : Shell_Selector_Argument) return Value_Vectors.Vector is
      Values : Args.Text_Lists.List := Args.Text_Lists.Empty_List;
   begin
      for I in 1 .. Length (Arg.Registry_Handle.all) loop
         Args.Text_Lists.Append (Values, Element (Arg.Registry_Handle.all, I).Name);
      end loop;
      for I in 1 .. Length (Arg.Registry_Handle.all) loop
         declare
            Aliases : constant Shell_Name_Array := Element (Arg.Registry_Handle.all, I).Aliases;
         begin
            for Position in 1 .. Natural (Value_Vectors.Length (Aliases)) loop
               Args.Text_Lists.Append (Values, Value_Vectors.Element (Aliases, Position));
            end loop;
         end;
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
            Names   : constant Shell_Name_Array := B.Aliases;
         begin
            for Position in 1 .. Natural (Value_Vectors.Length (Names)) loop
               Args.Text_Lists.Append (Aliases, Value_Vectors.Element (Names, Position));
            end loop;
            Info_Vectors.Append
              (Info.Values,
               Args.Make_Enumeration_Value_Info
                 (Value       => B.Name,
                  Image       => Aclida.UTF_8.UTF_8_String'(Ascii_Text.Upper (B.Name)),
                  Aliases     => Args.Text_Lists.To_Vector (Aliases),
                  Description => B.Description));
         end;
      end loop;
      return Info;
   end Get_Type_Info;

end Aclida.CLI.Completion.Shells.Registry;
