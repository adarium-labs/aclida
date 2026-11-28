--  An application, as a user of the framework writes it: two instances of the
--  typed generic, one handler with its captured handles, its binding package.
with K2.Arenas; use K2.Arenas;
with K2.Handlers;
with K2.Roots.Bindings;
with K2.Typed_Integers;

package K2.App
  with SPARK_Mode
is

   type Port_Type is range 1 .. 65_535;
   type Level_Type is range 0 .. 3;

   package Ports is new K2.Typed_Integers (Port_Type);
   package Levels is new K2.Typed_Integers (Level_Type);

   --  The handles the "serve" handler captured at declaration.
   type Serve_Env is record
      Verbose : Flag_Handle;
      Port    : Ports.Option_Handle;
      Level   : Levels.Option_Handle;
   end record;

   function Serve_Valid (View : Decl_View; Env : Serve_Env) return Boolean
   is (Owns_Flag (View, Env.Verbose) and then Ports.Owns (View, Env.Port) and then Levels.Owns (View, Env.Level))
   with Ghost;

   --  Reports the port and the verbose flag; exits with the level. The
   --  context is in out by profile (a handler may read it); this one does not.
   pragma Warnings (GNATprove, Off, "unused initial value", Reason => "profile of a handler");
   procedure Serve (Values : Arena; Env : Serve_Env; Context : in out Handlers.Execution_Context)
   with Always_Terminates, Global => null, Pre => Is_Valid (Values) and then Serve_Valid (View (Values), Env);

   pragma Warnings (GNATprove, On, "unused initial value");

   package Serve_Bindings is new K2.Roots.Bindings (Serve_Env, Serve_Valid);

end K2.App;
