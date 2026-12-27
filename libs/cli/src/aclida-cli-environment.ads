-------------------------------------------------------------------------------
--  Aclida.CLI.Environment - Environment Variable Access Helper
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Environment
--
--  Purpose: Centralises environment variable name derivation and reading for
--           the Aclida CLI framework.  All environment access goes through the
--           SPARK ingress seam (Aclida.OS_Ingress); Aclida never calls
--           Ada.Environment_Variables directly.
--
--  Responsibilities:
--    * Derive a normalised environment variable name from a long option name
--      and an optional application-level prefix (FUNC-SHELL-002-B).
--    * Perform a single lookup and return a discriminated `Env_Reading` record
--      that distinguishes the three POSIX-distinct states: Unset, Empty,
--      Present (FUNC-SHELL-002-F).
--    * Decode a raw environment variable string into multiple logical values
--      using delimiter-based splitting compatible with FUNC-PARSE-015
--      semantics (FUNC-SHELL-002-H).
--    * Keep all variable names and values in UTF-8 (`Aclida.UTF_8.UTF_8_String`) so they remain on
--      the project-standard string boundary throughout the Aclida framework.
--
--  Design Notes:
--    This is a leaf package with no child packages.  It is intentionally small
--    and has no dependency on the rest of the Aclida.CLI hierarchy, so it can
--    be with-ed freely from the parser and argument packages without cycles.
--
--    SPARK_Mode is On: the process environment is read through the SPARK seam
--    (Aclida.OS_Ingress.Read_Environment, Global Input OS_State, and the pure
--    Aclida.OS_Ingress_Value functions), never through the anystrings env
--    operations.  The only code that is not SPARK is the POSIX body of
--    Aclida.OS_Ingress itself (ADR-0045 §4.1).
--
--  Requirements Coverage:
--    - FUNC-SHELL-002:   Env variable backing for options/arguments (umbrella) @relation(FUNC-SHELL-002)
--    - FUNC-SHELL-002-A: Env variable lookup during parsing @relation(FUNC-SHELL-002-A)
--    - FUNC-SHELL-002-B: Automatic name derivation (prefix + upper-case) @relation(FUNC-SHELL-002-B)
--    - FUNC-SHELL-002-F: Empty-string / unset distinction @relation(FUNC-SHELL-002-F)
--    - FUNC-SHELL-002-H: Multi-value env decoding @relation(FUNC-SHELL-002-H)
--
--  External Effects: Reads process environment (via Aclida.OS_Ingress, in Read)
--  Thread Safety: Depends on platform env API; treat as read-only from one
--                 thread during parsing.
--  SPARK Status: SPARK_Mode On (see Design Notes)

pragma SPARK_Mode (On);

with Aclida.Containers.String_Vectors;
with Aclida.UTF_8;
with Aclida.UTF_8.Case_Mapping;

