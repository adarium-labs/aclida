--  Library-level instance of the string option constructors.  The instance
--  must sit at library level: instantiated in the procedure, Create_Option
--  fails its accessibility check (PROGRAM_ERROR) when the option is built.

with Aclida.CLI.Types.Constrained.Strings;

package Ki_051_Measure_Options is
   package Strs is new Aclida.CLI.Types.Constrained.Strings;
end Ki_051_Measure_Options;
