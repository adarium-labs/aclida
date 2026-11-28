package body K2.Identities
  with SPARK_Mode, Refined_State => (Issuer_State => Last)
is

   Last : Root_Identity := NO_IDENTITY;

   function Last_Issued return Root_Identity
   is (Last)
   with Refined_Global => Last;

   procedure Issue (Id : out Root_Identity)
   with Refined_Global => (In_Out => Last)
   is
   begin
      Last := Last + 1;
      Id := Last;
   end Issue;

end K2.Identities;
