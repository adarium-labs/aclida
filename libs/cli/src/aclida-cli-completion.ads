-------------------------------------------------------------------------------
--  Aclida.CLI.Completion - Shell Completion Types
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Core types for shell auto-completion support.
--
--  @description
--  This package provides the foundational types for shell TAB-completion.
--  It is intentionally dependency-free (no withs on Arguments, Command, or
--  Execution) so that Aclida.CLI.Arguments can with this package to add
--  completion fields without creating circular dependencies.
--
--  **Types defined here:**
--    - Value_Hint_Kind: Hints for shell-native completion (file, dir, etc.)
--    - Completion_Directive: Bit-flags controlling shell behavior
--    - Completion_Item: A single completion candidate (value + description)
--    - Completion_Result: List of candidates with directive
--    - Completion_Provider_Access: Callback for custom completions
--
--  The shell-agnostic completion engine is in Aclida.CLI.Completion.Engine.
--  Shell-specific backends are in Aclida.CLI.Completion.Shells and children.
--  The framework applies no limit on the number of dynamic candidates
--  (llr_19_config.9).
--
--  Requirements Coverage:
--    - FUNC-SHELL-006: Custom completion providers @relation(FUNC-SHELL-006)
--    - FUNC-SHELL-007: Value hints @relation(FUNC-SHELL-007)
--    - FUNC-SHELL-008: Completion directives @relation(FUNC-SHELL-008)
--    - FUNC-SHELL-010: Description-aware completions @relation(FUNC-SHELL-010)
--
--  Architecture:
--    - ADR-0014: Shell Completion Architecture
--
--  External Effects: None (pure type definitions)
--  Thread Safety: Thread-safe (no mutable state)
--  SPARK Status: SPARK-compatible (all types are SPARK-safe)

with Ada.Containers;
with Aclida.UTF_8;
private with Aclida.UTF_8_Storage;
with SPARK.Containers.Formal.Unbounded_Vectors;

