--  Negative probes, oracle d: a handler can only read what its binding owns.
--  * Reads_Library_Variable: the ADR-0015-before-D shape, a handle kept in a
--    library-level variable and read in the handler. Expected: the read is
--    not proved (nothing ties the variable to the arena), and the handler has
--    a global input, which its access-to-subprogram type forbids (Bind).
--  * Reads_Uncovered: a handler whose binding only covers Verbose reads Port.
--    Expected: the precondition of the typed read might fail.
with K2.Arenas; use K2.Arenas;
with K2.Handlers;
with K2.App; use K2.App;

package K2.Neg_Handler
  with SPARK_Mode
is

   Saved : Flag_Handle;

   procedure Reads_Library_Variable (Values : Arena; Env : Serve_Env; Context : in out Handlers.Execution_Context)
   with Pre => Is_Valid (Values) and then Serve_Valid (View (Values), Env);

   function Verbose_Only (View : Decl_View; Env : Serve_Env) return Boolean
   is (Owns_Flag (View, Env.Verbose))
   with Ghost;

   procedure Reads_Uncovered (Values : Arena; Env : Serve_Env; Context : in out Handlers.Execution_Context)
   with Global => null, Pre => Is_Valid (Values) and then Verbose_Only (View (Values), Env);

end K2.Neg_Handler;
