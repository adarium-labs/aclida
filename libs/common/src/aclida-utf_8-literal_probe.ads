-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Client-literal proof probe of lot utf8-string-type U0 (ADR-0045 section 2).
--
--  @description
--  Each procedure passes one kind of literal, or one concatenation, to a
--  parameter of subtype Aclida.UTF_8.UTF_8_String. GNATprove must prove the
--  predicate check at each call. Measured in
--  workflow/utf8-string-type/u0-measurements.md, section 4.
--
--  The procedures have no run-time behaviour. The unit sits in libs/common/src
--  so that `gmake prove-unit` reaches it (tools/prove.sh only proves the
--  Source_Dirs of a crate). It is a public child only so that the test suite
--  can call it (aclida_utf_8_tests); it is not part of the intended API, and
--  U0 closure decides whether it stays (open question, lot utf8-string-type).
--
--@covers none: backlog llr_39_nfr_backlog.11 (client-literal proof probe; proof evidence, no run-time clause)

package Aclida.UTF_8.Literal_Probe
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

   procedure Concatenation_With_Lemma (Left, Right : Aclida.UTF_8.UTF_8_String)
   with Global => null, Pre => (if Left'Length > 0 then Right'Length <= Positive'Last - Left'Last);

end Aclida.UTF_8.Literal_Probe;
