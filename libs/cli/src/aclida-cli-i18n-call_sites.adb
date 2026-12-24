-------------------------------------------------------------------------------
--  Aclida.CLI.I18n.Call_Sites - Seam Consultation Helpers for Call Sites
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-I18N-003)
--    @relation(FUNC-I18N-004)

with Ada.Exceptions;

with Aclida.CLI.Text_Seam;
with Aclida.CLI.Translator_Failure;
with String_Types; use String_Types;

package body Aclida.CLI.I18n.Call_Sites is

   --  The UTF-8 text of a parameter.
   function To_Param (Text : Aclida.UTF_8.UTF_8_String) return Param_Value is
   begin
      return (Text => Aclida.UTF_8_Storage.To_Stored (Text));
   end To_Param;

   --  The UTF-8 text of a String_Type value (total: Message_Text_Of, A-U5b-23).
   function Utf (Item : String_Type) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.CLI.Text_Seam.Message_Text_Of (Item);
   end Utf;

   --  Record a raising translator (ADR-0042, record-and-contain).  Total: it
   --  raises nothing.  The guard is set first, so no later failure below can
   --  leave the translator enabled.  The observer, when one is installed,
   --  receives the exception name and a bounded message; the message is bounded
   --  before any conversion, and the conversions are made only when an observer
   --  is installed.  An observer that raises is ignored: the guard stays set and
   --  the caller returns its default.  Calls no translator, so it cannot recurse.
   --  Redacted is True when the failing consultation carried a sensitive value
   --  (llr_16_i18n.11): the report then masks the exception message.
   procedure Contain (Occurrence : Ada.Exceptions.Exception_Occurrence; Redacted : Boolean) is
   begin
      Aclida.CLI.Translator_Failure.Set_Translator_Disabled (True);

      if Aclida.CLI.Translator_Failure.Current_Observer /= null then
         declare
            Observer : constant Aclida.CLI.I18n.Failure_Observer := Aclida.CLI.Translator_Failure.Current_Observer;
            --  Redacted before it is bounded, so that the cut cannot leave the beginning of a value.
            Whole    : constant String_Type :=
              (if Redacted
               then To_String_Type (Aclida.CLI.Translator_Failure.Redaction_Marker)
               else
                 Aclida.CLI.Translator_Failure.Redact_Text
                   (To_String_Type (Ada.Exceptions.Exception_Message (Occurrence))));
            --  The longest complete UTF-8 prefix within Max_Failure_Text octets (A-U5c-5).
            Message  : constant Aclida.UTF_8.UTF_8_String :=
              Aclida.CLI.Translator_Failure.Bounded_Message (Utf (Whole));
         begin
            Observer.all (Ada.Exceptions.Exception_Name (Occurrence), Message);
         end;
      end if;
   exception
      when others =>
         --  Total under the containment contract: whatever the observer, the
         --  conversions or the allocations raise is dropped here.
         null;
   end Contain;

   --  The one consultation point of every helper (ADR-0042, section 3.1).
   --  Identity after the first failure of the run (Default, no call).  The
   --  translator is handed the request with each sensitive parameter redacted
   --  (llr_16_i18n.11): equal to a registered value, or a whole delimited occurrence of it.
   --  A raising translator is re-raised under Propagate
   --  (standalone Generate_Help) or contained under Fallback: the helper
   --  returns its own Default and the failure is recorded.
   function Consult
     (Request : Aclida.CLI.I18n.Translation_Request; Default : Aclida.UTF_8.UTF_8_String)
      return Aclida.UTF_8.UTF_8_String is
   begin
      if Aclida.CLI.Translator_Failure.Translator_Disabled or else not Aclida.CLI.I18n.Active_Translation_Installed then
         return Default;
      end if;

      declare
         Safe     : Aclida.CLI.I18n.Translation_Request := Request;
         Redacted : Boolean := False;
      begin
         begin
            Aclida.CLI.Translator_Failure.Redact (Safe, Redacted);
            declare
               Translated : constant Aclida.UTF_8.UTF_8_String := Aclida.CLI.I18n.Translate (Safe);
            begin
               --  gettext rule (llr_16_i18n.3): an empty translation is not a
               --  translation, so the default text is used.  This is the one
               --  place where the rule lives; every helper consults through here.
               if Translated'Length = 0 then
                  return Default;
               end if;
               return Translated;
            end;
         exception
            when E : others =>
               if Aclida.CLI.Translator_Failure.Current_Policy = Aclida.CLI.I18n.Propagate then
                  Ada.Exceptions.Reraise_Occurrence (E);
               end if;

               Contain (E, Redacted);
               return Default;
         end;
      end;
   end Consult;

   --  Route a non-parameterized framework-owned literal through the active
   --  seam: identity (msgid unchanged) when no callback is installed — the
   --  byte-identical default — otherwise the callback's result, rendered
   --  verbatim by the caller.
   --  @relation(FUNC-I18N-003) @relation(FUNC-I18N-004)
   function Tr (Msgid : Aclida.UTF_8.UTF_8_String; Ctxt : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
   begin
      return
        Consult
          (Aclida.CLI.I18n.Make_Request
             (Kind => Aclida.CLI.I18n.Message_Contextual, Msgid_Text => Msgid, Msgctxt_Text => Ctxt),
           Default => Msgid);
   end Tr;

   --  Build the request of a Message_Contextual consultation with Params.
   function Contextual_Request
     (Msgid : Aclida.UTF_8.UTF_8_String; Ctxt : Aclida.UTF_8.UTF_8_String; Params : Param_Array)
      return Aclida.CLI.I18n.Translation_Request
   is
      Request : Aclida.CLI.I18n.Translation_Request :=
        Aclida.CLI.I18n.Make_Request
          (Kind => Aclida.CLI.I18n.Message_Contextual, Msgid_Text => Msgid, Msgctxt_Text => Ctxt);
   begin
      for I in Params'Range loop
         Aclida.CLI.I18n.Add_Param (Request, Aclida.UTF_8_Storage.Value (Params (I).Text));
      end loop;
      return Request;
   end Contextual_Request;

   --  Canonical-template consultation (decision D4): identity composition
   --  when no callback is active (byte-identical, template never
   --  surfaced); otherwise the (template, ordered params) request goes to
   --  the callback and its result is rendered verbatim.
   --  @relation(FUNC-I18N-003) @relation(FUNC-I18N-004)
   function Tr_Template
     (Msgid   : Aclida.UTF_8.UTF_8_String;
      Ctxt    : Aclida.UTF_8.UTF_8_String;
      Params  : Param_Array;
      Default : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
   begin
      if not Aclida.CLI.I18n.Active_Translation_Installed then
         return Default;
      end if;

      return Consult (Contextual_Request (Msgid, Ctxt, Params), Default);
   end Tr_Template;

   --  Plural consultation (ngettext shape, FUNC-I18N-006): count-driven
   --  composition when no callback is active (byte-identical, tuple never
   --  surfaced); otherwise the full (msgctxt, msgid, msgid_plural, N,
   --  params) request goes to the callback and its result is rendered
   --  verbatim.  No plural-rule table here (FUNC-I18N-004).
   --  @relation(FUNC-I18N-003) @relation(FUNC-I18N-004) @relation(FUNC-I18N-006)
   function Tr_Plural
     (Msgid        : Aclida.UTF_8.UTF_8_String;
      Msgid_Plural : Aclida.UTF_8.UTF_8_String;
      Ctxt         : Aclida.UTF_8.UTF_8_String;
      N            : Natural;
      Params       : Param_Array;
      Default      : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is
      Request : Aclida.CLI.I18n.Translation_Request :=
        Aclida.CLI.I18n.Make_Request
          (Kind              => Aclida.CLI.I18n.Message_Plural,
           Msgid_Text        => Msgid,
           Msgctxt_Text      => Ctxt,
           Msgid_Plural_Text => Msgid_Plural,
           Count             => N);
   begin
      if not Aclida.CLI.I18n.Active_Translation_Installed then
         return Default;
      end if;

      for I in Params'Range loop
         Aclida.CLI.I18n.Add_Param (Request, Aclida.UTF_8_Storage.Value (Params (I).Text));
      end loop;
      return Consult (Request, Default);
   end Tr_Plural;

   --  Record Msgid, Ctxt and Params (raw, not redacted: only the translator call is) beside Text.
   function Make_Text
     (Msgid  : Aclida.UTF_8.UTF_8_String;
      Ctxt   : Aclida.UTF_8.UTF_8_String;
      Params : Param_Array;
      Text   : Aclida.UTF_8.UTF_8_String) return Translated_Text
   is
      Result : Translated_Text := Aclida.CLI.I18n.Make_Translated (Msgid, Ctxt, Text);
   begin
      for I in Params'Range loop
         Aclida.CLI.I18n.Add_Text_Param (Result, Aclida.UTF_8_Storage.Value (Params (I).Text));
      end loop;
      return Result;
   end Make_Text;

   --  @relation(FUNC-DIAG-001) @relation(FUNC-I18N-004)
   function Tr_Text
     (Msgid   : Aclida.UTF_8.UTF_8_String;
      Ctxt    : Aclida.UTF_8.UTF_8_String;
      Params  : Param_Array;
      Default : Aclida.UTF_8.UTF_8_String) return Translated_Text is
   begin
      return Make_Text (Msgid, Ctxt, Params, Tr_Template (Msgid, Ctxt, Params, Default));
   end Tr_Text;

   --  @relation(FUNC-DIAG-001) @relation(FUNC-I18N-006)
   function Tr_Text_Plural
     (Msgid        : Aclida.UTF_8.UTF_8_String;
      Msgid_Plural : Aclida.UTF_8.UTF_8_String;
      Ctxt         : Aclida.UTF_8.UTF_8_String;
      N            : Natural;
      Params       : Param_Array;
      Default      : Aclida.UTF_8.UTF_8_String) return Translated_Text is
   begin
      return
        Make_Text
          (Msgid,
           Ctxt,
           Params,
           Tr_Plural
             (Msgid        => Msgid,
              Msgid_Plural => Msgid_Plural,
              Ctxt         => Ctxt,
              N            => N,
              Params       => Params,
              Default      => Default));
   end Tr_Text_Plural;

   function Opaque (Text : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
   begin
      return Utf (Aclida.CLI.Translator_Failure.Redact_Text (To_String_Type (Text)));
   end Opaque;

   --  @relation(FUNC-DIAG-001)
   function App_Text (Text : Aclida.UTF_8.UTF_8_String) return Translated_Text is
   begin
      return Aclida.CLI.I18n.Make_Translated ("", "", Text);
   end App_Text;

end Aclida.CLI.I18n.Call_Sites;
