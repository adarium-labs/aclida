--  Oracle d: a handler bound to a command with its captured handles.
--
--  Env_Type is the handler's environment: a record of the handles it reads,
--  stored by value in the root (owned binding object). Valid states that the
--  root owns them; it must be monotone under Extends (a conjunction of Owns
--  is), which the instance proves in Lemma_Extends. The handler is called
--  through Handler_Access, an access-to-subprogram whose precondition hands
--  that ownership to the handler body, so its reads are proved without any
--  library-level variable.
generic
   type Env_Type is private;
   with function Valid (View : Decl_View; Env : Env_Type) return Boolean with Ghost;
package K2.Roots.Bindings
  with SPARK_Mode
is

   type Handler_Access is
     not null access procedure (Values : Arena; Env : Env_Type; Context : in out Execution_Context)
   with Pre => Is_Valid (Values) and then Valid (View (Values), Env);

   procedure Bind (Root : in out Root_Command; Cmd : Command_Handle; Env : Env_Type; Handler : Handler_Access)
   with
     Always_Terminates,
     Global => null,
     Pre    => Owns (Root, Cmd) and then Bindings_Valid (Root) and then Valid (Values_View (Root), Env),
     Post   =>
       Is_Live (Root)
       and then Command_Count (Root) = Command_Count (Root)'Old
       and then Values_View (Root) = Values_View (Root)'Old
       and then Bindings_Valid (Root);

private

   type Binding is new Abstract_Binding with record
      Env     : Env_Type;
      Handler : Handler_Access;
   end record;

   overriding
   function Valid_For (B : Binding; View : Decl_View) return Boolean
   is (Valid (View, B.Env))
   with Ghost;

   overriding
   procedure Lemma_Extends (B : Binding; Old_View, New_View : Decl_View)
   with Ghost, Always_Terminates, Global => null;

   overriding
   procedure Invoke (B : Binding; Values : Arena; Context : in out Execution_Context)
   with Global => null;

end K2.Roots.Bindings;
