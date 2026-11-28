with Ada.Assertions;
with Ada.Text_IO;
with String_Types; use String_Types;
with K2.App; use K2.App;
with K2.Arenas; use K2.Arenas;
with K2.Handlers;
with K2.Roots;
with K2.Run_Driver;

package body K2.Report
  with SPARK_Mode => Off
is

   package IO renames Ada.Text_IO;

   procedure Show (R : K2.Scenario.Results) is
   begin
      IO.Put_Line
        ("scenario: serve_status="
         & R.Serve_Status'Image
         & " port="
         & R.Port'Image
         & " verbose="
         & R.Verbose'Image
         & " bad_port_status="
         & R.Bad_Status'Image
         & " after_late_declaration="
         & R.After_Add'Image
         & " arena_capacity="
         & R.Capacity'Image
         & " (MAX_ARGUMENTS="
         & MAX_ARGUMENTS'Image
         & ")");
      IO.Put_Line
        ("sizes (bits): Root_Command="
         & K2.Roots.Root_Command'Size'Image
         & " Arena="
         & Arena'Size'Image);
   end Show;

   --  A root with "serve", verbose, port, level; Env holds its handles.
   procedure Declare_Serve (Root : in out K2.Roots.Root_Command; Cmd : out K2.Roots.Command_Handle; Env : out Serve_Env)
   is
      Main : K2.Roots.Command_Handle;
   begin
      K2.Roots.Initialize (Root, To_String_Type ("probe"), Main);
      K2.Roots.Add_Subcommand (Root, Main, To_String_Type ("serve"), Cmd);
      K2.Roots.Add_Flag (Root, Main, To_String_Type ("verbose"), Env.Verbose);
      Ports.Add_Option (Root, Cmd, To_String_Type ("port"), Env.Port);
      Levels.Add_Option (Root, Cmd, To_String_Type ("level"), Env.Level);
   end Declare_Serve;

   --  Binding the handles of another root (a misuse only a non-SPARK client can
   --  write): Bind's precondition rejects it under -gnata; without assertions
   --  the binding is accepted and the handler reads the slots of its own root
   --  at the same indices (bounded, never dangling, but not the other root's).
   procedure Foreign_Binding is
      P, Q             : K2.Roots.Root_Command;
      P_Cmd, Q_Cmd     : K2.Roots.Command_Handle;
      P_Env, Q_Env     : Serve_Env;
      Context          : K2.Handlers.Execution_Context;
      Status           : K2.Handlers.Exit_Code;
   begin
      Declare_Serve (P, P_Cmd, P_Env);
      Declare_Serve (Q, Q_Cmd, Q_Env);
      begin
         Serve_Bindings.Bind (P, P_Cmd, Q_Env, Serve'Access);
         Status :=
           K2.Run_Driver.Run
             (P,
              [(To_String_Type ("serve"), 0), (To_String_Type ("port"), 8080), (To_String_Type ("level"), 3)],
              Context);
         IO.Put_Line
           ("foreign binding: NOT rejected; the handler read port="
            & Context.Reported'Image
            & " status="
            & Status'Image
            & " (the slots of its own root)");
      exception
         when Ada.Assertions.Assertion_Error =>
            IO.Put_Line ("foreign binding: rejected by the precondition of Bind (Assertion_Error)");
      end;
      K2.Roots.Destroy (P);
      K2.Roots.Destroy (Q);
   end Foreign_Binding;

   --  A handler that raises (user code in an Off unit): the dispatch B-CB-1
   --  catches the exception and the core reports callback-error, exit 3.
   procedure Raising_Serve (Values : Arena; Env : Serve_Env; Context : in out K2.Handlers.Execution_Context) is
      pragma Unreferenced (Values, Env);
   begin
      Context.Status := 0;
      raise Program_Error with "handler failure";
   end Raising_Serve;

   --  B-CB-2 tests, one per action kind: Stop (no handler), Stop (rejected
   --  token), Call_Handler returned (scenario, status 2) and raised (here).
   procedure Driver_Outcomes is
      P       : K2.Roots.Root_Command;
      P_Cmd   : K2.Roots.Command_Handle;
      P_Env   : Serve_Env;
      Context : K2.Handlers.Execution_Context;
      Status  : K2.Handlers.Exit_Code;
   begin
      Declare_Serve (P, P_Cmd, P_Env);
      Status := K2.Run_Driver.Run (P, [(To_String_Type ("level"), 1)], Context);
      IO.Put_Line ("driver, Stop (no handler on the root command): status" & Status'Image);
      Status := K2.Run_Driver.Run (P, [(To_String_Type ("serve"), 0), (To_String_Type ("level"), 9)], Context);
      IO.Put_Line ("driver, Stop (rejected token): status" & Status'Image);
      Serve_Bindings.Bind (P, P_Cmd, P_Env, Raising_Serve'Access);
      Status := K2.Run_Driver.Run (P, [(To_String_Type ("serve"), 0)], Context);
      IO.Put_Line ("driver, Call_Handler raised: status" & Status'Image & " (callback-error), no exception escaped");
      K2.Roots.Destroy (P);
   end Driver_Outcomes;

   procedure Runtime_Probes is
      App     : K2.Roots.Root_Command;
      Main    : K2.Roots.Command_Handle;
      Old     : Flag_Handle;
      Fresh   : Flag_Handle;
      Seen    : Boolean := False;
   begin
      K2.Roots.Initialize (App, To_String_Type ("probe"), Main);
      K2.Roots.Add_Flag (App, Main, To_String_Type ("verbose"), Old);
      K2.Roots.Destroy (App);
      begin
         Seen := K2.Roots.Get_Flag (App, Old);
         IO.Put_Line ("stale read after Destroy: NOT rejected (" & Seen'Image & ")");
      exception
         when Ada.Assertions.Assertion_Error =>
            IO.Put_Line ("stale read after Destroy: rejected by the precondition (Assertion_Error)");
         when Constraint_Error =>
            IO.Put_Line ("stale read after Destroy: Constraint_Error (null table; no dangling access)");
      end;
      K2.Roots.Initialize (App, To_String_Type ("probe"), Main);
      K2.Roots.Add_Flag (App, Main, To_String_Type ("verbose"), Fresh);
      begin
         Seen := K2.Roots.Get_Flag (App, Old);
         IO.Put_Line ("old handle after re-Initialize (same slot 1): NOT rejected (" & Seen'Image & ")");
      exception
         when Ada.Assertions.Assertion_Error =>
            IO.Put_Line
              ("old handle after re-Initialize (same slot 1): rejected by the precondition (Assertion_Error)");
      end;
      Seen := K2.Roots.Get_Flag (App, Fresh);
      IO.Put_Line ("fresh handle after re-Initialize: accepted (" & Seen'Image & ")");
      K2.Roots.Destroy (App);
      Foreign_Binding;
      Driver_Outcomes;
   end Runtime_Probes;

end K2.Report;