package Aclida.CLI.Environment is

   ---------------------------------------------------------------------------
   --  Env_Source Enumeration
   ---------------------------------------------------------------------------

   --  Distinguishes the three POSIX-distinct states of an environment variable
   --  lookup (FUNC-SHELL-002-F).
   --
   --  Unset   — the variable does not exist in the process environment.
   --  Empty   — the variable exists but is set to the empty string ("").
   --  Present — the variable exists and has a non-empty value.
   --  Oversized — the variable exists and its raw value is longer than the
   --  ingress limit (Aclida.CLI.Ingress.Argv_Limit, Q-U3-3 answer A3). The value
   --  is never converted: Value is Empty_String. A reader rejects it (a value
   --  binding), or counts it as present (a presence-only binding).
   --
   --  @relation(FUNC-SHELL-002-F)
   type Env_Source is (Unset, Empty, Present, Oversized);

   ---------------------------------------------------------------------------
   --  Env_Reading Record
   ---------------------------------------------------------------------------

   --  Wrapped result of a single environment variable lookup.
   --
   --  Length is the number of octets of Value. It is 0 unless Source = Present:
   --  when Source is Unset, Empty or Oversized, Value is empty and Length = 0.
   --  When Source = Present, Value holds the variable's content as UTF-8 text
   --  (lower bound 1) without any further transformation. The discriminant has
   --  no default: an Env_Reading object is always constructed with its Length.
   --
   --  @relation(FUNC-SHELL-002-F)
   type Env_Reading (Length : Natural) is record
      Source : Env_Source := Unset;
      Value  : Aclida.UTF_8.UTF_8_String (1 .. Length);
   end record;

   ---------------------------------------------------------------------------
   --  Name Derivation
   ---------------------------------------------------------------------------

   --  Predicate of the precondition of Derive_Env_Name and Resolve_Effective_Name.
   --
   --  True when the derived name is representable: three times the size of the upper-case mapping of the
   --  long name (Mapped_Length, as Aclida.UTF_8.Case_Mapping.Case_Length gives it), plus the prefix
   --  (Prefix_Length) and its separator, is at most Natural'Last. The factor 3 is the worst case of the
   --  conversion to well-formed UTF-8 that the derivation applies to the mapping.
   --
   --  @param Mapped_Length  Size, in octets, of the upper-case mapping of the long name.
   --  @param Prefix_Length  Size, in octets, of the prefix.
   function Derived_Name_Fits (Mapped_Length, Prefix_Length : Long_Long_Integer) return Boolean
   is (3 * Mapped_Length + Prefix_Length + 1 <= Long_Long_Integer (Natural'Last))
   with
     Pre =>
       Mapped_Length in 0 .. Long_Long_Integer'Last / 4 and then Prefix_Length in 0 .. Long_Long_Integer (Natural'Last);

   --  Derive a normalised environment variable name from a long option name
   --  and an optional application-level prefix.
   --
   --  Normalisation rules (FUNC-SHELL-002-B):
   --    1. Convert every character of Long_Name to upper-case.
   --    2. Replace each '-' with '_'.
   --    3. If Prefix is non-empty, prepend Prefix & "_".
   --       (Prefix is assumed already normalised by Set_Env_Prefix.)
   --
   --  Returns Empty_String when both Long_Name and Prefix are empty, or when
   --  Long_Name is empty (an env name cannot be derived without a long name).
   --
   --  The returned string satisfies POSIX env-name constraints (ASCII letters,
   --  digits, '_') when the inputs contain only ASCII letters, digits, '-',
   --  and '_'.  Non-ASCII or otherwise invalid characters are upper-cased but
   --  not validated here; validation is the caller's responsibility.
   --
   --  Precondition: three times the size of the upper-case mapping, plus the prefix and the separator, is
   --  representable (the mapping is made well-formed by Aclida.UTF_8.Substitution.To_Well_Formed, which
   --  returns a well-formed mapping unchanged and bounds the worst case at three times its input).
   --
   --  @param Long_Name  The long option/argument name (e.g., "database-url").
   --  @param Prefix     Application-level prefix (e.g., "MYAPP"); may be empty.
   --  @return Derived env variable name, or Empty_String if Long_Name is empty.
   --
   --  @relation(FUNC-SHELL-002-B)
   function Derive_Env_Name
     (Long_Name : Aclida.UTF_8.UTF_8_String; Prefix : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   with
     Pre =>
       Derived_Name_Fits (Aclida.UTF_8.Case_Mapping.Case_Length (Long_Name, True), Long_Long_Integer (Prefix'Length));

   ---------------------------------------------------------------------------
   --  Environment Lookup
   ---------------------------------------------------------------------------

   --  Read a single environment variable and return a discriminated result.
   --
   --  One read of the variable through Aclida.OS_Ingress.Read_Environment; the
   --  class and the text come from that snapshot (Aclida.CLI.Env_Reader), at the
   --  ingress limit Aclida.CLI.Ingress.Argv_Limit.
   --
   --  @param Name  The exact environment variable name to look up.
   --  @return Env_Reading with Source = Unset, Empty, or Present.
   --
   --  @relation(FUNC-SHELL-002-A)
   --  @relation(FUNC-SHELL-002-F)
   function Read (Name : Aclida.UTF_8.UTF_8_String) return Env_Reading
   with Volatile_Function;  --  the process environment changes asynchronously (OS_State)

   ---------------------------------------------------------------------------
   --  Multi-Value Decoding
   ---------------------------------------------------------------------------

   --  Decode a raw environment variable value into multiple logical values
   --  using delimiter-based splitting (FUNC-SHELL-002-H).
   --
   --  Splitting semantics:
   --    * Splits Raw on every occurrence of Delimiter.
   --    * Preserves order of appearance.
   --    * Does NOT apply shell-style whitespace splitting.
   --    * Does NOT interpret "++" (append mode) or any other CLI-only
   --      separator semantics inside environment contents.
   --    * Does NOT perform silent truncation, padding, merging, or discarding.
   --    * An empty Raw string produces a vector containing one empty element
   --      (the caller is responsible for applying Allow_Empty_Env logic before
   --      calling this function).
   --
   --  The returned vector is an Aclida.Containers.String_Vectors.Vector of capacity Raw'Length + 1.
   --
   --  @param Raw        Raw string value from the environment variable.
   --  @param Delimiter  Character used to split multiple values (e.g., ':').
   --  @return Vector of UTF-8 values in appearance order.
   --
   --  @relation(FUNC-SHELL-002-H)
   function Decode_Multi_Value
     (Raw : Aclida.UTF_8.UTF_8_String; Delimiter : Character) return Aclida.Containers.String_Vectors.Vector
   with Pre => Raw'Length < Natural'Last;

   ---------------------------------------------------------------------------
   --  Effective Name Resolution
   ---------------------------------------------------------------------------

   --  Resolve the effective environment variable name for an argument.
   --
   --  Resolution rules:
   --    1. If Env_Is_Explicit is True, return Env_Name unchanged.
   --    2. Otherwise, if both Long_Name and Prefix are non-empty, call
   --       Derive_Env_Name (Long_Name, Prefix).
   --    3. Otherwise, return Empty_String (automatic naming is disabled when
   --       the prefix is empty or when the argument has no long name).
   --
   --  Postcondition (Silver): returns Empty_String iff Env_Is_Explicit is
   --  False and (Prefix is empty or Long_Name is empty).
   --
   --  @param Long_Name       The argument's long name (empty for positional).
   --  @param Prefix          Application-level prefix from Root_Command.
   --  @param Env_Name        Explicitly set env name (may be empty).
   --  @param Env_Is_Explicit True if Env_Name was set via Set_Env_Name.
   --  @return Effective env variable name, or Empty_String if none applies.
   --
   --  Single source of truth for effective environment names: the runtime
   --  option-bound binding phase, help rendering, and the Command IR JSON
   --  dump all resolve every displayed or consulted name through this
   --  function; no surface may keep private derivation logic.
   --
   --  @relation(FUNC-SHELL-002-B)
   --  @relation(FUNC-SHELL-002-A)
   --  @relation(REQ-ENVPREF-002)
   --  @relation(REQ-ENVPREF-001)
   function Resolve_Effective_Name
     (Long_Name       : Aclida.UTF_8.UTF_8_String;
      Prefix          : Aclida.UTF_8.UTF_8_String;
      Env_Name        : Aclida.UTF_8.UTF_8_String;
      Env_Is_Explicit : Boolean) return Aclida.UTF_8.UTF_8_String
   with
     Pre =>
       Env_Is_Explicit
       or else Long_Name'Length = 0
       or else Prefix'Length = 0
       or else Derived_Name_Fits
                 (Aclida.UTF_8.Case_Mapping.Case_Length (Long_Name, True), Long_Long_Integer (Prefix'Length));

end Aclida.CLI.Environment;
