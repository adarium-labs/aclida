-------------------------------------------------------------------------------
--  Aclida.CLI.Arity - Value Arity and Delimiter Support
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Specifies and validates value arity for CLI arguments and options.
--
--  @description
--  This package provides:
--
--  - **Arity Specifications**: Define how many values an argument accepts
--    - Exactly (N): exactly N values required
--    - At_Least (N): minimum N values
--    - At_Most (N): maximum N values
--    - Range (Min, Max): between Min and Max values
--    - Zero_Or_One: optional single value (0..1)
--    - Zero_Or_More: any number (0..infinity)
--    - One_Or_More: at least one (1..infinity)
--
--  - **Arity Validation**: Check value counts against specifications
--
--  - **Delimiter Parsing**: Split single values by delimiter characters
--    - Comma (,), Colon (:), Semicolon (;), or custom character
--    - Enables --files=a.txt,b.txt,c.txt to become 3 values
--
--  Usage Example:
--  --------------
--     --  Define arity for an option that accepts 1-3 files
--     Files_Arity : constant Arity := Range_Arity (1, 3);
--
--     --  Validate value count
--     Result : Arity_Result := Validate_Arity (Files_Arity, 2);
--     --  Result.Is_Valid = True
--
--     --  Parse delimiter-separated values
--     Values : Value_List := Split_By_Delimiter ("a.txt,b.txt", Comma);
--     --  Values contains ["a.txt", "b.txt"]
--
--  Requirements Coverage:
--    - FUNC-PARSE-003: Variadic arguments (exact, min, max, range counts) @relation(FUNC-PARSE-003)
--    - FUNC-PARSE-014: Value arity specifications (fixed, range, optional, unbounded) @relation(FUNC-PARSE-014)
--    - FUNC-PARSE-015: Delimiter-separated values (comma, colon, semicolon, custom) @relation(FUNC-PARSE-015)
--    - FUNC-PARSE-024: Option_Arity, per-occurrence minimum >= 1 and compile-time
--      rejection of positional-only constructors @relation(FUNC-PARSE-024)
--    - FUNC-PARSE-030: Empty fields are values (code-point splitter) @relation(FUNC-PARSE-030)
--
--  @see Aclida.CLI.Validation for validation framework integration

with Aclida.CLI.Validation;
with Aclida.UTF_8;
with SPARK.Containers.Formal.Unbounded_Vectors;

private with Aclida.UTF_8_Storage;

