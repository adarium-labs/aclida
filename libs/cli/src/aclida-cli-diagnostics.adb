-------------------------------------------------------------------------------
--  Aclida.CLI.Diagnostics - Diagnostic Values (Errors and Warnings as Data)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-DIAG-001)
--    @relation(FUNC-DIAG-006)
--    @relation(FUNC-DIAG-009)

with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Recording;

--  The body installs the numbering setter of Recording when it is elaborated:
--  Recording's body has to be elaborated first.
pragma Elaborate (Aclida.CLI.Recording);

package body Aclida.CLI.Diagnostics is

   function Make
     (Severity : Severity_Level; Code : Aclida.UTF_8.UTF_8_String; Message : Translated_Text) return Diagnostic is
   begin
      return D : Diagnostic do
         D.Severity := Severity;
         D.Code := Aclida.UTF_8_Storage.To_Stored (Code);
         D.Message := Message;
      end return;
   end Make;

   function Error (Code : Aclida.UTF_8.UTF_8_String; Message : Translated_Text) return Diagnostic
   is (Make (Error, Code, Message));

   function Error (Code : Aclida.UTF_8.UTF_8_String; Message : Aclida.UTF_8.UTF_8_String) return Diagnostic
   is (Make (Error, Code, Aclida.CLI.I18n.Call_Sites.App_Text (Message)));

   function Warning (Code : Aclida.UTF_8.UTF_8_String; Message : Translated_Text) return Diagnostic
   is (Make (Warning, Code, Message));

   function Warning (Code : Aclida.UTF_8.UTF_8_String; Message : Aclida.UTF_8.UTF_8_String) return Diagnostic
   is (Make (Warning, Code, Aclida.CLI.I18n.Call_Sites.App_Text (Message)));

   procedure Set_Message (D : in out Diagnostic; Message : Translated_Text) is
   begin
      D.Message := Message;
   end Set_Message;

   procedure Set_Severity (D : in out Diagnostic; Severity : Severity_Level) is
   begin
      D.Severity := Severity;
   end Set_Severity;

   procedure Add_Span (D : in out Diagnostic; S : Span) is
   begin
      D.Spans.Append (S);
   end Add_Span;

   procedure Add_Redacted_Token (D : in out Diagnostic; Token : Natural) is
   begin
      for Existing of D.Redacted loop
         if Existing = Token then
            return;
         end if;
      end loop;
      D.Redacted.Append (Token);
   end Add_Redacted_Token;

   function Is_Redacted (D : Diagnostic; Token : Natural) return Boolean is
   begin
      for Existing of D.Redacted loop
         if Existing = Token then
            return True;
         end if;
      end loop;
      return False;
   end Is_Redacted;

   procedure Add_Help (D : in out Diagnostic; Text : Translated_Text) is
   begin
      D.Helps.Append (Text);
   end Add_Help;

   procedure Add_Help (D : in out Diagnostic; Text : Aclida.UTF_8.UTF_8_String) is
   begin
      D.Helps.Append (Aclida.CLI.I18n.Call_Sites.App_Text (Text));
   end Add_Help;

   procedure Add_Note (D : in out Diagnostic; Text : Translated_Text) is
   begin
      D.Notes.Append (Text);
   end Add_Note;

   procedure Add_Note (D : in out Diagnostic; Text : Aclida.UTF_8.UTF_8_String) is
   begin
      D.Notes.Append (Aclida.CLI.I18n.Call_Sites.App_Text (Text));
   end Add_Note;

   procedure Add_Highlight (D : in out Diagnostic; Text : Aclida.UTF_8.UTF_8_String; Role : Highlight_Role) is
   begin
      if Text'Length > 0 then
         D.Highlights.Append (Highlight'(Text => Aclida.UTF_8_Storage.To_Stored (Text), Role => Role));
      end if;
   end Add_Highlight;

   function Get_Text (H : Highlight) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (H.Text));

   function Get_Role (H : Highlight) return Highlight_Role
   is (H.Role);

   function Highlight_Count (D : Diagnostic) return Natural
   is (Natural (D.Highlights.Length));

   function Highlight_At (D : Diagnostic; Index : Positive) return Highlight
   is (D.Highlights.Element (Index));

   procedure Point_At
     (D       : in out Diagnostic;
      Handle  : Aclida.CLI.Arguments.Argument_Access;
      Label   : Translated_Text := No_Text;
      Primary : Boolean := True) is
   begin
      D.Pending.Append
        (Pending_Point'
           (Handle => Aclida.CLI.Arguments.Nullable_Argument_Access (Handle), Label => Label, Primary => Primary));
   end Point_At;

   procedure Point_At
     (D       : in out Diagnostic;
      Handle  : Aclida.CLI.Arguments.Argument_Access;
      Label   : Aclida.UTF_8.UTF_8_String;
      Primary : Boolean := True) is
   begin
      Point_At (D, Handle, Aclida.CLI.I18n.Call_Sites.App_Text (Label), Primary);
   end Point_At;

   procedure Set_Exit_Code (D : in out Diagnostic; Code : Integer) is
   begin
      D.Exit_Code := Code;
      D.Explicit_Exit := True;
   end Set_Exit_Code;

   procedure Set_Argv (D : in out Diagnostic; Argv : String_List) is
   begin
      D.Argv := Argv;
   end Set_Argv;

   procedure Set_Command_Path (D : in out Diagnostic; Path : String_List) is
   begin
      D.Command_Path := Path;
   end Set_Command_Path;

   function Severity (D : Diagnostic) return Severity_Level
   is (D.Severity);

   function Code (D : Diagnostic) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (D.Code));

   function Message (D : Diagnostic) return Translated_Text
   is (D.Message);

   function Span_Count (D : Diagnostic) return Natural
   is (Natural (D.Spans.Length));

   function Span_At (D : Diagnostic; Index : Positive) return Span
   is (D.Spans.Element (Index));

   function Help_Count (D : Diagnostic) return Natural
   is (Natural (D.Helps.Length));

   function Help_At (D : Diagnostic; Index : Positive) return Translated_Text
   is (D.Helps.Element (Index));

   function Note_Count (D : Diagnostic) return Natural
   is (Natural (D.Notes.Length));

   function Note_At (D : Diagnostic; Index : Positive) return Translated_Text
   is (D.Notes.Element (Index));

   function Argv (D : Diagnostic) return String_List
   is (D.Argv);

   function Command_Path (D : Diagnostic) return String_List
   is (D.Command_Path);

   function Exit_Code (D : Diagnostic) return Integer
   is (D.Exit_Code);

   function Has_Explicit_Exit_Code (D : Diagnostic) return Boolean
   is (D.Explicit_Exit);

   function Primary_Token (D : Diagnostic) return Natural is
   begin
      for S of D.Spans loop
         if S.Kind = Primary then
            return S.Token;
         end if;
      end loop;
      if D.Spans.Is_Empty then
         return Natural'Last;
      end if;
      return D.Spans.First_Element.Token;
   end Primary_Token;

   function Pending_Count (D : Diagnostic) return Natural
   is (Natural (D.Pending.Length));

   function Pending_At (D : Diagnostic; Index : Positive) return Pending_Point
   is (D.Pending.Element (Index));

   procedure Clear_Pending (D : in out Diagnostic) is
   begin
      D.Pending.Clear;
   end Clear_Pending;

   function Sequence (D : Diagnostic) return Sequence_Number
   is (D.Recorded_As);

   procedure Append_New (List : in out Diagnostic_List; D : Diagnostic) is
      Item : Diagnostic := D;
   begin
      Item.Recorded_As := Aclida.CLI.Recording.Take_Sequence;
      List.Items.Append (Item);
   end Append_New;

   procedure Append (List : in out Diagnostic_List; D : Diagnostic) is
      Item : Diagnostic := D;
   begin
      if Item.Recorded_As = 0 then
         Item.Recorded_As := Aclida.CLI.Recording.Take_Sequence;
      end if;
      List.Items.Append (Item);
   end Append;

   function Length (List : Diagnostic_List) return Natural
   is (Natural (List.Items.Length));

   function Element (List : Diagnostic_List; Index : Positive) return Diagnostic
   is (List.Items.Element (Index));

   procedure Replace_Element (List : in out Diagnostic_List; Index : Positive; D : Diagnostic) is
      Item : Diagnostic := D;
   begin
      Item.Recorded_As := List.Items.Element (Index).Recorded_As;
      List.Items.Replace_Element (Index, Item);
   end Replace_Element;

   procedure Clear (List : in out Diagnostic_List) is
   begin
      List.Items.Clear;
   end Clear;

   --  Insertion sort: stable, and the lists are short.
   procedure Sort_By_Position (List : in out Diagnostic_List) is
      Count : constant Natural := Natural (List.Items.Length);
   begin
      for I in 2 .. Count loop
         declare
            Item : constant Diagnostic := List.Items.Element (I);
            Key  : constant Natural := Primary_Token (Item);
            J    : Natural := I - 1;
         begin
            while J >= 1 and then Primary_Token (List.Items.Element (J)) > Key loop
               List.Items.Replace_Element (J + 1, List.Items.Element (J));
               J := J - 1;
            end loop;
            List.Items.Replace_Element (J + 1, Item);
         end;
      end loop;
   end Sort_By_Position;

   function Has_Errors (List : Diagnostic_List) return Boolean is
   begin
      for D of List.Items loop
         if D.Severity = Error then
            return True;
         end if;
      end loop;
      return False;
   end Has_Errors;

   procedure Record_Reported (D : Diagnostic) is
   begin
      Aclida.CLI.Recording.Record_Reported (D);
   end Record_Reported;

   function Reported return Diagnostic_List
   is (Aclida.CLI.Recording.Reported);

   procedure Clear_Reported is
   begin
      Aclida.CLI.Recording.Clear_Reported;
   end Clear_Reported;

   --  The numbering operation of Recording.Set_Sequence: only this package sees
   --  the private part of Diagnostic.
   procedure Apply_Sequence (D : in out Diagnostic; Number : Sequence_Number) is
   begin
      D.Recorded_As := Number;
   end Apply_Sequence;

begin
   Aclida.CLI.Recording.Install_Sequence_Setter (Apply_Sequence'Access);
end Aclida.CLI.Diagnostics;
