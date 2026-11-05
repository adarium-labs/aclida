--  Spike.Text: stand-in for String_Types.String_Type (anystrings). A fixed
--  SPARK-legal array keeps the out-parameter shape of Evaluate without
--  pulling the string back end into the spike.
package Spike.Text
  with SPARK_Mode
is

   type Text_Type is array (1 .. 16) of Character;

   Blank : constant Text_Type := (others => ' ');

end Spike.Text;
