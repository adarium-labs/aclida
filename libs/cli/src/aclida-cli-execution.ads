-------------------------------------------------------------------------------
--  Aclida.CLI.Execution - Command Execution Engine
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Command execution engine with handlers, lifecycle hooks, middleware, and
--  prerequisite evaluation.

with Ada.Containers;
with SPARK.Containers.Formal.Vectors;
with Aclida.CLI.Context;
with Aclida.CLI.Command;
with Aclida.CLI.Handler_Handle;
with Aclida.CLI.Handler_Handle.Callbacks;
with Aclida.CLI.Hooks;
with Aclida.CLI.Middleware_Chain.Callbacks;
with Aclida_Cli_Config;
with Aclida.UTF_8;

private with Aclida.UTF_8_Storage;

package Aclida.CLI.Execution
  with SPARK_Mode
is

   use type Ada.Containers.Count_Type;
   use type Aclida.CLI.Context.Execution_Phase;
   use type Aclida.CLI.Hooks.Hook_Procedure;
   use type Aclida.CLI.Hooks.Hook_Outcome;
   use type Aclida.CLI.Hooks.Legacy_Pre_Run_Hook;
   use type Aclida.CLI.Hooks.Legacy_Post_Run_Hook;
   use type Aclida.CLI.Handler_Handle.Callbacks.Handler_Callback;

   package Ctx renames Aclida.CLI.Context;
   package Cmd renames Aclida.CLI.Command;
   package Hks renames Aclida.CLI.Hooks;
   package Mw_Chain renames Aclida.CLI.Middleware_Chain;
   package Mw_Callbacks renames Aclida.CLI.Middleware_Chain.Callbacks;

   ---------------------------------------------------------------------------
   --  Constants
   ---------------------------------------------------------------------------

   Max_Hooks      : constant := Aclida_Cli_Config.Max_Hooks;
   Max_Middleware : constant := Aclida_Cli_Config.Max_Middleware;
   Max_Handlers   : constant := Aclida_Cli_Config.Max_Handlers;

   ---------------------------------------------------------------------------
   --  Handler Type
   ---------------------------------------------------------------------------

   --  A command handler is passed as Foo'Access. The registry stores it as an
   --  opaque Handler_Handle.Handle (ADR-0042, layer 4); its dispatch is the Off
   --  boundary B-CB-1, and a handler that raises is caught there.
   subtype Handler_Procedure is Handler_Handle.Callbacks.Handler_Callback;
   subtype Command_Handler is Handler_Procedure;

   ---------------------------------------------------------------------------
   --  Hook Types
   ---------------------------------------------------------------------------

   --  Legacy hook profiles are aliases of the Hooks package types so the
   --  engine can register them as entries of the named-point registry (at
   --  On_Pre_Handler / On_Post_Handler) instead of keeping a second,
   --  separately ordered registry.
   subtype Pre_Run_Hook is Hks.Legacy_Pre_Run_Hook;
   subtype Post_Run_Hook is Hks.Legacy_Post_Run_Hook;

   ---------------------------------------------------------------------------
   --  Middleware Types
   ---------------------------------------------------------------------------

   --  A middleware receives the chain it is in as Next, and continues it with
   --  Proceed (Next, Context) (ADR-0042, layer 3). The chain is a limited
   --  value of the run: it cannot be copied or kept after the middleware
   --  returns.
   subtype Middleware_Procedure is Mw_Callbacks.Middleware_Procedure;

   subtype Chain is Mw_Chain.Chain;

   procedure Proceed (Next : in out Chain; Context : in out Ctx.Execution_Context) renames Mw_Callbacks.Proceed;

   --  @relation(FUNC-CMD-020)
   type Middleware_Stage is (Stage_Pre_Prerequisites, Stage_Handler);

   ---------------------------------------------------------------------------
   --  Hook Entry Types
   ---------------------------------------------------------------------------

   ---------------------------------------------------------------------------
   --  Middleware Entry Type
   ---------------------------------------------------------------------------

   type Middleware_Entry is record
      Middleware : Mw_Chain.Handle;
      Command_Id : Cmd.Command_Id_Extended;
      Priority   : Natural;
      Stage      : Middleware_Stage := Stage_Handler;
   end record;

   function Middleware_Equal (Left, Right : Middleware_Entry) return Boolean
   is (Left.Priority = Right.Priority and then Left.Command_Id = Right.Command_Id and then Left.Stage = Right.Stage);

   package Middleware_Vectors is new
     SPARK.Containers.Formal.Vectors
       (Index_Type   => Positive,
        Element_Type => Middleware_Entry,
        "="          => Middleware_Equal);

   subtype Middleware_Vector is Middleware_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Handler Registration Entry
   ---------------------------------------------------------------------------

   type Handler_Entry is record
      Handler    : Handler_Handle.Handle;
      Command_Id : Cmd.Command_Id;
   end record;

   function Handlers_Equal (Left, Right : Handler_Entry) return Boolean
   is (Left.Command_Id = Right.Command_Id);

   package Handler_Vectors is new
     SPARK.Containers.Formal.Vectors (Index_Type => Positive, Element_Type => Handler_Entry, "=" => Handlers_Equal);

   subtype Handler_Vector is Handler_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Execution Engine
   ---------------------------------------------------------------------------

   type Execution_Engine is record
      Handlers   : Handler_Vector (Max_Handlers);
      Middleware : Middleware_Vector (Max_Middleware);
      Hooks      : Hks.Hook_Vector;
   end record;

   function Handler_Count (Engine : Execution_Engine) return Natural
   is (Natural (Handler_Vectors.Length (Engine.Handlers)));

   --  Legacy registrations live in the named-point registry, so these count
   --  the entries registered at the mapped point (named and legacy alike).
   function Pre_Hook_Count (Engine : Execution_Engine) return Natural
   is (Hks.Hook_Count_In_Vector (Engine.Hooks, Hks.On_Pre_Handler));

   function Post_Hook_Count (Engine : Execution_Engine) return Natural
   is (Hks.Hook_Count_In_Vector (Engine.Hooks, Hks.On_Post_Handler));

   function Middleware_Count (Engine : Execution_Engine) return Natural
   is (Natural (Middleware_Vectors.Length (Engine.Middleware)));

   function Create_Engine return Execution_Engine
   with Post => Handler_Count (Create_Engine'Result) = 0;

   ---------------------------------------------------------------------------
   --  Handler Registration
   ---------------------------------------------------------------------------

   --  True if a handler is attached to Command_Id.  An expression function: the proof of Attach_Handler reads the
   --  stored entries through it.
   function Has_Handler (Engine : Execution_Engine; Command_Id : Cmd.Command_Id) return Boolean
   is (for some I in 1 .. Natural (Handler_Vectors.Length (Engine.Handlers)) =>
         Handler_Vectors.Element (Engine.Handlers, I).Command_Id = Command_Id);

   --  Attach Handler to Command_Id; a handler already attached to it is replaced.  A new command needs a free
   --  slot: the call is accepted while Handler_Count (Engine) < Max_Handlers, or when Command_Id has a handler.
   procedure Attach_Handler (Engine : in out Execution_Engine; Command_Id : Cmd.Command_Id; Handler : Handler_Procedure)
   with
     Pre  => Handler /= null and then (Has_Handler (Engine, Command_Id) or else Handler_Count (Engine) < Max_Handlers),
     Post =>
       Handler_Count (Engine) = Handler_Count (Engine)'Old + Boolean'Pos (not Has_Handler (Engine, Command_Id)'Old)
       and then Has_Handler (Engine, Command_Id);
   --  The opaque handle of the handler, or Handler_Handle.No_Handle.
   function Get_Handler (Engine : Execution_Engine; Command_Id : Cmd.Command_Id) return Handler_Handle.Handle;

   ---------------------------------------------------------------------------
   --  Hook Registration
   ---------------------------------------------------------------------------

   procedure Register_Pre_Hook
     (Engine : in out Execution_Engine; Command_Id : Cmd.Command_Id; Hook : Pre_Run_Hook; Priority : Natural := 100)
   with
     Pre  =>
       Hook /= null
       and then Pre_Hook_Count (Engine) < Hks.Max_Hooks_Per_Point
       and then Total_Hook_Count (Engine) < Hks.Max_Total_Hooks,
     Post => Pre_Hook_Count (Engine) = Pre_Hook_Count (Engine)'Old + 1;

   procedure Register_Global_Pre_Hook (Engine : in out Execution_Engine; Hook : Pre_Run_Hook; Priority : Natural := 100)
   with
     Pre  =>
       Hook /= null
       and then Pre_Hook_Count (Engine) < Hks.Max_Hooks_Per_Point
       and then Total_Hook_Count (Engine) < Hks.Max_Total_Hooks,
     Post => Pre_Hook_Count (Engine) = Pre_Hook_Count (Engine)'Old + 1;

   procedure Register_Post_Hook
     (Engine : in out Execution_Engine; Command_Id : Cmd.Command_Id; Hook : Post_Run_Hook; Priority : Natural := 100)
   with
     Pre  =>
       Hook /= null
       and then Post_Hook_Count (Engine) < Hks.Max_Hooks_Per_Point
       and then Total_Hook_Count (Engine) < Hks.Max_Total_Hooks,
     Post => Post_Hook_Count (Engine) = Post_Hook_Count (Engine)'Old + 1;

   procedure Register_Global_Post_Hook
     (Engine : in out Execution_Engine; Hook : Post_Run_Hook; Priority : Natural := 100)
   with
     Pre  =>
       Hook /= null
       and then Post_Hook_Count (Engine) < Hks.Max_Hooks_Per_Point
       and then Total_Hook_Count (Engine) < Hks.Max_Total_Hooks,
     Post => Post_Hook_Count (Engine) = Post_Hook_Count (Engine)'Old + 1;

   ---------------------------------------------------------------------------
   --  Named Hook Point Registration
   ---------------------------------------------------------------------------

   procedure Register_Hook
     (Engine     : in out Execution_Engine;
      Hook_Point : Hks.Hook_Point_Name;
      Hook       : Hks.Hook_Procedure;
      Command_Id : Cmd.Command_Id_Extended;
      Priority   : Natural := 100)
   with
     Pre =>
       Hook /= null
       and then Hook_Count_For_Point (Engine, Hook_Point) < Hks.Max_Hooks_Per_Point
       and then Total_Hook_Count (Engine) < Hks.Max_Total_Hooks;

   procedure Register_Global_Hook
     (Engine     : in out Execution_Engine;
      Hook_Point : Hks.Hook_Point_Name;
      Hook       : Hks.Hook_Procedure;
      Priority   : Natural := 100)
   with
     Pre =>
       Hook /= null
       and then Hook_Count_For_Point (Engine, Hook_Point) < Hks.Max_Hooks_Per_Point
       and then Total_Hook_Count (Engine) < Hks.Max_Total_Hooks;

   ---------------------------------------------------------------------------
   --  Named Hook Point Execution
   ---------------------------------------------------------------------------

   procedure Execute_Hooks_At_Point
     (Engine     : Execution_Engine;
      Hook_Point : Hks.Hook_Point_Name;
      Command_Id : Cmd.Command_Id;
      Context    : in out Ctx.Execution_Context;
      Outcome    : out Hks.Hook_Outcome;
      Error_Msg  : out Hks.Callback_Text;
      Scope      : Hks.Hook_Scope := Hks.All_Scopes)
   with Pre => Ctx.Has_Command (Context);

   ---------------------------------------------------------------------------
   --  Named Hook Point Introspection
   ---------------------------------------------------------------------------

   function Hook_Count_For_Point (Engine : Execution_Engine; Hook_Point : Hks.Hook_Point_Name) return Natural
   is (Hks.Hook_Count_In_Vector (Engine.Hooks, Hook_Point));

   function Total_Hook_Count (Engine : Execution_Engine) return Natural
   is (Hks.Hook_Total_Count (Engine.Hooks));

   function Is_Global_Hook_Registered
     (Engine : Execution_Engine; Hook_Point : Hks.Hook_Point_Name; Hook : Hks.Hook_Procedure) return Boolean
   is (Hks.Is_Global_Hook_Registered_In_Vector (Engine.Hooks, Hook_Point, Hook));

   ---------------------------------------------------------------------------
   --  Middleware Registration
   ---------------------------------------------------------------------------

   procedure Register_Middleware
     (Engine     : in out Execution_Engine;
      Command_Id : Cmd.Command_Id;
      Mw         : Middleware_Procedure;
      Priority   : Natural := 100;
      Stage      : Middleware_Stage := Stage_Handler)
   with
     Pre  => Middleware_Count (Engine) < Max_Middleware,
     Post => Middleware_Count (Engine) = Middleware_Count (Engine)'Old + 1;

   procedure Register_Global_Middleware
     (Engine   : in out Execution_Engine;
      Mw       : Middleware_Procedure;
      Priority : Natural := 100;
      Stage    : Middleware_Stage := Stage_Handler)
   with
     Pre  => Middleware_Count (Engine) < Max_Middleware,
     Post => Middleware_Count (Engine) = Middleware_Count (Engine)'Old + 1;

   ---------------------------------------------------------------------------
   --  Command Execution
   ---------------------------------------------------------------------------

   type Execution_Status is
     (Exec_Success,
      Exec_No_Handler,
      Exec_Prerequisite_Error,
      --  A custom prerequisite predicate raised: an internal error with the
      --  Exit_Internal code, never a failed prerequisite (ADR-0042).
      Exec_Callback_Error,
      Exec_Pre_Hook_Error,
      Exec_Pre_Hook_Rejected,
      Exec_Handler_Error,
      Exec_Middleware_Error,
      Exec_Post_Hook_Error,
      Exec_Post_Hook_Rejected);

   --  Discriminated execution outcome (ADR-0030 amendment, Track 2 A7 N1 /
   --  opus:F19; A21 / W2-RI2): the exit code is a component of the variant
   --  part, present exactly for the code-bearing statuses -- success and the
   --  prerequisite / pre-hook / handler / middleware / post-hook errors -- and
   --  absent for Exec_No_Handler, Exec_Pre_Hook_Rejected and
   --  Exec_Post_Hook_Rejected, whose process exit code Root_Command decides.
   --  Error_Msg stays on every failure status.  Ada forbids reusing one
   --  component name across variants, hence the two distinct code components
   --  (Success_Exit_Code / Error_Exit_Code) and the nested case; the defaulted
   --  discriminant keeps the object mutable for the engine's variant switches.
   --  Callback_Raised / Callback_Message (every status) carry a hook or a
   --  middleware that raised (ADR-0042, first failure wins). A raised hook
   --  after the handler had already failed keeps the handler's status; the
   --  root command reports the message on standard error and keeps the code.
   --  Default: no raised callback; aggregates end with "others => <>".
   --  The record is private (ADR-0045 U5e, A-U5e-7.1): the messages are Stored_String and
   --  are read through Callback_Raised_Of, Callback_Message_Of and Error_Message_Of.
   type Execution_Result (Status : Execution_Status := Exec_Success) is private;

   --  True when a hook or a middleware raised: the first raise, its message as UTF-8.
   function Callback_Raised_Of (Result : Execution_Result) return Boolean
   with Global => null;

   --  The message of the first raise, empty when nothing raised.
   function Callback_Message_Of (Result : Execution_Result) return Aclida.UTF_8.UTF_8_String
   with Global => null;

   function Is_Success (Result : Execution_Result) return Boolean
   is (Result.Status = Exec_Success);

   --  Accessor guards: a caller must not read a field the active variant does
   --  not carry.  Has_Exit_Code is true exactly for the code-bearing statuses,
   --  so it is a function of Status alone and the type cannot represent a
   --  code-bearing status without a code or a non-code status with one.
   function Has_Exit_Code (Result : Execution_Result) return Boolean
   is (Result.Status
       in Exec_Success
        | Exec_Prerequisite_Error
        | Exec_Callback_Error
        | Exec_Pre_Hook_Error
        | Exec_Handler_Error
        | Exec_Middleware_Error
        | Exec_Post_Hook_Error);

   function Exit_Code_Of (Result : Execution_Result) return Integer
   with Pre => Has_Exit_Code (Result);

   function Error_Message_Of (Result : Execution_Result) return Aclida.UTF_8.UTF_8_String
   with Pre => not Is_Success (Result);

   procedure Execute_Command
     (Engine : Execution_Engine; Context : in out Ctx.Execution_Context; Result : out Execution_Result)
   with Pre => Ctx.Has_Command (Context);

   procedure Execute (Engine : Execution_Engine; Context : in out Ctx.Execution_Context)
   with Pre => Ctx.Has_Command (Context);

   --  Command_Execution holds the function form of Execute_Command (A-U5e-8.2).
   --  GNAT 16.1 wraps a function that returns a type whose full view has
   --  Stored_String components, under -gnata, and then loses the SPARK_Mode
   --  Off of its declaration ("incorrect application of SPARK_Mode",
   --  workflow/utf8-string-type/questions.md:141, A-T2-4). Declared in this
   --  nested package, which inherits On, the function keeps its Off. The
   --  renaming below keeps the name Aclida.CLI.Execution.Execute_Command.
   package Command_Execution is

      function Execute_Command
        (Engine : Execution_Engine; Context : in out Ctx.Execution_Context) return Execution_Result
      with SPARK_Mode => Off, Pre => Ctx.Has_Command (Context);

   end Command_Execution;

   function Execute_Command (Engine : Execution_Engine; Context : in out Ctx.Execution_Context) return Execution_Result
   renames Command_Execution.Execute_Command;

private

   type Execution_Result (Status : Execution_Status := Exec_Success) is record
      Callback_Raised  : Boolean := False;
      Callback_Message : Aclida.UTF_8_Storage.Stored_String;
      case Status is
         when Exec_Success =>
            Success_Exit_Code : Integer;

         when others =>
            Error_Msg : Aclida.UTF_8_Storage.Stored_String;
            case Status is
               when Exec_No_Handler | Exec_Pre_Hook_Rejected | Exec_Post_Hook_Rejected =>
                  null;

               when others =>
                  Error_Exit_Code : Integer;
            end case;
      end case;
   end record;

end Aclida.CLI.Execution;
