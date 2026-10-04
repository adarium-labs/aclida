-------------------------------------------------------------------------------
--  aclida_docgen - Constraints: format-neutral constraint documentation core
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Docgen.Constraints
--
--  Purpose:
--    The format-neutral core of the CONSTRAINTS documentation shared by the
--    man renderer (REQ-MAN-012) and the Markdown renderer (REQ-MKDN-008):
--    which constraints a page shows (Shown_On_Page: the page scope and the
--    hidden-argument omission rule) and the English sentence of a
--    constraint as a sequence of typed PARTS (plain text, argument
--    reference, literal value).  A renderer only maps the three part kinds
--    to its emphasis (man: bold / italic; Markdown: code span) and escapes
--    the text, so the two formats state the same sentences by construction
--    and cannot drift.
--
--  Crate Note (schema-only tool crate):
--    A child of Aclida_Docgen; reads only Aclida_Docgen.Model.  It MUST NOT
--    compile against any Aclida.CLI.* unit (REQ-MAN-002 / REQ-MKDN-001).
--
--  Responsibilities:
--    * Describe (REQ-MAN-012 "ENGLISH READING"): the relationship kinds, the
--      value / rule kinds with their condition and effect phrase tables, the
--      "(not describable)" fallback for an unknown operator or a missing
--      operand (nothing is guessed, nothing fails).  The text is derived from
--      kind / members / when / then only, never from the runtime message.
--    * Page_Constraints (REQ-MAN-012 "SCOPE", ADR-0034): a page lists the
--      constraints in scope on its command (inheritable ones of the
--      ancestors, root first, then its own); a constraint naming a hidden
--      option, positional or command is shown on no page; an unresolvable
--      reference is kept as carried.
--
--  Design Notes:
--    The English phrase tables are renderer constants (a localisation seam,
--    FUNC-MAN-024), not dump data.  A part's Text is format-neutral decoded
--    UTF-8; escaping belongs to the renderer.
--
--  Requirements Coverage:
--    * REQ-MAN-012 (@relation(REQ-MAN-012)) and REQ-MKDN-008
--      (@relation(REQ-MKDN-008)).
--
--  External Effects: None (pure queries).
--  Thread Safety: Pure functions over immutable model data.
--  SPARK Status: None (SPARK_Mode Off), like the rest of the tool crate.

with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with Aclida_Docgen.Model;

package Aclida_Docgen.Constraints
  with SPARK_Mode => Off
is

   use type Aclida_Docgen.Model.Command_Ptr;

   --  The three kinds of a sentence part.
   type Part_Kind is (Text_Part, Reference_Part, Literal_Part);

   --  One part of a sentence: plain text, an argument reference (already
   --  labelled, "config get --depth") or a literal value.
   type Part is record
      Kind : Part_Kind := Text_Part;
      Text : Ada.Strings.Unbounded.Unbounded_String;
   end record;

   package Part_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Part);

   --  What a node without a reading says (REQ-MAN-012: "(not describable)").
   NOT_DESCRIBABLE : constant String := "(not describable)";

   --  The label of an argument reference: "<name>" for a root argument,
   --  "<command> <name>" for any other.
   --
   --  @relation(REQ-MAN-012)
   function Reference_Label (Ref : Aclida_Docgen.Model.Constraint_Ref) return String;

   --  The English sentence of Item as parts (without id, severity or
   --  message): the relationship phrase of its kind, or "When <condition>,
   --  <effect>." for the value and rule kinds.  Never fails.
   --
   --  @relation(REQ-MAN-012)
   --  @relation(REQ-MKDN-008)
   function Describe (Item : Aclida_Docgen.Model.Constraint_Node) return Part_Vectors.Vector;

   --  The constraints documented on the page of the last command of Chain
   --  (the root..command chain): those in scope on that command (ADR-0034),
   --  i.e. the inheritable ("recursive") constraints of each ancestor, root
   --  first, then the command's own, registration order within one command
   --  -- the order of the standalone environment entries.  A constraint
   --  naming a hidden option, positional or command (or an argument of a
   --  hidden command) is shown nowhere.
   --
   --  @relation(REQ-MAN-012)
   --  @relation(REQ-MKDN-008)
   function Page_Constraints
     (Dump : Aclida_Docgen.Model.Document; Chain : Aclida_Docgen.Model.Command_Ptr_Vectors.Vector)
      return Aclida_Docgen.Model.Constraint_Vectors.Vector
   with Pre => Dump.Root /= null and then Natural (Chain.Length) >= 1;

end Aclida_Docgen.Constraints;
