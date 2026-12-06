-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test access to the bounded Store_Ingress of Aclida.CLI.Arguments (test crate only).
--
--  @description
--  Store_Ingress takes the octet limit of its text as a parameter (private part of
--  Aclida.CLI.Arguments). This child package exposes the outcome of a store with a
--  given limit, so the boundary is tested with small texts and no large allocation.

package Aclida.CLI.Arguments.Ingress_Access is

   --  Whether a text of Text stored as an ingress value with the octet limit Limit is accepted.
   --  Limit is in octets; the body checks it against the seam bound.
   function Accepted (Text : String; Limit : Natural) return Boolean;

end Aclida.CLI.Arguments.Ingress_Access;