package Aclida.CLI.Completion is

   use type Ada.Containers.Count_Type;

   ---------------------------------------------------------------------------
   --  Value Hint Kind
   ---------------------------------------------------------------------------

   --  Hints for shell-native completion behavior.
   --  Value hints provide a simpler alternative to custom completion providers
   --  for common cases. The shell backend translates these into shell-specific
   --  directives (e.g., Bash compopt -o filenames for File_Path).
   --  @relation(FUNC-SHELL-007)
   type Value_Hint_Kind is
     (No_Hint,         --  No hint (default, no shell-native completion)
      File_Path,       --  File path completion (shell-native)
      Dir_Path,        --  Directory path completion (shell-native)
      Username,        --  System username completion
      Hostname,        --  Hostname completion
      Url,             --  URL (no shell-native, hint for custom providers)
      Command_Name,    --  Executable name completion (from PATH)
      Environment);    --  Environment variable name completion

   ---------------------------------------------------------------------------
   --  Completion Directives
   ---------------------------------------------------------------------------

   --  Bit-flag type controlling shell behavior for completion candidates.
   --  Combine with "or": Directive_No_Space or Directive_Keep_Order.
   --  @relation(FUNC-SHELL-008)
   type Completion_Directive is mod 2**8;

   --  Default behavior: add trailing space, allow file fallback, sort results
   Directive_Default : constant Completion_Directive := 0;

   --  Do not add a trailing space after the completed value
   Directive_No_Space : constant Completion_Directive := 1;

   --  Suppress fallback to file completion when no matches found
   Directive_No_File_Completion : constant Completion_Directive := 2;

   --  Preserve candidate order (do not sort alphabetically)
   Directive_Keep_Order : constant Completion_Directive := 4;

   --  Enable shell-native file completion
   Directive_File_Completion : constant Completion_Directive := 8;

   --  Enable shell-native directory completion
   Directive_Dir_Completion : constant Completion_Directive := 16;

   ---------------------------------------------------------------------------
   --  Completion Item
   ---------------------------------------------------------------------------

   --  A single completion candidate with optional description.
   --  Shells that support descriptions (Zsh, Fish) display them alongside
   --  the completion value. Others (Bash) ignore the description.
   --  @relation(FUNC-SHELL-010)
   --  The texts are private UTF-8 (ADR-0045 A9), in the nested package
   --  Item_Texts (as Allowed_Value_Detail): the vector instance below needs
   --  the complete type.
   package Item_Texts is

      type Completion_Item is private;

      function Value_Of (Item : Completion_Item) return Aclida.UTF_8.UTF_8_String;

      function Description_Of (Item : Completion_Item) return Aclida.UTF_8.UTF_8_String;

      --  Value: the completion text inserted on TAB.
      --  Description: optional description ("" = none; Zsh/Fish display it).
      function Make_Item
        (Value : Aclida.UTF_8.UTF_8_String; Description : Aclida.UTF_8.UTF_8_String := "")
         return Completion_Item
      with
        Post =>
          Value_Of (Make_Item'Result) = Value and then Description_Of (Make_Item'Result) = Description;

      --  Equality of both texts (the element equality of the vector instance)
      function Same_Completion_Item (Left, Right : Completion_Item) return Boolean;

   private

      type Completion_Item is record
         Value       : Aclida.UTF_8_Storage.Stored_String;
         Description : Aclida.UTF_8_Storage.Stored_String;
      end record;

   end Item_Texts;

   subtype Completion_Item is Item_Texts.Completion_Item;

   function Make_Item
     (Value : Aclida.UTF_8.UTF_8_String; Description : Aclida.UTF_8.UTF_8_String := "") return Completion_Item
   is (Item_Texts.Make_Item (Value, Description));

   function Value_Of (Item : Completion_Item) return Aclida.UTF_8.UTF_8_String
   is (Item_Texts.Value_Of (Item));

   function Description_Of (Item : Completion_Item) return Aclida.UTF_8.UTF_8_String
   is (Item_Texts.Description_Of (Item));

   ---------------------------------------------------------------------------
   --  Completion Item Vector
   ---------------------------------------------------------------------------

   --  The framework applies no limit on the number of candidates a result
   --  carries: a dynamic provider's candidates are all included
   --  (llr_19_config.9).

   package Completion_Item_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors
       (Index_Type   => Positive,
        Element_Type => Completion_Item,
        "="          => Item_Texts.Same_Completion_Item);

   ---------------------------------------------------------------------------
   --  Completion Result
   ---------------------------------------------------------------------------

   --  The full return value from the completion engine or a custom provider.
   --  Contains a list of candidates and a directive controlling shell behavior.
   type Completion_Result is record
      Items     : Completion_Item_Vectors.Vector;
      Directive : Completion_Directive := Directive_Default;
   end record;

   --  Create an empty completion result with default directive
   function Empty_Result return Completion_Result;

   --  Create a completion result with a single item
   function Single_Result
     (Value       : Aclida.UTF_8.UTF_8_String;
      Description : Aclida.UTF_8.UTF_8_String := "";
      Directive   : Completion_Directive := Directive_Default) return Completion_Result;

   --  Append an item to a completion result
   procedure Append
     (Result      : in out Completion_Result;
      Value       : Aclida.UTF_8.UTF_8_String;
      Description : Aclida.UTF_8.UTF_8_String := "");

   --  Get number of items in a completion result
   function Item_Count (Result : Completion_Result) return Natural
   is (Natural (Completion_Item_Vectors.Length (Result.Items)));

   --  Returns True when Result carries no candidate items, regardless of any
   --  directives or other non-candidate fields present.
   --
   --  This is a pure query over existing state; it complements Item_Count and
   --  Empty_Result. It is the intent-revealing emptiness check used by tests
   --  and backend code to avoid inspecting candidate-count internals.
   --
   --  @param Result The completion result to inspect
   --  @return True iff Result contains no candidate entries
   --  @relation(FUNC-SHELL-018)
   function Is_Empty (Result : Completion_Result) return Boolean
   is (Item_Count (Result) = 0);

   ---------------------------------------------------------------------------
   --  Completion Provider
   ---------------------------------------------------------------------------

   --  Callback type for custom completion providers.
   --  Receives the incomplete input (what the user has typed so far for
   --  this argument/option) and returns completion candidates.
   --
   --  Example:
   --    function Format_Completer
   --      (Incomplete : String_Type) return Completion_Result
   --    is
   --       Result : Completion_Result := Empty_Result;
   --    begin
   --       Append (Result, To_String_Type ("json"), To_String_Type ("JSON output"));
   --       Append (Result, To_String_Type ("yaml"), To_String_Type ("YAML output"));
   --       return Result;
   --    end Format_Completer;
   --
   --  @relation(FUNC-SHELL-006)
   type Completion_Provider_Access is access function (Incomplete : Aclida.UTF_8.UTF_8_String) return Completion_Result;

   --  Generate a completion result based on a value hint.
   --  For hints with shell-native support (File_Path, Dir_Path), this
   --  returns an empty item list with appropriate directives. The shell
   --  backend will interpret the directive to enable native completion.
   --  For other hints, returns an empty result (no candidates).
   --
   --  @param Hint The value hint to apply
   --  @return Completion result with appropriate directives
   function Apply_Value_Hint (Hint : Value_Hint_Kind) return Completion_Result;

end Aclida.CLI.Completion;
