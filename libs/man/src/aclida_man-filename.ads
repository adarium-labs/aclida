-------------------------------------------------------------------------------
--  aclida_man - Filename: page-name/filename derivation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Man.Filename
--
--  Purpose:
--    THE single place that derives man page names and filenames from a
--    command-name chain (FUNC-MAN-011 / FUNC-MAN-021 / REQ-MAN-008): the
--    one name builder shared by output FILENAMES and .BR CROSS-REFERENCES
--    (tech spec §4.1), so a cross-reference can never drift from the file
--    it names.
--
--  Crate Note (there is no root package Aclida_Man):
--    The library-level unit Aclida_Man IS the main procedure
--    (src/aclida_man.adb; exec-crate precedent, tech spec §4.1), so no
--    aclida_man.ads exists; every child package carries this crate note.
--    The crate MUST NOT compile against any Aclida CLI.* unit (REQ-MAN-002);
--    only libs/common's Aclida.Results is used.  Sibling modules: Errors,
--    Options, Json_Reader, Model, Roff_Escape, Roff, Renderer, Writer.
--
--  Responsibilities:
--    * Page_Name: hierarchical page token — root, child, deeper nesting:
--      {root}{sep}{cmd1}{sep}{cmd2}; spaces in command names are replaced
--      by the separator before joining (FUNC-MAN-001's comment, cobra
--      precedent); used verbatim for output filenames AND (after the
--      render-side escapes apply '\-' to hyphens) inside NAME/.BR text.
--    * Page_Filename: Page_Name & "." & section image — the on-disk name
--      (e.g. "myapp-clone.1"); no escaping (the file system gets the clean
--      token).
--    * Separator validity lives in Options.Is_Well_Formed_Separator
--      (FUNC-MAN-021, §4.7); this package refrains from duplicating it and
--      states it as a precondition.
--
--  Design Notes:
--    Name chains come from the renderer's Model walks (root..leaf).  Model
--    text is ROFF-protected (§3.3), so a command name carrying non-ASCII
--    yields page names/refs containing '\[uXXXX]' literally — accepted
--    edge behaviour (tech spec §8, R3; lossless, single representation).
--    Pathological characters ('/' and '\' inside command names) are not
--    schema-legal and are out of scope (documented, not defended).
--
--  Requirements Coverage:
--    * FUNC-MAN-011 — hierarchical naming convention + space replacement.
--    * FUNC-MAN-021 — configurable separator, applied consistently to all
--      filenames and cross-references of the same run.
--    * FUNC-MAN-009 — the section number suffix in filenames.
--    * REQ-MAN-008 — auto-derived references match files by construction
--      (shared builder).
--
--  External Effects: None (pure functions).
--  Thread Safety: Pure; no shared state.
--  SPARK Status: None — string-heavy tool; SPARK_Mode (Off) deliberately per
--    tech spec §5 (roadmap spark_level: none).

with Ada.Strings.Unbounded;
with Aclida_Man.Options;

package Aclida_Man.Filename
  with SPARK_Mode => Off
is

   use Ada.Strings.Unbounded;

   --  Root..leaf command-name chain (the renderer maps Model chains to
   --  this array; root at Names'First).  Definite element type keeps the
   --  container free of access types.
   type Name_List is array (Positive range <>) of Unbounded_String;

   --  Derives the hierarchical page name from the command-name chain:
   --  each name has its spaces replaced by Separator, then the names are
   --  joined with Separator (FUNC-MAN-011's {root}{sep}{cmdN} rule;
   --  FUNC-MAN-021's consistent-same-run application).  The result is the
   --  SHARED token: output filenames use it verbatim; cross-references
   --  use it after the render-side '-' -> '\-' escapes (whose result
   --  cannot drift from these bytes, §4.1 one-builder rule).
   --
   --  Separator must satisfy Options.Is_Well_Formed_Separator (1..4
   --  printable-ASCII characters, none of '/' '.' '\' ' ' — §4.7; the
   --  Option parser has validated it before this point).
   --
   --  @relation(FUNC-MAN-011)
   --  @relation(FUNC-MAN-021)
   function Page_Name
     (Names     : Name_List;
      Separator : String) return String
   with
     Pre  => Names'Length > 0
             and then Aclida_Man.Options.Is_Well_Formed_Separator (Separator),
     Post => (for all Char_C of Page_Name'Result => Char_C /= ' ');

   --  Derives the on-disk filename: Page_Name & "." & section image, no
   --  internal space in the section part (e.g. "myapp-clone.1"; the suffix
   --  digit is the same-run configured section, FUNC-MAN-009).
   --
   --  @relation(FUNC-MAN-011)
   --  @relation(FUNC-MAN-021)
   --  @relation(FUNC-MAN-009)
   function Page_Filename
     (Names     : Name_List;
      Separator : String;
      Section   : Aclida_Man.Options.Section_Number) return String
   with
     Pre  => Names'Length > 0
             and then Aclida_Man.Options.Is_Well_Formed_Separator (Separator),
     Post => (if Page_Filename'Result'Length > 0
              then Page_Filename'Result (Page_Filename'Result'Last) in '0' .. '9');

end Aclida_Man.Filename;
