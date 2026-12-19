-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  A client of the public contract of Aclida.CLI.Context.Bounded_Failure_Text (private, SPARK, ADR-0045,
--  A-U5b-2): it deduces the shape of a truncated failure text from Is_Prescribed_Cut alone.
--
--  @description
--  The package is a proof-only client: its procedure is ghost and static (no run-time code). It uses the
--  public contract only, not the body of Aclida.CLI.Context, and it shows that a caller of Bounded_Failure_Text
--  learns, for a text too long to fit, that the result starts with a prefix of the text and ends with
--  TRUNCATION_MARKER.

with Aclida.CLI.Context;
with Aclida.UTF_8;

private package Aclida.CLI.Context_Contract_Client
  with SPARK_Mode => On, Always_Terminates
is

   --  For a text longer than the bound, the bounded text ends with TRUNCATION_MARKER and starts with the
   --  prefix of the text that precedes the marker.
   procedure Deduce_Truncated_Shape (Text : Aclida.UTF_8.UTF_8_String)
   with
     Ghost  => Static,
     Global => null,
     Pre    => Text'First = 1 and then Text'Length > Aclida.CLI.Context.MAX_FAILURE_TEXT_LENGTH,
     Post   =>
       Aclida.CLI.Context.Bounded_Failure_Text (Text)'Length >= Aclida.CLI.Context.TRUNCATION_MARKER'Length
       and then Aclida.CLI.Context.Bounded_Failure_Text (Text)
                  (Aclida.CLI.Context.Bounded_Failure_Text (Text)'Length
                   - Aclida.CLI.Context.TRUNCATION_MARKER'Length
                   + 1
                   .. Aclida.CLI.Context.Bounded_Failure_Text (Text)'Length)
                = Aclida.CLI.Context.TRUNCATION_MARKER
       and then Aclida.CLI.Context.Bounded_Failure_Text (Text)
                  (1
                   .. Aclida.CLI.Context.Bounded_Failure_Text (Text)'Length
                      - Aclida.CLI.Context.TRUNCATION_MARKER'Length)
                = Text
                    (1
                     .. Aclida.CLI.Context.Bounded_Failure_Text (Text)'Length
                        - Aclida.CLI.Context.TRUNCATION_MARKER'Length);

end Aclida.CLI.Context_Contract_Client;
