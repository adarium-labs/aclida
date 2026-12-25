-------------------------------------------------------------------------------
--  Aclida.CLI.Diagnostics - Diagnostic Values (Errors and Warnings as Data)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Diagnostics
--
--  Purpose: The value that every usage error and warning of the framework
--  is, before it is rendered (ADR-0030).  It holds as data every piece that
--  a renderer shows: severity, a stable code, the message (untranslated
--  msgid, msgctxt and parameters beside the translated text), spans over the
--  argv tokens, help and note lines, the argv, the command path and the
--  exit code.  The terminal renderer (Aclida.CLI.Diagnostics.Rendering) is
--  one consumer; a structured renderer (KI-019) can be another.
--
--  Responsibilities:
--    * Build a diagnostic (Error, Warning, Add_Span, Add_Help, Add_Note).
--    * Let an application point a diagnostic at a captured argument handle
--      (Point_At, ADR-0015); Root_Command resolves the handle to its tokens.
--    * Keep an ordered list of diagnostics (Diagnostic_List).
--
--  Design Notes:
--    * Span.Token is the argv index (0 = the program name) of the argv
--      stored in the diagnostic, after shortcut expansion.  First .. Last is
--      a code-point range inside that token; 0 .. 0 covers the whole token.
--      An insertion span is a point after its token (something missing).
--    * The exit code is Aclida.Defaults.Exit_Usage_Error unless set
--      explicitly; Root_Command maps the default to the usage code of the
--      exit-code style (FUNC-DIAG-011).
--
--  External Effects: None.
--  Thread Safety:   Values, except the reported list and the recording
--                   counter of the current run (Aclida.CLI.Recording),
--                   process-wide like Run itself.
--  SPARK Status:    SPARK_Mode Off (Ada.Containers vectors, argument
--                   handles; no proof obligations).
--
--  Requirements Coverage:
--    - FUNC-DIAG-001: diagnostic value  @relation(FUNC-DIAG-001)
--    - FUNC-DIAG-006: ordered list       @relation(FUNC-DIAG-006)
--    - FUNC-DIAG-009: application API    @relation(FUNC-DIAG-009)
--
--  Architecture:
--    - ADR-0030: Diagnostic value separate from rendering (primary)
--    - ADR-0015: captured handles, no name or index lookup
--    - ADR-0027: translation seam (Translated_Text)

with Ada.Containers.Indefinite_Vectors;
with Ada.Containers.Vectors;
with Aclida.CLI.Arguments;
with Aclida.CLI.I18n;
with Aclida.UTF_8;

private with Aclida.UTF_8_Storage;

package Aclida.CLI.Diagnostics
  with SPARK_Mode => Off
