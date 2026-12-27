-------------------------------------------------------------------------------
--  Aclida.CLI.Help - Help Pipeline IR Types (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Body: element equality for the IR vectors, example construction, and the
--  arity-annotation composers consulted by Help.Builder.  The legacy
--  registry-based Generate_Help and the Format_Argument / Format_Option_Or_Flag
--  / Format_Flag helpers were deleted by Track 2 / W2-RL (A20); the man-page
--  and Markdown exporters live in aclida-doc (ADR-0024/0025).
--
--  @relation(FUNC-HELP-001)
--  @relation(FUNC-HELP-002)
--  @relation(FUNC-HELP-005)

with Aclida.CLI.I18n.Call_Sites;
with Ada.Unchecked_Deallocation;

package body Aclida.CLI.Help
  with SPARK_Mode
is

   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

   ---------------------------------------------------------------------------
   --  Owning-handle lifecycle (Track 2 / A22, W2-RL2 R1/R2)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-001)
   procedure Free (Document : in out Help_Document) with SPARK_Mode => Off is
      procedure Free_IR is new Ada.Unchecked_Deallocation (Help_Document_IR, Help_Document_IR_Access);
   begin
      if Document.IR /= null then
         Free_IR (Document.IR);
         Note_Document_Freed;
      end if;
   end Free;

   procedure Note_Document_Allocated with SPARK_Mode => Off is
   begin
      Live_Help_Documents := Live_Help_Documents + 1;
   end Note_Document_Allocated;

   procedure Note_Document_Freed with SPARK_Mode => Off is
   begin
      if Live_Help_Documents > 0 then
         Live_Help_Documents := Live_Help_Documents - 1;
      end if;
   end Note_Document_Freed;

   procedure Note_Merged_List_Allocated with SPARK_Mode => Off is
   begin
      Live_Merged_Lists := Live_Merged_Lists + 1;
   end Note_Merged_List_Allocated;

   procedure Note_Merged_List_Freed with SPARK_Mode => Off is
   begin
      if Live_Merged_Lists > 0 then
         Live_Merged_Lists := Live_Merged_Lists - 1;
      end if;
   end Note_Merged_List_Freed;

   --  Element-by-element equality of two Allowed_Value_Details vectors:
   --  same length, and matching Label + Description at every index.
   --  @relation(FUNC-CE-002)
   ---------------------------------------------------------------------------
   --  Pull facade over a built document (llr_12_help.22-24)
   --
   --  Every query reads the heap IR through a reference (never a by-value
   --  section or group copy) and is total under its declared precondition.
   --
   --  Section_Count, Content_Kind_Of, Group_Count and Entry_Count carry a
   --  Refined_Post naming the IR component they return, so that inside this
   --  body the index preconditions of the vector references and the bounded
   --  Posts of the other queries are proved; the public Post stays the
   --  configuration bound (ADR-0036, tech spec section 6).
   --  @relation(FUNC-HELP-004)
   ---------------------------------------------------------------------------

   function Section_Count (Document : Help_Document) return Natural
   with Refined_Post => Section_Count'Result = Natural (Section_Vectors.Length (Document.IR.Sections))
   is
   begin
      return Natural (Section_Vectors.Length (Document.IR.Sections));
   end Section_Count;

   function Document_Width (Document : Help_Document) return Positive is
   begin
      return Document.IR.Width;
   end Document_Width;

   function Application_Name (Document : Help_Document) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8_Storage.Value (Document.IR.App_Name);
   end Application_Name;

   function Layout_Of (Document : Help_Document) return Help_Layout is
   begin
      return Document.IR.Layout;
   end Layout_Of;

   function Styles_Of (Document : Help_Document) return Help_Styles is
   begin
      return Document.IR.Styles;
   end Styles_Of;

   function Context_Of (Document : Help_Document) return Rendering_Context is
   begin
      return (Layout => Document.IR.Layout, Styles => Document.IR.Styles, Caps => Document.IR.Caps);
   end Context_Of;

   function Kind_Of (Document : Help_Document; Section : Section_Index) return Section_Kind is
      Sec : constant not null access constant Help_Section :=
        Section_Vectors.Constant_Reference (Document.IR.Sections, Section);
   begin
      return Sec.Kind;
   end Kind_Of;

   function Find_Section (Document : Help_Document; Kind : Section_Kind) return Natural is
   begin
      for I in 1 .. Section_Count (Document) loop
         pragma Loop_Invariant (for all J in 1 .. I - 1 => Kind_Of (Document, J) /= Kind);
         if Kind_Of (Document, I) = Kind then
            return I;
         end if;
      end loop;
      return 0;
   end Find_Section;

   function Title_Of (Document : Help_Document; Section : Section_Index) return Aclida.UTF_8.UTF_8_String is
      Sec : constant not null access constant Help_Section :=
        Section_Vectors.Constant_Reference (Document.IR.Sections, Section);
   begin
      return Aclida.UTF_8_Storage.Value (Sec.Title);
   end Title_Of;

   function Description_Of (Document : Help_Document; Section : Section_Index) return Aclida.UTF_8.UTF_8_String is
      Sec : constant not null access constant Help_Section :=
        Section_Vectors.Constant_Reference (Document.IR.Sections, Section);
   begin
      return Aclida.UTF_8_Storage.Value (Sec.Description);
   end Description_Of;

   function Is_Visible (Document : Help_Document; Section : Section_Index) return Boolean is
      Sec : constant not null access constant Help_Section :=
        Section_Vectors.Constant_Reference (Document.IR.Sections, Section);
   begin
      return Sec.Visible;
   end Is_Visible;

   function Content_Kind_Of (Document : Help_Document; Section : Section_Index) return Section_Content_Kind
   with
     Refined_Post =>
       Content_Kind_Of'Result = Section_Vectors.Constant_Reference (Document.IR.Sections, Section).Content.Kind
   is
      Sec : constant not null access constant Help_Section :=
        Section_Vectors.Constant_Reference (Document.IR.Sections, Section);
   begin
      return Sec.Content.Kind;
   end Content_Kind_Of;

   function Text_Of (Document : Help_Document; Section : Section_Index) return Aclida.UTF_8.UTF_8_String is
      Sec : constant not null access constant Help_Section :=
        Section_Vectors.Constant_Reference (Document.IR.Sections, Section);
   begin
      return Aclida.UTF_8_Storage.Value (Sec.Content.Text);
   end Text_Of;

   function Is_Wrapped_On_Render (Document : Help_Document; Section : Section_Index) return Boolean is
      Sec : constant not null access constant Help_Section :=
        Section_Vectors.Constant_Reference (Document.IR.Sections, Section);
   begin
      return Sec.Content.Wrap_On_Render;
   end Is_Wrapped_On_Render;

   function Group_Count (Document : Help_Document; Section : Section_Index) return Natural
   with
     Refined_Post =>
       Group_Count'Result
       = (case Section_Vectors.Constant_Reference (Document.IR.Sections, Section).Content.Kind is
            when Content_Free_Text       => 0,
            when Content_Definition_List => 1,
            when Content_Group_List      =>
              Natural
                (Group_Vectors.Length
                   (Section_Vectors.Constant_Reference (Document.IR.Sections, Section).Content.Groups)))
   is
      Sec : constant not null access constant Help_Section :=
        Section_Vectors.Constant_Reference (Document.IR.Sections, Section);
   begin
      case Sec.Content.Kind is
         when Content_Free_Text       =>
            return 0;

         when Content_Definition_List =>
            return 1;

         when Content_Group_List      =>
            return Natural (Group_Vectors.Length (Sec.Content.Groups));
      end case;
   end Group_Count;

   function Group_Title
     (Document : Help_Document; Section : Section_Index; Group : Group_Index) return Aclida.UTF_8.UTF_8_String
   is
      Sec : constant not null access constant Help_Section :=
        Section_Vectors.Constant_Reference (Document.IR.Sections, Section);
   begin
      case Sec.Content.Kind is
         when Content_Free_Text | Content_Definition_List =>
            return "";

         when Content_Group_List                          =>
            declare
               Grp : constant not null access constant Section_Group :=
                 Group_Vectors.Constant_Reference (Sec.Content.Groups, Group);
            begin
               return Aclida.UTF_8_Storage.Value (Grp.Title);
            end;
      end case;
   end Group_Title;

   function Group_Description
     (Document : Help_Document; Section : Section_Index; Group : Group_Index) return Aclida.UTF_8.UTF_8_String
   is
      Sec : constant not null access constant Help_Section :=
        Section_Vectors.Constant_Reference (Document.IR.Sections, Section);
   begin
      case Sec.Content.Kind is
         when Content_Free_Text | Content_Definition_List =>
            return "";

         when Content_Group_List                          =>
            declare
               Grp : constant not null access constant Section_Group :=
                 Group_Vectors.Constant_Reference (Sec.Content.Groups, Group);
            begin
               return Aclida.UTF_8_Storage.Value (Grp.Description);
            end;
      end case;
   end Group_Description;

   function Group_Display_Priority
     (Document : Help_Document; Section : Section_Index; Group : Group_Index) return Integer
   is
      Sec : constant not null access constant Help_Section :=
        Section_Vectors.Constant_Reference (Document.IR.Sections, Section);
   begin
      case Sec.Content.Kind is
         when Content_Free_Text | Content_Definition_List =>
            return 0;

         when Content_Group_List                          =>
            declare
               Grp : constant not null access constant Section_Group :=
                 Group_Vectors.Constant_Reference (Sec.Content.Groups, Group);
            begin
               return Grp.Display_Priority;
            end;
      end case;
   end Group_Display_Priority;

   function Group_Overflow_Count (Document : Help_Document; Section : Section_Index; Group : Group_Index) return Natural
   is
      Sec : constant not null access constant Help_Section :=
        Section_Vectors.Constant_Reference (Document.IR.Sections, Section);
   begin
      case Sec.Content.Kind is
         when Content_Free_Text | Content_Definition_List =>
            return 0;

         when Content_Group_List                          =>
            declare
               Grp : constant not null access constant Section_Group :=
                 Group_Vectors.Constant_Reference (Sec.Content.Groups, Group);
            begin
               return Grp.Overflow_Count;
            end;
      end case;
   end Group_Overflow_Count;

   function Is_Overflow_Group (Document : Help_Document; Section : Section_Index; Group : Group_Index) return Boolean is
      Sec : constant not null access constant Help_Section :=
        Section_Vectors.Constant_Reference (Document.IR.Sections, Section);
   begin
      case Sec.Content.Kind is
         when Content_Free_Text | Content_Definition_List =>
            return False;

         when Content_Group_List                          =>
            declare
               Grp : constant not null access constant Section_Group :=
                 Group_Vectors.Constant_Reference (Sec.Content.Groups, Group);
            begin
               return Grp.Is_Overflow;
            end;
      end case;
   end Is_Overflow_Group;

   --  Length of an entry list with the configuration bound, stated on a plain
   --  parameter: the same fact about a vector reached through the heap IR is
   --  far costlier for the provers (the IR is twelve megabytes of context in
   --  every verification condition).
   function Entries_Length (Entries : Definition_Vectors.Vector) return Natural
   is (Natural (Definition_Vectors.Length (Entries)))
   with
     Pre  => Definition_Vectors.Capacity (Entries) = Max_Entries_Per_Section,
     Post =>
       Entries_Length'Result = Natural (Definition_Vectors.Length (Entries))
       and then Entries_Length'Result <= Max_Entries_Per_Section;

   function Entry_Count (Document : Help_Document; Section : Section_Index; Group : Group_Index) return Entry_Total
   with
     Refined_Post =>
       Entry_Count'Result
       = (case Section_Vectors.Constant_Reference (Document.IR.Sections, Section).Content.Kind is
            when Content_Free_Text       => 0,
            when Content_Definition_List =>
              Natural
                (Definition_Vectors.Length
                   (Section_Vectors.Constant_Reference (Document.IR.Sections, Section).Content.Entries)),
            when Content_Group_List      =>
              Natural
                (Definition_Vectors.Length
                   (Group_Vectors.Constant_Reference
                      (Section_Vectors.Constant_Reference (Document.IR.Sections, Section).Content.Groups, Group)
                      .Entries)))
   is
      Sec : constant not null access constant Help_Section :=
        Section_Vectors.Constant_Reference (Document.IR.Sections, Section);
   begin
      case Sec.Content.Kind is
         when Content_Free_Text       =>
            return 0;

         when Content_Definition_List =>
            return Entries_Length (Sec.Content.Entries);

         when Content_Group_List      =>
            declare
               Grp : constant not null access constant Section_Group :=
                 Group_Vectors.Constant_Reference (Sec.Content.Groups, Group);
            begin
               return Entries_Length (Grp.Entries);
            end;
      end case;
   end Entry_Count;

   function Entry_At
     (Document : Help_Document; Section : Section_Index; Group : Group_Index; Position : Entry_Index)
      return Definition_Entry
   is
      Sec : constant not null access constant Help_Section :=
        Section_Vectors.Constant_Reference (Document.IR.Sections, Section);
   begin
      case Sec.Content.Kind is
         when Content_Free_Text       =>
            --  Unreachable under the precondition (a free-text section has
            --  Entry_Count = 0, so no Position satisfies it); a fully
            --  initialised value keeps the function total for flow analysis.
            return (Make_Definition_Entry ("", ""));

         when Content_Definition_List =>
            return Definition_Vectors.Element (Sec.Content.Entries, Position);

         when Content_Group_List      =>
            declare
               Grp : constant not null access constant Section_Group :=
                 Group_Vectors.Constant_Reference (Sec.Content.Groups, Group);
            begin
               return Definition_Vectors.Element (Grp.Entries, Position);
            end;
      end case;
   end Entry_At;

   function Details_Equal (Left, Right : Aclida.CLI.Arguments.Allowed_Value_Details) return Boolean is
      package AVD renames Aclida.CLI.Arguments.Allowed_Value_Detail_Vectors;
      L_Count : constant Natural := Natural (AVD.Length (Left));
      R_Count : constant Natural := Natural (AVD.Length (Right));
   begin
      if L_Count /= R_Count then
         return False;
      end if;
      for I in 1 .. L_Count loop
         pragma
           Loop_Invariant
             (for all J in 1 .. I - 1 =>
                Aclida.CLI.Arguments.Label_Of (AVD.Element (Left, J))
                = Aclida.CLI.Arguments.Label_Of (AVD.Element (Right, J))
                and then Aclida.CLI.Arguments.Description_Of (AVD.Element (Left, J))
                         = Aclida.CLI.Arguments.Description_Of (AVD.Element (Right, J)));
         declare
            L : constant Aclida.CLI.Arguments.Allowed_Value_Detail := AVD.Element (Left, I);
            R : constant Aclida.CLI.Arguments.Allowed_Value_Detail := AVD.Element (Right, I);
         begin
            if Aclida.CLI.Arguments.Label_Of (L) /= Aclida.CLI.Arguments.Label_Of (R)
              or else Aclida.CLI.Arguments.Description_Of (L) /= Aclida.CLI.Arguments.Description_Of (R)
            then
               return False;
            end if;
         end;
      end loop;
      return True;
   end Details_Equal;

   ---------------------------------------------------------------------------
   --  Example Entry Creation
   ---------------------------------------------------------------------------

   function Make_Example
     (Description : Aclida.UTF_8.UTF_8_String; Command : Aclida.UTF_8.UTF_8_String) return Example_Entry is
   begin
      return
        (Description => Aclida.UTF_8_Storage.To_Stored (Description),
         Command     => Aclida.UTF_8_Storage.To_Stored (Command));
   end Make_Example;

   ---------------------------------------------------------------------------
   --  Definition entry, annotation constructors and readers (ADR-0045 A9)
   ---------------------------------------------------------------------------

   function Left_Column_Of (Item : Definition_Entry) return Aclida.UTF_8.UTF_8_String
   is (Entry_Texts.Left_Of (Item.Columns));

   function Right_Column_Of (Item : Definition_Entry) return Aclida.UTF_8.UTF_8_String
   is (Entry_Texts.Right_Of (Item.Columns));

   function Make_Definition_Entry
     (Left_Column : Aclida.UTF_8.UTF_8_String; Right_Column : Aclida.UTF_8.UTF_8_String) return Definition_Entry is
   begin
      return
        (Columns       => Entry_Texts.Make_Columns (Left_Column, Right_Column),
         Annotations   => Annotation_Vectors.Empty_Vector (Max_Annotations_Per_Entry),
         Is_Deprecated => False,
         Is_Hidden     => False);
   end Make_Definition_Entry;

   function Text_Of (Item : Annotation) return Aclida.UTF_8.UTF_8_String
   is (Annotation_Texts.Value_Of (Item.Text));

   function Env_Name_Of (Item : Annotation) return Aclida.UTF_8.UTF_8_String
   is (Annotation_Texts.Value_Of (Item.Env_Name));

   --  The annotation kinds that carry one text and nothing else: every kind but Annot_Env and
   --  Annot_Allowed_Values_Detailed, the exact complement excluded by the precondition of Make_Annotation.
   subtype Text_Annotation_Kind is Annotation_Kind
   with
     Static_Predicate =>
       Text_Annotation_Kind
       in Annot_Default_Value
        | Annot_Arity
        | Annot_Repeatable
        | Annot_Delimiters
        | Annot_Allowed_Values
        | Annot_Deprecated
        | Annot_Sensitive;

   function Make_Text_Annotation (Kind : Text_Annotation_Kind; Value : Aclida.UTF_8.UTF_8_String) return Annotation
   with Post => Make_Text_Annotation'Result.Kind = Kind and then Text_Of (Make_Text_Annotation'Result) = Value;

   function Make_Text_Annotation (Kind : Text_Annotation_Kind; Value : Aclida.UTF_8.UTF_8_String) return Annotation is
      Text : constant Annotation_Texts.Annotation_Text := Annotation_Texts.Make_Text (Value);
   begin
      --  One aggregate per text kind: a variable discriminant would leave the
      --  components of the other variants uninitialised for flow analysis.
      case Kind is
         when Annot_Default_Value  =>
            return (Kind => Annot_Default_Value, Text => Text);

         when Annot_Arity          =>
            return (Kind => Annot_Arity, Text => Text);

         when Annot_Repeatable     =>
            return (Kind => Annot_Repeatable, Text => Text);

         when Annot_Delimiters     =>
            return (Kind => Annot_Delimiters, Text => Text);

         when Annot_Allowed_Values =>
            return (Kind => Annot_Allowed_Values, Text => Text);

         when Annot_Deprecated     =>
            return (Kind => Annot_Deprecated, Text => Text);

         when Annot_Sensitive      =>
            return (Kind => Annot_Sensitive, Text => Text);
      end case;
   end Make_Text_Annotation;

   function Make_Annotation (Kind : Annotation_Kind; Value : Aclida.UTF_8.UTF_8_String) return Annotation is
   begin
      return Make_Text_Annotation (Text_Annotation_Kind'(Kind), Value);
   end Make_Annotation;

   function Make_Env_Annotation
     (Env_Name : Aclida.UTF_8.UTF_8_String; Is_Sensitive, Allow_Empty : Boolean; Hide_Name : Boolean := False)
      return Annotation is
   begin
      return
        (Kind         => Annot_Env,
         Env_Name     => Annotation_Texts.Make_Text (Env_Name),
         Is_Sensitive => Is_Sensitive,
         Allow_Empty  => Allow_Empty,
         Hide_Name    => Hide_Name);
   end Make_Env_Annotation;

   ---------------------------------------------------------------------------
   --  Default Help Styles
   ---------------------------------------------------------------------------

   function Default_Help_Styles return Help_Styles is
      use Aclida.Style;
   begin
      return
        (Section_Header        => With_Bold (Default_Style),
         Usage_Prefix          => With_Bold (Default_Style),
         Literal               => With_Bold (With_Foreground (Default_Style, Bright_Blue)),
         Placeholder           => With_Foreground (Default_Style, Bright_Magenta),
         Placeholder_Delimiter => With_Foreground (Default_Style, Bright_Yellow),
         Command_Name          => With_Bold (With_Foreground (Default_Style, Bright_Blue)),
         Required_Marker       => With_Bold (With_Foreground (Default_Style, Yellow)),
         Default_Annotation    => With_Attribute (Default_Style, Dim),
         Allowed_Annotation    => With_Attribute (Default_Style, Dim),
         Env_Annotation        => With_Attribute (Default_Style, Dim),
         Deprecated_Annotation => With_Bold (With_Foreground (Default_Style, Yellow)),
         Number_Value          => With_Foreground (Default_Style, Yellow),
         String_Value          => With_Foreground (Default_Style, Green));
   end Default_Help_Styles;

   ---------------------------------------------------------------------------
   --  Arity Description
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-005)
   --  section 4.6.D (FUNC-I18N-003/FUNC-I18N-004): arity annotations route
   --  through the translation seam (ctxt "annotation").  Simple literals
   --  consult the seam directly (identity returns them unchanged); the three
   --  parameterized literals follow the D4 canonical-template rule --
   --  identity keeps today's 'Image composition byte-for-byte (leading
   --  space), while the callback receives trimmed decimal params
   --  (documented asymmetry, tech-spec section 4.6.D).
   function Get_Arity_Description
     (Arity : Ari.Arity; Required_Marker : Aclida.Style.Style_Type := Default_Help_Styles.Required_Marker)
      return Aclida.UTF_8.UTF_8_String
   is
      --  Both calls below are SPARK-restricted: Termicap.Capabilities.Get
      --  and the Side_Effects function Arity_Description may only be called
      --  as the right-hand side of an assignment (SPARK RM 6.1.11), never as
      --  an actual parameter, an object initialisation or a return expression.
      Caps : Termicap.Capabilities.Terminal_Capabilities;
      Text : Annotation_Texts.Annotation_Text;
   begin
      Caps := Termicap.Capabilities.Get;
      Text := Arity_Description (Arity, Required_Marker, Caps);
      return Annotation_Texts.Value_Of (Text);
   end Get_Arity_Description;

   function Arity_Description
     (Arity : Ari.Arity; Required_Marker : Aclida.Style.Style_Type; Caps : Termicap.Capabilities.Terminal_Capabilities)
      return Annotation_Texts.Annotation_Text
   with SPARK_Mode => Off
   is
      --  The text is composed as UTF-8, then carried in the definite
      --  Annotation_Text so that SPARK callers can take it with a plain
      --  assignment (SPARK RM 6.1.11).
      function Compose return Aclida.UTF_8.UTF_8_String is

         --  Decimal image without the leading space 'Image adds (the callback
         --  path receives trimmed decimals, tech-spec section 4.6.D).
         function Decimal (N : Natural) return Aclida.UTF_8.UTF_8_String is
            Img : constant String := Natural'Image (N);
         begin
            if Img'Length > 0 and then Img (Img'First) = ' ' then
               return (Img (Img'First + 1 .. Img'Last));
            end if;
            return (Img);
         end Decimal;
      begin
         case Arity.Kind is
            when Ari.Zero_Or_One  =>
               return (I18n_Calls.Tr ("(optional)", "annotation"));

            when Ari.Zero_Or_More =>
               return (I18n_Calls.Tr ("(optional, multiple values)", "annotation"));

            when Ari.One_Or_More  =>
               return (I18n_Calls.Tr ("(required, 1 or more values)", "annotation"));

            when Ari.Exactly_N    =>
               if Arity.Exact_Count = 1 then
                  return Aclida.Style.Render (Required_Marker, (I18n_Calls.Tr ("(required)", "annotation")), Caps);
               else
                  return

                    (I18n_Calls.Tr_Template
                       (Msgid   => "(required, exactly {0} values)",
                        Ctxt    => "annotation",
                        Params  => [1 => I18n_Calls.To_Param ((Decimal (Arity.Exact_Count)))],
                        Default =>

                           (("(required, exactly") & (Natural'Image (Arity.Exact_Count)) & (" values)"))));
               end if;

            when Ari.At_Least_N   =>
               if Arity.Min_Count = 1 then
                  return (I18n_Calls.Tr ("(required, 1 or more values)", "annotation"));
               else
                  return

                    (I18n_Calls.Tr_Template
                       (Msgid   => "(required, at least {0} values)",
                        Ctxt    => "annotation",
                        Params  => [1 => I18n_Calls.To_Param ((Decimal (Arity.Min_Count)))],
                        Default =>

                           (("(required, at least") & (Natural'Image (Arity.Min_Count)) & (" values)"))));
               end if;

            when Ari.At_Most_N    =>
               if Arity.Max_Count = 0 then
                  return "";
               elsif Arity.Max_Count = 1 then
                  return (I18n_Calls.Tr ("(optional)", "annotation"));
               else
                  return

                    (I18n_Calls.Tr_Template
                       (Msgid   => "(optional, up to {0} values)",
                        Ctxt    => "annotation",
                        Params  => [1 => I18n_Calls.To_Param ((Decimal (Arity.Max_Count)))],
                        Default =>

                           (("(optional, up to") & (Natural'Image (Arity.Max_Count)) & (" values)"))));
               end if;

            when Ari.Range_N_M    =>
               if Arity.Range_Min = 0 and then Arity.Range_Max = 1 then
                  return (I18n_Calls.Tr ("(optional)", "annotation"));
               elsif Arity.Range_Min = 1 and then Arity.Range_Max = 1 then
                  return Aclida.Style.Render (Required_Marker, (I18n_Calls.Tr ("(required)", "annotation")), Caps);
               else
                  return

                    (I18n_Calls.Tr_Template
                       (Msgid   => "(required, {0} to {1} values)",
                        Ctxt    => "annotation",
                        Params  =>
                          [1 => I18n_Calls.To_Param ((Decimal (Arity.Range_Min))),
                           2 => I18n_Calls.To_Param ((Decimal (Arity.Range_Max)))],
                        Default =>

                           (("(required,")
                            & (Natural'Image (Arity.Range_Min))
                            & (" to")
                            & (Natural'Image (Arity.Range_Max))
                            & (" values)"))));
               end if;
         end case;
      end Compose;
   begin
      return Annotation_Texts.Make_Text (Compose);
   end Arity_Description;

   --  @relation(FUNC-HELP-005) @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-026)
   --  Option arity annotation: the arity is the value count of ONE
   --  occurrence and presence is the separate Required declaration.
   --  Required cases reuse the positional (required, ...) wordings of
   --  Get_Arity_Description; non-required cases use the per-occurrence
   --  msgids (ctxt "annotation", D4 canonical-template rule).
   function Get_Option_Arity_Description (Arity : Ari.Arity; Required : Boolean) return Aclida.UTF_8.UTF_8_String
   with SPARK_Mode => Off
   is

      --  Decimal image without the leading space 'Image adds.
      function Decimal (N : Natural) return Aclida.UTF_8.UTF_8_String is
         Img : constant String := Natural'Image (N);
      begin
         if Img'Length > 0 and then Img (Img'First) = ' ' then
            return (Img (Img'First + 1 .. Img'Last));
         end if;
         return (Img);
      end Decimal;

      function Exactly_Values (N : Natural) return Aclida.UTF_8.UTF_8_String
      is ((I18n_Calls.Tr_Template
             (Msgid   => "(exactly {0} values)",
              Ctxt    => "annotation",
              Params  => [1 => I18n_Calls.To_Param ((Decimal (N)))],
              Default =>

                 (("(exactly") & (Natural'Image (N)) & (" values)")))));

      function One_Or_More_Values return Aclida.UTF_8.UTF_8_String
      is ((I18n_Calls.Tr ("(1 or more values)", "annotation")));

      function At_Least_Values (N : Natural) return Aclida.UTF_8.UTF_8_String
      is ((I18n_Calls.Tr_Template
             (Msgid   => "(at least {0} values)",
              Ctxt    => "annotation",
              Params  => [1 => I18n_Calls.To_Param ((Decimal (N)))],
              Default =>

                 (("(at least") & (Natural'Image (N)) & (" values)")))));

      function Range_Values (Low, High : Natural) return Aclida.UTF_8.UTF_8_String
      is ((I18n_Calls.Tr_Template
             (Msgid   => "({0} to {1} values)",
              Ctxt    => "annotation",
              Params  => [1 => I18n_Calls.To_Param ((Decimal (Low))), 2 => I18n_Calls.To_Param ((Decimal (High)))],
              Default =>

                 (("(") & Decimal (Low) & (" to") & (Natural'Image (High)) & (" values)")))));
   begin
      --  Minimum-0 arities are unreachable for options (factory
      --  precondition): fall back to the positional wording for totality.
      if Ari.Minimum_Required (Arity) = 0 then
         return Get_Arity_Description (Arity);
      end if;

      if Required then
         return Get_Arity_Description (Arity);
      end if;

      case Arity.Kind is
         when Ari.Exactly_N                                      =>
            if Arity.Exact_Count = 1 then
               return "";
            else
               return Exactly_Values (Arity.Exact_Count);
            end if;

         when Ari.One_Or_More                                    =>
            return One_Or_More_Values;

         when Ari.At_Least_N                                     =>
            if Arity.Min_Count = 1 then
               return One_Or_More_Values;
            else
               return At_Least_Values (Arity.Min_Count);
            end if;

         when Ari.Range_N_M                                      =>
            if Arity.Range_Min = 1 and then Arity.Range_Max = 1 then
               return "";
            else
               return Range_Values (Arity.Range_Min, Arity.Range_Max);
            end if;

         when Ari.Zero_Or_One | Ari.Zero_Or_More | Ari.At_Most_N =>
            --  Minimum 0: handled above
            return Get_Arity_Description (Arity);
      end case;
   end Get_Option_Arity_Description;

end Aclida.CLI.Help;
