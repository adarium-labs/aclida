-------------------------------------------------------------------------------
--  Aclida.CLI.Prerequisites - Declarative Command Prerequisites (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Directories; use Ada.Directories;
with Ada.Environment_Variables;
with Aclida.CLI.Command;
with Aclida.CLI.Context;

package body Aclida.CLI.Prerequisites
  with SPARK_Mode => Off
is

   package Cmd renames Aclida.CLI.Command;
   package Ctx renames Aclida.CLI.Context;

   function Prerequisites_Equal (Left, Right : Prerequisite_Definition) return Boolean is
   begin
      return Left.Kind = Right.Kind and then Left.Failure_Message = Right.Failure_Message;
   end Prerequisites_Equal;

   function Require_Metadata (Key : String_Type; Message : String_Type := Empty_String) return Prerequisite_Definition
   is
   begin
      return (Kind => Metadata_Key_Present, Failure_Message => Message, Metadata_Presence_Key => Key);
   end Require_Metadata;

   function Require_Metadata_Value
     (Key : String_Type; Expected_Value : String_Type; Message : String_Type := Empty_String)
      return Prerequisite_Definition is
   begin
      return
        (Kind                  => Metadata_Key_Equals,
         Failure_Message       => Message,
         Metadata_Equals_Key   => Key,
         Metadata_Equals_Value => Expected_Value);
   end Require_Metadata_Value;

   function Require_File (Path : String_Type; Message : String_Type := Empty_String) return Prerequisite_Definition is
   begin
      return (Kind => File_Exists, Failure_Message => Message, Path => Path);
   end Require_File;

   function Require_Directory (Path : String_Type; Message : String_Type := Empty_String) return Prerequisite_Definition
   is
   begin
      return (Kind => Directory_Exists, Failure_Message => Message, Path => Path);
   end Require_Directory;

   function Require_Environment
     (Variable_Name : String_Type; Message : String_Type := Empty_String) return Prerequisite_Definition is
   begin
      return
        (Kind => Environment_Variable_Present, Failure_Message => Message, Environment_Presence_Name => Variable_Name);
   end Require_Environment;

   function Require_Environment_Value
     (Variable_Name : String_Type; Expected_Value : String_Type; Message : String_Type := Empty_String)
      return Prerequisite_Definition is
   begin
      return
        (Kind                     => Environment_Variable_Equals,
         Failure_Message          => Message,
         Environment_Equals_Name  => Variable_Name,
         Environment_Equals_Value => Expected_Value);
   end Require_Environment_Value;

   function Require_Predicate
     (Predicate        : not null Predicate_Function;
      Predicate_Name   : String_Type := Empty_String;
      Message          : String_Type := Empty_String;
      Spark_Compatible : Boolean := False) return Prerequisite_Definition is
   begin
      return
        (Kind             => Custom_Predicate,
         Failure_Message  => Message,
         Predicate        => Predicate,
         Predicate_Name   => Predicate_Name,
         Spark_Compatible => Spark_Compatible);
   end Require_Predicate;

   function Path_Matches (Path : String_Type; Expect_Directory : Boolean) return Boolean is
      Native_Path : constant String := To_Latin_1 (Path);
   begin
      if not Ada.Directories.Exists (Native_Path) then
         return False;
      end if;

      if Expect_Directory then
         return Kind (Native_Path) = Directory;
      end if;

      return Kind (Native_Path) = Ordinary_File;
   exception
      when others =>
         return False;
   end Path_Matches;

   function Environment_Present (Variable_Name : String_Type) return Boolean is
      Native_Name : constant String := To_Latin_1 (Variable_Name);
   begin
      return Ada.Environment_Variables.Exists (Native_Name);
   exception
      when others =>
         return False;
   end Environment_Present;

   function Environment_Equals (Variable_Name, Expected_Value : String_Type) return Boolean is
      Native_Name : constant String := To_Latin_1 (Variable_Name);
   begin
      return
        Ada.Environment_Variables.Exists (Native_Name)
        and then Ada.Environment_Variables.Value (Native_Name) = To_Latin_1 (Expected_Value);
   exception
      when others =>
         return False;
   end Environment_Equals;

   function Default_Message (Command_Definition : Cmd.Command; Item : Prerequisite_Definition) return String_Type is
      Command_Name : constant String := Cmd.Get_Name (Command_Definition);
   begin
      case Item.Kind is
         when Metadata_Key_Present         =>
            return
              To_String_Type
                ("command '"
                 & Command_Name
                 & "' requires metadata key '"
                 & To_Latin_1 (Item.Metadata_Presence_Key)
                 & "'");

         when Metadata_Key_Equals          =>
            return
              To_String_Type
                ("command '"
                 & Command_Name
                 & "' requires metadata '"
                 & To_Latin_1 (Item.Metadata_Equals_Key)
                 & "' = '"
                 & To_Latin_1 (Item.Metadata_Equals_Value)
                 & "'");

         when File_Exists                  =>
            return
              To_String_Type ("command '" & Command_Name & "' requires file '" & To_Latin_1 (Item.Path) & "' to exist");

         when Directory_Exists             =>
            return
              To_String_Type
                ("command '" & Command_Name & "' requires directory '" & To_Latin_1 (Item.Path) & "' to exist");

         when Environment_Variable_Present =>
            return
              To_String_Type
                ("command '"
                 & Command_Name
                 & "' requires environment variable '"
                 & To_Latin_1 (Item.Environment_Presence_Name)
                 & "'");

         when Environment_Variable_Equals  =>
            return
              To_String_Type
                ("command '"
                 & Command_Name
                 & "' requires environment variable '"
                 & To_Latin_1 (Item.Environment_Equals_Name)
                 & "' = '"
                 & To_Latin_1 (Item.Environment_Equals_Value)
                 & "'");

         when Custom_Predicate             =>
            return
              To_String_Type
                ("command '" & Command_Name & "' failed prerequisite '" & To_Latin_1 (Item.Predicate_Name) & "'");
      end case;
   end Default_Message;

   function Failure_Message (Command_Definition : Cmd.Command; Item : Prerequisite_Definition) return String_Type is
   begin
      if Is_Empty (Item.Failure_Message) then
         return Default_Message (Command_Definition, Item);
      end if;

      return Item.Failure_Message;
   end Failure_Message;

   function Is_Satisfied (Item : Prerequisite_Definition; Context : Ctx.Execution_Context) return Boolean is
   begin
      case Item.Kind is
         when Metadata_Key_Present         =>
            return Ctx.Has_Metadata (Context, Item.Metadata_Presence_Key);

         when Metadata_Key_Equals          =>
            return
              Ctx.Has_Metadata (Context, Item.Metadata_Equals_Key)
              and then Ctx.Get_Metadata (Context, Item.Metadata_Equals_Key) = To_Latin_1 (Item.Metadata_Equals_Value);

         when File_Exists                  =>
            return Path_Matches (Item.Path, Expect_Directory => False);

         when Directory_Exists             =>
            return Path_Matches (Item.Path, Expect_Directory => True);

         when Environment_Variable_Present =>
            return Environment_Present (Item.Environment_Presence_Name);

         when Environment_Variable_Equals  =>
            return Environment_Equals (Item.Environment_Equals_Name, Item.Environment_Equals_Value);

         when Custom_Predicate             =>
            return Item.Predicate /= null and then Item.Predicate (Context);
      end case;
   end Is_Satisfied;

   function Evaluate_All (Command_Definition : Cmd.Command; Context : Ctx.Execution_Context) return Evaluation_Result is
      Count : constant Natural := Cmd.Prerequisite_Count (Command_Definition);
   begin
      if Context.Prerequisites.Mode = Bypass_All or else Count = 0 then
         return (Satisfied => True, Failed_Index => 0, Error_Message => Empty_String);
      end if;

      for Index in 1 .. Count loop
         declare
            Item : constant Prerequisite_Definition := Cmd.Get_Prerequisite (Command_Definition, Index);
         begin
            if not Is_Satisfied (Item, Context) then
               return
                 (Satisfied     => False,
                  Failed_Index  => Index,
                  Error_Message => Failure_Message (Command_Definition, Item));
            end if;
         end;
      end loop;

      return (Satisfied => True, Failed_Index => 0, Error_Message => Empty_String);
   end Evaluate_All;

end Aclida.CLI.Prerequisites;
