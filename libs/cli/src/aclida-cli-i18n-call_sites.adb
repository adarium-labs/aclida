-------------------------------------------------------------------------------
--  Aclida.CLI.I18n.Call_Sites - Seam Consultation Helpers for Call Sites
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-I18N-003)
--    @relation(FUNC-I18N-004)

package body Aclida.CLI.I18n.Call_Sites is

   --  Route a non-parameterized framework-owned literal through the active
   --  seam: identity (msgid unchanged) when no callback is installed — the
   --  byte-identical default — otherwise the callback's result, rendered
   --  verbatim by the caller.
   --  @relation(FUNC-I18N-003) @relation(FUNC-I18N-004)
   function Tr (Msgid : String_Type; Ctxt : String) return String_Type is
   begin
      return
        Aclida.CLI.I18n.Translate
          (Aclida.CLI.I18n.Translation_Request'
             (Kind         => Aclida.CLI.I18n.Message_Contextual,
              Msgid        => Msgid,
              Msgctxt      => To_String_Type (Ctxt),
              Msgid_Plural => Empty_String,
              N            => 0,
              Params       => [others => Empty_String],
              Param_Count  => 0));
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

   --  String_Type-msgid variant: templates composed at run time from
   --  String_Type fragments (e.g. active Aclida.Defaults.Config values).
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
         return Aclida.CLI.I18n.Translate (Request);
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
         return Aclida.CLI.I18n.Translate (Request);
      end;
   end Tr_Plural;

   --  Record Msgid, Ctxt and Params (as-is) beside Text.
   function Make_Text
     (Msgid : String; Ctxt : String; Params : Param_Array; Text : String_Type) return Translated_Text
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

   --  @relation(FUNC-DIAG-001)
   function App_Text (Text : String_Type) return Translated_Text is
   begin
      return (Msgid => Empty_String, Msgctxt => Empty_String, Params => <>, Param_Count => 0, Text => Text);
   end App_Text;

end Aclida.CLI.I18n.Call_Sites;
