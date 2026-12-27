-------------------------------------------------------------------------------
--  Aclida.CLI.Arity - Value Arity and Delimiter Support (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-PARSE-003)
--    @relation(FUNC-PARSE-014)
--    @relation(FUNC-PARSE-015)

with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Text_Seam;

package body Aclida.CLI.Arity is

   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

   ---------------------------------------------------------------------------
   --  Helper Functions
   ---------------------------------------------------------------------------

   function Natural_Image (N : Natural) return String with SPARK_Mode => Off is
      Img : constant String := Natural'Image (N);
   begin
      --  Remove leading space from 'Image
      if Img'Length > 0 and then Img (Img'First) = ' ' then
         return Img (Img'First + 1 .. Img'Last);
      else
         return Img;
      end if;
   end Natural_Image;

   --  Internal helper: build an Arity_Result from a plain String message
   function Make_Error (Message : String) return Arity_Result is
   begin
      return (Is_Valid => False, Error_Message => Aclida.UTF_8_Storage.To_Stored (Message));
   end Make_Error;

   function Is_Valid_Of (Result : Arity_Result) return Boolean is
   begin
      return Result.Is_Valid;
   end Is_Valid_Of;

   function Error_Message_Of (Result : Arity_Result) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8_Storage.Value (Result.Error_Message);
   end Error_Message_Of;

   ---------------------------------------------------------------------------
   --  Arity Constructors
   ---------------------------------------------------------------------------

   function Exactly (N : Positive) return Arity is
   begin
      return (Kind => Exactly_N, Exact_Count => N);
   end Exactly;

   function At_Least (N : Positive) return Arity is
   begin
      return (Kind => At_Least_N, Min_Count => N);
   end At_Least;

   function At_Most (N : Natural) return Arity is
   begin
      return (Kind => At_Most_N, Max_Count => N);
   end At_Most;

   function In_Range (Min : Natural; Max : Positive) return Arity is
   begin
      return (Kind => Range_N_M, Range_Min => Min, Range_Max => Max);
   end In_Range;

   function Optional return Arity is
   begin
      return (Kind => Zero_Or_One);
   end Optional;

   function Required return Arity is
   begin
      return Exactly (1);
   end Required;

   function Any_Count return Arity is
   begin
      return (Kind => Zero_Or_More);
   end Any_Count;

   function One_Plus return Arity is
   begin
      return (Kind => One_Or_More);
   end One_Plus;

   ---------------------------------------------------------------------------
   --  Arity Validation Functions
   ---------------------------------------------------------------------------

   function Satisfies_Arity (Spec : Arity; Value_Count : Natural) return Boolean is
   begin
      case Spec.Kind is
         when Exactly_N    =>
            return Value_Count = Spec.Exact_Count;

         when At_Least_N   =>
            return Value_Count >= Spec.Min_Count;

         when At_Most_N    =>
            return Value_Count <= Spec.Max_Count;

         when Range_N_M    =>
            return Value_Count >= Spec.Range_Min and then Value_Count <= Spec.Range_Max;

         when Zero_Or_One  =>
            return Value_Count <= 1;

         when Zero_Or_More =>
            return True;

         when One_Or_More  =>
            return Value_Count >= 1;
      end case;
   end Satisfies_Arity;

   function Validate_Arity (Spec : Arity; Value_Count : Natural) return Arity_Result with SPARK_Mode => Off is
      --  I18N-LOCALIZATION (§4.6.L): route the arity-mismatch composition
      --  through the seam (D4, ADR-0027).  With no callback the Default
      --  composition below is returned byte-identical; with a callback the
      --  (template, ordered params) request is forwarded and the host's
      --  result is rendered verbatim (FUNC-I18N-004).  Singular/plural
      --  selection is spec-known (count-driven two-msgid precedent) — the
      --  framework never selects plural forms.  The literal msgid is written
      --  at the seam call (FUNC-I18N-006: static, source-extractable).
   begin
      if Satisfies_Arity (Spec, Value_Count) then
         return Valid_Arity;
      end if;

      --  Generate appropriate error message
      case Spec.Kind is
         when Exactly_N    =>
            if Spec.Exact_Count = 1 then
               return
                 Make_Error
                   (As_UTF_8
                      (String_Types.To_String_Type
                         (I18n_Calls.Tr_Template
                            (Msgid   => "expected exactly {0} value, got {1}",
                             Ctxt    => "error",
                             Params  =>
                               [I18n_Calls.To_Param
                                  (Aclida.CLI.Text_Seam.Message_Text_Of
                                     (To_String_Type (Natural_Image (Spec.Exact_Count)))),
                                I18n_Calls.To_Param
                                  (Aclida.CLI.Text_Seam.Message_Text_Of
                                     (To_String_Type (Natural_Image (Value_Count))))],
                             Default =>
                               Aclida.CLI.Text_Seam.Message_Text_Of
                                 (To_String_Type
                                    ("expected exactly "
                                     & Natural_Image (Spec.Exact_Count)
                                     & " value, got "
                                     & Natural_Image (Value_Count)))))));
            else
               return
                 Make_Error
                   (As_UTF_8
                      (String_Types.To_String_Type
                         (I18n_Calls.Tr_Template
                            (Msgid   => "expected exactly {0} values, got {1}",
                             Ctxt    => "error",
                             Params  =>
                               [I18n_Calls.To_Param
                                  (Aclida.CLI.Text_Seam.Message_Text_Of
                                     (To_String_Type (Natural_Image (Spec.Exact_Count)))),
                                I18n_Calls.To_Param
                                  (Aclida.CLI.Text_Seam.Message_Text_Of
                                     (To_String_Type (Natural_Image (Value_Count))))],
                             Default =>
                               Aclida.CLI.Text_Seam.Message_Text_Of
                                 (To_String_Type
                                    ("expected exactly "
                                     & Natural_Image (Spec.Exact_Count)
                                     & " values, got "
                                     & Natural_Image (Value_Count)))))));
            end if;

         when At_Least_N   =>
            if Spec.Min_Count = 1 then
               return
                 Make_Error
                   (As_UTF_8
                      (String_Types.To_String_Type
                         (I18n_Calls.Tr_Template
                            (Msgid   => "expected at least {0} value, got none",
                             Ctxt    => "error",
                             Params  =>
                               [1 =>
                                  I18n_Calls.To_Param
                                    (Aclida.CLI.Text_Seam.Message_Text_Of
                                       (To_String_Type (Natural_Image (Spec.Min_Count))))],
                             Default =>
                               Aclida.CLI.Text_Seam.Message_Text_Of
                                 (To_String_Type
                                    ("expected at least " & Natural_Image (Spec.Min_Count) & " value, got none"))))));
            else
               return
                 Make_Error
                   (As_UTF_8
                      (String_Types.To_String_Type
                         (I18n_Calls.Tr_Template
                            (Msgid   => "expected at least {0} values, got {1}",
                             Ctxt    => "error",
                             Params  =>
                               [I18n_Calls.To_Param
                                  (Aclida.CLI.Text_Seam.Message_Text_Of
                                     (To_String_Type (Natural_Image (Spec.Min_Count)))),
                                I18n_Calls.To_Param
                                  (Aclida.CLI.Text_Seam.Message_Text_Of
                                     (To_String_Type (Natural_Image (Value_Count))))],
                             Default =>
                               Aclida.CLI.Text_Seam.Message_Text_Of
                                 (To_String_Type
                                    ("expected at least "
                                     & Natural_Image (Spec.Min_Count)
                                     & " values, got "
                                     & Natural_Image (Value_Count)))))));
            end if;

         when At_Most_N    =>
            if Spec.Max_Count = 0 then
               return
                 Make_Error
                   (As_UTF_8
                      (String_Types.To_String_Type
                         (I18n_Calls.Tr_Template
                            (Msgid   => "expected no value, got {0}",
                             Ctxt    => "error",
                             Params  =>
                               [1 =>
                                  I18n_Calls.To_Param
                                    (Aclida.CLI.Text_Seam.Message_Text_Of
                                       (To_String_Type (Natural_Image (Value_Count))))],
                             Default =>
                               Aclida.CLI.Text_Seam.Message_Text_Of
                                 (To_String_Type ("expected no value, got " & Natural_Image (Value_Count)))))));
            elsif Spec.Max_Count = 1 then
               return
                 Make_Error
                   (As_UTF_8
                      (String_Types.To_String_Type
                         (I18n_Calls.Tr_Template
                            (Msgid   => "expected at most 1 value, got {0}",
                             Ctxt    => "error",
                             Params  =>
                               [1 =>
                                  I18n_Calls.To_Param
                                    (Aclida.CLI.Text_Seam.Message_Text_Of
                                       (To_String_Type (Natural_Image (Value_Count))))],
                             Default =>
                               Aclida.CLI.Text_Seam.Message_Text_Of
                                 (To_String_Type ("expected at most 1 value, got " & Natural_Image (Value_Count)))))));
            else
               return
                 Make_Error
                   (As_UTF_8
                      (String_Types.To_String_Type
                         (I18n_Calls.Tr_Template
                            (Msgid   => "expected at most {0} values, got {1}",
                             Ctxt    => "error",
                             Params  =>
                               [I18n_Calls.To_Param
                                  (Aclida.CLI.Text_Seam.Message_Text_Of
                                     (To_String_Type (Natural_Image (Spec.Max_Count)))),
                                I18n_Calls.To_Param
                                  (Aclida.CLI.Text_Seam.Message_Text_Of
                                     (To_String_Type (Natural_Image (Value_Count))))],
                             Default =>
                               Aclida.CLI.Text_Seam.Message_Text_Of
                                 (To_String_Type
                                    ("expected at most "
                                     & Natural_Image (Spec.Max_Count)
                                     & " values, got "
                                     & Natural_Image (Value_Count)))))));
            end if;

         when Range_N_M    =>
            return
              Make_Error
                (As_UTF_8
                   (String_Types.To_String_Type
                      (I18n_Calls.Tr_Template
                         (Msgid   => "expected {0} to {1} values, got {2}",
                          Ctxt    => "error",
                          Params  =>
                            [I18n_Calls.To_Param
                               (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Natural_Image (Spec.Range_Min)))),
                             I18n_Calls.To_Param
                               (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Natural_Image (Spec.Range_Max)))),
                             I18n_Calls.To_Param
                               (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Natural_Image (Value_Count))))],
                          Default =>
                            Aclida.CLI.Text_Seam.Message_Text_Of
                              (To_String_Type
                                 ("expected "
                                  & Natural_Image (Spec.Range_Min)
                                  & " to "
                                  & Natural_Image (Spec.Range_Max)
                                  & " values, got "
                                  & Natural_Image (Value_Count)))))));

         when Zero_Or_One  =>
            return
              Make_Error
                (As_UTF_8
                   (String_Types.To_String_Type
                      (I18n_Calls.Tr_Template
                         (Msgid   => "expected at most 1 value, got {0}",
                          Ctxt    => "error",
                          Params  =>
                            [1 =>
                               I18n_Calls.To_Param
                                 (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Natural_Image (Value_Count))))],
                          Default =>
                            Aclida.CLI.Text_Seam.Message_Text_Of
                              (To_String_Type ("expected at most 1 value, got " & Natural_Image (Value_Count)))))));

         when Zero_Or_More =>
            return Valid_Arity;

         when One_Or_More  =>
            return
              Make_Error
                (As_UTF_8
                   (String_Types.To_String_Type
                      (I18n_Calls.Tr_Template
                         (Msgid   => "expected at least {0} value, got none",
                          Ctxt    => "error",
                          Params  => [1 => I18n_Calls.To_Param ("1")],
                          Default => "expected at least 1 value, got none"))));
      end case;
   end Validate_Arity;

   --  The description as the message seam composes it (String_Type); the
   --  public Describe_Arity returns it as UTF-8 text.
   function Describe_Text (Spec : Arity) return String_Type with SPARK_Mode => Off is
      --  I18N-LOCALIZATION (§4.6.L): the parameterizable branches route the
      --  (template, ordered params) request through the seam (D4 identity
      --  — the Default composition is byte-identical to today's bytes,
      --  e.g. "exactly 1" from "exactly {0}" with param 1).  The literal
      --  msgid is written at the seam call (FUNC-I18N-006: static).
   begin
      case Spec.Kind is
         when Exactly_N    =>
            --  Both the count-1 and the generic branch compose the same
            --  bytes today ("exactly 1" / "exactly N"); one template with
            --  the count parameter preserves both identities.
            return
              String_Types.To_String_Type
                (I18n_Calls.Tr_Template
                   (Msgid   => "exactly {0}",
                    Ctxt    => "error",
                    Params  =>
                      [1 =>
                         I18n_Calls.To_Param
                           (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Natural_Image (Spec.Exact_Count))))],
                    Default =>
                      Aclida.CLI.Text_Seam.Message_Text_Of
                        (To_String_Type ("exactly " & Natural_Image (Spec.Exact_Count)))));

         when At_Least_N   =>
            return
              String_Types.To_String_Type
                (I18n_Calls.Tr_Template
                   (Msgid   => "at least {0}",
                    Ctxt    => "error",
                    Params  =>
                      [1 =>
                         I18n_Calls.To_Param
                           (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Natural_Image (Spec.Min_Count))))],
                    Default =>
                      Aclida.CLI.Text_Seam.Message_Text_Of
                        (To_String_Type ("at least " & Natural_Image (Spec.Min_Count)))));

         when At_Most_N    =>
            if Spec.Max_Count = 0 then
               return To_String_Type (I18n_Calls.Tr ("none", "error"));
            else
               return
                 String_Types.To_String_Type
                   (I18n_Calls.Tr_Template
                      (Msgid   => "at most {0}",
                       Ctxt    => "error",
                       Params  =>
                         [1 =>
                            I18n_Calls.To_Param
                              (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Natural_Image (Spec.Max_Count))))],
                       Default =>
                         Aclida.CLI.Text_Seam.Message_Text_Of
                           (To_String_Type ("at most " & Natural_Image (Spec.Max_Count)))));
            end if;

         when Range_N_M    =>
            return
              String_Types.To_String_Type
                (I18n_Calls.Tr_Template
                   (Msgid   => "{0} to {1}",
                    Ctxt    => "error",
                    Params  =>
                      [I18n_Calls.To_Param
                         (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Natural_Image (Spec.Range_Min)))),
                       I18n_Calls.To_Param
                         (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Natural_Image (Spec.Range_Max))))],
                    Default =>
                      Aclida.CLI.Text_Seam.Message_Text_Of
                        (To_String_Type (Natural_Image (Spec.Range_Min) & " to " & Natural_Image (Spec.Range_Max)))));

         when Zero_Or_One  =>
            return To_String_Type (I18n_Calls.Tr ("0 or 1", "error"));

         when Zero_Or_More =>
            return To_String_Type (I18n_Calls.Tr ("any number", "error"));

         when One_Or_More  =>
            return To_String_Type (I18n_Calls.Tr ("1 or more", "error"));
      end case;
   end Describe_Text;

   function Describe_Arity (Spec : Arity) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.CLI.Text_Seam.Message_Text_Of (Describe_Text (Spec));
   end Describe_Arity;

   ---------------------------------------------------------------------------
   --  Integration with Validation Framework
   ---------------------------------------------------------------------------

   function To_Validation_Result (Result : Arity_Result) return Aclida.CLI.Validation.Validation_Result is
      use Aclida.CLI.Validation;
   begin
      if Is_Valid_Of (Result) then
         return Validation_Success;
      else
         return Validation_Failure (Error_Message_Of (Result));
      end if;
   end To_Validation_Result;

   procedure Add_Arity_Result (Aggregate : in out Aclida.CLI.Validation.Aggregate_Result; Result : Arity_Result) is
      use Aclida.CLI.Validation;
   begin
      if not Is_Valid_Of (Result) then
         Add_Error (Aggregate, Error_Message_Of (Result));
      end if;
   end Add_Arity_Result;

   ---------------------------------------------------------------------------
   --  Delimiter Functions
   ---------------------------------------------------------------------------

   function Custom_Delimiter (Char : Character_Type) return Delimiter_Spec is
   begin
      return (Kind => Custom, Char => Char);
   end Custom_Delimiter;

   function Get_Delimiter_Char (Spec : Delimiter_Spec) return Character_Type is
   begin
      case Spec.Kind is
         when No_Delimiter =>
            return Character_Type'Val (0);

         when Comma        =>
            return ',';

         when Colon        =>
            return ':';

         when Semicolon    =>
            return ';';

         when Pipe         =>
            return '|';

         when Custom       =>
            return Spec.Char;
      end case;
   end Get_Delimiter_Char;

   ---------------------------------------------------------------------------
   --  Delimiter Parsing Implementation
   ---------------------------------------------------------------------------

   --  The split of a code-point string, SPARK On (KI-046 L5).  The fields are
   --  cut from Wide; an empty value is one empty field; past Max_Values the
   --  list reports the truncation (llr_8_parse.54).
   function Split_Octets (Text : Aclida.UTF_8.UTF_8_String; Delimiter : Aclida.UTF_8.UTF_8_String) return Value_List is
      Result      : Value_List;
      Pos         : Natural := 0;
      Field_Start : Natural := 0;

      --  Keep the field while the list has room; past Max_Values report the
      --  truncation instead (llr_8_parse.54).
      procedure Add_Field (Value : Aclida.UTF_8.UTF_8_String) is
      begin
         if Result.Count < Max_Values then
            Append (Result, Value);
         else
            Result.Truncated := True;
         end if;
      end Add_Field;
   begin
      --  An empty raw value is one empty value (FUNC-PARSE-030 /
      --  llr_8_parse.49): whether it is acceptable is for the argument's
      --  conversion and validators to decide, not the splitter.
      --  A delimiter is at least one octet long (Encode_Delimiter), so Pos
      --  grows at every step.
      while Pos < Text'Length loop
         pragma Loop_Invariant (Pos <= Text'Length);
         pragma Loop_Invariant (Field_Start <= Pos);
         if Pos + Delimiter'Length <= Text'Length
           and then Text (Text'First + Pos .. Text'First + Pos + Delimiter'Length - 1) = Delimiter
         then
            Add_Field (Text (Text'First + Field_Start .. Text'First + Pos - 1));
            Pos := Pos + Delimiter'Length;
            Field_Start := Pos;
         else
            Pos := Pos + 1;
         end if;
      end loop;
      Add_Field (Text (Text'First + Field_Start .. Text'Last));
      return Result;
   end Split_Octets;

   package body Delimited_Fields is

      function Value_Of (Item : Delimited_Field) return Aclida.UTF_8.UTF_8_String is
      begin
         return Aclida.UTF_8_Storage.Value (Item.Value);
      end Value_Of;

      function Span_Of (Item : Delimited_Field) return Field_Span is
      begin
         return Item.Span;
      end Span_Of;

      function Make_Field (Value : Aclida.UTF_8.UTF_8_String; Span : Field_Span) return Delimited_Field is
      begin
         return (Value => Aclida.UTF_8_Storage.To_Stored (Value), Span => Span);
      end Make_Field;

      overriding
      function "=" (Left, Right : Delimited_Field) return Boolean is
      begin
         return Aclida.UTF_8_Storage."=" (Left.Value, Right.Value) and then Left.Span = Right.Span;
      end "=";

   end Delimited_Fields;

   --  The UTF-8 octets of the delimiter character (Latin-1: one or two octets).
   function Encode_Delimiter (Delimiter : Character_Type) return Aclida.UTF_8.UTF_8_String is
      Code : constant Natural := Character_Type'Pos (Delimiter);
   begin
      if Code < 16#80# then
         return [1 => Character'Val (Code)];
      else
         return [Character'Val (16#C0# + Code / 16#40#), Character'Val (16#80# + Code mod 16#40#)];
      end if;
   end Encode_Delimiter;

   function Split_By_Char (Input : Aclida.UTF_8.UTF_8_String; Delimiter : Character_Type) return Value_List
   with SPARK_Mode => Off
   is
   begin
      return Split_Octets (Input, Encode_Delimiter (Delimiter));
   end Split_By_Char;

   function Split_By_Delimiter (Input : Aclida.UTF_8.UTF_8_String; Spec : Delimiter_Spec) return Value_List is
      Result : Value_List;
   begin
      if Spec.Kind = No_Delimiter then
         --  No delimiter: the whole value -- an empty one included -- is one
         --  value (FUNC-PARSE-030 / llr_8_parse.49).
         Append (Result, Input);
         return Result;
      end if;

      return Split_By_Char (Input, Get_Delimiter_Char (Spec));
   end Split_By_Delimiter;

   ---------------------------------------------------------------------------
   --  Code-Point Field Splitting (FUNC-PARSE-015, FUNC-PARSE-030)
   ---------------------------------------------------------------------------

   --  True when the code point of Raw that starts at Octet (of width Width) is
   --  one of the code points of Delimiters (compared as their UTF-8 octets).
   function Is_Delimiter_At
     (Raw : Aclida.UTF_8.UTF_8_String; Delimiters : Aclida.UTF_8.UTF_8_String; Octet : Natural; Width : Positive)
      return Boolean
   with SPARK_Mode => Off
   is
      Set_Octet : Natural := 0;
   begin
      while Set_Octet < Delimiters'Length loop
         declare
            Set_Width : constant Positive := Aclida.UTF_8.Sequence_Width_At (Delimiters, Set_Octet);
         begin
            if Set_Width = Width
              and then Raw (Raw'First + Octet .. Raw'First + Octet + Width - 1)
                       = Delimiters (Delimiters'First + Set_Octet .. Delimiters'First + Set_Octet + Width - 1)
            then
               return True;
            end if;
            Set_Octet := Set_Octet + Set_Width;
         end;
      end loop;
      return False;
   end Is_Delimiter_At;

   --  @relation(FUNC-PARSE-015, FUNC-PARSE-030)
   function Field_Count_Up_To
     (Raw : Aclida.UTF_8.UTF_8_String; Delimiters : Aclida.UTF_8.UTF_8_String; Limit : Positive) return Positive
   with SPARK_Mode => Off
   is
      Count : Positive := 1;
      Octet : Natural := 0;
   begin
      if Delimiters'Length = 0 then
         return 1;
      end if;
      while Octet < Raw'Length loop
         --  Count never passes Limit: the exit is tested before each increment.
         exit when Count = Limit;
         declare
            Width : constant Positive := Aclida.UTF_8.Sequence_Width_At (Raw, Octet);
         begin
            if Is_Delimiter_At (Raw, Delimiters, Octet, Width) then
               Count := Count + 1;
            end if;
            Octet := Octet + Width;
         end;
      end loop;
      return Count;
   end Field_Count_Up_To;

   --  @relation(FUNC-PARSE-015, FUNC-PARSE-030)
   function Split_Delimited
     (Raw : Aclida.UTF_8.UTF_8_String; Delimiters : Aclida.UTF_8.UTF_8_String; Limit : Positive) return Delimited_Split
   with SPARK_Mode => Off
   is
      Result : Delimited_Split;

      --  Offsets are zero-based octets of Raw; the code point numbers of the
      --  spans count the code points, as the lexer gives them.
      Octet       : Natural := 0;
      Code_Point  : Natural := 0;
      Field_Octet : Natural := 0;
      Field_First : Positive := 1;

      --  Keeps the field of the code points First .. Last (its octets
      --  Field_Octet .. Stop_Octet - 1 of Raw) while the limit has room; past
      --  it only records the truncation.
      procedure Add_Field (First : Positive; Last : Natural; Stop_Octet : Natural) is
      begin
         if Natural (Delimited_Field_Vectors.Length (Result.Fields)) < Limit then
            declare
               Value : constant Aclida.UTF_8.UTF_8_String :=
                 Raw (Raw'First + Field_Octet .. Raw'First + Stop_Octet - 1);
            begin
               Delimited_Field_Vectors.Append
                 (Result.Fields, Delimited_Fields.Make_Field (Value, (First => First, Last => Last)));
            end;
         else
            Result.Truncated := True;
         end if;
      end Add_Field;

   begin
      while Octet < Raw'Length loop
         declare
            Width : constant Positive := Aclida.UTF_8.Sequence_Width_At (Raw, Octet);
         begin
            Code_Point := Code_Point + 1;
            if Is_Delimiter_At (Raw, Delimiters, Octet, Width) then
               Add_Field (Field_First, Code_Point - 1, Octet);
               Field_First := Code_Point + 1;
               Field_Octet := Octet + Width;
            end if;
            Octet := Octet + Width;
         end;
      end loop;
      Add_Field (Field_First, Code_Point, Raw'Length);
      return Result;
   end Split_Delimited;

   ---------------------------------------------------------------------------
   --  Value List Operations
   ---------------------------------------------------------------------------

   function Value_Count (List : Value_List) return Natural is
   begin
      return List.Count;
   end Value_Count;

   function Is_Empty (List : Value_List) return Boolean is
   begin
      return List.Count = 0;
   end Is_Empty;

   function Truncated_Of (List : Value_List) return Boolean is
   begin
      return List.Truncated;
   end Truncated_Of;

   function Get_Value (List : Value_List; Index : Positive) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8_Storage.Value (List.Values (Index));
   end Get_Value;

   procedure Append (List : in out Value_List; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      List.Count := List.Count + 1;
      List.Values (List.Count) := Aclida.UTF_8_Storage.To_Stored (Value);
   end Append;

   function Validate_Value_List (List : Value_List; Spec : Arity) return Arity_Result with SPARK_Mode => Off is
   begin
      return Validate_Arity (Spec, List.Count);
   end Validate_Value_List;

   ---------------------------------------------------------------------------
   --  Combined Parsing and Validation
   ---------------------------------------------------------------------------

   function Parse_And_Validate
     (Input : Aclida.UTF_8.UTF_8_String; Delim : Delimiter_Spec; Arity_Spec : Arity; Values : out Value_List)
      return Arity_Result
   with SPARK_Mode => Off
   is
   begin
      Values := Split_By_Delimiter (Input, Delim);
      return Validate_Value_List (Values, Arity_Spec);
   end Parse_And_Validate;

end Aclida.CLI.Arity;
