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
with String_Types; use String_Types;
with Aclida.CLI.Context;
with Aclida.CLI.Command;
with Aclida.CLI.Hooks;
with Aclida.CLI.Prerequisites;
with Aclida.Defaults.Errors;

package Aclida.CLI.Execution
  with SPARK_Mode
is

   use type Ada.Containers.Count_Type;
   use type Aclida.CLI.Command.Command_Id_Extended;
   use type Aclida.CLI.Context.Execution_Phase;
   use type Aclida.CLI.Hooks.Hook_Procedure;

   package Ctx renames Aclida.CLI.Context;
   package Cmd renames Aclida.CLI.Command;
   package Hks renames Aclida.CLI.Hooks;

   ---------------------------------------------------------------------------
   --  Constants
   ---------------------------------------------------------------------------

   Max_Hooks      : constant := Aclida.Defaults.Errors.Default_Max_Hooks;
   Max_Middleware : constant := Aclida.Defaults.Errors.Default_Max_Middleware;
   Max_Handlers   : constant := Aclida.Defaults.Errors.Default_Max_Handlers;

   ---------------------------------------------------------------------------
   --  Handler Type
   ---------------------------------------------------------------------------

   type Handler_Procedure is
     access procedure (Context : in out Ctx.Execution_Context);
   subtype Command_Handler is Handler_Procedure;

   ---------------------------------------------------------------------------
   --  Hook Types
   ---------------------------------------------------------------------------

   type Pre_Run_Hook is
     access procedure (Context : in out Ctx.Execution_Context);
   type Post_Run_Hook is
     access procedure (Context : in out Ctx.Execution_Context);

   ---------------------------------------------------------------------------
   --  Middleware Types
   ---------------------------------------------------------------------------

   type Next_Procedure is
     access procedure (Context : in out Ctx.Execution_Context);

   type Middleware_Procedure is
     access procedure
       (Context : in out Ctx.Execution_Context; Next : Next_Procedure);

   --  @relation(FUNC-CMD-020)
   type Middleware_Stage is (Stage_Pre_Prerequisites, Stage_Handler);

   ---------------------------------------------------------------------------
   --  Hook Entry Types
   ---------------------------------------------------------------------------

   type Pre_Hook_Entry is record
      Hook       : Pre_Run_Hook;
      Command_Id : Cmd.Command_Id_Extended;
      Priority   : Natural;
   end record;

   function Pre_Hooks_Equal (Left, Right : Pre_Hook_Entry) return Boolean
   is (Left.Priority = Right.Priority
       and then Left.Command_Id = Right.Command_Id);

   package Pre_Hook_Vectors is new
     SPARK.Containers.Formal.Vectors
       (Index_Type   => Positive,
        Element_Type => Pre_Hook_Entry,
        "="          => Pre_Hooks_Equal);

   subtype Pre_Hook_Vector is Pre_Hook_Vectors.Vector;

   type Post_Hook_Entry is record
      Hook       : Post_Run_Hook;
      Command_Id : Cmd.Command_Id_Extended;
      Priority   : Natural;
   end record;

   function Post_Hooks_Equal (Left, Right : Post_Hook_Entry) return Boolean
   is (Left.Priority = Right.Priority
       and then Left.Command_Id = Right.Command_Id);

   package Post_Hook_Vectors is new
     SPARK.Containers.Formal.Vectors
       (Index_Type   => Positive,
        Element_Type => Post_Hook_Entry,
        "="          => Post_Hooks_Equal);

   subtype Post_Hook_Vector is Post_Hook_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Middleware Entry Type
   ---------------------------------------------------------------------------

   type Middleware_Entry is record
      Middleware : Middleware_Procedure;
      Command_Id : Cmd.Command_Id_Extended;
      Priority   : Natural;
      Stage      : Middleware_Stage := Stage_Handler;
   end record;

   function Middleware_Equal (Left, Right : Middleware_Entry) return Boolean
   is (Left.Priority = Right.Priority
       and then Left.Command_Id = Right.Command_Id
       and then Left.Stage = Right.Stage);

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
      Handler    : Handler_Procedure;
      Command_Id : Cmd.Command_Id;
   end record;

   function Handlers_Equal (Left, Right : Handler_Entry) return Boolean
   is (Left.Command_Id = Right.Command_Id);

   package Handler_Vectors is new
     SPARK.Containers.Formal.Vectors
       (Index_Type   => Positive,
        Element_Type => Handler_Entry,
        "="          => Handlers_Equal);

   subtype Handler_Vector is Handler_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Execution Engine
   ---------------------------------------------------------------------------

   type Execution_Engine is record
      Handlers   : Handler_Vector (Max_Handlers);
      Pre_Hooks  : Pre_Hook_Vector (Max_Hooks);
      Post_Hooks : Post_Hook_Vector (Max_Hooks);
      Middleware : Middleware_Vector (Max_Middleware);
      Hooks      : Hks.Hook_Vector (Hks.Max_Total_Hooks);
   end record;

   function Create_Engine return Execution_Engine
   with Post => Handler_Count (Create_Engine'Result) = 0;

   function Handler_Count (Engine : Execution_Engine) return Natural
   is (Natural (Handler_Vectors.Length (Engine.Handlers)));

   function Pre_Hook_Count (Engine : Execution_Engine) return Natural
   is (Natural (Pre_Hook_Vectors.Length (Engine.Pre_Hooks)));

   function Post_Hook_Count (Engine : Execution_Engine) return Natural
   is (Natural (Post_Hook_Vectors.Length (Engine.Post_Hooks)));

   function Middleware_Count (Engine : Execution_Engine) return Natural
   is (Natural (Middleware_Vectors.Length (Engine.Middleware)));

   ---------------------------------------------------------------------------
   --  Handler Registration
   ---------------------------------------------------------------------------

   procedure Attach_Handler
     (Engine     : in out Execution_Engine;
      Command_Id : Cmd.Command_Id;
      Handler    : Handler_Procedure)
   with
     Pre  => Handler /= null and then Handler_Count (Engine) < Max_Handlers,
     Post => Handler_Count (Engine) >= Handler_Count (Engine)'Old;

   function Has_Handler
     (Engine : Execution_Engine; Command_Id : Cmd.Command_Id) return Boolean;
   function Get_Handler
     (Engine : Execution_Engine; Command_Id : Cmd.Command_Id)
      return Handler_Procedure;

   ---------------------------------------------------------------------------
   --  Hook Registration
   ---------------------------------------------------------------------------

   procedure Register_Pre_Hook
     (Engine     : in out Execution_Engine;
      Command_Id : Cmd.Command_Id;
      Hook       : Pre_Run_Hook;
      Priority   : Natural := 100)
   with
     Pre  => Hook /= null and then Pre_Hook_Count (Engine) < Max_Hooks,
     Post => Pre_Hook_Count (Engine) = Pre_Hook_Count (Engine)'Old + 1;

   procedure Register_Global_Pre_Hook
     (Engine   : in out Execution_Engine;
      Hook     : Pre_Run_Hook;
      Priority : Natural := 100)
   with
     Pre  => Hook /= null and then Pre_Hook_Count (Engine) < Max_Hooks,
     Post => Pre_Hook_Count (Engine) = Pre_Hook_Count (Engine)'Old + 1;

   procedure Register_Post_Hook
     (Engine     : in out Execution_Engine;
      Command_Id : Cmd.Command_Id;
      Hook       : Post_Run_Hook;
      Priority   : Natural := 100)
   with
     Pre  => Hook /= null and then Post_Hook_Count (Engine) < Max_Hooks,
     Post => Post_Hook_Count (Engine) = Post_Hook_Count (Engine)'Old + 1;

   procedure Register_Global_Post_Hook
     (Engine   : in out Execution_Engine;
      Hook     : Post_Run_Hook;
      Priority : Natural := 100)
   with
     Pre  => Hook /= null and then Post_Hook_Count (Engine) < Max_Hooks,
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
       and then Hook_Count_For_Point (Engine, Hook_Point)
                < Hks.Max_Hooks_Per_Point;

   procedure Register_Global_Hook
     (Engine     : in out Execution_Engine;
      Hook_Point : Hks.Hook_Point_Name;
      Hook       : Hks.Hook_Procedure;
      Priority   : Natural := 100)
   with
     Pre =>
       Hook /= null
       and then Hook_Count_For_Point (Engine, Hook_Point)
                < Hks.Max_Hooks_Per_Point;

   ---------------------------------------------------------------------------
   --  Named Hook Point Execution
   ---------------------------------------------------------------------------

   procedure Execute_Hooks_At_Point
     (Engine     : Execution_Engine;
      Hook_Point : Hks.Hook_Point_Name;
      Command_Id : Cmd.Command_Id;
      Context    : in out Ctx.Execution_Context;
      Aborted    : out Boolean;
      Error_Msg  : out String_Type)
   with Pre => Ctx.Has_Command (Context);

   ---------------------------------------------------------------------------
   --  Named Hook Point Introspection
   ---------------------------------------------------------------------------

   function Hook_Count_For_Point
     (Engine : Execution_Engine; Hook_Point : Hks.Hook_Point_Name)
      return Natural
   is (Hks.Hook_Count_In_Vector (Engine.Hooks, Hook_Point));

   function Total_Hook_Count (Engine : Execution_Engine) return Natural
   is (Natural (Hks.Hook_Vectors.Length (Engine.Hooks)));

   function Is_Global_Hook_Registered
     (Engine     : Execution_Engine;
      Hook_Point : Hks.Hook_Point_Name;
      Hook       : Hks.Hook_Procedure) return Boolean
   is (Hks.Is_Global_Hook_Registered_In_Vector
         (Engine.Hooks, Hook_Point, Hook));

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
     Pre  => Mw /= null and then Middleware_Count (Engine) < Max_Middleware,
     Post => Middleware_Count (Engine) = Middleware_Count (Engine)'Old + 1;

   procedure Register_Global_Middleware
     (Engine   : in out Execution_Engine;
      Mw       : Middleware_Procedure;
      Priority : Natural := 100;
      Stage    : Middleware_Stage := Stage_Handler)
   with
     Pre  => Mw /= null and then Middleware_Count (Engine) < Max_Middleware,
     Post => Middleware_Count (Engine) = Middleware_Count (Engine)'Old + 1;

   ---------------------------------------------------------------------------
   --  Command Execution
   ---------------------------------------------------------------------------

   type Execution_Status is
     (Exec_Success,
      Exec_No_Handler,
      Exec_Prerequisite_Error,
      Exec_Pre_Hook_Error,
      Exec_Handler_Error,
      Exec_Middleware_Error,
      Exec_Post_Hook_Error);

   type Execution_Result is record
      Status    : Execution_Status;
      Exit_Code : Integer;
      Error_Msg : String_Type;
   end record;

   function Is_Success (Result : Execution_Result) return Boolean
   is (Result.Status = Exec_Success);

   procedure Execute_Command
     (Engine  : Execution_Engine;
      Context : in out Ctx.Execution_Context;
      Result  : out Execution_Result)
   with Pre => Ctx.Has_Command (Context);

   procedure Execute
     (Engine : Execution_Engine; Context : in out Ctx.Execution_Context)
   with Pre => Ctx.Has_Command (Context);

   function Execute_Command
     (Engine : Execution_Engine; Context : in out Ctx.Execution_Context)
      return Execution_Result
   with SPARK_Mode => Off, Pre => Ctx.Has_Command (Context);

private

   procedure Run_Middleware_Stage
     (Engine     : Execution_Engine;
      Command_Id : Cmd.Command_Id;
      Stage      : Middleware_Stage;
      Handler    : Handler_Procedure;
      Context    : in out Ctx.Execution_Context);

   procedure Run_Pre_Hooks
     (Engine     : Execution_Engine;
      Command_Id : Cmd.Command_Id;
      Context    : in out Ctx.Execution_Context);

   procedure Run_Post_Hooks
     (Engine     : Execution_Engine;
      Command_Id : Cmd.Command_Id;
      Context    : in out Ctx.Execution_Context);

end Aclida.CLI.Execution;
