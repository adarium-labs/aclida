-------------------------------------------------------------------------------
--  Aclida.CLI.Arity - Value Arity and Delimiter Support
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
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
--    - FUNC-PARSE-003: Variadic arguments (exact, min, max, range counts)
--    - FUNC-PARSE-014: Value arity specifications (fixed, range, optional, unbounded)
--    - FUNC-PARSE-015: Delimiter-separated values (comma, colon, semicolon, custom)
--
--  @see Aclida.CLI.Validation for validation framework integration

with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Aclida.CLI.Validation;

package Aclida.CLI.Arity is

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
     with Post => Exactly'Result.Kind = Exactly_N
                  and then Exactly'Result.Exact_Count = N;

   --  Creates an Arity requiring at least N values
   function At_Least (N : Positive) return Arity
     with Post => At_Least'Result.Kind = At_Least_N
                  and then At_Least'Result.Min_Count = N;

   --  Creates an Arity accepting at most N values
   function At_Most (N : Natural) return Arity
     with Post => At_Most'Result.Kind = At_Most_N
                  and then At_Most'Result.Max_Count = N;

   --  Creates an Arity accepting between Min and Max values
   function In_Range (Min : Natural; Max : Positive) return Arity
     with Pre  => Min <= Max,
          Post => In_Range'Result.Kind = Range_N_M
                  and then In_Range'Result.Range_Min = Min
                  and then In_Range'Result.Range_Max = Max;

   --  Predefined common arities
   function Optional return Arity;     --  Zero_Or_One (0..1)
   function Required return Arity;     --  Exactly (1)
   function Any_Count return Arity;    --  Zero_Or_More (0..infinity)
   function One_Plus return Arity;     --  One_Or_More (1..infinity)

   ---------------------------------------------------------------------------
   --  Arity Validation Result
   ---------------------------------------------------------------------------

   --  Result of arity validation
   type Arity_Result is record
      Is_Valid      : Boolean := True;
      Error_Message : Unbounded_String := Null_Unbounded_String;
   end record;

   --  Successful arity validation
   Valid_Arity : constant Arity_Result :=
     (Is_Valid => True, Error_Message => Null_Unbounded_String);

   ---------------------------------------------------------------------------
   --  Arity Validation Functions
   ---------------------------------------------------------------------------

   --  Validates a value count against an arity specification.
   --  @param Spec The arity specification to validate against
   --  @param Value_Count The actual number of values provided
   --  @return Arity_Result indicating success or failure with error message
   function Validate_Arity
     (Spec        : Arity;
      Value_Count : Natural) return Arity_Result;

   --  Checks if a value count satisfies an arity specification.
   --  @param Spec The arity specification
   --  @param Value_Count The actual number of values
   --  @return True if the count satisfies the arity
   function Satisfies_Arity
     (Spec        : Arity;
      Value_Count : Natural) return Boolean;

   --  Returns the minimum number of values required by an arity.
   function Minimum_Required (Spec : Arity) return Natural;

   --  Returns the maximum number of values allowed by an arity.
   --  Returns Natural'Last for unbounded arities.
   function Maximum_Allowed (Spec : Arity) return Natural;

   --  Returns a human-readable description of an arity specification.
   --  Examples: "exactly 2", "at least 1", "0 to 3", "any number"
   function Describe_Arity (Spec : Arity) return String;

   ---------------------------------------------------------------------------
   --  Integration with Validation Framework
   ---------------------------------------------------------------------------

   --  Converts Arity_Result to Validation_Result for framework integration
   function To_Validation_Result
     (Result : Arity_Result) return Aclida.CLI.Validation.Validation_Result;

   --  Adds an arity validation result to an aggregate result
   procedure Add_Arity_Result
     (Aggregate : in out Aclida.CLI.Validation.Aggregate_Result;
      Result    : Arity_Result);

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
     with Post => Custom_Delimiter'Result.Kind = Custom
                  and then Custom_Delimiter'Result.Char = Char;

   --  Returns the actual delimiter character for a specification
   --  Returns ASCII.NUL for No_Delimiter
   function Get_Delimiter_Char (Spec : Delimiter_Spec) return Character;

   ---------------------------------------------------------------------------
   --  Value List Type
   ---------------------------------------------------------------------------

   --  Array of values after parsing/splitting
   type Value_Array is array (Positive range <>) of Unbounded_String;

   --  Fixed-size value list with count
   type Value_List is record
      Values : Value_Array (1 .. Max_Values);
      Count  : Natural := 0;
   end record;

   --  Empty value list constant
   Empty_Value_List : constant Value_List;

   ---------------------------------------------------------------------------
   --  Delimiter Parsing Functions
   ---------------------------------------------------------------------------

   --  Splits a string by the specified delimiter.
   --  @param Input The string to split
   --  @param Spec The delimiter specification
   --  @return Value_List containing the split values
   function Split_By_Delimiter
     (Input : String;
      Spec  : Delimiter_Spec) return Value_List;

   --  Splits a string by the specified delimiter (Unbounded variant).
   function Split_By_Delimiter
     (Input : Unbounded_String;
      Spec  : Delimiter_Spec) return Value_List;

   --  Splits by a single character delimiter (convenience function).
   function Split_By_Char
     (Input     : String;
      Delimiter : Character) return Value_List;

   ---------------------------------------------------------------------------
   --  Value List Operations
   ---------------------------------------------------------------------------

   --  Returns the number of values in the list.
   function Value_Count (List : Value_List) return Natural
     with Inline;

   --  Returns True if the list is empty.
   function Is_Empty (List : Value_List) return Boolean
     with Inline;

   --  Returns a specific value by index (1-based).
   function Get_Value (List : Value_List; Index : Positive) return Unbounded_String
     with Pre => Index <= List.Count;

   --  Adds a value to the list.
   procedure Append
     (List  : in out Value_List;
      Value : Unbounded_String)
     with Pre => List.Count < Max_Values;

   --  Adds a value to the list (String variant).
   procedure Append
     (List  : in out Value_List;
      Value : String)
     with Pre => List.Count < Max_Values;

   --  Validates a value list against an arity specification.
   function Validate_Value_List
     (List : Value_List;
      Spec : Arity) return Arity_Result;

   ---------------------------------------------------------------------------
   --  Combined Parsing and Validation
   ---------------------------------------------------------------------------

   --  Parses a delimited string and validates against arity.
   --  @param Input The input string (possibly delimiter-separated)
   --  @param Delim The delimiter to split by
   --  @param Arity_Spec The arity to validate against
   --  @param Values Output: the parsed values
   --  @return Arity_Result indicating validation success/failure
   function Parse_And_Validate
     (Input      : String;
      Delim      : Delimiter_Spec;
      Arity_Spec : Arity;
      Values     : out Value_List) return Arity_Result;

private

   Empty_Value_List : constant Value_List :=
     (Values => (others => Null_Unbounded_String),
      Count  => 0);

end Aclida.CLI.Arity;
