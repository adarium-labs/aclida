--  Client-literal proof probe for lot utf8-string-type U0 (ADR-0045 section 2).

with Aclida.UTF_8;

package Literal_Probe
  with SPARK_Mode
is

   --  An API that takes text, as Set_Long_Description will.
   procedure Consume (Text : Aclida.UTF_8.UTF_8_String)
   with Global => null;

   procedure Short_ASCII
   with Global => null;

   procedure Non_ASCII
   with Global => null;

   procedure ASCII_200_One_Line
   with Global => null;

   procedure ASCII_200_Pieces
   with Global => null;

   procedure Mixed_200_Pieces
   with Global => null;

   procedure Concatenation_Unaided (Left, Right : Aclida.UTF_8.UTF_8_String)
   with Global => null, Pre => (if Left'Length > 0 then Right'Length <= Positive'Last - Left'Last);

   procedure Concatenation_With_Lemma (Left, Right : Aclida.UTF_8.UTF_8_String)
   with Global => null, Pre => (if Left'Length > 0 then Right'Length <= Positive'Last - Left'Last);

end Literal_Probe;
