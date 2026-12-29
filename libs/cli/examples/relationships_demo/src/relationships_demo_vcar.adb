-------------------------------------------------------------------------------
--  Relationships Demo VCAR - Captured-Handle Callback API Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  This body implements Register_Manual_Rules, which explicitly constructs
--  validation rules using the VCAR captured-handle API:
--
--    CC.Present (Handle)       -- stores Argument_Access, not String_Type name
--    CE.Must_Have ([H1, H2])   -- Argument_Access_Array, not an array of names
--    CE.Must_Not_Have ([H])    -- same: handle-based forbidden list
--    TR.Rule (Cond => ..., Eff => ...)
--
--  The presence callback (Argument_Present_Function) defined in
--  Condition_Interface takes:
--
--     (Argument_Ref : not null Argument_Access) return Boolean
--
--  The library's own implementation (Rel_Is_Argument_Present) satisfies this
--  contract by calling Args.Is_Set on the captured handle — no by-name context
--  lookup. The library supplies no value callback (Argument_Value_Function)
--  when it evaluates the rules: the typed conditions read the typed value
--  through their own handle.
--  Application code registering constraints never needs to supply custom
--  callbacks; it supplies captured handles at construction time.

package body Relationships_Demo_Vcar is

   procedure Register_Manual_Rules
     (App        : in Root.Root_Command_Access;
      Ssl_Flag   : in Argument_Access;
      Cert_Flag  : in Argument_Access;
      Key_Flag   : in Argument_Access;
      Debug_Flag : in Argument_Access;
      Quiet_Flag : in Argument_Access)
   is
      --  -------------------------------------------------------------------
      --  VCAR API demonstration 1: Present condition with captured handle.
      --
      --  Old API (removed by FUNC-VCAR-007):
      --    Present_Condition'(Option_Name => To_String_Type ("ssl"))
      --
      --  New API (FUNC-VCAR-003): the handle is captured at construction;
      --  no name string is involved in identity resolution.
      --
      --  CC.Present takes Argument_Access directly:
      --    function Present (Option_Instance : Argument_Access)
      --       return Condition_Interface_Ref;
      --  -------------------------------------------------------------------
      Ssl_Present_Cond : constant CC.Condition_Interface_Ref := CC.Present (Ssl_Flag);
      --  Ssl_Flag is an Argument_Access (widened from Flag_Access).
      --  Because Argument_Access dispatches Is_Set, this covers flags and
      --  options uniformly — satisfying FUNC-VCAR-002 (no separate
      --  Flag_Present_Function type needed).

      --  -------------------------------------------------------------------
      --  VCAR API demonstration 2: Must_Have effect with captured handles.
      --
      --  Old API (removed by FUNC-VCAR-007):
      --    Must_Have_Effect'(Arguments => (To_String_Type ("cert"),
      --                                    To_String_Type ("key")), ...)
      --
      --  New API (FUNC-VCAR-003): Argument_Access_Array — handles, not names.
      --    function Must_Have (Required_Arguments : Argument_Access_Array)
      --       return Effect_Interface_Ref;
      --  -------------------------------------------------------------------
      Ssl_Requires_Cert_And_Key : constant CE.Effect_Interface_Ref := CE.Must_Have ([Cert_Flag, Key_Flag]);
      --  Cert_Flag and Key_Flag are the captured handles — identity is fixed
      --  at this point and does not depend on any runtime name lookup.

      --  -------------------------------------------------------------------
      --  VCAR API demonstration 3: Manual Rule composition.
      --
      --  TR.Rule (Cond, Eff) wires Ssl_Present_Cond → Ssl_Requires_Cert_And_Key.
      --  Evaluation calls:
      --    Is_Present (Ssl_Flag)   -- via Argument_Present_Function callback
      --    Is_Present (Cert_Flag)  -- same callback for each required handle
      --    Is_Present (Key_Flag)
      --  No by-name context accessor is involved.
      --  -------------------------------------------------------------------
      Ssl_Rule : constant TR.Typed_Rule := TR.Rule (Cond => Ssl_Present_Cond, Eff => Ssl_Requires_Cert_And_Key);

      --  -------------------------------------------------------------------
      --  VCAR API demonstration 4: Absent condition + Must_Not_Have effect.
      --
      --  CC.Absent stores the captured handle for the negative check.
      --  CE.Must_Not_Have takes an Argument_Access_Array of forbidden args.
      --  -------------------------------------------------------------------
      Debug_Present_Cond : constant CC.Condition_Interface_Ref := CC.Present (Debug_Flag);

      Debug_Forbids_Quiet : constant CE.Effect_Interface_Ref := CE.Must_Not_Have ([Quiet_Flag]);
      --  When --debug is present, --quiet must NOT be present.
      --  Quiet_Flag is the captured handle; evaluation calls
      --    Is_Present (Quiet_Flag) and checks it is False.

      Debug_Rule : constant TR.Typed_Rule := TR.Rule (Cond => Debug_Present_Cond, Eff => Debug_Forbids_Quiet);

      --  -------------------------------------------------------------------
      --  VCAR API demonstration 5: "Always" condition (unconditional effect).
      --
      --  CC.Always returns a condition that is always true.  Combined with
      --  Must_Have, it enforces an unconditional requirement.
      --
      --  This demonstrates that non-argument conditions compose naturally
      --  with handle-based effects.
      --  -------------------------------------------------------------------
      Either_Source_Rule : constant TR.Typed_Rule :=
        TR.Rule (Cond => CC.Always, Eff => CE.Must_Have_One ([Ssl_Flag, Debug_Flag]));
      --  "At least one of --ssl or --debug must be present, always."
      --  This mirrors the Typed_Relationships.At_Least_One helper but
      --  is expressed at the lower condition/effect level for illustration.

   begin
      Root.Add_Constraint (App, Ssl_Rule);
      Root.Add_Constraint (App, Debug_Rule);
      Root.Add_Constraint (App, Either_Source_Rule);
   end Register_Manual_Rules;

end Relationships_Demo_Vcar;
