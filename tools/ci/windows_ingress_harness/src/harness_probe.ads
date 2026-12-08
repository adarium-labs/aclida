--  Child side of the Windows ingress harness (lot CI-W).
--
--  Reports, on standard output and in hexadecimal (four digits per UTF-16 code unit), the code units of
--  the command line this process received from GetCommandLineW and the value of Harness_Launch.Probe_Variable
--  read through GetEnvironmentVariableW. The output is:
--
--     CMD <hex>
--     ENV <hex>
--
--  each line ending with a line feed. The parent compares it with the units it sent.

package Harness_Probe is

   procedure Report;

end Harness_Probe;