package Aclida.CLI.Arity
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Constants
   ---------------------------------------------------------------------------

   --  Maximum number of values in a value list
   Max_Values : constant := 256;

   --  Default delimiter character
   Default_Delimiter : constant Character := ',';

   ---------------------------------------------------------------------------
   --  Arity Kind Enumeration
   ---------------------------------------------------------------------------

   type Arity_Kind is
     (Exactly_N,      --  Exactly N values required
      At_Least_N,     --  Minimum N values
      At_Most_N,      --  Maximum N values
      Range_N_M,      --  Between Min and Max values
      Zero_Or_One,    --  Optional single value (0..1)
      Zero_Or_More,   --  Any number of values (0..infinity)
      One_Or_More);   --  At least one value (1..infinity)

   ---------------------------------------------------------------------------
   --  Arity Specification Type
   ---------------------------------------------------------------------------

   --  Specifies how many values an argument or option can accept
   type Arity (Kind : Arity_Kind := Zero_Or_One) is record
      case Kind is
         when Exactly_N =>
            Exact_Count : Positive;

         when At_Least_N =>
            Min_Count : Positive;

         when At_Most_N =>
            Max_Count : Natural;

         when Range_N_M =>
            Range_Min : Natural;
            Range_Max : Positive;

         when Zero_Or_One | Zero_Or_More | One_Or_More =>
            null;
      end case;
   end record;

   ---------------------------------------------------------------------------
   --  Arity Constructors
   ---------------------------------------------------------------------------

   --  Creates an Arity requiring exactly N values
   function Exactly (N : Positive) return Arity
   with Post => Exactly'Result.Kind = Exactly_N and then Exactly'Result.Exact_Count = N;

   --  Creates an Arity requiring at least N values
   function At_Least (N : Positive) return Arity
   with Post => At_Least'Result.Kind = At_Least_N and then At_Least'Result.Min_Count = N;

   --  Creates an Arity accepting between Min and Max values
   function In_Range (Min : Natural; Max : Positive) return Arity
   with
     Pre  => Min <= Max,
     Post =>
       In_Range'Result.Kind = Range_N_M
       and then In_Range'Result.Range_Min = Min
       and then In_Range'Result.Range_Max = Max;

   --  Predefined common arities.  The positional-only Optional, Any_Count
   --  and At_Most are declared after Option_Arity (below), so that it does
   --  not inherit them (FUNC-PARSE-024).

   --  Exactly (1).
   --  @relation(FUNC-PARSE-024)
   function Required return Arity
   with Post => Required'Result.Kind = Exactly_N and then Required'Result.Exact_Count = 1;

   --  One_Or_More (1..infinity).
   --  @relation(FUNC-PARSE-024)
   function One_Plus return Arity
   with Post => One_Plus'Result.Kind = One_Or_More;

   ---------------------------------------------------------------------------
   --  Arity Validation Result
   ---------------------------------------------------------------------------

   --  Result of arity validation
   --  Private (A-U5e-7.2): read it with Is_Valid_Of and Error_Message_Of.
   type Arity_Result is private;

   --  True for a successful validation.
   function Is_Valid_Of (Result : Arity_Result) return Boolean;

   --  The error message of a failed validation (empty when valid).
   function Error_Message_Of (Result : Arity_Result) return Aclida.UTF_8.UTF_8_String;

   --  Successful arity validation
   Valid_Arity : constant Arity_Result;

   ---------------------------------------------------------------------------
   --  Arity Validation Functions
   ---------------------------------------------------------------------------

   --  Validates a value count against an arity specification.
   --  @param Spec The arity specification to validate against
   --  @param Value_Count The actual number of values provided
   --  @return Arity_Result indicating success or failure with error message
   --  Arity_Validation and Value_Operations hold the functions that return a private type and stay
   --  SPARK_Mode Off.  GNAT 16.1 loses the Off of such a function declared directly in a SPARK_Mode On
   --  body and refuses the body ("incorrect application of SPARK_Mode", A-T2-4,
   --  workflow/utf8-string-type/questions.md:141).  In a nested package, which inherits On, the
   --  function keeps its Off; the renaming keeps the name Aclida.CLI.Arity.Validate_Arity (A-U5e-14).
   package Arity_Validation is

      function Validate_Arity (Spec : Arity; Value_Count : Natural) return Arity_Result
      with SPARK_Mode => Off;

   end Arity_Validation;

   function Validate_Arity (Spec : Arity; Value_Count : Natural) return Arity_Result
   renames Arity_Validation.Validate_Arity;

   --  Checks if a value count satisfies an arity specification.
   --  @param Spec The arity specification
   --  @param Value_Count The actual number of values
   --  @return True if the count satisfies the arity
   function Satisfies_Arity (Spec : Arity; Value_Count : Natural) return Boolean;

   --  Returns the minimum number of values required by an arity.
   --  Expression function: visible to the prover, so that every
   --  library-level Option_Arity constant proves its predicate
   --  (FUNC-PARSE-024).
   --  @relation(FUNC-PARSE-014, FUNC-PARSE-024)
   function Minimum_Required (Spec : Arity) return Natural
   is (case Spec.Kind is
         when Exactly_N    => Spec.Exact_Count,
         when At_Least_N   => Spec.Min_Count,
         when At_Most_N    => 0,
         when Range_N_M    => Spec.Range_Min,
         when Zero_Or_One  => 0,
         when Zero_Or_More => 0,
         when One_Or_More  => 1);

   --  Returns the maximum number of values allowed by an arity.
   --  Returns Natural'Last for unbounded arities.
   --  @relation(FUNC-PARSE-014, FUNC-PARSE-024)
   function Maximum_Allowed (Spec : Arity) return Natural
   is (case Spec.Kind is
         when Exactly_N    => Spec.Exact_Count,
         when At_Least_N   => Natural'Last,
         when At_Most_N    => Spec.Max_Count,
         when Range_N_M    => Spec.Range_Max,
         when Zero_Or_One  => 1,
         when Zero_Or_More => Natural'Last,
         when One_Or_More  => Natural'Last);

   --  Returns a human-readable description of an arity specification.
   --  Examples: "exactly 2", "at least 1", "0 to 3", "any number"
   function Describe_Arity (Spec : Arity) return Aclida.UTF_8.UTF_8_String
   with SPARK_Mode => Off;

   ---------------------------------------------------------------------------
   --  Option Arity (ADR-0031 §1)
   ---------------------------------------------------------------------------

   --  The arity of ONE occurrence of an option: minimum at least 1
   --  (FUNC-PARSE-024).  Declared after the queries so that every
   --  constructor and query above is inherited (Exactly, At_Least, In_Range,
   --  Required, One_Plus, Validate_Arity, Satisfies_Arity, Minimum_Required,
   --  Maximum_Allowed, Describe_Arity).  The positional-only Optional,
   --  Any_Count and At_Most are declared after it, hence not inherited.
   --
   --  Rule: never declare an object, component or out parameter of this type
   --  without an initial value. GNAT does not check the predicate of a
   --  default-initialised object (it silently holds Zero_Or_One). Storage
   --  stays Arity; only constants and defaulted in parameters use this type.
   --
   --  Consequence of the inheritance: a call such as
   --  Minimum_Required (Exactly (2)) is ambiguous; qualify the inner call
   --  with Arity'(...).
   --  @relation(FUNC-PARSE-024)
   type Option_Arity is new Arity with Dynamic_Predicate => Minimum_Required (Arity (Option_Arity)) >= 1;

   ---------------------------------------------------------------------------
   --  Positional-Only Constructors (ADR-0031 §1)
   ---------------------------------------------------------------------------

   --  Declared AFTER the Option_Arity derivation: they stay primitives of
   --  Arity, but a derived type only inherits the primitive subprograms
   --  declared before its derivation, so Option_Arity has no Optional,
   --  Any_Count or At_Most.  Passing them where an Option_Arity is expected
   --  is a compile-time error (GNAT: "expected type Option_Arity" / "found
   --  type Arity").
   --  @relation(FUNC-PARSE-024)

   --  Zero_Or_One (0..1)
   --  @relation(FUNC-PARSE-024)
   function Optional return Arity;

   --  Zero_Or_More (0..infinity)
   --  @relation(FUNC-PARSE-024)
   function Any_Count return Arity;

   --  Creates an Arity accepting at most N values
   --  @relation(FUNC-PARSE-024)
   function At_Most (N : Natural) return Arity
   with Post => At_Most'Result.Kind = At_Most_N and then At_Most'Result.Max_Count = N;

   --  Words taken by one occurrence of a delimited option (FUNC-PARSE-015).
   --    One_Word : the occurrence takes exactly one word, split on the
   --               declared delimiters (default).
   --    Variadic : the occurrence also captures the following bare words
   --               until the arity maximum is reached, counting fields.
   --  @relation(FUNC-PARSE-015)
   type Word_Capture_Mode is (One_Word, Variadic);

   ---------------------------------------------------------------------------
   --  Integration with Validation Framework
   ---------------------------------------------------------------------------

   --  Converts Arity_Result to Validation_Result for framework integration
   function To_Validation_Result (Result : Arity_Result) return Aclida.CLI.Validation.Validation_Result;

   --  Adds an arity validation result to an aggregate result.  A failed
   --  result needs a free place (O-U5b-26: the precondition of Add_Error).
   procedure Add_Arity_Result (Aggregate : in out Aclida.CLI.Validation.Aggregate_Result; Result : Arity_Result)
   with Pre => Is_Valid_Of (Result) or else Aclida.CLI.Validation.Error_Count (Aggregate) < Aggregate.Max_Errors;

   ---------------------------------------------------------------------------
   --  Delimiter Specification
   ---------------------------------------------------------------------------

   --  Delimiter for splitting values
   type Delimiter_Kind is
     (No_Delimiter,   --  Values are not split
      Comma,          --  Split by comma (,)
      Colon,          --  Split by colon (:)
      Semicolon,      --  Split by semicolon (;)
      Pipe,           --  Split by pipe (|)
      Custom);        --  Split by custom character

   type Delimiter_Spec (Kind : Delimiter_Kind := No_Delimiter) is record
      case Kind is
         when Custom =>
            Char : Character;

         when others =>
            null;
      end case;
   end record;

   --  Predefined delimiter specifications
   No_Split        : constant Delimiter_Spec := (Kind => No_Delimiter);
   Comma_Delimiter : constant Delimiter_Spec := (Kind => Comma);
   Colon_Delimiter : constant Delimiter_Spec := (Kind => Colon);
   Semi_Delimiter  : constant Delimiter_Spec := (Kind => Semicolon);
   Pipe_Delimiter  : constant Delimiter_Spec := (Kind => Pipe);

   --  Creates a custom delimiter specification
   function Custom_Delimiter (Char : Character) return Delimiter_Spec
   with Post => Custom_Delimiter'Result.Kind = Custom and then Custom_Delimiter'Result.Char = Char;

   --  Returns the actual delimiter character for a specification
   --  Returns ASCII.NUL for No_Delimiter
   function Get_Delimiter_Char (Spec : Delimiter_Spec) return Character;

   ---------------------------------------------------------------------------
   --  Value List Type
   ---------------------------------------------------------------------------

   --  Array of values after parsing/splitting
   --  Number of values held by a Value_List: never more than the capacity,
   --  so Count is a valid index of Values for every object (SPARK range check).
   subtype Value_Total is Natural range 0 .. Max_Values;

   --  Fixed-size value list with count.  Truncated is set by the splitters
   --  when the input held more than Max_Values fields: the first Max_Values
   --  are kept and the loss is reported, never silent (llr_8_parse.54).
   --  Private (A-U5e-7.2): read it with Value_Count, Get_Value and Truncated_Of.
   type Value_List is private;

   --  Empty value list constant
   Empty_Value_List : constant Value_List;

   ---------------------------------------------------------------------------
   --  Delimiter Parsing Functions
   ---------------------------------------------------------------------------

   --  Splits a string by the specified delimiter.
   --  An empty Input yields exactly ONE empty value (FUNC-PARSE-030 /
   --  llr_8_parse.49); a No_Delimiter spec keeps the whole input as one
   --  value, empty included.
   --  More than Max_Values (256) fields keep the first Max_Values and set
   --  Value_List.Truncated (llr_8_parse.54).
   --  @param Input The string to split
   --  @param Spec The delimiter specification
   --  @return Value_List containing the split values (never empty)
   --  Input is a UTF_8_String: its predicate makes it well-formed, and this
   --  function never substitutes U+FFFD (KI-046 L5, decision 3a). The
   --  substitution happens on the ingress text path, before the value reaches
   --  the parser (decisions Q11 and Q12): the POSIX OS ingress applies Algorithm
   --  R (one U+FFFD per maximal ill-formed subpart, Aclida.UTF_8.Substitution,
   --  through Aclida.OS_Ingress_Octets), and the Windows body decodes the UTF-16
   --  units directly (Aclida.OS_Ingress_Value). The native octets are kept apart
   --  as the raw value (Get_Raw_Value, aclida-cli-arguments.ads:1612), which this
   --  function never receives.
   --  A Character delimiter denotes a Latin-1 code point, matched as its one- or
   --  two-octet UTF-8 encoding (U+00E9 is C3 A9).
   function Split_By_Delimiter (Input : Aclida.UTF_8.UTF_8_String; Spec : Delimiter_Spec) return Value_List;

   --  Splits by a single character delimiter (convenience function).
   --  An empty Input yields exactly one empty value (FUNC-PARSE-030 /
   --  llr_8_parse.49).  More than Max_Values fields keep the first Max_Values
   --  and set Value_List.Truncated (llr_8_parse.54).
   function Split_By_Char (Input : Aclida.UTF_8.UTF_8_String; Delimiter : Character) return Value_List;

   ---------------------------------------------------------------------------
   --  Code-Point Field Splitting (FUNC-PARSE-015, FUNC-PARSE-030)
   ---------------------------------------------------------------------------
   --  Splits a raw value on EVERY character of a declared delimiter set.
   --  Code-point based (a non-ASCII delimiter splits on its whole code
   --  point, not on its UTF-8 octets), keeps empty fields, no cap.
   --  With an empty Delimiters set the count is 1 and the only field is Raw.
   --  "" gives one empty field.

   --  Code-point range of a field inside Raw (First > Last for an empty
   --  field).
   type Field_Span is record
      First : Positive;
      Last  : Natural;
   end record;

   --  One field of a split: its text and its code-point range inside Raw.
   --  Private (A-U5e-7.2): the field is nested so that its element type is
   --  visible to the vector instance below.  Read it with Value_Of and Span_Of;
   --  Make_Field is the constructor used by Split_Delimited.
   package Delimited_Fields is
      type Delimited_Field is private;

      function Value_Of (Item : Delimited_Field) return Aclida.UTF_8.UTF_8_String;

      function Span_Of (Item : Delimited_Field) return Field_Span;

      function Make_Field (Value : Aclida.UTF_8.UTF_8_String; Span : Field_Span) return Delimited_Field
      with Post => Value_Of (Make_Field'Result) = Value and then Span_Of (Make_Field'Result) = Span;
   private
      type Delimited_Field is record
         Value : Aclida.UTF_8_Storage.Stored_String;
         Span  : Field_Span;
      end record;

      --  The equality of the fields (the text and the span), as the predefined equality gives it.  Written out,
      --  it is an equivalence by construction, as the formal vector requires of its element equality (as
      --  Same_Text does for Aclida.CLI.Value_Providers).  Private: clients use the predefined operator.
      overriding
      function "=" (Left, Right : Delimited_Field) return Boolean
      is (Aclida.UTF_8_Storage.Value (Left.Value) = Aclida.UTF_8_Storage.Value (Right.Value)
          and then Left.Span = Right.Span);

      --  The accessors, where the proof of Make_Field sees them.
      function Value_Of (Item : Delimited_Field) return Aclida.UTF_8.UTF_8_String
      is (Aclida.UTF_8_Storage.Value (Item.Value));

      function Span_Of (Item : Delimited_Field) return Field_Span
      is (Item.Span);
   end Delimited_Fields;

   subtype Delimited_Field is Delimited_Fields.Delimited_Field;

   --  Makes the equality of the fields directly visible to the vector instance.
   use type Delimited_Fields.Delimited_Field;

   package Delimited_Field_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => Delimited_Field);

   --  The fields of a split: the first min (Total, Limit) fields in order,
   --  and Truncated = (Total > Limit).  Total is the number of fields of Raw
   --  split on every character of the delimiter set (1 + its code points);
   --  an empty set gives one field, Raw.  Empty fields are values.
   type Delimited_Split is record
      Fields    : Delimited_Field_Vectors.Vector;
      Truncated : Boolean := False;
   end record;

   --  Predicate of the precondition of Split_Delimited: True when a raw value of Length octets can be split
   --  without overflow.  The code points of a value number at most its octets, and the number of the field
   --  that follows a final delimiter is the code point count plus one, so Length = Positive'Last overflows.
   --  @param Length The length of the raw value, in octets
   --  @return Length < Positive'Last
   function Split_Delimited_Fits (Length : Natural) return Boolean
   is (Length < Positive'Last);

   --  Splits Raw on every character of Delimiters, keeping the first Limit
   --  fields (Limit = Positive'Last keeps all).  One whole-value conversion of
   --  Raw; a field is converted only when it is kept.  Spans are code points.
   --  @param Raw The raw value word
   --  @param Delimiters The declared delimiter set ("" = none)
   --  @param Limit The largest number of fields kept
   --  @return The kept fields and the truncation flag
   --  @relation(FUNC-PARSE-015, FUNC-PARSE-030)
   --  Value_Operations holds the three value functions that stay SPARK_Mode Off (A-T2-4: see
   --  Arity_Validation above); the renamings below keep their names in Aclida.CLI.Arity.
   package Value_Operations is

      function Split_Delimited
        (Raw : Aclida.UTF_8.UTF_8_String; Delimiters : Aclida.UTF_8.UTF_8_String; Limit : Positive)
         return Delimited_Split
      with SPARK_Mode => Off, Pre => Split_Delimited_Fits (Raw'Length);

      --  Validates a value list against an arity specification.
      function Validate_Value_List (List : Value_List; Spec : Arity) return Arity_Result
      with SPARK_Mode => Off;

      --  Parses a delimited string and validates against arity.
      --  @param Input The input string (possibly delimiter-separated)
      --  @param Delim The delimiter to split by
      --  @param Arity_Spec The arity to validate against
      --  @param Values Output: the parsed values
      --  @return Arity_Result indicating validation success/failure
      function Parse_And_Validate
        (Input : Aclida.UTF_8.UTF_8_String; Delim : Delimiter_Spec; Arity_Spec : Arity; Values : out Value_List)
         return Arity_Result
      with SPARK_Mode => Off;

   end Value_Operations;

   function Split_Delimited
     (Raw : Aclida.UTF_8.UTF_8_String; Delimiters : Aclida.UTF_8.UTF_8_String; Limit : Positive) return Delimited_Split
   renames Value_Operations.Split_Delimited;

   function Validate_Value_List (List : Value_List; Spec : Arity) return Arity_Result
   renames Value_Operations.Validate_Value_List;

   function Parse_And_Validate
     (Input : Aclida.UTF_8.UTF_8_String; Delim : Delimiter_Spec; Arity_Spec : Arity; Values : out Value_List)
      return Arity_Result
   renames Value_Operations.Parse_And_Validate;

   --  min (Total, Limit): the number of fields Split_Delimited keeps, computed
   --  without building them.  The parser uses it to bound a continuation run.
   --  The profile is in SPARK (the parser calls it); only the body is
   --  SPARK_Mode Off (wide-string decoding, tech spec section 5.2).
   --  @param Raw The raw value word
   --  @param Delimiters The declared delimiter set ("" = none)
   --  @param Limit The largest count the caller needs
   --  @return min (Total, Limit), at least 1
   --  @relation(FUNC-PARSE-015, FUNC-PARSE-030)
   function Field_Count_Up_To
     (Raw : Aclida.UTF_8.UTF_8_String; Delimiters : Aclida.UTF_8.UTF_8_String; Limit : Positive) return Positive
   with Post => Field_Count_Up_To'Result <= Limit;

   ---------------------------------------------------------------------------
   --  Value List Operations
   ---------------------------------------------------------------------------

   --  Returns the number of values in the list.
   function Value_Count (List : Value_List) return Natural
   with Inline;

   --  Returns True if the list is empty.
   function Is_Empty (List : Value_List) return Boolean
   with Inline;

   --  Returns True if the input held more than Max_Values fields (the list
   --  keeps the first Max_Values; llr_8_parse.54).
   function Truncated_Of (List : Value_List) return Boolean;

   --  Returns a specific value by index (1-based).
   function Get_Value (List : Value_List; Index : Positive) return Aclida.UTF_8.UTF_8_String
   with Pre => Index <= Value_Count (List);

   --  Adds a value to the list.
   procedure Append (List : in out Value_List; Value : Aclida.UTF_8.UTF_8_String)
   with Pre => Value_Count (List) < Max_Values;

private

   --  The stored result: a failed validation keeps its message as UTF-8 text.
   type Arity_Result is record
      Is_Valid      : Boolean := True;
      Error_Message : Aclida.UTF_8_Storage.Stored_String;
   end record;

   Valid_Arity : constant Arity_Result := (Is_Valid => True, Error_Message => Aclida.UTF_8_Storage.To_Stored (""));

   --  The values of a list, each one stored as UTF-8 text.
   type Value_Array is array (Positive range <>) of Aclida.UTF_8_Storage.Stored_String;

   type Value_List is record
      Values    : Value_Array (1 .. Max_Values);
      Count     : Value_Total := 0;
      Truncated : Boolean := False;
   end record;

   Empty_Value_List : constant Value_List :=
     (Values => [others => Aclida.UTF_8_Storage.To_Stored ("")], Count => 0, Truncated => False);

   --  The number of values of a list, where the proof of the list operations sees it.
   function Value_Count (List : Value_List) return Natural
   is (List.Count);

   --  The SPARK core of Split_By_Char: the split of UTF-8 text at every
   --  occurrence of Delimiter (its UTF-8 octets, one or two), with the same
   --  result as Split_By_Char.  Not API: the only caller is the body of
   --  Split_By_Char.
   function Split_Octets (Text : Aclida.UTF_8.UTF_8_String; Delimiter : Aclida.UTF_8.UTF_8_String) return Value_List;

end Aclida.CLI.Arity;
