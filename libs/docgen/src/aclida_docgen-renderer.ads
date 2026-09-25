-------------------------------------------------------------------------------
--  aclida_docgen - Renderer: format dispatcher and shared page types
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Docgen.Renderer
--
--  Purpose:
--    The format dispatcher of the generic documentation tool (ADR-0025,
--    tech spec §1.1/§4.1): it owns the shared output unit (Page /
--    Page_Vectors) and the shared Render_Results instantiation, and
--    Render_Tree routes a validated Model + Tool_Options to the renderer
--    selected by Tool_Options.Format:
--
--        Format_Man      -> Aclida_Docgen.Man_Renderer.Render_Man_Tree
--        Format_Markdown -> Aclida_Docgen.Markdown_Renderer.Render_Markdown_Tree
--
--    Writer.Write_Pages and the exit-code mapping are therefore
--    format-blind, and adding a format is a renderer module plus a format
--    value (REQ-MKDN-006).
--
--  Crate Note (schema-only tool crate):
--    This is a child of the library package Aclida_Docgen (the
--    documentation-only crate root, aclida_docgen.ads); the thin glue main
--    procedure lives in aclida_docgen_main.adb (unit Aclida_Docgen_Main,
--    binary "aclida-doc").  The crate MUST NOT compile against any Aclida
--    CLI.* unit (REQ-MKDN-001 / REQ-MAN-002); only libs/common's
--    Aclida.Results is used.  Sibling modules: Errors, Options, Model,
--    Unicode, Json_Reader, Writer, Filename, Roff_Escape, Roff,
--    Man_Renderer, Markdown_Escape, Markdown, Markdown_Renderer.
--
--  Responsibilities:
--    * Page / Page_Vectors: the shared output unit consumed by
--      Writer.Write_Pages — filename + full body bytes including one
--      trailing LF.
--    * Render_Results: the crate-wide Result instantiation for renderer
--      failures (Error_Type => Aclida_Docgen.Errors.Error_Record).
--    * Render_Tree: the single format-discriminated entry point; the
--      selected renderer owns all section/escaping behaviour.  A model
--      invariant failure from either renderer is Kind K_Invalid_Dump
--      (§7.2 exit 2).
--
--  Design Notes (format-neutral core, ADR-0025):
--    This unit knows only the format value and the shared output type; no
--    roff or CommonMark vocabulary leaks here.  The man renderer's
--    pure-ASCII guarantee (REQ-MAN-004) and the Markdown renderer's UTF-8
--    output (FUNC-MKDN-017) are asserted by those modules, not here.
--
--  Requirements Coverage:
--    * FUNC-MKDN-001 — input derived exclusively from the dump document;
--      the dispatcher consumes the shared Model only.
--      @relation(FUNC-MKDN-001)
--    * FUNC-MKDN-003 — one binary with a format selector; both renderers
--      are selected from the same program.
--      @relation(FUNC-MKDN-003)
--    * REQ-MKDN-001 — shared schema core (one Model, one Writer surface,
--      one Errors type); renderers are siblings over it.
--      @relation(REQ-MKDN-001)
--    * REQ-MKDN-006 — the format-selection surface routes to additive
--      renderer modules.
--      @relation(REQ-MKDN-006)
--
--  External Effects: None (pure derivation; file I/O belongs to Writer).
--  Thread Safety: Pure functions over immutable model data.
--  SPARK Status: None — string-heavy tool; SPARK_Mode (Off) deliberately per
--    tech spec §5 (roadmap spark_level: none).

with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with Aclida.Results;
with Aclida_Docgen.Errors;
with Aclida_Docgen.Model;
with Aclida_Docgen.Options;

package Aclida_Docgen.Renderer
  with SPARK_Mode => Off
is

   use Ada.Strings.Unbounded;
   use Aclida_Docgen.Model;

   ---------------------------------------------------------------------------
   --  Pages (shared output unit)
   ---------------------------------------------------------------------------

   --  One rendered page: the on-disk filename ("myapp-install.1" for man,
   --  "myapp-install.md" for Markdown; FUNC-MAN-011 convention / §4.1) and
   --  the full file bytes including the trailing LF (§4.4).  Man bodies are
   --  byte-pure ASCII (REQ-MAN-004); Markdown bodies are UTF-8
   --  (FUNC-MKDN-017).
   type Page is record
      Filename  : Unbounded_String;
      Body_Text : Unbounded_String;
   end record;

   package Page_Vectors is new Ada.Containers.Vectors
     (Index_Type => Positive, Element_Type => Page);

   ---------------------------------------------------------------------------
   --  Tree rendering (format dispatch)
   ---------------------------------------------------------------------------

   package Render_Results is new Aclida.Results
     (Success_Type => Page_Vectors.Vector,
      Error_Type   => Aclida_Docgen.Errors.Error_Record);

   --  Renders one page per non-hidden command (root and every non-hidden
   --  subcommand, FUNC-MAN-004 / FUNC-MKDN-004), depth-first in
   --  REGISTRATION order, by dispatching on Tool_Options.Format to the
   --  selected renderer.  Failures (Kind K_Invalid_Dump, §7.2 exit 2):
   --    * output-filename collision (two distinct commands, same derived
   --      page filename);
   --    * renderer invariants the selected format's contract depends on.
   --  Success carries at least one page (the root command always yields a
   --  page) in depth-first registration order, ready for
   --  Writer.Write_Pages.
   --
   --  @relation(FUNC-MKDN-001)
   --  @relation(FUNC-MKDN-003)
   --  @relation(REQ-MKDN-001)
   --  @relation(REQ-MKDN-006)
   function Render_Tree
     (Document     : Aclida_Docgen.Model.Document;
      Tool_Options : Aclida_Docgen.Options.Tool_Options) return Render_Results.Result
   with
     Pre  => Document.Root /= null,
     Post => (if Render_Results.Is_Success (Render_Tree'Result)
              then not Page_Vectors.Is_Empty (Render_Results.Get_Value (Render_Tree'Result)));

end Aclida_Docgen.Renderer;
