-------------------------------------------------------------------------------
--  Dotenv_Provider - body
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Environment;
with Aclida.Errors;
with Aclida.UTF_8.Case_Mapping;
with Aclida.UTF_8.Substitution;

package body Dotenv_Provider is

   --  Strip leading/trailing ASCII spaces and tabs from a plain String.
   function Strip (S : String) return String is
      First : Integer := S'First;
      Last  : Integer := S'Last;
   begin
      while First <= Last and then (S (First) = ' ' or else S (First) = ASCII.HT) loop
         First := First + 1;
      end loop;
      while Last >= First and then (S (Last) = ' ' or else S (Last) = ASCII.HT) loop
         Last := Last - 1;
      end loop;
      return S (First .. Last);
   end Strip;

   ----------
   -- Make --
   ----------

   function Make (Content : Aclida.UTF_8.UTF_8_String) return Dotenv_Provider is
   begin
      return (VP.Value_Provider with Content_Length => Content'Length, Content => Content);
   end Make;

   ----------
   -- Name --
   ----------

   overriding
   function Name (Self : Dotenv_Provider) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "dotenv provider";
   end Name;

   ------------
   -- Lookup --
   ------------

   overriding
   function Lookup
     (Self : Dotenv_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path) return VP.Lookup_Result
   is
      --  The KEY is the framework's environment name for the option (empty prefix): the full
      --  Unicode upper-case mapping, then '-' -> '_'. Ada.Characters.Handling.To_Upper works octet
      --  by octet and would corrupt multi-byte UTF-8 (e.g. e-acute C3 A9 -> E3 A9).
      --  Derive_Env_Name requires its mapped length to fit (Derived_Name_Fits). A name that does
      --  not fit is reported absent below: it cannot match any key, and no exception is raised.
      Fits : constant Boolean :=
        Aclida.CLI.Environment.Derived_Name_Fits (Aclida.UTF_8.Case_Mapping.Case_Length (Long_Name, True), 0);
      Want : constant String := (if Fits then Aclida.CLI.Environment.Derive_Env_Name (Long_Name, "") else "");
      Doc  : constant String := Self.Content;

      Line_Start : Integer := Doc'First;

   begin
      --  Self-filtering: this provider only serves root-scope arguments.
      --  Subcommand-declared arguments are declined, letting later providers
      --  (or the default) handle them.  @relation(FUNC-SHELL-003-A)
      if VP.Length (Path) > 0 then
         return VP.Make_Skipped;
      end if;

      if not Fits then
         return VP.Make_Absent;
      end if;

      --  Scan the document line by line.
      for I in Doc'First .. Doc'Last + 1 loop
         if I > Doc'Last or else Doc (I) = ASCII.LF then
            declare
               Raw : constant String := Strip (Doc (Line_Start .. I - 1));
               Eq  : Natural := 0;
            begin
               if Raw'Length > 0 and then Raw (Raw'First) /= '#' then
                  for J in Raw'Range loop
                     if Raw (J) = '=' then
                        Eq := J;
                        exit;
                     end if;
                  end loop;

                  if Eq = 0 then
                     --  Non-comment, non-blank line with no '=' is malformed.
                     --  Report it as a Failed result rather than raising.
                     --  @relation(FUNC-SHELL-003-D)
                     return
                       VP.Make_Failed
                         (Aclida.Errors.Make_Error
                            (Aclida.UTF_8.Substitution.To_Well_Formed
                               (("dotenv: malformed line (missing '='): " & Raw))));
                  end if;

                  declare
                     Key : constant String := Strip (Raw (Raw'First .. Eq - 1));
                     Val : constant String := Strip (Raw (Eq + 1 .. Raw'Last));
                  begin
                     if Key = Want then
                        --  DB_PASS is a secret: flag the Found result Sensitive
                        --  so the framework redacts it everywhere.  The
                        --  single-value Make_Found overload avoids building a
                        --  Value_Vector by hand.  @relation(FUNC-SHELL-003-E)
                        return VP.Make_Found (Val, Sensitive => Key = "DB_PASS");
                     end if;
                  end;
               end if;
            end;
            Line_Start := I + 1;
         end if;
      end loop;

      --  Consulted, no matching key: absent (resolution continues).
      return VP.Make_Absent;
   end Lookup;

end Dotenv_Provider;
