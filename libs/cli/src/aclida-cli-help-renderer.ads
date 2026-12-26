-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Renderer - Help_Document → Plain Text
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Help.Renderer
--
--  Purpose:
--    Default visitor over a built Help_Document, the per-section renderer
--    override dispatch, and Render_Section (the default rendering of one
--    section for custom renderers).  Iterates each visible section in
--    document order and produces a single UTF_8_String by delegating layout to
--    the Help layout primitives.
--
--  Responsibilities:
--    * Iterate the visible sections of a built Help_Document (public facade)
--    * Dispatch on the section content through the public query functions
--    * Apply per-section renderer overrides from Root_Command (when Root /= null)
--    * Delegate definition-list layout to the private child Help.List_Layout
--    * Delegate word-wrap to Help.Layout.Word_Wrap
--    * Emit section titles per the dispatch table in tech-spec §4.3
--    * Skip sections where Is_Visible is False
--    * Render one section on demand for a custom renderer (Render_Section)
--
--  Design Notes:
--    The per-section renderer override dispatch (Root.Section_Renderers(Kind))
--    is isolated in a helper annotated with SPARK_Mode => Off per tech-spec §5
--    (indirect calls fall outside SPARK).
--
--    An override returns an Aclida.Terminal.Terminal_Buffer; the body
--    materialises it with Aclida.Terminal.Render_To_String_Type against
--    Termicap.Capabilities.Get (ADR-0036, llr_12_help.21).  Render_Section's
--    interim output is the default rendering with colour disabled and is
--    lifted with Plain (tech-spec §5.5); no span is added until the ADR-0019
--    renderer migration lands.
--
--    Layout, palette and capabilities come from the document
--    (Aclida.CLI.Help.Layout_Of / Styles_Of and the IR capabilities
--    snapshot; llr_19_config.3 / .13, plan P3/P10): the renderer takes one
--    private Rendering_Context from the document instead of hard-coded
--    indent / gap / cap values, a fresh capability read or a process-global
--    palette.
--
--    Root is optional (null = use only default rendering; no override dispatch).
--    This allows tests to call Render without a live Root_Command.
--
--  External Effects: the live merged-list counter (Help.Live_Merged_Lists,
--    test instrumentation) and the termicap / style caches filled on first
--    render; both Render overloads and Render_Section are declared
--    Side_Effects for that reason, and SPARK code calls them only as the
--    right-hand side of an assignment.
--  Thread Safety: Not applicable
--  SPARK Status: SPARK_Mode => On for the default visitor; SPARK_Mode => Off
--    for the Apply_Override helper (access-to-function dispatch).
--
--  Requirements Coverage:
--    @relation(FUNC-HELP-001)
--    @relation(FUNC-HELP-002)
--    @relation(FUNC-HELP-004)
--    @relation(FUNC-HELP-005)
--    @relation(FUNC-HELP-006)
--    @relation(FUNC-HELP-007)
--    @relation(FUNC-HELP-008)
--    @relation(FUNC-HELP-009)
--    @relation(FUNC-HELP-012)
--
--  ADR References:
--    ADR-0003: SPARK Gold target for core
--    ADR-0006: Generic string abstraction (String_Type mandate)

with Aclida.CLI.Commands.Root_Command;
with Aclida.Terminal;
with Aclida.UTF_8;

package Aclida.CLI.Help.Renderer
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Render  @relation(FUNC-HELP-001)
   --
   --  Convert a Help_Document to a plain-text UTF_8_String.
   --
   --  Section dispatch behaviour (when section.Title = ""):
   --    Header              → no title, free-text, no wrap
   --    Usage               → no title, free-text, wrap at Width
   --    Description         → no title, free-text, wrapped
   --    Positional_Arguments→ "Arguments:",   def-list
   --    Options             → "Options:",     group-list
   --    Inherited_Options   → "Inherited Options:", group-list
   --    Subcommands         → "Commands:",    group-list
   --    Environment_Variables → "Environment:", def-list
   --    Examples            → "Examples:",    def-list
   --    See_Also            → "See Also:",    def-list
   --    Epilogue            → no title, free-text, NO wrap
   --    Custom              → section.Title,  as supplied
   --
   --  Sections with Visible = False are silently skipped.
   --  Per-section renderer overrides in Root (if /= null) take precedence.
   --
   --  Precondition: Doc must own a built IR (Help.Is_Built).  Rendering a
   --  never-built or already-freed handle fails the assertion instead of
   --  dereferencing the null IR (Track 2 / A23, W2-RL3 R6).
   --
   --  Side_Effects: the rendering merges annotations into a heap definition
   --  list counted by Help.Live_Merged_Lists and styles through the detecting
   --  Aclida.Style.Render (KI-039); SPARK code calls it only as the right-hand
   --  side of an assignment.
   --
   --  @param Doc   The Help_Document to render
   --  @param Root  Optional root command for per-section override dispatch
   --  @return      Formatted help text as UTF_8_String
   ---------------------------------------------------------------------------

   function Render
     (Doc : Aclida.CLI.Help.Help_Document; Root : Aclida.CLI.Commands.Root_Command.Root_Command_Access)
      return Aclida.UTF_8.UTF_8_String
   with Pre => Aclida.CLI.Help.Is_Built (Doc), Side_Effects;
   --  @relation(FUNC-HELP-001)

   --  Convenience overload: render without section-renderer overrides.
   --  Precondition: Doc must own a built IR (Help.Is_Built).
   --  @relation(FUNC-HELP-001)
   function Render (Doc : Aclida.CLI.Help.Help_Document) return Aclida.UTF_8.UTF_8_String
   with Pre => Aclida.CLI.Help.Is_Built (Doc), Side_Effects;

   ---------------------------------------------------------------------------
   --  Render_Section  @relation(FUNC-HELP-002) @relation(FUNC-HELP-004)
   --
   --  Default rendering of ONE section, without override dispatch, as a
   --  styled buffer.  Lets a custom renderer decorate, indent or box the
   --  framework's own output of its section (or of another section reached
   --  through Find_Section) -- picocli's help.optionList() from inside an
   --  IHelpSectionRenderer.  Renders with the default options format
   --  (Set_Options_Format_Config is a Root_Command setting the callback has
   --  no handle to) and the document's shared options column width.
   --
   --  The returned text is the default rendering with colour disabled; until
   --  the ADR-0019 renderer migration the buffer carries no style span.  The
   --  signature is final: only the span content grows when the migration
   --  lands.
   --
   --  Side_Effects: the default rendering merges annotations into a heap
   --  definition list counted by Help.Live_Merged_Lists and styles through the
   --  detecting Aclida.Style.Render (KI-039); SPARK code calls it only as the
   --  right-hand side of an assignment.
   --
   --  @param Doc     A built document handle
   --  @param Section A position, 1 .. Section_Count (Doc)
   --  @return The default rendering of the section as a styled, ANSI-free buffer
   ---------------------------------------------------------------------------

   function Render_Section
     (Doc : Aclida.CLI.Help.Help_Document; Section : Aclida.CLI.Help.Section_Index)
      return Aclida.Terminal.Terminal_Buffer
   with Pre => Aclida.CLI.Help.Is_Built (Doc) and then Section <= Aclida.CLI.Help.Section_Count (Doc), Side_Effects;

end Aclida.CLI.Help.Renderer;
