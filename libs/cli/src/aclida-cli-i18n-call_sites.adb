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

with Aclida.CLI.Translator_Failure;

package body Aclida.CLI.I18n.Call_Sites is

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
            Observer : constant Aclida.CLI.I18n.Failure_Observer :=
              Aclida.CLI.Translator_Failure.Current_Observer;
            Limit    : constant := Aclida.CLI.Translator_Failure.Max_Failure_Text;
            --  Redacted before it is bounded, so that the cut cannot leave the beginning of a value.
            Whole    : constant String_Type :=
              (if Redacted
               then To_String_Type (Aclida.CLI.Translator_Failure.Redaction_Marker)
               else
                 Aclida.CLI.Translator_Failure.Redact_Text
                   (To_String_Type (Ada.Exceptions.Exception_Message (Occurrence))));
         begin
            Observer.all
              (To_String_Type (Ada.Exceptions.Exception_Name (Occurrence)),
               (if Length (Whole) <= Limit then Whole else Slice (Whole, 1, Limit)));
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
   function Consult (Request : Aclida.CLI.I18n.Translation_Request; Default : String_Type) return String_Type is
   begin
      if Aclida.CLI.Translator_Failure.Translator_Disabled
        or else not Aclida.CLI.I18n.Active_Translation_Installed
      then
         return Default;
      end if;

      declare
         Safe     : Aclida.CLI.I18n.Translation_Request := Request;
         Redacted : Boolean := False;
      begin
         begin
            Aclida.CLI.Translator_Failure.Redact (Safe, Redacted);
            declare
               Translated : constant String_Type := Aclida.CLI.I18n.Translate (Safe);
            begin
               --  gettext rule (llr_16_i18n.3): an empty translation is not a
               --  translation, so the default text is used.  This is the one
               --  place where the rule lives; every helper consults through here.
               if Length (Translated) = 0 then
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
   function Tr (Msgid : String_Type; Ctxt : String) return String_Type is
   begin
      return
        Consult
          (Aclida.CLI.I18n.Translation_Request'
             (Kind         => Aclida.CLI.I18n.Message_Contextual,
              Msgid        => Msgid,
              Msgctxt      => To_String_Type (Ctxt),
              Msgid_Plural => Empty_String,
              N            => 0,
              Params       => [others => Empty_String],
              Param_Count  => 0),
           Default => Msgid);
   end Tr;

   --  Canonical-template consultation (decision D4): identity composition
   --  when no callback is active (byte-identical, template never
   --  surfaced); otherwise the (template, ordered params) request goes to
   --  the callback and its result is rendered verbatim.
   --  @relation(FUNC-I18N-003) @relation(FUNC-I18N-004)
   function Tr_Template (Msgid : String; Ctxt : String; Params : Param_Array; Default : String_Type) return String_Type
   is
   begin
      return Tr_Template_ST (To_String_Type (Msgid), Ctxt, Params, Default);
   end Tr_Template;

   --  String_Type-msgid variant: templates carried as String_Type
   --  fragments (e.g. the IR-carried pass-through sites).
   --  @relation(FUNC-I18N-003) @relation(FUNC-I18N-004)
   function Tr_Template_ST
     (Msgid : String_Type; Ctxt : String; Params : Param_Array; Default : String_Type) return String_Type is
   begin
      if not Aclida.CLI.I18n.Active_Translation_Installed then
         return Default;
      end if;

      declare
         Request : Aclida.CLI.I18n.Translation_Request :=
           (Kind         => Aclida.CLI.I18n.Message_Contextual,
            Msgid        => Msgid,
            Msgctxt      => To_String_Type (Ctxt),
            Msgid_Plural => Empty_String,
            N            => 0,
            Params       => [others => Empty_String],
            Param_Count  => Params'Length);
      begin
         for I in Params'Range loop
            Request.Params (I - Params'First + 1) := Params (I);
         end loop;
         return Consult (Request, Default);
      end;
   end Tr_Template_ST;

   --  Plural consultation (ngettext shape, FUNC-I18N-006): count-driven
   --  composition when no callback is active (byte-identical, tuple never
   --  surfaced); otherwise the full (msgctxt, msgid, msgid_plural, N,
   --  params) request goes to the callback and its result is rendered
   --  verbatim.  No plural-rule table here (FUNC-I18N-004).
   --  @relation(FUNC-I18N-003) @relation(FUNC-I18N-004) @relation(FUNC-I18N-006)
   function Tr_Plural
     (Msgid : String; Msgid_Plural : String; Ctxt : String; N : Natural; Params : Param_Array; Default : String_Type)
      return String_Type is
   begin
      if not Aclida.CLI.I18n.Active_Translation_Installed then
         return Default;
      end if;

      declare
         Request : Aclida.CLI.I18n.Translation_Request :=
           (Kind         => Aclida.CLI.I18n.Message_Plural,
            Msgid        => To_String_Type (Msgid),
            Msgctxt      => To_String_Type (Ctxt),
            Msgid_Plural => To_String_Type (Msgid_Plural),
            N            => N,
            Params       => [others => Empty_String],
            Param_Count  => Params'Length);
      begin
         for I in Params'Range loop
            Request.Params (I - Params'First + 1) := Params (I);
         end loop;
         return Consult (Request, Default);
      end;
   end Tr_Plural;

   --  Record Msgid, Ctxt and Params (raw, not redacted: only the translator call is) beside Text.
   function Make_Text (Msgid : String; Ctxt : String; Params : Param_Array; Text : String_Type) return Translated_Text
   is
      Result : Translated_Text :=
        (Msgid       => To_String_Type (Msgid),
         Msgctxt     => To_String_Type (Ctxt),
         Params      => [others => Empty_String],
         Param_Count => Params'Length,
         Text        => Text);
   begin
      for I in Params'Range loop
         Result.Params (I - Params'First + 1) := Params (I);
      end loop;
      return Result;
   end Make_Text;

   --  @relation(FUNC-DIAG-001) @relation(FUNC-I18N-004)
   function Tr_Text (Msgid : String; Ctxt : String; Params : Param_Array; Default : String_Type) return Translated_Text
   is
   begin
      return Make_Text (Msgid, Ctxt, Params, Tr_Template_ST (To_String_Type (Msgid), Ctxt, Params, Default));
   end Tr_Text;

   --  @relation(FUNC-DIAG-001) @relation(FUNC-I18N-006)
   function Tr_Text_Plural
     (Msgid : String; Msgid_Plural : String; Ctxt : String; N : Natural; Params : Param_Array; Default : String_Type)
      return Translated_Text is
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

   function Opaque (Text : String_Type) return String_Type is
   begin
      return Aclida.CLI.Translator_Failure.Redact_Text (Text);
   end Opaque;

   --  @relation(FUNC-DIAG-001)
   function App_Text (Text : String_Type) return Translated_Text is
   begin
      return (Msgid => Empty_String, Msgctxt => Empty_String, Params => <>, Param_Count => 0, Text => Text);
   end App_Text;

end Aclida.CLI.I18n.Call_Sites;
