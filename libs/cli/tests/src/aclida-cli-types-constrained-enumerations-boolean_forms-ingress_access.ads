-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test access to Parse_And_Store of the generic Boolean_Forms (test crate only).
--
--  @description
--  Parse_And_Store is declared in the private part of Boolean_Forms, which this generic child sees. It stores a
--  form with a length limit given by the test, so the length boundary is exercised with small texts and no large
--  allocation.

generic
package Aclida.CLI.Types.Constrained.Enumerations.Boolean_Forms.Ingress_Access is

   --  Parses Value as a registered form and stores it in Arg with its raw octets Raw. A form above Limit octets is
   --  refused on its length, before anything is stored; Outcome carries the result.
   procedure Store
     (Arg     : in out Aclida.CLI.Arguments.Argument;
      Value   : String_Type;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   --  The String_Type ingress of a boolean argument or option, as the overriding Add_Value_From_String (Store_Text)
   --  and Add_Value_From_Ingress (Store_Ingress): a form above Limit octets is refused on its length before it is
   --  converted; otherwise it is dispatched to the UTF-8 primitive of the boolean kind.  Outcome carries the result.

   procedure Store_Text
     (Arg     : in out Enum_Argument'Class;
      Value   : String_Type;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   procedure Store_Ingress
     (Arg     : in out Enum_Argument'Class;
      Value   : String_Type;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   procedure Store_Text
     (Arg     : in out Enum_Option'Class;
      Value   : String_Type;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   procedure Store_Ingress
     (Arg     : in out Enum_Option'Class;
      Value   : String_Type;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result);

end Aclida.CLI.Types.Constrained.Enumerations.Boolean_Forms.Ingress_Access;
