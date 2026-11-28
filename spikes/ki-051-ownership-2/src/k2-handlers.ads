--  What Run hands to a handler. The class of bindings is closed: it is declared
--  in the private part of K2.Roots and extended only by K2.Roots.Bindings.
pragma Unevaluated_Use_Of_Old (Allow);

with K2.Arenas; use K2.Arenas;

package K2.Handlers
  with SPARK_Mode
is

   type Exit_Code is range 0 .. 255;

   PARSE_ERROR : constant Exit_Code := 64;

   --  What a handler may change during Run.
   type Execution_Context is record
      Status   : Exit_Code := 0;
      Reported : Number := 0;
      Seen     : Boolean := False;
   end record;

end K2.Handlers;
