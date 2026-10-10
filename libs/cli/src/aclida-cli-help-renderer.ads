-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Renderer - Help_Document → Plain Text
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Help.Renderer
--
--  Purpose:
--    Default plain-text visitor over a Help_Document value.  Iterates each
--    visible Help_Section in document order and produces a single String_Type
--    by delegating layout to Help.Layout primitives.
--
--  Responsibilities:
--    * Iterate visible sections in Help_Document.Sections order
--    * Dispatch on Section_Content_Kind to select rendering strategy
--    * Apply per-section renderer overrides from Root_Command (when Root /= null)
--    * Delegate definition-list layout to Help.Layout.Render_Definition_List
--    * Delegate word-wrap to Help.Layout.Word_Wrap
--    * Emit section titles per the dispatch table in tech-spec §4.3
--    * Skip sections where Visible = False
--
--  Design Notes:
--    The per-section renderer override dispatch (Root.Section_Renderers(Kind))
--    is isolated in a helper procedure Apply_Override annotated with
--    SPARK_Mode => Off per tech-spec §5 (indirect calls fall outside SPARK).
--
--    Root is optional (null = use only default rendering; no override dispatch).
--    This allows tests to call Render without a live Root_Command.
--
--  External Effects: None (pure function modulo override callbacks)
--  Thread Safety: Not applicable (pure function)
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

limited with Aclida.CLI.Commands.Root_Command;

package Aclida.CLI.Help.Renderer
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Render  @relation(FUNC-HELP-001)
   --
   --  Convert a Help_Document to a plain-text String_Type.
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
   --  @param Doc   The Help_Document to render
   --  @param Root  Optional root command for per-section override dispatch
   --  @return      Formatted help text as String_Type
   ---------------------------------------------------------------------------

   function Render
     (Doc : Aclida.CLI.Help.Help_Document; Root : Aclida.CLI.Commands.Root_Command.Root_Command_Access)
      return String_Type
   with Pre => Aclida.CLI.Help.Is_Built (Doc);
   --  @relation(FUNC-HELP-001)

   --  Convenience overload: render without section-renderer overrides.
   --  Precondition: Doc must own a built IR (Help.Is_Built).
   --  @relation(FUNC-HELP-001)
   function Render (Doc : Aclida.CLI.Help.Help_Document) return String_Type
   with Pre => Aclida.CLI.Help.Is_Built (Doc);

end Aclida.CLI.Help.Renderer;
