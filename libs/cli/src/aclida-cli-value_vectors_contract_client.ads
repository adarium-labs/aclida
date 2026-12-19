-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  A client of the public contract of Aclida.CLI.Value_Vectors (private, SPARK, A-U5b-42, A-U5b-44): it deduces,
--  from the postconditions alone, the facts a caller of Replace_Element, "&", First, Next and Find can rely on.
--
--  @description
--  The package is a proof-only client: each procedure is ghost and static (no run-time code). The bodies use the
--  public contract only, not the body of Aclida.CLI.Value_Vectors.

with Ada.Containers;
with Aclida.CLI.Value_Vectors;
with Aclida.UTF_8;

private package Aclida.CLI.Value_Vectors_Contract_Client
  with SPARK_Mode => On, Always_Terminates
is

   use Aclida.CLI.Value_Vectors;
   use type Ada.Containers.Count_Type;

   --  Replacing the text at Position leaves the text at every other index unchanged.
   procedure Deduce_Replace_Keeps_Other
     (Container : in out Vector; Position : Cursor; Other : Positive; New_Item : Aclida.UTF_8.UTF_8_String)
   with
     Ghost  => Static,
     Global => null,
     Pre    =>
       Has_Element (Container, Position)
       and then Other <= Natural (Length (Container))
       and then Other /= Position_Index (Container, Position),
     Post   =>
       Element (Container, Other) = Element (Container'Old, Other) and then Element (Container, Position) = New_Item;

   --  The text at index Length (Left) + 1 of a concatenation is the first text of Right.
   procedure Deduce_Concatenation_Element (Left : Vector; Right : Vector)
   with
     Ghost  => Static,
     Global => null,
     Pre    => Length (Left) <= Ada.Containers.Count_Type'Last - Length (Right) and then not Is_Empty (Right),
     Post   => Element (Left & Right, Natural (Length (Left)) + 1) = First_Element (Right);

   --  With two texts or more, the position after the first one has index 2.
   procedure Deduce_Second_Position (Container : Vector)
   with
     Ghost  => Static,
     Global => null,
     Pre    => Length (Container) >= 2,
     Post   =>
       Has_Element (Container, Next (Container, First (Container)))
       and then Position_Index (Container, Next (Container, First (Container))) = 2;

   --  With the texts (Item, other, Item), Find returns the position of index 1, not the one of index 3.
   procedure Deduce_Find_Returns_First (Container : Vector; Item : Aclida.UTF_8.UTF_8_String)
   with
     Ghost  => Static,
     Global => null,
     Pre    =>
       Length (Container) = 3
       and then Element (Container, 1) = Item
       and then Element (Container, 2) /= Item
       and then Element (Container, 3) = Item,
     Post   =>
       Has_Element (Container, Find (Container, Item)) and then Position_Index (Container, Find (Container, Item)) = 1;

end Aclida.CLI.Value_Vectors_Contract_Client;
