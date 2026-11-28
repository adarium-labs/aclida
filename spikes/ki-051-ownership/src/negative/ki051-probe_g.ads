--  KI-051 spike, GNATprove crash probe (g): a formal unbounded vector of plain
--  String_Type (the shape libs/cli already uses, e.g. String_Type_Vectors).
with SPARK.Containers.Formal.Unbounded_Vectors;
with SPARK.Containers.Types; use SPARK.Containers.Types;
with String_Types; use String_Types;

package Ki051.Probe_G
  with SPARK_Mode, Always_Terminates
is
   package Text_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => String_Type);
   use Text_Vectors;

   procedure Push (Texts : in out Vector; Item : String_Type)
   with Global => null, Pre => Length (Texts) < 1_000, Post => Length (Texts) = Length (Texts)'Old + 1;
end Ki051.Probe_G;