is

   subtype Translated_Text is Aclida.CLI.I18n.Translated_Text;

   --  The empty text (no label).
   No_Text : Translated_Text renames Aclida.CLI.I18n.No_Text;

   ---------------------------------------------------------------------------
   --  Strings
   ---------------------------------------------------------------------------

   --  The ordered UTF-8 texts of the argv and of the command path.
   package String_Lists is new
     Ada.Containers.Indefinite_Vectors (Index_Type => Positive, Element_Type => Aclida.UTF_8.UTF_8_String);

   subtype String_List is String_Lists.Vector;

   ---------------------------------------------------------------------------
   --  Spans  @relation(FUNC-DIAG-001)
   ---------------------------------------------------------------------------

   type Severity_Level is (Error, Warning);

   type Span_Kind is (Primary, Secondary);

   --  One marked place on the command line.
   type Span is record
      Kind      : Span_Kind := Primary;
      Token     : Natural := 0;        --  argv index, 0 = program name
      First     : Natural := 0;        --  code-point range in the token,
      Last      : Natural := 0;        --  0 .. 0 = the whole token
      Insertion : Boolean := False;    --  a point after the token
      Label     : Translated_Text := No_Text;
   end record;

   --  A span over the whole token Token.
   function Token_Span (Token : Natural; Kind : Span_Kind := Primary; Label : Translated_Text := No_Text) return Span
   is ((Kind => Kind, Token => Token, First => 0, Last => 0, Insertion => False, Label => Label));

   --  An insertion point after the token Token.
   function Insertion_Span
     (Token : Natural; Kind : Span_Kind := Primary; Label : Translated_Text := No_Text) return Span
   is ((Kind => Kind, Token => Token, First => 0, Last => 0, Insertion => True, Label => Label));

   ---------------------------------------------------------------------------
   --  Diagnostic  @relation(FUNC-DIAG-001)
   ---------------------------------------------------------------------------

   type Diagnostic is private;

   --  An error with its stable kebab-case code and message.
   function Error (Code : Aclida.UTF_8.UTF_8_String; Message : Translated_Text) return Diagnostic;

   --  An error with an application message (shown as is).
   --  @relation(FUNC-DIAG-009)
   function Error (Code : Aclida.UTF_8.UTF_8_String; Message : Aclida.UTF_8.UTF_8_String) return Diagnostic;

   --  A warning (never changes the exit code, FUNC-DIAG-011).
   function Warning (Code : Aclida.UTF_8.UTF_8_String; Message : Translated_Text) return Diagnostic;

   --  A warning with an application message.
   function Warning (Code : Aclida.UTF_8.UTF_8_String; Message : Aclida.UTF_8.UTF_8_String) return Diagnostic;

   procedure Set_Message (D : in out Diagnostic; Message : Translated_Text);

   --  Overrides the severity of an already built diagnostic (the rule
   --  diagnostics of FUNC-VAL-014 carry a Warning severity,
   --  llr_9_val.16).
   procedure Set_Severity (D : in out Diagnostic; Severity : Severity_Level);

   procedure Add_Span (D : in out Diagnostic; S : Span);

   --  The fixed marker shown in place of every value token of an effectively
   --  sensitive argument in the command-line excerpt (llr_15_diagnostics.14,
   --  A86).  Never a raw value.
   Redacted_Marker : constant String := "***";

   --  Mark an argv token as redacted: the renderer shows Redacted_Marker in
   --  its place and keeps the span carets and underlines aligned with the
   --  redacted excerpt.
   procedure Add_Redacted_Token (D : in out Diagnostic; Token : Natural);

   function Is_Redacted (D : Diagnostic; Token : Natural) return Boolean;

   procedure Add_Help (D : in out Diagnostic; Text : Translated_Text);

   --  Application help line (shown as is).
   procedure Add_Help (D : in out Diagnostic; Text : Aclida.UTF_8.UTF_8_String);

   procedure Add_Note (D : in out Diagnostic; Text : Translated_Text);

   --  Application note line (shown as is).
   procedure Add_Note (D : in out Diagnostic; Text : Aclida.UTF_8.UTF_8_String);

   --  What a highlighted piece of text is, for the styles of the renderer
   --  (clap): an option or command name (bold), the rejected value
   --  (yellow), an allowed or suggested value (green).  @relation(FUNC-DIAG-002)
   type Highlight_Role is (Highlight_Name, Highlight_Invalid, Highlight_Valid);

   --  One highlighted text of a diagnostic: its text and its role.  The
   --  representation is private (decision A-U5c-10); read it with Get_Text
   --  and Get_Role.
   type Highlight is private;

   function Get_Text (H : Highlight) return Aclida.UTF_8.UTF_8_String;

   function Get_Role (H : Highlight) return Highlight_Role;

   --  Mark Text with Role where it appears between single quotes in the
   --  message or in a help or note line.  The renderer also marks, by
   --  itself, the text of the primary spans (rejected) and the quoted
   --  names that start with "-" or "<" (names).
   procedure Add_Highlight (D : in out Diagnostic; Text : Aclida.UTF_8.UTF_8_String; Role : Highlight_Role);

   function Highlight_Count (D : Diagnostic) return Natural;

   function Highlight_At (D : Diagnostic; Index : Positive) return Highlight
   with Pre => Index <= Highlight_Count (D);

   --  Point the diagnostic at a captured argument handle (ADR-0015).  The
   --  run maps the handle to its tokens (the option word and its value, or
   --  the positional value) when the diagnostic is reported.
   --  @relation(FUNC-DIAG-009)
   procedure Point_At
     (D       : in out Diagnostic;
      Handle  : Aclida.CLI.Arguments.Argument_Access;
      Label   : Translated_Text := No_Text;
      Primary : Boolean := True);

   --  Point_At with an application label.
   procedure Point_At
     (D       : in out Diagnostic;
      Handle  : Aclida.CLI.Arguments.Argument_Access;
      Label   : Aclida.UTF_8.UTF_8_String;
      Primary : Boolean := True);

   --  The code that Run returns for this diagnostic (an error only).
   --  @relation(FUNC-DIAG-009) @relation(FUNC-DIAG-011)
   procedure Set_Exit_Code (D : in out Diagnostic; Code : Integer);

   procedure Set_Argv (D : in out Diagnostic; Argv : String_List);

   procedure Set_Command_Path (D : in out Diagnostic; Path : String_List);

   ---------------------------------------------------------------------------
   --  Accessors
   ---------------------------------------------------------------------------

   function Severity (D : Diagnostic) return Severity_Level;

   function Code (D : Diagnostic) return Aclida.UTF_8.UTF_8_String;

   function Message (D : Diagnostic) return Translated_Text;

   function Span_Count (D : Diagnostic) return Natural;

   function Span_At (D : Diagnostic; Index : Positive) return Span
   with Pre => Index <= Span_Count (D);

   function Help_Count (D : Diagnostic) return Natural;

   function Help_At (D : Diagnostic; Index : Positive) return Translated_Text
   with Pre => Index <= Help_Count (D);

   function Note_Count (D : Diagnostic) return Natural;

   function Note_At (D : Diagnostic; Index : Positive) return Translated_Text
   with Pre => Index <= Note_Count (D);

   function Argv (D : Diagnostic) return String_List;

   function Command_Path (D : Diagnostic) return String_List;

   function Exit_Code (D : Diagnostic) return Integer;

   function Has_Explicit_Exit_Code (D : Diagnostic) return Boolean;

   ---------------------------------------------------------------------------
   --  Recording order
   ---------------------------------------------------------------------------

   --  The order in which the failures of a run were recorded. A failure takes the
   --  next number when it is RECORDED: Append_New (a binding error), Record_Reported
   --  (what a handler, a hook or the help command reports, whether or not the
   --  diagnostic had a number before) and, for a failure that is not a diagnostic
   --  (a hook rejection, a provider that raised), the framework. The numbers of a
   --  run only grow, and they restart only when the framework starts a run. A client
   --  cannot choose a number: there is no setter, Append keeps the number of the copy
   --  it is given only in a list of the client's own, Replace_Element keeps the
   --  number of the entry it replaces, and the framework operations that set the
   --  counter or put a saved list back (Aclida.CLI.Recording) are a private child that
   --  client code cannot name. Whoever merges lists still sorts on Sequence. The
   --  counter saturates at the largest number (Successor): later failures then tie
   --  with it, and stay in the order they were recorded.
   type Sequence_Number is new Long_Long_Integer range 0 .. Long_Long_Integer'Last;

   --  The number after N: N + 1, or N itself at the largest number (total, no
   --  overflow).
   function Successor (N : Sequence_Number) return Sequence_Number
   is (if N = Sequence_Number'Last then N else N + 1);

   --  The number of D, 0 when it was never recorded.
   function Sequence (D : Diagnostic) return Sequence_Number;

   --  Argv index of the first primary span, or of the first span, or
   --  Natural'Last when the diagnostic has no span: the sort key of
   --  FUNC-DIAG-006.
   function Primary_Token (D : Diagnostic) return Natural;

   ---------------------------------------------------------------------------
   --  Pending handle points (resolved by Root_Command)
   ---------------------------------------------------------------------------

   type Pending_Point is record
      Handle  : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Label   : Translated_Text := No_Text;
      Primary : Boolean := True;
   end record;

   function Pending_Count (D : Diagnostic) return Natural;

   function Pending_At (D : Diagnostic; Index : Positive) return Pending_Point
   with Pre => Index <= Pending_Count (D);

   procedure Clear_Pending (D : in out Diagnostic);

   ---------------------------------------------------------------------------
   --  Diagnostic lists  @relation(FUNC-DIAG-006)
   ---------------------------------------------------------------------------

   type Diagnostic_List is private;

   Empty_List : constant Diagnostic_List;

   --  Add a COPY of D: it keeps its number. A diagnostic without one (never
   --  recorded) takes the next.
   procedure Append (List : in out Diagnostic_List; D : Diagnostic);

   --  Add D as a NEW failure: it takes the next number, whatever it had before.
   procedure Append_New (List : in out Diagnostic_List; D : Diagnostic);

   function Length (List : Diagnostic_List) return Natural;

   function Element (List : Diagnostic_List; Index : Positive) return Diagnostic
   with Pre => Index <= Length (List);

   --  The entry keeps the number of the one it replaces: replacing a diagnostic does
   --  not change when its place in the list was recorded.
   procedure Replace_Element (List : in out Diagnostic_List; Index : Positive; D : Diagnostic)
   with Pre => Index <= Length (List);

   procedure Clear (List : in out Diagnostic_List);

   --  Stable sort by Primary_Token (diagnostics without a span last, in
   --  their order).
   procedure Sort_By_Position (List : in out Diagnostic_List);

   --  True when the list holds at least one error.
   function Has_Errors (List : Diagnostic_List) return Boolean;

   ---------------------------------------------------------------------------
   --  Reported diagnostics of the current run  @relation(FUNC-DIAG-009)
   ---------------------------------------------------------------------------

   --  Aclida.CLI.Context.Report records a handler's diagnostic here;
   --  Root_Command renders the list after the handler and starts it empty at
   --  each run.  Process-wide, like the active translation seam. The list is held
   --  by Aclida.CLI.Recording, which only the framework can name.

   --  Record D as a new reported failure: it takes the next recording number,
   --  whether or not D had one (a copy reported again is a new failure).
   procedure Record_Reported (D : Diagnostic);

   --  A copy of what has been reported so far in the run, in recording order.
   function Reported return Diagnostic_List;

   --  Remove what has been reported. The recording numbers do not restart, so
   --  what is reported next still comes after everything recorded before.
   procedure Clear_Reported;

private

   package Span_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Span);

   package Natural_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Natural);

   package Text_Vectors is new
     Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Translated_Text, "=" => Aclida.CLI.I18n."=");

   package Pending_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Pending_Point);

   type Highlight is record
      Text : Aclida.UTF_8_Storage.Stored_String;
      Role : Highlight_Role := Highlight_Name;
   end record;

   package Highlight_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Highlight);

   DEFAULT_EXIT_CODE : constant := 2;

   type Diagnostic is record
      Severity      : Severity_Level := Error;
      Code          : Aclida.UTF_8_Storage.Stored_String;
      Message       : Translated_Text := No_Text;
      Spans         : Span_Vectors.Vector;
      Helps         : Text_Vectors.Vector;
      Notes         : Text_Vectors.Vector;
      Argv          : String_List;
      Command_Path  : String_List;
      Exit_Code     : Integer := DEFAULT_EXIT_CODE;
      Explicit_Exit : Boolean := False;
      Pending       : Pending_Vectors.Vector;
      Highlights    : Highlight_Vectors.Vector;
      Redacted      : Natural_Vectors.Vector;
      Recorded_As   : Sequence_Number := 0;
   end record;

   package Diagnostic_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Diagnostic);

   type Diagnostic_List is record
      Items : Diagnostic_Vectors.Vector;
   end record;

   Empty_List : constant Diagnostic_List := (Items => Diagnostic_Vectors.Empty_Vector);

end Aclida.CLI.Diagnostics;
