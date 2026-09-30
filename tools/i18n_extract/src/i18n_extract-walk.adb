-------------------------------------------------------------------------------
--  I18n_Extract.Walk - Seam Call Scan of One Analysis Unit
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Directories;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;

with Langkit_Support.Slocs; use Langkit_Support.Slocs;
with Langkit_Support.Text;  use Langkit_Support.Text;

with Libadalang.Analysis; use Libadalang.Analysis;
with Libadalang.Common;   use Libadalang.Common;

with I18n_Extract.Pot;

package body I18n_Extract.Walk is

   ------------------------------------------------------------------
   --  Run state
   ------------------------------------------------------------------

   Current_File : Unbounded_String;
   --  The #: reference file form of the unit scanned last.

   Failures : Unbounded_String;
   --  Accumulated extraction-failure reports (empty when none).

   Failed : Boolean := False;

   procedure Fail (File : String; Line : Positive; Reason : String);
   --  Record one extraction failure.
   --  @param File The #: reference file
   --  @param Line The source line of the offending call
   --  @param Reason A one-line description

   procedure Fail (File : String; Line : Positive; Reason : String) is
   begin
      Failed := True;
      Append (Failures, File);
      Append (Failures, ":");
      Append (Failures, Line'Image (2 .. Line'Image'Last));
      Append (Failures, ": ");
      Append (Failures, Reason);
      Append (Failures, Character'Val (16#0A#));
   end Fail;

   ------------------------------------------------------------------
   --  Static string extraction
   ------------------------------------------------------------------

   --  Raised when an actual cannot be certified static.  Never escapes
   --  Static_String: callers catch it and classify the site.
   Not_Static : exception;

   function Static_String (Of_Expr : Expr) return String;
   --  The bytes of a string actual when it is built from string literals
   --  only: string literals, String' (…) qualifiers, parenthesizations,
   --  "&" chains and String_Types.To_String_Type (…) wrappers.  Raises
   --  Not_Static for anything else (identifiers, function calls, …).
   --  @param Of_Expr The actual expression
   --  @return Its concatenated literal bytes
   --  @exception Not_Static The expression is not a static string

   function Static_String (Of_Expr : Expr) return String is
   begin
      if Of_Expr.Is_Null then
         raise Not_Static;
      end if;

      case Of_Expr.Kind is
         when Ada_Paren_Expr     =>
            return Static_String (Of_Expr.As_Paren_Expr.F_Expr);

         when Ada_Qual_Expr      =>
            return Static_String (Of_Expr.As_Qual_Expr.F_Suffix);

         when Ada_String_Literal =>
            declare
               Raw : constant String := To_UTF8 (Of_Expr.As_Ada_Node.Text);
            begin
               if Raw'Length >= 2 and then Raw (Raw'First) = '"' and then Raw (Raw'Last) = '"' then
                  return Raw (Raw'First + 1 .. Raw'Last - 1);
               else
                  raise Not_Static;
               end if;
            end;

         when Ada_Concat_Op      =>
            declare
               Op       : constant Concat_Op := Of_Expr.As_Concat_Op;
               Operands : constant Expr_Array := Op.P_Operands;
               Acc      : Unbounded_String := Null_Unbounded_String;
            begin
               if Operands'Length = 0 then
                  raise Not_Static;
               end if;
               for E of Operands loop
                  Append (Acc, Static_String (E));
               end loop;
               return To_String (Acc);
            end;

         when Ada_Call_Expr      =>
            --  The only call that preserves staticness is the String_Type
            --  constructor String_Types.To_String_Type (<literal>).
            declare
               Call : constant Call_Expr := Of_Expr.As_Call_Expr;
               Decl : Basic_Decl;
            begin
               if Call.F_Name.Is_Null then
                  raise Not_Static;
               end if;

               Decl := Call.F_Name.P_Referenced_Decl;

               if not Decl.Is_Null
                 and then To_UTF8 (Decl.P_Fully_Qualified_Name) = "String_Types.To_String_Type"
                 and then not Call.F_Suffix.Is_Null
                 and then Call.F_Suffix.Kind in Ada_Basic_Assoc_List
                 and then Integer (Call.F_Suffix.Children_Count) = 1
               then
                  return Static_String (As_Param_Assoc (Call.F_Suffix.Child (1)).F_R_Expr);
               end if;

               raise Not_Static;
            exception
               when Property_Error | Precondition_Failure =>
                  raise Not_Static;
            end;

         when others             =>
            raise Not_Static;
      end case;
   end Static_String;

   ------------------------------------------------------------------
   --  Call recognition
   ------------------------------------------------------------------

   function Callee_Name (Call : Call_Expr) return String;
   --  The fully qualified name of the subprogram a call reaches, resolved
   --  through qualifications and local renames (P_Referenced_Decl).  Empty
   --  when the call target cannot be resolved.
   --  @param Call The call expression
   --  @return The canonical callee name, or ""

   function Callee_Name (Call : Call_Expr) return String is
   begin
      if Call.F_Name.Is_Null then
         return "";
      end if;

      declare
         Decl : Basic_Decl;
      begin
         Decl := Call.F_Name.P_Referenced_Decl;
         if Decl.Is_Null then
            return "";
         end if;
         return To_UTF8 (Decl.P_Fully_Qualified_Name);
      exception
         when Property_Error | Precondition_Failure =>
            return "";
      end;
   end Callee_Name;

   function Classification (Name : String) return Consultation_Kind;
   --  Map a canonical callee name onto the consultation it is, when it is
   --  one of the four Call_Sites helpers.
   --  @param Name The canonical callee name
   --  @return The consultation, or R_None

   function Classification (Name : String) return Consultation_Kind is
      Prefix : constant String := "Aclida.CLI.I18n.Call_Sites.";
   begin
      if Name = Prefix & "Tr" then
         return R_Tr;
      elsif Name = Prefix & "Tr_Template" or else Name = Prefix & "Tr_Text" then
         --  Tr_Text (ADR-0030) has Tr_Template's formals and msgid rules.
         return R_Tr_Template;
      elsif Name = Prefix & "Tr_Template_ST" then
         return R_Tr_Template_ST;
      elsif Name = Prefix & "Tr_Plural" or else Name = Prefix & "Tr_Text_Plural" then
         return R_Tr_Plural;
      else
         return R_None;
      end if;
   end Classification;

   ------------------------------------------------------------------
   --  Actuals
   ------------------------------------------------------------------

   --  One actual as found on the call: the formal it binds to and its
   --  expression, wrapped in the static / dynamic distinction.
   type Actual_Value (Static : Boolean := False) is record
      case Static is
         when True =>
            Text : Unbounded_String;

         when False =>
            null;
      end case;
   end record;

   --  The formal name each actual binds to.  Positional actuals take the
   --  formal at their index in this fixed, documented order (the same
   --  order as the Call_Sites spec); named ones their designator.
   type Formal_Names is array (Positive range <>) of Unbounded_String;

   Tr_Formals          : constant Formal_Names := [To_Unbounded_String ("Msgid"), To_Unbounded_String ("Ctxt")];
   Tr_Template_Formals : constant Formal_Names :=
     [To_Unbounded_String ("Msgid"),
      To_Unbounded_String ("Ctxt"),
      To_Unbounded_String ("Params"),
      To_Unbounded_String ("Default")];
   Tr_Plural_Formals   : constant Formal_Names :=
     [To_Unbounded_String ("Msgid"),
      To_Unbounded_String ("Msgid_Plural"),
      To_Unbounded_String ("Ctxt"),
      To_Unbounded_String ("N"),
      To_Unbounded_String ("Params"),
      To_Unbounded_String ("Default")];

   function Formals_For (Kind : Consultation_Kind) return Formal_Names;
   --  The formal order of a consultation (Tr_Template_ST shares
   --  Tr_Template's shape).
   --  @param Kind The consultation
   --  @return Its ordered formal names

   function Formals_For (Kind : Consultation_Kind) return Formal_Names is
   begin
      case Kind is
         when R_Tr                             =>
            return Tr_Formals;

         when R_Tr_Template | R_Tr_Template_ST =>
            return Tr_Template_Formals;

         when R_Tr_Plural                      =>
            return Tr_Plural_Formals;

         when R_None                           =>
            return Tr_Formals;
      end case;
   end Formals_For;

   function Actual_Of (Assoc : Param_Assoc) return Actual_Value;
   --  Certify one actual expression: a static string when it is built
   --  from literals only, dynamic otherwise.
   --  @param Assoc The association
   --  @return The certified actual

   function Actual_Of (Assoc : Param_Assoc) return Actual_Value is
   begin
      begin
         return (Static => True, Text => To_Unbounded_String (Static_String (Assoc.F_R_Expr)));
      exception
         when Not_Static =>
            return (Static => False);
      end;
   end Actual_Of;

   procedure Record_Site (Kind : Consultation_Kind; Call : Call_Expr; Line : Positive);
   --  Read one Call_Sites consultation, classify it and feed the
   --  skeleton (framework entry) or the application-catalogue trailer
   --  (application site).  A framework msgid that is not static is an
   --  extraction failure.
   --  @param Kind The consultation
   --  @param Call The call expression
   --  @param Line The 1-based source line of the call

   procedure Record_Site (Kind : Consultation_Kind; Call : Call_Expr; Line : Positive) is
      Msgctxt      : Unbounded_String;
      Msgid        : Actual_Value;
      Msgid_Plural : Actual_Value;
      Ctxt_Static  : Boolean := False;
   begin
      if Call.F_Suffix.Is_Null or else Call.F_Suffix.Kind not in Ada_Basic_Assoc_List then
         return;
      end if;

      declare
         Suffix  : constant Ada_Node := Call.F_Suffix;
         Formals : constant Formal_Names := Formals_For (Kind);
         Index   : Positive := 1;
      begin
         for I in 1 .. Integer (Suffix.Children_Count) loop
            declare
               Assoc  : constant Param_Assoc := As_Param_Assoc (Suffix.Child (I));
               Formal : constant Unbounded_String :=
                 (if not Assoc.F_Designator.Is_Null
                  then To_Unbounded_String (To_UTF8 (Assoc.F_Designator.Text))
                  elsif Index <= Formals'Length
                  then Formals (Formals'First + Index - 1)
                  else Null_Unbounded_String);
               F      : constant String := To_String (Formal);
            begin
               Index := Index + 1;

               if F = "Msgid" then
                  Msgid := Actual_Of (Assoc);
               elsif F = "Ctxt" then
                  Ctxt_Static := Actual_Of (Assoc).Static;
                  if Ctxt_Static then
                     Msgctxt := Actual_Of (Assoc).Text;
                  end if;
               elsif F = "Msgid_Plural" then
                  Msgid_Plural := Actual_Of (Assoc);
               end if;
            end;
         end loop;
      end;

      --  Classification (FUNC-I18N-006):
      --    * framework catalogue — a static msgid; the entry is emitted.
      --    * application catalogue — a dynamic msgid on a plain/contextual
      --      consultation (IR-carried "app-text" pass-through, an
      --      Aclida.Defaults.Config-derived title/label, or a
      --      Tr_Template_ST Config-composed template); noted as a comment.
      --    * extraction failure — a dynamic msgid where the framework owns
      --      the message (the plural tuple): the framework msgid must be
      --      statically extractable.

      if not Ctxt_Static then
         Fail (To_String (Current_File), Line, "non-static msgctxt on a Call_Sites consultation");
         return;
      end if;

      if Kind = R_Tr_Plural then
         if not Msgid.Static or else not Msgid_Plural.Static then
            Fail (To_String (Current_File), Line, "non-static framework plural msgid (must be built from literals)");
         else
            I18n_Extract.Pot.Add
              (Ctxt         => To_String (Msgctxt),
               Msgid        => To_String (Msgid.Text),
               Msgid_Plural => To_String (Msgid_Plural.Text),
               Ref_File     => To_String (Current_File),
               Ref_Line     => Line);
         end if;
         return;
      end if;

      if Msgid.Static then
         I18n_Extract.Pot.Add
           (Ctxt     => To_String (Msgctxt),
            Msgid    => To_String (Msgid.Text),
            Ref_File => To_String (Current_File),
            Ref_Line => Line);
      else
         I18n_Extract.Pot.Note_Application_Site (To_String (Current_File), Line);
      end if;
   end Record_Site;

   ------------------------------------------------------------------
   --  Traversal
   ------------------------------------------------------------------

   function Scan (Node : Ada_Node'Class) return Visit_Status;

   function Scan (Node : Ada_Node'Class) return Visit_Status is
   begin
      if Node.Is_Null or else Node.Kind /= Ada_Call_Expr then
         return Into;
      end if;

      declare
         Call : constant Call_Expr := As_Call_Expr (Node);
         Kind : constant Consultation_Kind := Classification (Callee_Name (Call));
      begin
         if Kind /= R_None then
            declare
               Sloc : constant Source_Location_Range := Sloc_Range (Node);
            begin
               Record_Site (Kind, Call, Positive (Sloc.Start_Line));
            end;
         end if;
      end;

      return Into;
   end Scan;

   ----------
   -- Unit --
   ----------

   procedure Unit (Base_Dir : String; Source : Analysis_Unit) is
   begin
      declare
         Name : constant String := Source.Get_Filename;
      begin
         if Base_Dir /= "" then
            declare
               Full   : constant String := Ada.Directories.Full_Name (Name);
               Prefix : constant String := (if Base_Dir (Base_Dir'Last) = '/' then Base_Dir else Base_Dir & '/');
            begin
               if Full'Length > Prefix'Length and then Full (Full'First .. Full'First + Prefix'Length - 1) = Prefix then
                  Current_File := To_Unbounded_String (Full (Full'First + Prefix'Length .. Full'Last));
               else
                  Current_File := To_Unbounded_String (Name);
               end if;
            end;
         else
            Current_File := To_Unbounded_String (Name);
         end if;

         --  The Call_Sites package body is the seam's own definition, not a
         --  call site: its Tr_Template forwards to Tr_Template_ST with a
         --  formal msgctxt, which is internal plumbing.  Skip it.
         if Ada.Directories.Base_Name (Name) = "aclida-cli-i18n-call_sites"
           or else Ada.Directories.Base_Name (Name) = "aclida-cli-i18n-call_sites.adb"
           or else Ada.Directories.Base_Name (Name) = "aclida-cli-i18n-call_sites.ads"
         then
            return;
         end if;
      end;

      if not Source.Root.Is_Null then
         Source.Root.Traverse (Scan'Access);
      end if;
   end Unit;

   function Extraction_Failed return Boolean
   is (Failed);

   procedure Report_Failures is
   begin
      if Failures /= Null_Unbounded_String then
         Ada.Text_IO.Put (Ada.Text_IO.Standard_Error, To_String (Failures));
      end if;
   end Report_Failures;

end I18n_Extract.Walk;
