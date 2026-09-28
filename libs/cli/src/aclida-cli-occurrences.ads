-------------------------------------------------------------------------------
--  Aclida.CLI.Occurrences - Option and Flag Occurrence Policy
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Occurrences
--
--  Purpose: Defines how often an option or flag may appear on the command
--           line (its occurrence policy), separately from the number of
--           values one occurrence carries (its arity, ADR-0029).
--
--  Responsibilities:
--    * Enumerate the declared occurrence policy of an option or flag,
--      including the "no explicit policy" literal Root_Default.
--    * Provide the effective policy subtype (Single | Repeatable | Last_Wins).
--    * Resolve a declaration against the root command's default policy
--      (Effective), lazily and without state.
--
--  Design Notes:
--    This is a leaf Pure unit (same placement rationale as
--    Aclida.CLI.Value_Source): Aclida.CLI.Arguments stores the declaration,
--    Root_Command holds the root default, and help, completion and the IR
--    dump resolve the effective policy.  All of them can `with` this unit
--    without creating new dependency edges between each other.
--
--    The root default is resolved lazily through Effective rather than
--    stamped onto handles: handles are often library-level and registered on
--    several roots, the root setter may run before or after registration, and
--    help and completion can run without Run.  A stamped copy would go stale.
--
--    Policies:
--      Single     - a second occurrence is a usage error (framework default)
--      Repeatable - each occurrence appends its values; flags count
--      Last_Wins  - a later occurrence replaces all earlier values
--
--  Requirements Coverage:
--    - FUNC-PARSE-025: Occurrence policy per option and flag, root default
--      @relation(FUNC-PARSE-025)
--
--  Architecture:
--    - ADR-0029: Option occurrence policy
--
--  External Effects: None (pure enumeration package)
--  Thread Safety: Not applicable (no state)
--  SPARK Status: Compatible (SPARK_Mode On, trivially provable contracts)

package Aclida.CLI.Occurrences
  with Pure, SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Occurrence Declaration and Policy
   ---------------------------------------------------------------------------

   --  Occurrence policy as declared on an option or flag.
   --
   --  Root_Default means "no explicit policy": the root command's default
   --  occurrence policy applies (Single unless changed with
   --  Root_Command.Set_Default_Occurrence_Policy).  The other literals are
   --  explicit policies.
   --
   --  @relation(FUNC-PARSE-025)
   type Occurrence_Declaration is
     (Root_Default,  --  No explicit policy: use the root command default
      Single,        --  At most one occurrence; a repeat is a usage error
      Repeatable,    --  Each occurrence accumulates (flags: count)
      Last_Wins);    --  A later occurrence replaces all earlier values

   --  Effective occurrence policy (an explicit declaration or the resolved
   --  root default).  Used for the root default itself and for every
   --  resolved policy.
   --
   --  @relation(FUNC-PARSE-025)
   subtype Occurrence_Policy is Occurrence_Declaration range Single .. Last_Wins;

   --  Resolve a declared policy against the root command default.
   --
   --  Returns Root when Declared is Root_Default, Declared otherwise.
   --
   --  **Postconditions:**
   --    - An explicit declaration is returned unchanged.
   --    - Root_Default resolves to Root.
   --
   --  @param Declared The policy declared on the option or flag
   --  @param Root     The root command's default occurrence policy
   --  @return The effective occurrence policy
   --  @relation(FUNC-PARSE-025)
   function Effective (Declared : Occurrence_Declaration; Root : Occurrence_Policy) return Occurrence_Policy
   is (if Declared = Root_Default then Root else Declared)
   with
     Post =>
       (if Declared /= Root_Default then Effective'Result = Declared else Effective'Result = Root);

end Aclida.CLI.Occurrences;
