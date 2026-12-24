-------------------------------------------------------------------------------
--  Showcase App I18n — French Stub Translation Catalog (I18N Demo)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.I18n; use Aclida.CLI.I18n;
with String_Types;    use String_Types;

package body Showcase_App_I18n is

   --  One catalog row: the optional msgctxt ("" for plain gettext
   --  lookups), the msgid (the canonical en-US source string) and the fr
   --  translation.
   type Catalog_Entry is record
      Ctxt : String_Type;
      Key  : String_Type;   --  msgid
      Text : String_Type;   --  fr translation (may contain "{N}" slots)
   end record;

   --  Tiny French stub catalog (I18N-LOCALIZATION demo): one simple, one
   --  contextual and one parameterized entry.  The msgids are taken from
   --  the framework's published message inventory (tech-spec i18n.md
   --  4.6.C/G/J) so a real gettext catalog could be grafted here later.
   French_Catalog : constant array (1 .. 3) of Catalog_Entry :=
     [1 =>
        (Ctxt => Empty_String,
         Key  => To_String_Type ("Install a package from the registry"),
         Text => To_String_Type ("Installe un paquet depuis le registre")),
      --  simple

      2 =>
        (Ctxt => To_String_Type ("usage-prefix"),
         Key  => To_String_Type ("Usage:"),
         Text => To_String_Type ("Utilisation :")),
      --  contextual

      3 =>
        (Ctxt => To_String_Type ("help"),
         Key  => To_String_Type ("a similar command exists: '{0}'"),
         Text => To_String_Type ("une commande proche existe : '{0}'"))];        --  parameterized

   --  Host-side "{0}" expansion (FUNC-I18N-004): the framework passes the
   --  parameters AS-IS, unformatted, in the fixed documented per-msgid
   --  order, and never interpolates — substitution is the host i18n
   --  framework's job, demonstrated here in miniature.  Only the first
   --  parameter is used: this stub's only parameterized msgid has one slot.
   function Expand_First_Slot
     (Template : String_Type; Request : Aclida.CLI.I18n.Translation_Request) return String_Type;

   function Expand_First_Slot (Template : String_Type; Request : Aclida.CLI.I18n.Translation_Request) return String_Type
   is
      At_Slot : constant Natural := Index (Template, String'("{0}"));
   begin
      if At_Slot = 0 or else Param_Count (Request) = 0 then
         return Template;
      end if;
      return
        Slice (Template, 1, At_Slot - 1)
        & To_String_Type (Param (Request, 1))
        & (if At_Slot + 3 <= Length (Template) then Slice (Template, At_Slot + 3, Length (Template)) else Empty_String);
   end Expand_First_Slot;

   function French_Text (Request : Aclida.CLI.I18n.Translation_Request) return String_Type;

   --  The catalog lookup of a request, in String_Type (the example's text type).
   function French_Text (Request : Aclida.CLI.I18n.Translation_Request) return String_Type is
      Key  : constant String_Type := To_String_Type (Msgid (Request));
      Ctxt : constant String_Type := To_String_Type (Msgctxt (Request));
   begin
      --  Contextual requests (Message_Contextual) match on
      --  (msgctxt, msgid); plain and plural requests match on the bare
      --  msgid against msgctxt-less entries (gettext semantics: a
      --  msgctxt'd entry and a bare msgid are distinct catalog entries).
      --  Message_Plural is not used by any framework msgid this slice;
      --  the stub simply falls back to the msgid text.
      for E of French_Catalog loop
         if E.Key = Key and then (if Request.Kind = Message_Contextual then E.Ctxt = Ctxt else E.Ctxt = Empty_String)
         then
            return Expand_First_Slot (E.Text, Request);
         end if;
      end loop;

      --  Not in catalog: return the msgid untranslated (byte-identical
      --  en-US source, FUNC-I18N-003 identity posture).
      return Key;
   end French_Text;

   function French_Translate (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
   begin
      --  The stub catalog is ASCII-plus-accents text held as String_Type: the same octets, as UTF-8.
      return String_Types.To_UTF_8 (French_Text (Request));
   end French_Translate;

end Showcase_App_I18n;
