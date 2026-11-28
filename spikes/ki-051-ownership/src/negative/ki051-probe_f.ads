--  KI-051 spike, probe (f): the argument arena as a SPARK formal unbounded
--  vector of class-wide elements (no SPARK access type, so no ownership
--  reasoning on String_Type objects; heap-backed, grows on demand).
with SPARK.Containers.Formal.Unbounded_Vectors;
with SPARK.Containers.Types; use SPARK.Containers.Types;
with String_Types; use String_Types;
with Ki051.Arguments; use Ki051.Arguments;

package Ki051.Probe_F
  with SPARK_Mode, Always_Terminates
is

   package Argument_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => Abstract_Argument'Class);
   use Argument_Vectors;

   MAX_ARGUMENTS : constant := 1_000;

   function Is_Flag (Arena : Vector; Index : Positive) return Boolean
   is (Index <= Last_Index (Arena) and then Element (Arena, Index) in Flag_Argument'Class)
   with Ghost;

   procedure Add_Flag (Arena : in out Vector; Name : String_Type; Index : out Positive)
   with
     Global => null,
     Pre    => Length (Arena) < MAX_ARGUMENTS,
     Post   =>
       Length (Arena) = Length (Arena)'Old + 1
       and then Index = Last_Index (Arena)
       and then Is_Flag (Arena, Index)
       and then not Get_Flag (Arena, Index);

   function Get_Flag (Arena : Vector; Index : Positive) return Boolean
   with Global => null, Pre => Is_Flag (Arena, Index);

   procedure Record_Flag (Arena : in out Vector; Index : Positive)
   with
     Global => null,
     Pre    => Is_Flag (Arena, Index),
     Post   => Length (Arena) = Length (Arena)'Old and then Is_Flag (Arena, Index) and then Get_Flag (Arena, Index);

   procedure Destroy (Arena : in out Vector)
   with Global => null, Post => Is_Empty (Arena);

end Ki051.Probe_F;
