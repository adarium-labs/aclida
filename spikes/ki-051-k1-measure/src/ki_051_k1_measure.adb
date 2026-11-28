--  KI-051 K1b, cost per root (protocol step 2).  Declares Roots_To_Build root
--  commands, each with Options_Per_Root options on its own command, and prints
--  the glibc in-use bytes (mallinfo2.uordblks) and VmRSS before and after.  No
--  root is destroyed: before K3 there is no Destroy, so this is the retained
--  cost per root, not a leak.

with Ada.Strings.Fixed;
with Ada.Text_IO;
with Interfaces.C;
with String_Types; use String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Ki_051_Measure_Options;

procedure Ki_051_K1_Measure is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Strs renames Ki_051_Measure_Options.Strs;

   Roots_To_Build   : constant := 500;
   Options_Per_Root : constant := 5;

   Option_Names : constant array (1 .. Options_Per_Root) of String_Type :=
     (To_String_Type ("alpha"),
      To_String_Type ("beta"),
      To_String_Type ("gamma"),
      To_String_Type ("delta"),
      To_String_Type ("epsilon"));

   --  struct mallinfo2 of glibc: ten size_t fields, uordblks is the eighth.
   type Malloc_Info is record
      Arena    : Interfaces.C.size_t;
      Ordblks  : Interfaces.C.size_t;
      Smblks   : Interfaces.C.size_t;
      Hblks    : Interfaces.C.size_t;
      Hblkhd   : Interfaces.C.size_t;
      Usmblks  : Interfaces.C.size_t;
      Fsmblks  : Interfaces.C.size_t;
      Uordblks : Interfaces.C.size_t;
      Fordblks : Interfaces.C.size_t;
      Keepcost : Interfaces.C.size_t;
   end record
   with Convention => C;

   function C_Mallinfo2 return Malloc_Info
   with Import, Convention => C, External_Name => "mallinfo2";

   --  VmRSS of /proc/self/status, in kB.
   function Vm_Rss_Kib return Long_Long_Integer is
      use Ada.Text_IO;
      File   : File_Type;
      Result : Long_Long_Integer := 0;
   begin
      Open (File, In_File, "/proc/self/status");
      while not End_Of_File (File) loop
         declare
            Line : constant String := Get_Line (File);
         begin
            if Line'Length >= 6 and then Line (Line'First .. Line'First + 5) = "VmRSS:" then
               for C of Line loop
                  if C in '0' .. '9' then
                     Result := Result * 10 + Long_Long_Integer (Character'Pos (C) - Character'Pos ('0'));
                  end if;
               end loop;
            end if;
         end;
      end loop;
      Close (File);
      return Result;
   end Vm_Rss_Kib;

   function Img (N : Long_Long_Integer) return String is
     (Ada.Strings.Fixed.Trim (Long_Long_Integer'Image (N), Ada.Strings.Left));

   Heap_Before : constant Long_Long_Integer := Long_Long_Integer (C_Mallinfo2.Uordblks);
   Rss_Before  : constant Long_Long_Integer := Vm_Rss_Kib;

   Handle : Root.Root_Command_Access;

begin
   for I in 1 .. Roots_To_Build loop
      Handle := Root.New_Root_Command (Name => To_String_Type ("app"), Description => To_String_Type ("measure"));
      for J in 1 .. Options_Per_Root loop
         Root.Add_Option
           (Handle,
            Root.Get_Command_Id (Handle),
            Strs.Create_Option (Long_Name => Option_Names (J), Description => To_String_Type ("measure")));
      end loop;
   end loop;

   declare
      Heap_After : constant Long_Long_Integer := Long_Long_Integer (C_Mallinfo2.Uordblks);
      Rss_After  : constant Long_Long_Integer := Vm_Rss_Kib;
   begin
      Ada.Text_IO.Put_Line ("roots=" & Img (Roots_To_Build) & " options_per_root=" & Img (Options_Per_Root));
      Ada.Text_IO.Put_Line ("uordblks_before=" & Img (Heap_Before) & " uordblks_after=" & Img (Heap_After));
      Ada.Text_IO.Put_Line
        ("uordblks_per_root_bytes=" & Img ((Heap_After - Heap_Before) / Roots_To_Build));
      Ada.Text_IO.Put_Line ("vmrss_before_kib=" & Img (Rss_Before) & " vmrss_after_kib=" & Img (Rss_After));
      Ada.Text_IO.Put_Line
        ("vmrss_per_root_bytes=" & Img ((Rss_After - Rss_Before) * 1024 / Roots_To_Build));
   end;
end Ki_051_K1_Measure;
