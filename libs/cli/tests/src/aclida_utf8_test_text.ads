-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test-support identity for the UTF-8 text contract (utf8-u5a, migration-plan principle 5).
--
--  @description
--  Literal wraps To_String_Type ("...") in the test units still compile while the API takes
--  Aclida.UTF_8.UTF_8_String: Ada resolves the overload by the expected type. The octets are unchanged.

package Aclida_UTF8_Test_Text is

   function To_String_Type (Item : String) return String is (Item);

end Aclida_UTF8_Test_Text;
