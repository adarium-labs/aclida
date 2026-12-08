--  The transport vectors of the Windows ingress harness (lot CI-W).
--
--  Each vector is a raw command-line tail, sent after the harness executable and the --child marker,
--  and a value for the probe environment variable. The parent compares, unit for unit, what the child
--  reads back with what it sent. The vector list is fixed: a change here changes the oracle.

package Harness_Vectors is

   type Vector_Index is range 1 .. 9;

   --  Short description, printed in the result table.
   function Name (Index : Vector_Index) return String;

   --  Raw command-line tail (UTF-16 code units, one Wide_Character each).
   function Command_Tail (Index : Vector_Index) return Wide_String;

   --  Value of the probe environment variable for this vector.
   function Environment_Value (Index : Vector_Index) return Wide_String;

end Harness_Vectors;
