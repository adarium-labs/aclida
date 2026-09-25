-------------------------------------------------------------------------------
--  aclida_docgen - Filename: shared page-name/filename derivation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Docgen.Filename
--
--  Purpose:
--    THE single place that derives page names and filenames from a
--    command-name chain, shared by BOTH renderers (FUNC-MAN-011 /
--    FUNC-MAN-021 / REQ-MAN-008; tech spec §4.1): the one name builder
--    shared by output FILENAMES and CROSS-REFERENCES, so a Markdown link can
--    never drift from the file it names (the man one-builder rule
--    generalised).  Man_Renderer derives Page_Name & "." & section;
--    Markdown_Renderer derives Page_Name & ".md".
--
--  Crate Note (schema-only tool crate):
--    This is a child of the library package Aclida_Docgen (the
--    documentation-only crate root, aclida_docgen.ads); the thin glue main
--    procedure lives in aclida_docgen_main.adb (unit Aclida_Docgen_Main,
--    binary "aclida-doc").  The crate MUST NOT compile against any Aclida
--    CLI.* unit (REQ-MKDN-001 / REQ-MAN-002); only libs/common's
--    Aclida.Results is used.  Sibling modules: Errors, Options, Model,
--    Unicode, Json_Reader, Writer, Renderer, Roff_Escape, Roff,
--    Man_Renderer, Markdown_Escape, Markdown, Markdown_Renderer.
--
--  Responsibilities:
--    * Page_Name: hierarchical page token — root, child, deeper nesting:
--      {root}{sep}{cmd1}{sep}{cmd2}; spaces in command names are replaced
--      by the separator before joining (FUNC-MAN-001's comment, cobra
--      precedent); used verbatim for output filenames AND (after the
--      man render-side escapes apply '\-' to hyphens) inside NAME/.BR text.
--    * Page_Filename: the man on-disk name — Page_Name & "." & section
--      image (e.g. "myapp-clone.1"); a thin man-renderer wrapper over
--      Page_Filename_With_Extension.
--    * Page_Filename_With_Extension: the extension-parameterised helper
--      shared by both renderers (section image for man, "md" for Markdown).
--    * Separator validity lives in Options.Is_Well_Formed_Separator
--      (FUNC-MAN-021, §4.7); this package refrains from duplicating it and
--      states it as a precondition.
--
--  Design Notes:
--    Name chains come from the renderers' Model walks (root..leaf).  Model
--    text is format-neutral decoded UTF-8 (tech spec §3.2), so a command
--    name carrying non-ASCII now yields a UTF-8 filename (was the literal
--    '\[uXXXX]' under the man-only design — accepted edge amendment, tech
--    spec §3.5; lossless, single representation).  Pathological characters
--    ('/' and '\' inside command names) are not schema-legal and are out of
--    scope (documented, not defended).
--
--  Requirements Coverage:
--    * FUNC-MAN-011 — hierarchical naming convention + space replacement.
--    * FUNC-MAN-021 — configurable separator, applied consistently to all
--      filenames and cross-references of the same run.
--    * FUNC-MAN-009 — the section number suffix in man filenames.
--    * REQ-MAN-008 — auto-derived references match files by construction
--      (shared builder).
--    * FUNC-MKDN-010 / FUNC-MKDN-014 — Markdown Commands links and See-also
--      links use the same builder as the ".md" filename.
--      @relation(FUNC-MKDN-010)
--      @relation(FUNC-MKDN-014)
--    * REQ-MKDN-001 — shared core module for both renderers.
--      @relation(REQ-MKDN-001)
--
--  External Effects: None (pure functions).
--  Thread Safety: Pure; no shared state.
--  SPARK Status: None — string-heavy tool; SPARK_Mode (Off) deliberately per
--    tech spec §5 (roadmap spark_level: none).

with Ada.Strings.Unbounded;
with Aclida_Docgen.Options;

package Aclida_Docgen.Filename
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
   --  @relation(FUNC-MKDN-010)
   --  @relation(FUNC-MKDN-014)
   function Page_Name
     (Names     : Name_List;
      Separator : String) return String
   with
     Pre  => Names'Length > 0
             and then Aclida_Docgen.Options.Is_Well_Formed_Separator (Separator),
     Post => (for all Char_C of Page_Name'Result => Char_C /= ' ');

   --  Derives the on-disk filename with an explicit extension:
   --  Page_Name & "." & Extension, no internal space (e.g. "myapp-clone.1"
   --  for the man section image, "myapp-install.md" for Markdown; tech spec
   --  §4.1).  Both renderers use this one builder so filenames and
   --  cross-references cannot drift.
   --
   --  @relation(FUNC-MAN-011)
   --  @relation(FUNC-MAN-021)
   --  @relation(FUNC-MAN-009)
   --  @relation(FUNC-MKDN-010)
   --  @relation(FUNC-MKDN-014)
   function Page_Filename_With_Extension
     (Names     : Name_List;
      Separator : String;
      Extension : String) return String
   with
     Pre  => Names'Length > 0
             and then Aclida_Docgen.Options.Is_Well_Formed_Separator (Separator)
             and then Extension'Length > 0,
     Post => (if Page_Filename_With_Extension'Result'Length >= Extension'Length
              then Page_Filename_With_Extension'Result
                     (Page_Filename_With_Extension'Result'Last)
                   = Extension (Extension'Last));

   --  Derives the man on-disk filename: Page_Name & "." & section image,
   --  no internal space in the section part (e.g. "myapp-clone.1"; the
   --  suffix digit is the same-run configured section, FUNC-MAN-009).  A
   --  thin wrapper over Page_Filename_With_Extension.
   --
   --  @relation(FUNC-MAN-011)
   --  @relation(FUNC-MAN-021)
   --  @relation(FUNC-MAN-009)
   function Page_Filename
     (Names     : Name_List;
      Separator : String;
      Section   : Aclida_Docgen.Options.Section_Number) return String
   with
     Pre  => Names'Length > 0
             and then Aclida_Docgen.Options.Is_Well_Formed_Separator (Separator),
     Post => (if Page_Filename'Result'Length > 0
              then Page_Filename'Result (Page_Filename'Result'Last) in '0' .. '9');

end Aclida_Docgen.Filename;
