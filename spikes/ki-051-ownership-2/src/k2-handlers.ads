--  What Run hands to a handler, and what the dispatch reports back (ADR-0042
--  § 3: an exception a handler raises is caught at the boundary and becomes
--  an outcome value). The class of bindings is closed: it is declared in the
--  private part of K2.Roots and extended only by K2.Roots.Bindings.
with String_Types; use String_Types;
with K2.Arenas; use K2.Arenas;

package K2.Handlers
  with SPARK_Mode
is

   type Exit_Code is range 0 .. 255;

   PARSE_ERROR    : constant Exit_Code := 64;
   CALLBACK_ERROR : constant Exit_Code := 3;     --  a handler raised (ADR-0042 § 3, callback-error)

   type Outcome_Kind is (Handler_Returned, Handler_Raised);

   type Handler_Outcome is record
      Kind           : Outcome_Kind := Handler_Returned;
      Exception_Name : String_Type := Null_String_Value;
   end record;

   --  What a handler may change during Run.
   type Execution_Context is record
      Status   : Exit_Code := 0;
      Reported : Number := 0;
      Seen     : Boolean := False;
   end record;

end K2.Handlers;
