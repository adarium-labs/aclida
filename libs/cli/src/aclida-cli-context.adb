-------------------------------------------------------------------------------
--  Aclida.CLI.Context - Execution Context for Command Handlers (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-CMD-004)
--    @relation(FUNC-CMD-005)
--    @relation(FUNC-CMD-009)
--    @relation(FUNC-VAL-008)
--    @relation(FUNC-VAL-009)

with Aclida.Defaults;

package body Aclida.CLI.Context
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Helper Functions
   ---------------------------------------------------------------------------

   --  Case-insensitive comparison of two UTF-8 texts: the simple (Unicode) lower case of each, which is
   --  what String_Types.Simple_To_Lower did on the String_Type texts (the same octets give the same result).

   ---------------------------------------------------------------------------
   --  Context Creation
   ---------------------------------------------------------------------------

   function Create_Context return Execution_Context is
   begin
      return
        (Command_Id         => Cmd.No_Command,
         Command_Name       => (Text => Aclida.UTF_8_Storage.To_Stored ("")),
         Command_Path       => Cmd.Path_Vectors.Empty_Vector (Cmd.Max_Path_Depth),
         Command_Definition => Cmd.Make_Command (""),
         Options            => Opt.Recorded_Option_Vectors.Empty_Vector (Opt.Max_Extended_Options),
         Unknown_Params     => AST.Unknown_Parameter_Vectors.Empty_Vector (AST.MAX_UNKNOWN_PARAMETERS),
         State              =>
           (Phase           => Phase_Not_Started,
            Error_Msg       => Empty_String,
            Exit_Code       => 0,
            Should_Exit     => False,
            Last_Error_Msg  => Empty_String,
            Later_Error_Msg => Empty_String,
            Later_Truncated => False,
            In_Hook         => False,
            Reported_Texts  => Empty_String,
            Error_Writes    => 0,
            Frozen_Below    => False),
         Metadata           => Empty_Metadata,
         Prerequisites      =>
           (Mode            => Aclida.CLI.Prerequisites.Evaluate_Normally,
            Last_Index      => 0,
            Failed          => False,
            Failure_Message => <>),
         Conflict_Strategy  => Opt.Local_Priority);
   end Create_Context;

   function Create_Context (Command_Id : Cmd.Command_Id; Path : Cmd.Command_Path) return Execution_Context is
      Ctx : Execution_Context := Create_Context;
   begin
      Ctx.Command_Id := Cmd.Command_Id_Extended (Command_Id);
      Ctx.Command_Path := Path;
      return Ctx;
   end Create_Context;

   ---------------------------------------------------------------------------
   --  Command Path Access
   ---------------------------------------------------------------------------

   function Get_Path_Command_Id (Ctx : Execution_Context; Index : Positive) return Cmd.Command_Id is
   begin
      return Cmd.Path_Element (Ctx.Command_Path, Index);
   end Get_Path_Command_Id;

   ---------------------------------------------------------------------------
   --  Option Access
   ---------------------------------------------------------------------------

   ---------------------------------------------------------------------------
   --  Level-Aware Option Access (FUNC-PARSE-005) @relation(FUNC-PARSE-005)
   ---------------------------------------------------------------------------

   --  Helper: the raw value holding one octet string (ADR-0045 section 4)
   function Single_Raw (Octets : String) return Aclida.CLI.Native_Vectors.Vector
   with Post => Aclida.CLI.Native_Vectors.Length (Single_Raw'Result) = 1
   is
      Result : Aclida.CLI.Native_Vectors.Vector := Aclida.CLI.Native_Vectors.Empty_Vector;
   begin
      Aclida.CLI.Native_Vectors.Append (Result, Octets);
      return Result;
   end Single_Raw;

   --  Helper: the result of the first entry of a recorded occurrence (ADR-0043 D13).
   --  Value_Text is "true" or "false" for a flag, the empty string for an Empty
   --  occurrence and for nothing bound, else the first value of the entry.
   --  Raw_Value holds the octets of the bound value as received (ADR-0045 section 4).
   function To_Option_Result (Opt_Entry : Opt.Recorded_Option) return Option_Result
   is (Occ_State  => Opt_Entry.Occurrence,
       Origin     => Aclida.CLI.Value_Source.CLI,
       Value_Text =>
         Aclida.UTF_8_Storage.To_Stored
           (if Opt.Is_Flag (Opt_Entry)
            then (if Opt.Get_Flag_Value (Opt_Entry) then "true" else "false")
            elsif Opt_Entry.Occurrence = Vs.Empty
            then ""
            else Opt.First_Text (Opt_Entry)),
       Bound      => Opt.Is_Flag (Opt_Entry) or else Opt.Value_Count (Opt_Entry) >= 1,
       Raw_Value  =>
         (if Opt.Is_Flag (Opt_Entry)
          then Single_Raw (if Opt.Get_Flag_Value (Opt_Entry) then "true" else "false")
          elsif Opt.Value_Count (Opt_Entry) >= 1
          then Single_Raw (Opt.Get_Raw_Value_At (Opt_Entry, 1))
          else Aclida.CLI.Native_Vectors.Empty_Vector));

   --  Helper: Index is 0 or the index of an entry that is not a continuation.  The postcondition of
   --  every index helper below: a lookup builds its Option_Result from such an entry only, and the
   --  Option_Result invariant needs a first entry (ADR-0043 D13).
   function Is_Entry_Index (Ctx : Execution_Context; Index : Natural) return Boolean
   is (Index <= Natural (Opt.Recorded_Option_Vectors.Length (Ctx.Options))
       and then (if Index /= 0 then not Opt.Recorded_Option_Vectors.Element (Ctx.Options, Index).Is_Continuation));

   --  Helper: index of the first entry matching Name with a specific Origin_Command_Id (0 when none).
   --  The loops live in index helpers: GNATprove does not inline a subprogram that contains a loop, so
   --  an Option_Result built inside one would reach its callers without the invariant.
   function Find_Index_At_Level
     (Ctx : Execution_Context; Name : Aclida.UTF_8.UTF_8_String; Level_Id : Cmd.Command_Id_Extended) return Natural
   with Post => Is_Entry_Index (Ctx, Find_Index_At_Level'Result)
   is
   begin
      for I in 1 .. Natural (Opt.Recorded_Option_Vectors.Length (Ctx.Options)) loop
         declare
            Opt_Entry : constant Opt.Recorded_Option := Opt.Recorded_Option_Vectors.Element (Ctx.Options, I);
         begin
            if not Opt_Entry.Is_Continuation
              and then Opt.Matches_Any (Opt_Entry, Name)
              and then Opt_Entry.Origin_Command_Id = Level_Id
            then
               return I;
            end if;
         end;
      end loop;

      return 0;
   end Find_Index_At_Level;

   --  Helper: index of the entry at Level_Id, else of the untagged entry (Origin = No_Command)
   --  kept for backward compatibility (0 when none).
   function Find_Index_With_Fallback
     (Ctx : Execution_Context; Name : Aclida.UTF_8.UTF_8_String; Level_Id : Cmd.Command_Id_Extended) return Natural
   with Post => Is_Entry_Index (Ctx, Find_Index_With_Fallback'Result)
   is
      Index : constant Natural := Find_Index_At_Level (Ctx, Name, Level_Id);
   begin
      return (if Index /= 0 then Index else Find_Index_At_Level (Ctx, Name, Cmd.No_Command));
   end Find_Index_With_Fallback;

   --  Helper: index of the first match walking the command path from the leaf (From_Leaf) or from
   --  the root, then the untagged entry (0 when none).
   function Find_Index_On_Path
     (Ctx : Execution_Context; Name : Aclida.UTF_8.UTF_8_String; From_Leaf : Boolean) return Natural
   with Post => Is_Entry_Index (Ctx, Find_Index_On_Path'Result)
   is
      Depth : constant Natural := Get_Path_Depth (Ctx);
   begin
      for Step in 1 .. Depth loop
         declare
            Position : constant Positive := (if From_Leaf then Depth - Step + 1 else Step);
            Index    : constant Natural :=
              Find_Index_At_Level (Ctx, Name, Cmd.Command_Id_Extended (Cmd.Path_Element (Ctx.Command_Path, Position)));
         begin
            if Index /= 0 then
               return Index;
            end if;
         end;
      end loop;

      return Find_Index_At_Level (Ctx, Name, Cmd.No_Command);
   end Find_Index_On_Path;

   --  Helper: the only matching entry across levels; 0 when none, or when matches of
   --  different origins conflict.
   function Find_Index_Strict (Ctx : Execution_Context; Name : Aclida.UTF_8.UTF_8_String) return Natural
   with Post => Is_Entry_Index (Ctx, Find_Index_Strict'Result)
   is
      Found_Index  : Natural := 0;
      Found_Origin : Cmd.Command_Id_Extended := Cmd.No_Command;
      Conflict     : Boolean := False;
   begin
      for I in 1 .. Natural (Opt.Recorded_Option_Vectors.Length (Ctx.Options)) loop
         pragma Loop_Invariant (Found_Index < I and then Is_Entry_Index (Ctx, Found_Index));
         declare
            Opt_Entry : constant Opt.Recorded_Option := Opt.Recorded_Option_Vectors.Element (Ctx.Options, I);
         begin
            if not Opt_Entry.Is_Continuation and then Opt.Matches_Any (Opt_Entry, Name) then
               if Found_Index = 0 then
                  Found_Index := I;
                  Found_Origin := Opt_Entry.Origin_Command_Id;
               elsif Opt_Entry.Origin_Command_Id /= Found_Origin then
                  Conflict := True;
               end if;
            end if;
         end;
      end loop;

      return (if Conflict then 0 else Found_Index);
   end Find_Index_Strict;

   --  Strategy-aware option resolution.
   --  Searches the command hierarchy according to the given strategy.  Every lookup computes an
   --  entry index first and builds the Option_Result at its own return, from the recorded entry
   --  (the predicate carries the facts the Option_Result invariant needs).
   --  @relation(FUNC-PARSE-005)
   function Get_Option
     (Ctx : Execution_Context; Name : Aclida.UTF_8.UTF_8_String; Strategy : Opt.Conflict_Strategy) return Option_Result
   is
      --  Local_Priority: from the leaf toward the root.  Global_Priority: from the root toward
      --  the leaf.  Strict_Error: the single match, none when origins conflict.  Merge_Values:
      --  the leaf value (Get_Option_Chain gives the full merged list).
      Index : constant Natural :=
        (case Strategy is
           when Opt.Local_Priority | Opt.Merge_Values => Find_Index_On_Path (Ctx, Name, From_Leaf => True),
           when Opt.Global_Priority                   => Find_Index_On_Path (Ctx, Name, From_Leaf => False),
           when Opt.Strict_Error                      => Find_Index_Strict (Ctx, Name));
   begin
      return
        (if Index = 0 then No_Option else To_Option_Result (Opt.Recorded_Option_Vectors.Element (Ctx.Options, Index)));
   end Get_Option;

   --  Get option from the local (leaf) command only.
   --  Search for option whose origin matches the leaf command (Ctx.Command_Id).
   --  Fall back to untagged options (No_Command) for backward compatibility.
   --  @relation(FUNC-PARSE-005)
   function Get_Local_Option (Ctx : Execution_Context; Name : Aclida.UTF_8.UTF_8_String) return Option_Result is
      Index : constant Natural := Find_Index_With_Fallback (Ctx, Name, Ctx.Command_Id);
   begin
      return
        (if Index = 0 then No_Option else To_Option_Result (Opt.Recorded_Option_Vectors.Element (Ctx.Options, Index)));
   end Get_Local_Option;

   function Get_Parent_Option (Ctx : Execution_Context; Name : Aclida.UTF_8.UTF_8_String) return Option_Result is
      --  Stub: need at least 2 levels for a parent to exist
      Index : constant Natural :=
        (if Get_Path_Depth (Ctx) < 2
         then 0
         else
           Find_Index_At_Level
             (Ctx, Name, Cmd.Command_Id_Extended (Cmd.Path_Element (Ctx.Command_Path, Get_Path_Depth (Ctx) - 1))));
   begin
      return
        (if Index = 0 then No_Option else To_Option_Result (Opt.Recorded_Option_Vectors.Element (Ctx.Options, Index)));
   end Get_Parent_Option;

   --  Get option from the root command only.
   --  Falls back to untagged options (No_Command) for backward compatibility.
   --  @relation(FUNC-PARSE-005)
   function Get_Root_Option (Ctx : Execution_Context; Name : Aclida.UTF_8.UTF_8_String) return Option_Result is
      Index : constant Natural :=
        (if Get_Path_Depth (Ctx) < 1
         then 0
         else Find_Index_With_Fallback (Ctx, Name, Cmd.Command_Id_Extended (Cmd.Path_Element (Ctx.Command_Path, 1))));
   begin
      return
        (if Index = 0 then No_Option else To_Option_Result (Opt.Recorded_Option_Vectors.Element (Ctx.Options, Index)));
   end Get_Root_Option;

   function Get_Option_Chain (Ctx : Execution_Context; Name : Aclida.UTF_8.UTF_8_String) return Opt.Value_Vector is
      Result : Opt.Value_Vector (Opt.Max_Stored_Values);
   begin
      --  Walk the command path from root (index 1) to leaf, then include
      --  untagged options (No_Command origin) for backward compatibility.
      for Path_Idx in 1 .. Get_Path_Depth (Ctx) + 1 loop
         declare
            Level_Id : constant Cmd.Command_Id_Extended :=
              (if Path_Idx <= Get_Path_Depth (Ctx)
               then Cmd.Command_Id_Extended (Cmd.Path_Element (Ctx.Command_Path, Path_Idx))
               else Cmd.No_Command);
         begin
            for I in 1 .. Natural (Opt.Recorded_Option_Vectors.Length (Ctx.Options)) loop
               declare
                  Opt_Entry : constant Opt.Recorded_Option := Opt.Recorded_Option_Vectors.Element (Ctx.Options, I);
               begin
                  if Opt.Matches_Any (Opt_Entry, Name) and then Opt_Entry.Origin_Command_Id = Level_Id then
                     for V in 1 .. Opt.Value_Count (Opt_Entry) loop
                        if Natural (Opt.Value_Vectors.Length (Result)) < Opt.Max_Stored_Values then
                           Opt.Value_Vectors.Append (Result, Opt.Stored_Value_Vectors.Element (Opt_Entry.Values, V));
                        end if;
                     end loop;
                  end if;
               end;
            end loop;
         end;
      end loop;

      return Result;
   end Get_Option_Chain;

   ---------------------------------------------------------------------------
   --  Metadata Access
   ---------------------------------------------------------------------------

   function Find_Metadata (Store : Metadata_Store; Key : Aclida.UTF_8.UTF_8_String) return Natural is
   begin
      for I in 1 .. Store.Count loop
         pragma
           Loop_Invariant
             (for all J in 1 .. I - 1 =>
                not Equal_Case_Insensitive (Aclida.UTF_8_Storage.Value (Store.Entries (J).Key), Key));
         if Equal_Case_Insensitive (Aclida.UTF_8_Storage.Value (Store.Entries (I).Key), Key) then
            return I;
         end if;
         --  Ground fact of this iteration: the invariant holds for the next one.
         pragma Assert (not Equal_Case_Insensitive (Aclida.UTF_8_Storage.Value (Store.Entries (I).Key), Key));
      end loop;

      return 0;
   end Find_Metadata;

   --  Expression functions: their definitions are visible to the proof of this unit (the public
   --  contracts do not repeat them). Get_Metadata is one too, so the postcondition of Set_Metadata
   --  can read the value of the key after the call.
   function Metadata_Count (Ctx : Execution_Context) return Natural
   is (Ctx.Metadata.Count);

   function Has_Metadata (Ctx : Execution_Context; Key : Aclida.UTF_8.UTF_8_String) return Boolean
   is (Find_Metadata (Ctx.Metadata, Key) > 0);

   --  Empty unless an entry matches (the default of the storage is the empty text)
   function Get_Metadata (Ctx : Execution_Context; Key : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is (if Find_Metadata (Ctx.Metadata, Key) = 0
       then ""
       else Aclida.UTF_8_Storage.Value (Ctx.Metadata.Entries (Find_Metadata (Ctx.Metadata, Key)).Value));

   ---------------------------------------------------------------------------
   --  Context Modification
   ---------------------------------------------------------------------------

   procedure Record_Occurrence
     (Ctx              : in out Execution_Context;
      Short            : Character_Type;
      Long             : Aclida.UTF_8.UTF_8_String;
      Origin_Id        : Cmd.Command_Id_Extended;
      Is_Flag_Node     : Boolean;
      Occurrence_State : Vs.Value_State;
      Has_Value        : Boolean;
      Value            : Aclida.UTF_8.UTF_8_String;
      Raw              : String;
      Is_Continuation  : Boolean;
      Is_Negated       : Boolean;
      Added            : out Boolean)
   is
      Entry_Option : constant Opt.Recorded_Option :=
        Opt.Make_Occurrence
          (Short           => Short,
           Long            => Long,
           Is_Flag_Node    => Is_Flag_Node,
           State           => Occurrence_State,
           Has_Value       => Has_Value,
           Value           => Value,
           Raw             => Raw,
           Origin_Id       => Origin_Id,
           Is_Continuation => Is_Continuation,
           Is_Negated      => Is_Negated);
   begin
      Added := Option_Count (Ctx) < Max_Options;
      if Added then
         Opt.Recorded_Option_Vectors.Append (Ctx.Options, Entry_Option);
      end if;
   end Record_Occurrence;

   procedure Remove_Option_Entries
     (Ctx       : in out Execution_Context;
      Short     : Character_Type;
      Long      : Aclida.UTF_8.UTF_8_String;
      Origin_Id : Cmd.Command_Id_Extended)
   is
      Index : Natural := Option_Count (Ctx);
   begin
      while Index >= 1 loop
         pragma Loop_Invariant (Index <= Option_Count (Ctx));
         pragma Loop_Invariant (Option_Count (Ctx) <= Option_Count (Ctx'Loop_Entry));
         declare
            Candidate : constant Opt.Recorded_Option := Opt.Recorded_Option_Vectors.Element (Ctx.Options, Index);
         begin
            if Candidate.Short_Name = Short
              and then Opt.Get_Long (Candidate) = Long
              and then Candidate.Origin_Command_Id = Origin_Id
            then
               Opt.Recorded_Option_Vectors.Delete (Ctx.Options, Index);
            end if;
         end;
         Index := Index - 1;
      end loop;
   end Remove_Option_Entries;

   procedure Set_Metadata
     (Ctx : in out Execution_Context; Key : Aclida.UTF_8.UTF_8_String; Value : Aclida.UTF_8.UTF_8_String)
   is
      Index : constant Natural := Find_Metadata (Ctx.Metadata, Key);
   begin
      if Index > 0 then
         --  The key exists: its entry takes the value, the count is unchanged. The entry keeps its key, so it
         --  still matches (ground instance for the proof of the lookup after the call).
         Ctx.Metadata.Entries (Index).Value := Aclida.UTF_8_Storage.To_Stored (Value);
         pragma Assert (Equal_Case_Insensitive (Aclida.UTF_8_Storage.Value (Ctx.Metadata.Entries (Index).Key), Key));
      else
         --  No entry has the key, so the precondition gives room for a new one.
         Ctx.Metadata.Count := Ctx.Metadata.Count + 1;
         Ctx.Metadata.Entries (Ctx.Metadata.Count) :=
           (Key => Aclida.UTF_8_Storage.To_Stored (Key), Value => Aclida.UTF_8_Storage.To_Stored (Value));
         pragma
           Assert
             (Equal_Case_Insensitive (Aclida.UTF_8_Storage.Value (Ctx.Metadata.Entries (Ctx.Metadata.Count).Key), Key));
      end if;
   end Set_Metadata;

   --  A phase transition never erases a recorded failure (first failure wins, llr_1_cmd.22, human decision
   --  2026-11-08): while a failure is recorded the phase stays Phase_Error, whatever phase is asked for. The
   --  failure's state is what a later frame restores (Clear_Error ends it), so Has_Error keeps classifying it.
   procedure Set_Phase (Ctx : in out Execution_Context; Phase : Execution_Phase) is
   begin
      if Has_Failure (Ctx) then
         Ctx.State.Phase := Phase_Error;
      else
         Ctx.State.Phase := Phase;
      end if;
   end Set_Phase;

   --  First failure wins (llr_1_cmd.22, human decision 2026-11-07): a failure
   --  already recorded keeps its message and its exit code. The later message
   --  is kept as the last one, for the rejection that reports it.
   --  Add a later failure text to the reported message (first failure wins,
   --  human decision 2026-11-07): after "; ", and only once per text.
   --  Total (human decision 2026-11-09, FIXED-9): the text is bounded first. The joined
   --  message is stored whole while it fits MAX_FAILURE_TEXT_LENGTH; otherwise it is cut to
   --  its longest prefix that fits with TRUNCATION_MARKER, and it is then full: later texts
   --  are ignored. A text that is not keyed (it holds a NUL) may be reported more than once:
   --  its dedupe is exact equality only.
   procedure Append_Failure_Text (Ctx : in out Execution_Context; Text : String_Type) is
      --  The raw text is longer than the bound. It is kept here, not only its bounded form, so the
      --  cut is known whatever the text before it: a cut text makes the message full (Later_Truncated).
      Cut       : constant Boolean := Length (Text) > MAX_FAILURE_TEXT_LENGTH;
      Bounded   : constant Failure_Text := Bounded_Failure_Text (Text);
      --  An entry of Reported_Texts is a text between two NUL characters, so a whole text is matched, never a part
      --  of another text. A text containing a NUL is never looked up in the delimited key: it is matched only by
      --  exact equality with the first failure message, and it is not keyed.
      Mark      : constant String_Type := Empty_String & Character_Type'Val (0);
      Keyed     : constant Boolean := Index (Bounded, Mark) = 0;
      Entry_Key : constant Reported_Key := Mark & Bounded & Mark;
   begin
      --  Each text is reported once, wherever it stands in the message (human decision 2026-11-08, plan step 8).
      if Length (Bounded) = 0
        or else Bounded = Ctx.State.Error_Msg
        or else (Keyed and then Index (Ctx.State.Reported_Texts, Entry_Key) > 0)
      then
         return;
      end if;

      if Length (Ctx.State.Error_Msg) = 0 then
         Ctx.State.Error_Msg := Bounded;
      elsif Ctx.State.Later_Truncated then
         return;  --  The message ends with TRUNCATION_MARKER: a later text is ignored.
      else
         declare
            Later    : constant Failure_Text := Ctx.State.Later_Error_Msg;
            Appended : constant String_Type := (if Length (Later) = 0 then Bounded else String'("; ") & Bounded);
            --  The untruncated joined message is longer than the bound exactly when Cut or when the
            --  bounded joined message is: then its longest prefix that fits with the marker is stored.
            Full     : constant String_Type := Later & Appended;
         begin
            if not Cut and then Length (Full) <= MAX_FAILURE_TEXT_LENGTH then
               Ctx.State.Later_Error_Msg := Failure_Text (Full);
            else
               Ctx.State.Later_Error_Msg :=
                 Failure_Text (Slice (Full, 1, MAX_FAILURE_TEXT_LENGTH - TRUNCATION_MARKER'Length) & TRUNCATION_MARKER);
               Ctx.State.Later_Truncated := True;
            end if;
         end;
      end if;

      --  A key that would overflow MAX_REPORTED_TEXTS_LENGTH is not added (dedupe limited to the keyed texts).
      if Keyed and then Length (Ctx.State.Reported_Texts) + Length (Entry_Key) <= MAX_REPORTED_TEXTS_LENGTH then
         Ctx.State.Reported_Texts := Ctx.State.Reported_Texts & Entry_Key;
      end if;
   end Append_Failure_Text;

   --  First failure wins (llr_1_cmd.22, human decision 2026-11-07): a failure
   --  already recorded keeps its exit code; a later text is added to the message.
   procedure Set_Error (Ctx : in out Execution_Context; Message : String_Type) is
      Bounded : constant Failure_Text := Bounded_Failure_Text (Message);
   begin
      Ctx.State.Error_Writes := Ctx.State.Error_Writes + 1;
      if Has_Failure (Ctx) then
         Append_Failure_Text (Ctx, Message);  --  raw: Append_Failure_Text tracks the cut

      else
         Ctx.State.Error_Msg := Bounded;
         if Ctx.State.Exit_Code = 0 then
            Ctx.State.Exit_Code := 1;  --  Default error exit code

         end if;
      end if;
      Ctx.State.Phase := Phase_Error;
      Ctx.State.Last_Error_Msg := Bounded;
      Ctx.State.Should_Exit := True;
   end Set_Error;

   procedure Record_Failure (Ctx : in out Execution_Context; Message : String_Type; Exit_Code : Integer) is
      Bounded : constant Failure_Text := Bounded_Failure_Text (Message);
   begin
      Ctx.State.Error_Writes := Ctx.State.Error_Writes + 1;
      if Has_Failure (Ctx) then
         Append_Failure_Text (Ctx, Message);  --  raw: Append_Failure_Text tracks the cut

      else
         Ctx.State.Error_Msg := Bounded;
         Ctx.State.Exit_Code := Exit_Code;
      end if;
      Ctx.State.Phase := Phase_Error;
      Ctx.State.Last_Error_Msg := Bounded;
      Ctx.State.Should_Exit := True;
   end Record_Failure;

   --  Once a failure is recorded its exit code is frozen (human decision 2026-11-07,
   --  review of d175042): a later exit code request does not change the run's exit code.
   procedure Request_Exit (Ctx : in out Execution_Context; Exit_Code : Integer := 0) is
   begin
      if not Failure_Frozen (Ctx) then
         Ctx.State.Exit_Code := Exit_Code;
      end if;
      Ctx.State.Should_Exit := True;
   end Request_Exit;

   procedure Set_Exit_Code (Ctx : in out Execution_Context; Exit_Code : Integer) is
   begin
      if not Failure_Frozen (Ctx) then
         Ctx.State.Exit_Code := Exit_Code;
      end if;
   end Set_Exit_Code;

   procedure Set_Command_Name (Ctx : in out Execution_Context; Name : Aclida.UTF_8.UTF_8_String) is
   begin
      Ctx.Command_Name := (Text => Aclida.UTF_8_Storage.To_Stored (Name));
   end Set_Command_Name;

   procedure Set_Prerequisite_Failure_Message (State : in out Prerequisite_State; Message : Aclida.UTF_8.UTF_8_String)
   is
   begin
      State.Failure_Message := (Text => Aclida.UTF_8_Storage.To_Stored (Message));
   end Set_Prerequisite_Failure_Message;

   procedure Clear_Error (Ctx : in out Execution_Context) is
   begin
      --  A recorded failure is not erased by a hook or by a middleware after its Next
      --  (review of c51982c, point 1): the same freeze as the exit code.
      if Failure_Frozen (Ctx) then
         return;
      end if;

      if Ctx.State.Phase = Phase_Error then
         Ctx.State.Phase := Phase_Not_Started;
      end if;
      Ctx.State.Error_Msg := Empty_String;
      Ctx.State.Last_Error_Msg := Empty_String;
      Ctx.State.Later_Error_Msg := Empty_String;
      Ctx.State.Later_Truncated := False;
      Ctx.State.Reported_Texts := Empty_String;
      Ctx.State.Should_Exit := False;
      Ctx.State.Exit_Code := 0;
   end Clear_Error;

   ---------------------------------------------------------------------------
   --  Unknown Parameter Access (FUNC-PARSE-007) @relation(FUNC-PARSE-007)
   ---------------------------------------------------------------------------

   function Get_Unknown_Parameter (Ctx : Execution_Context; Index : Positive) return AST.Unknown_Parameter is
   begin
      return AST.Unknown_Parameter_Vectors.Element (Ctx.Unknown_Params, Index);
   end Get_Unknown_Parameter;

   procedure Add_Unknown_Parameter (Ctx : in out Execution_Context; Param : AST.Unknown_Parameter) is
   begin
      AST.Unknown_Parameter_Vectors.Append (Ctx.Unknown_Params, Param);
   end Add_Unknown_Parameter;

   ---------------------------------------------------------------------------
   --  Application Diagnostics (ADR-0030)  @relation(FUNC-DIAG-009)
   ---------------------------------------------------------------------------

   package body Diagnostic_Reports
     with SPARK_Mode => Off
   is

      procedure Report (Ctx : in out Execution_Context; D : Aclida.CLI.Diagnostics.Diagnostic) with SPARK_Mode => Off is
         use type Aclida.CLI.Diagnostics.Severity_Level;
      begin
         Aclida.CLI.Diagnostics.Record_Reported (D);
         if Aclida.CLI.Diagnostics.Severity (D) = Aclida.CLI.Diagnostics.Error then
            Set_Error (Ctx, Aclida.CLI.Diagnostics.Message (D).Text);
            Set_Exit_Code
              (Ctx,
               (if Aclida.CLI.Diagnostics.Has_Explicit_Exit_Code (D)
                then Aclida.CLI.Diagnostics.Exit_Code (D)
                else Integer (Aclida.Defaults.Exit_Usage_Error)));
         end if;
      end Report;

      procedure Report_Error
        (Ctx : in out Execution_Context; Handle : Aclida.CLI.Arguments.Argument_Access; Message : String_Type)
      with SPARK_Mode => Off
      is
         D : Aclida.CLI.Diagnostics.Diagnostic := Aclida.CLI.Diagnostics.Error ("application", Message);
      begin
         Aclida.CLI.Diagnostics.Point_At (D, Handle);
         Report (Ctx, D);
      end Report_Error;

   end Diagnostic_Reports;

end Aclida.CLI.Context;
