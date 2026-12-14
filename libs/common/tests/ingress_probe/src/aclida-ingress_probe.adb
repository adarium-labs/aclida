-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Text_IO;
with Aclida.OS_Ingress;
with Aclida.OS_Ingress_Value;

package body Aclida.Ingress_Probe is

   Hex_Digits : constant String := "0123456789ABCDEF";
   Prefix     : constant String := "ACLIDA_PROBE_";

   function Hex (Octets : String) return String is
      Result : String (1 .. 2 * Octets'Length);
      J      : Positive := 1;
   begin
      if Octets'Length = 0 then
         return "-";
      end if;
      for C of Octets loop
         Result (J) := Hex_Digits (Character'Pos (C) / 16 + 1);
         Result (J + 1) := Hex_Digits (Character'Pos (C) mod 16 + 1);
         J := J + 2;
      end loop;
      return Result;
   end Hex;

   procedure Read_Env (Name : String; Item : out Aclida.OS_Ingress.Environment_Value; Ok : out Boolean) is
      Outcome : Aclida.OS_Ingress.Environment_Results.Result;
   begin
      Aclida.OS_Ingress.Read_Environment (Name, Outcome);
      Ok := Aclida.OS_Ingress.Environment_Results.Is_Success (Outcome);
      if Ok then
         Item := Aclida.OS_Ingress.Environment_Results.Get_Value (Outcome);
      end if;
   end Read_Env;

   --  Prints the lookup of Name. Is_Set is True when the variable is present and not empty
   --  (the NO_COLOR rule of ADR-0019).
   procedure Print_Env (Name : String; Is_Set : out Boolean) is
      Item : Aclida.OS_Ingress.Environment_Value;
      Ok   : Boolean;
   begin
      Read_Env (Name, Item, Ok);
      Is_Set := False;
      if not Ok then
         Ada.Text_IO.Put_Line ("ENV " & Name & " OS-ERROR");
      elsif not Aclida.OS_Ingress_Value.Is_Present (Item) then
         Ada.Text_IO.Put_Line ("ENV " & Name & " ABSENT");
      elsif Aclida.OS_Ingress_Value.Length (Item) = 0 then
         Ada.Text_IO.Put_Line ("ENV " & Name & " PRESENT EMPTY");
      else
         Is_Set := True;
         Ada.Text_IO.Put_Line ("ENV " & Name & " PRESENT " & Hex (Aclida.OS_Ingress_Value.Raw (Item)));
      end if;
   end Print_Env;

   --  The visitor of Iterate_Environment: only the probe's own variables are printed.
   --  An entry without a name (such as the hidden "=..." entries of a Windows block) must never be visited.
   procedure Visit (Name : String; Item : Aclida.OS_Ingress.Environment_Value) is
   begin
      if Name'Length = 0 then
         Ada.Text_IO.Put_Line ("ITER NAMELESS VISITED");
      elsif Name'Length >= Prefix'Length and then Name (Name'First .. Name'First + Prefix'Length - 1) = Prefix then
         Ada.Text_IO.Put_Line ("ITER " & Name & " " & Hex (Aclida.OS_Ingress_Value.Raw (Item)));
      end if;
   end Visit;

   --  Opens the file whose name is the raw octets of ACLIDA_PROBE_OPEN with the narrow Ada API
   --  (Ada.Text_IO.Open), and prints the outcome. Nothing is printed when the variable is not set.
   procedure Try_Open is
      Item : Aclida.OS_Ingress.Environment_Value;
      Ok   : Boolean;
      File : Ada.Text_IO.File_Type;
   begin
      Read_Env ("ACLIDA_PROBE_OPEN", Item, Ok);
      if Ok and then Aclida.OS_Ingress_Value.Is_Present (Item) then
         begin
            Ada.Text_IO.Open (File, Ada.Text_IO.In_File, Aclida.OS_Ingress_Value.Raw (Item));
            Ada.Text_IO.Close (File);
            Ada.Text_IO.Put_Line ("OPEN OK");
         exception
            when Error : others =>
               Ada.Text_IO.Put_Line ("OPEN ERROR " & Ada.Exceptions.Exception_Name (Error));
         end;
      end if;
   end Try_Open;

   procedure Run is
      --@covers llr_8_parse.77
      --@covers llr_8_parse.78
      --@covers llr_8_parse.79
      --@covers llr_8_parse.80
      --@covers llr_8_parse.81
      --@covers llr_8_parse.82
      --@covers llr_8_parse.83
      --@covers llr_8_parse.84
      --@covers llr_8_parse.85
      --@covers llr_8_parse.86
      --@covers llr_8_parse.87
      --@covers llr_8_parse.88
      --@covers llr_17_env.51
      Count       : constant Natural := Aclida.OS_Ingress.Argument_Count;
      Iterated_Ok : Boolean;
      Disabled    : Boolean;
      Ignored     : Boolean;
   begin
      Ada.Text_IO.Put_Line
        ("ARGC ACLIDA" & Natural'Image (Count) & " CL" & Natural'Image (Ada.Command_Line.Argument_Count));

      for I in 1 .. Count loop
         declare
            Raw_Octets : constant String := Aclida.OS_Ingress.Argument_Raw (I);
            Shown      : constant String := Aclida.OS_Ingress.Argument_Text (I);
            Command    : constant String := Ada.Command_Line.Argument (I);
         begin
            Ada.Text_IO.Put_Line
              ("ARG"
               & Natural'Image (I)
               & " LENGTH"
               & Natural'Image (Aclida.OS_Ingress.Argument_Length (I))
               & " SCALARS"
               & Natural'Image (Aclida.OS_Ingress.Argument_Scalar_Count (I))
               & " RAW "
               & Hex (Raw_Octets)
               & " TEXT "
               & Hex (Shown)
               & " CL "
               & Hex (Command)
               & " VERDICT "
               & (if Raw_Octets = Command then "SAME" else "DIFF"));
         end;
      end loop;

      Print_Env ("NO_COLOR", Disabled);
      Ada.Text_IO.Put_Line ("NO_COLOR_DISABLED " & (if Disabled then "TRUE" else "FALSE"));
      Print_Env ("ACLIDA_PROBE_NONBMP", Ignored);
      Print_Env ("ACLIDA_PROBE_EMPTY", Ignored);
      Print_Env ("ACLIDA_PROBE_ABSENT", Ignored);

      Aclida.OS_Ingress.Iterate_Environment (Visit'Access, Iterated_Ok);
      Ada.Text_IO.Put_Line ("ENVIRONMENT ITERATED " & (if Iterated_Ok then "TRUE" else "FALSE"));

      Try_Open;
   end Run;

end Aclida.Ingress_Probe;
