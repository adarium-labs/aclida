-------------------------------------------------------------------------------
--  Showcase App I18n — French Stub Translation Catalog (I18N Demo)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Strings.Fixed;

with Aclida.CLI.I18n; use Aclida.CLI.I18n;

package body Showcase_App_I18n is

   --  Tiny French stub catalog (I18N-LOCALIZATION demo): one simple, one
   --  contextual and one parameterized entry.  The msgids are taken from
   --  the framework's published message inventory (tech-spec i18n.md
   --  4.6.C/G/J) so a real gettext catalog could be grafted here later.
   --
   --  Each row is a (msgctxt, msgid) pair with its French translation; the
   --  msgctxt is "" for plain gettext lookups.  Rows are tested in order by
   --  Catalog_Text, which returns "" when no row matches.
   function Catalog_Text
     (Key : Aclida.UTF_8.UTF_8_String; Ctxt : Aclida.UTF_8.UTF_8_String; Contextual : Boolean)
      return Aclida.UTF_8.UTF_8_String;

   function Catalog_Text
     (Key : Aclida.UTF_8.UTF_8_String; Ctxt : Aclida.UTF_8.UTF_8_String; Contextual : Boolean)
      return Aclida.UTF_8.UTF_8_String
   is
      --  Plain and plural requests match msgctxt-less rows only
      --  (gettext semantics: a msgctxt'd row and a bare msgid are distinct).
      Wanted_Ctxt : constant Aclida.UTF_8.UTF_8_String := (if Contextual then Ctxt else "");
   begin
      if Key = "Install a package from the registry" and then Wanted_Ctxt = "" then
         --  simple
         return "Installe un paquet depuis le registre";
      elsif Key = "Usage:" and then Wanted_Ctxt = "usage-prefix" then
         --  contextual
         return "Utilisation :";
      elsif Key = "a similar command exists: '{0}'" and then Wanted_Ctxt = "help" then
         --  parameterized
         return "une commande proche existe : '{0}'";
      end if;
      return "";
   end Catalog_Text;

   --  Host-side "{0}" expansion (FUNC-I18N-004): the framework passes the
   --  parameters AS-IS, unformatted, in the fixed documented per-msgid
   --  order, and never interpolates — substitution is the host i18n
   --  framework's job, demonstrated here in miniature.  Only the first
   --  parameter is used: this stub's only parameterized msgid has one slot.
   function Expand_First_Slot
     (Template : Aclida.UTF_8.UTF_8_String; Request : Aclida.CLI.I18n.Translation_Request)
      return Aclida.UTF_8.UTF_8_String;

   function Expand_First_Slot
     (Template : Aclida.UTF_8.UTF_8_String; Request : Aclida.CLI.I18n.Translation_Request)
      return Aclida.UTF_8.UTF_8_String
   is
      At_Slot : constant Natural := Ada.Strings.Fixed.Index (Template, String'("{0}"));
   begin
      if At_Slot = 0 or else Param_Count (Request) = 0 then
         return Template;
      end if;
      return Template (Template'First .. At_Slot - 1) & Param (Request, 1) & Template (At_Slot + 3 .. Template'Last);
   end Expand_First_Slot;

   function French_Text (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String;

   --  The catalog lookup of a request, as UTF-8 text.
   function French_Text (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
      Key  : constant Aclida.UTF_8.UTF_8_String := Msgid (Request);
      Text : constant Aclida.UTF_8.UTF_8_String :=
        Catalog_Text (Key, Msgctxt (Request), Request.Kind = Message_Contextual);
   begin
      --  Contextual requests (Message_Contextual) match on
      --  (msgctxt, msgid); plain and plural requests match on the bare
      --  msgid against msgctxt-less entries.  Message_Plural is not used by
      --  any framework msgid this slice; the stub simply falls back to the
      --  msgid text.
      if Text'Length = 0 then
         --  Not in catalog: return the msgid untranslated (byte-identical
         --  en-US source, FUNC-I18N-003 identity posture).
         return Key;
      end if;
      return Expand_First_Slot (Text, Request);
   end French_Text;

   function French_Translate (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
   begin
      --  The stub catalog is ASCII-plus-accents UTF-8 text: returned as is.
      return French_Text (Request);
   end French_Translate;

end Showcase_App_I18n;
