--  Spike.Context: stand-in for Aclida.CLI.Context.Execution_Context.
--  The real type is a large record; only its by-copy passing matters here.
package Spike.Context
  with SPARK_Mode
is

   type Execution_Context is record
      Depth : Natural := 0;
   end record;

end Spike.Context;
