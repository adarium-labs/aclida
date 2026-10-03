-------------------------------------------------------------------------------
--  aclida_docgen - Constraints: format-neutral constraint documentation core
--  (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Pure queries over the constraint facts of the model (REQ-MAN-012).  No
--  I/O, no exceptions: an unknown kind or operator, a missing operand or an
--  unresolvable reference degrades to the documented fallback, never to a
--  failure.  Recursion is bounded by the reader's tree depth cap.

package body Aclida_Docgen.Constraints
  with SPARK_Mode => Off
is

   use Ada.Strings.Unbounded;
   use Aclida_Docgen.Model;

   ---------------------------------------------------------------------------
   --  Part builders
   ---------------------------------------------------------------------------

   procedure Add_Part (Parts : in out Part_Vectors.Vector; Kind : Part_Kind; Text : String) is
   begin
      Parts.Append (Part'(Kind => Kind, Text => To_Unbounded_String (Text)));
   end Add_Part;

   procedure Add_Text (Parts : in out Part_Vectors.Vector; Text : String) is
   begin
      Add_Part (Parts, Text_Part, Text);
   end Add_Text;

   procedure Add_Ref (Parts : in out Part_Vectors.Vector; Ref : Constraint_Ref) is
   begin
      Add_Part (Parts, Reference_Part, Reference_Label (Ref));
   end Add_Ref;

   procedure Add_Literal (Parts : in out Part_Vectors.Vector; Text : Unbounded_String) is
   begin
      Add_Part (Parts, Literal_Part, To_String (Text));
   end Add_Literal;

   --  Refs (First .. last) as a list: "A, B and C" (Use_And: "A and B" for
   --  two, "A" for one) or "A, B, C" (the "of" lists).
   procedure Add_Ref_List
     (Parts : in out Part_Vectors.Vector; Refs : Ref_Vectors.Vector; First : Positive; Use_And : Boolean)
   is
      Last : constant Natural := Natural (Refs.Last_Index);
   begin
      for I in First .. Last loop
         if I > First then
            Add_Text (Parts, (if Use_And and then I = Last then " and " else ", "));
         end if;
         Add_Ref (Parts, Refs.Element (I));
      end loop;
   end Add_Ref_List;

   --  The values of a one-of / not-one-of node, ", "-joined literals.
   procedure Add_Literal_List (Parts : in out Part_Vectors.Vector; Values : String_Vectors.Vector) is
      First : Boolean := True;
   begin
      for Value of Values loop
         if not First then
            Add_Text (Parts, ", ");
         end if;
         Add_Literal (Parts, Value);
         First := False;
      end loop;
   end Add_Literal_List;

   --  The first letter of the first plain-text part upper-cased (ASCII); a
   --  sentence that starts with a reference or a literal is left as carried
   --  (the spelling of an argument is never altered).
   procedure Capitalise (Parts : in out Part_Vectors.Vector) is
   begin
      if Parts.Is_Empty or else Parts.First_Element.Kind /= Text_Part then
         return;
      end if;
      declare
         Head : Part := Parts.First_Element;
         Text : String := To_String (Head.Text);
      begin
         if Text'Length > 0 and then Text (Text'First) in 'a' .. 'z' then
            Text (Text'First) := Character'Val (Character'Pos (Text (Text'First)) - 32);
            Head.Text := To_Unbounded_String (Text);
            Parts.Replace_Element (Parts.First_Index, Head);
         end if;
      end;
   end Capitalise;

   ---------------------------------------------------------------------------
   --  Reference label
   ---------------------------------------------------------------------------

   --  @relation(REQ-MAN-012)
   function Reference_Label (Ref : Constraint_Ref) return String is
   begin
      if Length (Ref.Command) > 0 then
         return To_String (Ref.Command) & " " & To_String (Ref.Name);
      end if;
      return To_String (Ref.Name);
   end Reference_Label;

   ---------------------------------------------------------------------------
   --  Condition and effect phrase tables (REQ-MAN-012 "ENGLISH READING")
   ---------------------------------------------------------------------------

   --  True when a child of an and / or / not condition needs parentheses.
   function Is_Compound (Node : Tree_Ptr) return Boolean is
      Op : constant String := (if Node = null then "" else To_String (Node.all.Op));
   begin
      return Op = "and" or else Op = "or" or else Op = "not";
   end Is_Compound;

   procedure Describe_Condition (Parts : in out Part_Vectors.Vector; Node : Tree_Ptr; Depth : Natural);

   --  The children of an and / or node joined by Joiner (" and " / " or ");
   --  False (and nothing added) when there is no child.
   procedure Describe_Condition_Children
     (Parts : in out Part_Vectors.Vector; Node : Tree_Ptr; Joiner : String; Depth : Natural)
   is
      First : Boolean := True;
   begin
      for Child of Node.all.Of_Nodes loop
         if not First then
            Add_Text (Parts, Joiner);
         end if;
         First := False;
         if Is_Compound (Child) then
            Add_Text (Parts, "(");
            Describe_Condition (Parts, Child, Depth + 1);
            Add_Text (Parts, ")");
         else
            Describe_Condition (Parts, Child, Depth + 1);
         end if;
      end loop;
   end Describe_Condition_Children;

   procedure Describe_Condition (Parts : in out Part_Vectors.Vector; Node : Tree_Ptr; Depth : Natural) is

      --  An operator that needs its argument and one operand.
      function Arg_Ok return Boolean
      is (Node.all.Arg_Present and then Length (Node.all.Arg.Name) > 0);

      --  "<arg> <phrase> <value>"; Lead is "the length of " for the
      --  length operators.
      procedure Comparison (Lead : String; Phrase : String) is
      begin
         if not Arg_Ok or else Length (Node.all.Value) = 0 then
            Add_Text (Parts, NOT_DESCRIBABLE);
            return;
         end if;
         if Lead'Length > 0 then
            Add_Text (Parts, Lead);
         end if;
         Add_Ref (Parts, Node.all.Arg);
         Add_Text (Parts, Phrase);
         Add_Literal (Parts, Node.all.Value);
      end Comparison;

      procedure Between (Lead : String) is
      begin
         if not Arg_Ok or else Length (Node.all.Minimum) = 0 or else Length (Node.all.Maximum) = 0 then
            Add_Text (Parts, NOT_DESCRIBABLE);
            return;
         end if;
         if Lead'Length > 0 then
            Add_Text (Parts, Lead);
         end if;
         Add_Ref (Parts, Node.all.Arg);
         Add_Text (Parts, " is between ");
         Add_Literal (Parts, Node.all.Minimum);
         Add_Text (Parts, " and ");
         Add_Literal (Parts, Node.all.Maximum);
      end Between;

      procedure One_Of (Phrase : String) is
      begin
         if not Arg_Ok or else Node.all.Values.Is_Empty then
            Add_Text (Parts, NOT_DESCRIBABLE);
            return;
         end if;
         Add_Ref (Parts, Node.all.Arg);
         Add_Text (Parts, Phrase);
         Add_Literal_List (Parts, Node.all.Values);
      end One_Of;

      procedure Presence (Phrase : String) is
      begin
         if not Arg_Ok then
            Add_Text (Parts, NOT_DESCRIBABLE);
            return;
         end if;
         Add_Ref (Parts, Node.all.Arg);
         Add_Text (Parts, Phrase);
      end Presence;

      Op : constant String := (if Node = null then "" else To_String (Node.all.Op));
   begin
      if Node = null or else Depth > 64 then
         Add_Text (Parts, NOT_DESCRIBABLE);
      elsif Op = "present" then
         Presence (" is given");
      elsif Op = "absent" then
         Presence (" is not given");
      elsif Op = "always" then
         Add_Text (Parts, "always");
      elsif Op = "never" then
         Add_Text (Parts, "never");
      elsif Op = "eq" then
         Comparison ("", " is ");
      elsif Op = "ne" then
         Comparison ("", " is not ");
      elsif Op = "lt" then
         Comparison ("", " is less than ");
      elsif Op = "le" then
         Comparison ("", " is at most ");
      elsif Op = "gt" then
         Comparison ("", " is greater than ");
      elsif Op = "ge" then
         Comparison ("", " is at least ");
      elsif Op = "in-range" then
         Between ("");
      elsif Op = "one-of" then
         One_Of (" is one of ");
      elsif Op = "not-one-of" then
         One_Of (" is none of ");
      elsif Op = "length-lt" then
         Comparison ("the length of ", " is less than ");
      elsif Op = "length-le" then
         Comparison ("the length of ", " is at most ");
      elsif Op = "length-gt" then
         Comparison ("the length of ", " is greater than ");
      elsif Op = "length-ge" then
         Comparison ("the length of ", " is at least ");
      elsif Op = "length-in-range" then
         Between ("the length of ");
      elsif Op = "starts-with" then
         Comparison ("", " starts with ");
      elsif Op = "ends-with" then
         Comparison ("", " ends with ");
      elsif Op = "contains" then
         Comparison ("", " contains ");
      elsif Op = "only-chars" then
         Comparison ("", " contains only the characters ");
      elsif Op = "without-chars" then
         Comparison ("", " contains none of the characters ");
      elsif Op = "and" or else Op = "or" then
         if Node.all.Of_Nodes.Is_Empty then
            Add_Text (Parts, NOT_DESCRIBABLE);
         else
            Describe_Condition_Children (Parts, Node, (if Op = "and" then " and " else " or "), Depth);
         end if;
      elsif Op = "not" then
         if Node.all.Of_Nodes.Is_Empty then
            Add_Text (Parts, NOT_DESCRIBABLE);
         else
            declare
               Child : constant Tree_Ptr := Node.all.Of_Nodes.First_Element;
               Op_C  : constant String := (if Child = null then "" else To_String (Child.all.Op));
               Wrap  : constant Boolean := Op_C = "and" or else Op_C = "or";
            begin
               Add_Text (Parts, "it is not true that ");
               if Wrap then
                  Add_Text (Parts, "(");
               end if;
               Describe_Condition (Parts, Child, Depth + 1);
               if Wrap then
                  Add_Text (Parts, ")");
               end if;
            end;
         end if;
      else
         Add_Text (Parts, NOT_DESCRIBABLE);
      end if;
   end Describe_Condition;

   procedure Describe_Effect (Parts : in out Part_Vectors.Vector; Node : Tree_Ptr; Depth : Natural) is

      --  "<args> <phrase>" (the and-list of the arguments).
      procedure Arguments (Lead : String; Use_And : Boolean; Phrase : String) is
      begin
         if Node.all.Args.Is_Empty then
            Add_Text (Parts, NOT_DESCRIBABLE);
            return;
         end if;
         if Lead'Length > 0 then
            Add_Text (Parts, Lead);
         end if;
         Add_Ref_List (Parts, Node.all.Args, Node.all.Args.First_Index, Use_And);
         Add_Text (Parts, Phrase);
      end Arguments;

      Op : constant String := (if Node = null then "" else To_String (Node.all.Op));
   begin
      if Node = null or else Depth > 64 then
         Add_Text (Parts, NOT_DESCRIBABLE);
      elsif Op = "must-have" then
         Arguments ("", True, " must be given");
      elsif Op = "must-have-one" then
         Arguments ("at least one of ", False, " must be given");
      elsif Op = "must-not-have" then
         Arguments ("", True, " must not be given");
      elsif Op = "exactly-one" then
         Arguments ("exactly one of ", False, " must be given");
      elsif Op = "fail" then
         Add_Text (Parts, "the command line is rejected");
      elsif Op = "and" or else Op = "or" then
         if Node.all.Of_Nodes.Is_Empty then
            Add_Text (Parts, NOT_DESCRIBABLE);
         else
            declare
               First : Boolean := True;
            begin
               for Child of Node.all.Of_Nodes loop
                  if not First then
                     Add_Text (Parts, (if Op = "and" then " and " else " or "));
                  end if;
                  First := False;
                  Describe_Effect (Parts, Child, Depth + 1);
               end loop;
            end;
         end if;
      else
         Add_Text (Parts, NOT_DESCRIBABLE);
      end if;
   end Describe_Effect;

   ---------------------------------------------------------------------------
   --  The sentence of a constraint
   ---------------------------------------------------------------------------

   --  @relation(REQ-MAN-012)
   --  @relation(REQ-MKDN-008)
   function Describe (Item : Constraint_Node) return Part_Vectors.Vector is
      Parts : Part_Vectors.Vector;
      Kind  : constant String := To_String (Item.Kind);

      --  "<Lead><members of>[<Trail>]": the "of" relationship sentences.
      procedure Of_Sentence (Lead : String; Trail : String) is
      begin
         if Item.Members.Is_Empty then
            Add_Text (Parts, NOT_DESCRIBABLE);
            return;
         end if;
         Add_Text (Parts, Lead);
         Add_Ref_List (Parts, Item.Members, Item.Members.First_Index, Use_And => False);
         Add_Text (Parts, Trail);
      end Of_Sentence;

      --  "<source> <phrase> <rest>.": the directional relationship sentences.
      procedure Directional (Phrase : String) is
      begin
         if Natural (Item.Members.Length) < 2 then
            Add_Text (Parts, NOT_DESCRIBABLE);
            return;
         end if;
         Add_Ref (Parts, Item.Members.First_Element);
         Add_Text (Parts, Phrase);
         Add_Ref_List (Parts, Item.Members, Item.Members.First_Index + 1, Use_And => True);
         Add_Text (Parts, ".");
      end Directional;
   begin
      if Kind = "mutually-exclusive" then
         Of_Sentence ("At most one of ", " may be given.");
      elsif Kind = "at-least-one" then
         Of_Sentence ("At least one of ", " must be given.");
      elsif Kind = "exactly-one" then
         Of_Sentence ("Exactly one of ", " must be given.");
      elsif Kind = "co-occurring" then
         if Item.Members.Is_Empty then
            Add_Text (Parts, NOT_DESCRIBABLE);
         else
            Add_Ref_List (Parts, Item.Members, Item.Members.First_Index, Use_And => True);
            Add_Text (Parts, " must be given together or not at all.");
         end if;
      elsif Kind = "requires" then
         Directional (" requires ");
      elsif Kind = "implies" then
         Directional (" implies ");
      elsif Kind = "conflicts" then
         Directional (" conflicts with ");
      elsif Kind = "value" or else Kind = "rule" then
         if Item.When_Tree /= null then
            Add_Text (Parts, "When ");
            Describe_Condition (Parts, Item.When_Tree, 0);
            Add_Text (Parts, ", ");
            if Item.Then_Tree /= null then
               Describe_Effect (Parts, Item.Then_Tree, 0);
            else
               Add_Text (Parts, "the command line is rejected");
            end if;
         elsif Item.Then_Tree /= null then
            Describe_Effect (Parts, Item.Then_Tree, 0);
            Capitalise (Parts);
         else
            Add_Text (Parts, "The command line is rejected");
         end if;
         Add_Text (Parts, ".");
      else
         Add_Text (Parts, NOT_DESCRIBABLE);
      end if;
      return Parts;
   end Describe;

   ---------------------------------------------------------------------------
   --  Scope and hidden-argument omission
   ---------------------------------------------------------------------------

   --  Every reference of Item: the members, then the references of the trees.
   function References_Of (Item : Constraint_Node) return Ref_Vectors.Vector is
      Refs : Ref_Vectors.Vector := Item.Members;

      procedure Collect (Node : Tree_Ptr; Depth : Natural) is
      begin
         if Node = null or else Depth > 64 then
            return;
         end if;
         if Node.all.Arg_Present then
            Refs.Append (Node.all.Arg);
         end if;
         for Ref of Node.all.Args loop
            Refs.Append (Ref);
         end loop;
         for Child of Node.all.Of_Nodes loop
            Collect (Child, Depth + 1);
         end loop;
      end Collect;
   begin
      Collect (Item.When_Tree, 0);
      Collect (Item.Then_Tree, 0);
      return Refs;
   end References_Of;

   type Resolution is (Unresolved, Resolved_Visible, Resolved_Hidden);

   --  Resolves Ref against the tree: the command path (hidden at any step
   --  hides the argument), then the option (name or alias) or positional.
   function Resolve (Dump : Document; Ref : Constraint_Ref) return Resolution is
      Path    : constant String := To_String (Ref.Command);
      Current : Command_Ptr := Dump.Root;
      Start   : Natural := Path'First;
   begin
      while Start <= Path'Last loop
         declare
            Stop  : Natural := Start;
            Found : Command_Ptr := null;
         begin
            while Stop <= Path'Last and then Path (Stop) /= ' ' loop
               Stop := Stop + 1;
            end loop;
            if Stop > Start then
               for Child of Current.all.Subcommands loop
                  if Found = null
                    and then (To_String (Child.all.Name) = Path (Start .. Stop - 1)
                              or else (for some Alias of Child.all.Aliases =>
                                         To_String (Alias) = Path (Start .. Stop - 1)))
                  then
                     Found := Child;
                  end if;
               end loop;
               if Found = null then
                  return Unresolved;
               end if;
               if Found.all.Hidden then
                  return Resolved_Hidden;
               end if;
               Current := Found;
            end if;
            Start := Stop + 1;
         end;
      end loop;
      for O of Current.all.Options loop
         if O.Name = Ref.Name or else (for some Alias of O.Aliases => Alias = Ref.Name) then
            return (if O.Hidden then Resolved_Hidden else Resolved_Visible);
         end if;
      end loop;
      for A of Current.all.Arguments loop
         if A.Name = Ref.Name then
            return (if A.Hidden then Resolved_Hidden else Resolved_Visible);
         end if;
      end loop;
      return Unresolved;
   end Resolve;

   --  The path of the last command of Chain below the root, "" for the root.
   function Page_Path (Chain : Command_Ptr_Vectors.Vector) return String is
      Path : Unbounded_String;
   begin
      for I in Chain.First_Index + 1 .. Chain.Last_Index loop
         if I > Chain.First_Index + 1 then
            Append (Path, " ");
         end if;
         Append (Path, Chain.Element (I).all.Name);
      end loop;
      return To_String (Path);
   end Page_Path;

   --  @relation(REQ-MAN-012)
   --  @relation(REQ-MKDN-008)
   function Shown_On_Page (Dump : Document; Item : Constraint_Node; Chain : Command_Ptr_Vectors.Vector) return Boolean
   is
      Refs : constant Ref_Vectors.Vector := References_Of (Item);
   begin
      for Ref of Refs loop
         if Resolve (Dump, Ref) = Resolved_Hidden then
            return False;
         end if;
      end loop;
      if Natural (Chain.Length) = 1 then
         return True;
      end if;
      declare
         Path : constant String := Page_Path (Chain);
      begin
         for Ref of Refs loop
            if To_String (Ref.Command) = Path then
               return True;
            end if;
         end loop;
      end;
      return False;
   end Shown_On_Page;

end Aclida_Docgen.Constraints;
