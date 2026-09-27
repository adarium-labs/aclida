-------------------------------------------------------------------------------
--  aclida_docgen - Defaults: cycle-free home of the tool value domains
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Docgen.Defaults
--
--  Purpose:
--    The cycle-free home of the tool's small value domains and their
--    defaults: the --format enumeration (REQ-MKDN-006), the man-section
--    subtype (FUNC-MAN-009) and the filename/reference separator default
--    (FUNC-MAN-011).  They live here — and not in Aclida_Docgen.Options —
--    because the dogfooding command surface (Aclida_Docgen.Command,
--    ADR-0028) must instantiate the framework's typed-argument factories
--    over them, while Options must stay free to depend on Command.
--    Options re-exports every name, so its public surface is unchanged for
--    renderer and tests.
--
--  Requirements Coverage:
--    * REQ-MKDN-006 — the format-selection surface.  @relation(REQ-MKDN-006)
--    * FUNC-MAN-009 — --section, 1..9 subtype, default 1.
--      @relation(FUNC-MAN-009)
--    * FUNC-MAN-011 — --separator, default "-".  @relation(FUNC-MAN-011)
--
--  External Effects: None.
--  Thread Safety: Pure declarations.
--  SPARK Status: None (declarative; SPARK_Mode Off for uniformity).

package Aclida_Docgen.Defaults
  with SPARK_Mode => Off
is

   ---------------------------------------------------------------------------
   --  Output format selector (REQ-MKDN-006)
   ---------------------------------------------------------------------------

   --  The renderer format selected by --format (ADR-0025).  The default is
   --  Format_Man: with no selector, aclida-doc is behaviourally the former
   --  aclida-man, so the Markdown renderer is strictly opt-in.
   type Output_Format is (Format_Man, Format_Markdown);

   Default_Format : constant Output_Format := Format_Man;

   ---------------------------------------------------------------------------
   --  Section number (FUNC-MAN-009)
   ---------------------------------------------------------------------------

   --  Man section, constrained to the standard Unix range 1..9 (ADR-0009
   --  style type-level domain).  Platform-specific extended sections
   --  ("3pm", "3tcl", ...) are intentionally out of scope.
   subtype Section_Number is Integer range 1 .. 9;

   Default_Section : constant Section_Number := 1;

   ---------------------------------------------------------------------------
   --  Separator default (FUNC-MAN-011)
   ---------------------------------------------------------------------------

   --  Default filename/reference separator.  Shared by both formats: the
   --  shared Filename.Page_Name derives Markdown filenames with it too.
   Default_Separator : constant String := "-";

end Aclida_Docgen.Defaults;
