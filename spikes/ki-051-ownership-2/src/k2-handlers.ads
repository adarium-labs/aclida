--  What Run hands to a handler, and the class of bindings (one per bound
--  command, extended by the generic K2.Roots.Bindings). In its own unit, below
--  K2.Roots: a dispatching callee declared in the caller's unit "could hide
--  recursive calls" for GNATprove's termination check.
pragma Unevaluated_Use_Of_Old (Allow);

with K2.Arenas; use K2.Arenas;

package K2.Handlers
  with SPARK_Mode, Always_Terminates
is

   type Exit_Code is range 0 .. 255;

   PARSE_ERROR : constant Exit_Code := 64;

   --  What a handler may change during Run.
   type Execution_Context is record
      Status   : Exit_Code := 0;
      Reported : Number := 0;
      Seen     : Boolean := False;
   end record;

   type Abstract_Binding is abstract tagged null record;

   --  The captured handles of Binding are owned by the arena of View.
   function Valid_For (Binding : Abstract_Binding; View : Decl_View) return Boolean is abstract
   with Ghost, Global => null;

   --  A declaration does not invalidate a binding.
   procedure Lemma_Extends (Binding : Abstract_Binding; Old_View, New_View : Decl_View) is abstract
   with
     Ghost,
     Global     => null,
     Pre'Class  => Valid_For (Binding, Old_View) and then Extends (New_View, Old_View),
     Post'Class => Valid_For (Binding, New_View);

   --  Calls user code (through an access-to-subprogram): no termination claim.
   --  Concrete (empty body) because an abstract subprogram cannot carry the
   --  aspect; every binding overrides it.
   procedure Invoke (Binding : Abstract_Binding; Values : Arena; Context : in out Execution_Context)
   with
     Always_Terminates => False,
     Global            => null,
     Pre'Class         => Is_Valid (Values) and then Valid_For (Binding, View (Values));

end K2.Handlers;
