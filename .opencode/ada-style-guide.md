---
trigger: glob
globs: *.ads,*.adb
---

# Ada Code Conformance Review and Refactoring Assistant

This short document defines coding conventions for Ada developers.

## String Type — MANDATORY

**Public text is `Aclida.UTF_8.UTF_8_String`** (ADR-0045), for parameters, return types and public record fields. Stored
text is the private `Stored_String` (ADR-0045, section 2). There is no `String_Type`, no `STRING_TYPE` scenario and
no anystrings dependency (lot U7).

```ada
with Aclida.UTF_8;  --  declares the subtype UTF_8_String
```

- **Never** use `Ada.Strings.Unbounded.Unbounded_String` for data storage or in public specs.
- **Never** use Ada's standard `String` type for record fields, parameters, or return types in public APIs.
- Plain `String` is acceptable only for local/temporary conversion inside subprogram bodies (e.g., the octets of a
  well-formed `UTF_8_String`).

## Naming Conventions to Enforce

### Mandatory Naming Rules

| Element | Convention | Pattern/Rule | Example |
|---------|------------|--------------|---------|
| **Packages** | Pascal_Case with underscore | Noun phrases describing abstraction | `Command_Line_Parser` |
| **Types** | Pascal_Case with underscore | Descriptive nouns | `User_Account_Type` |
| **Subtypes** | Pascal_Case with underscore | Descriptive with constraints | `Valid_Port_Range` |
| **Constants** | ALL_CAPS with underscore | Descriptive, avoid magic numbers | `MAX_RETRY_ATTEMPTS` |
| **Variables** | Pascal_Case with underscore | Intention-revealing nouns | `Current_User_Session` |
| **Procedures** | Pascal_Case | `<Verb><Object><State>` pattern | `Initialize_Database_Connection` |
| **Functions (Boolean)** | Pascal_Case | Predicate clauses (Is_/Has_/Can_/Was_) | `Is_Valid_Email_Address` |
| **Functions (Non-Bool)** | Pascal_Case | Descriptive nouns | `Calculate_Tax_Amount` |
| **Parameters** | Pascal_Case with underscore | Context-specific, descriptive | `Source_File_Path` |
| **Exceptions** | E_Pascal_Case | Error condition description | `E_Invalid_Configuration` |
| **Access Types** | Pascal_Case_Ptr | Clear pointer indication | `User_Account_Ptr` |

### Special Prefixes/Suffixes

- **Interfaces**: `I_` prefix (e.g., `I_Payment_Processor`)
- **Abstract types**: `Abstract_` prefix (e.g., `Abstract_Database_Driver`)
- **Private types**: `_Type` suffix (e.g., `Internal_State_Type`)
- **Arrays**: `_Array` suffix (e.g., `User_Accounts_Array`)
- **Protected Types**: `Protected_` prefix (e.g., `Protected_Message_Queue`)
- **Task Types**: `Task_` prefix (e.g., `Task_Background_Processor`)

## Documentation Requirements

### Package Headers (Mandatory)
Every package must have a comprehensive header:

```ada
--------------------------------------------------------------------------------
--  <project_name> - <project_description>
--  Copyright (c) <year>
--  SPDX-License-Identifier: <license>
--------------------------------------------------------------------------------

--  Package: <Package_Name>
--
--  Purpose: <Clear description of package responsibility>
--
--  Responsibilities:
--    * <Specific responsibility 1>
--    * <Specific responsibility 2>
--    * <Specific responsibility 3>
--
--  Design Notes (optional):
--    <Description of the package, its intent, etc.>
--
--  External Effects: <Describe side effects or "None" for pure packages>
--  Thread Safety: <Describe thread safety guarantees>
--  SPARK Status: <Compatible/Verified/Not Applicable>
```

### Subprogram Documentation (Required for Public Interface)
All public subprograms need documentation:

```ada
--  <Brief description of what the subprogram does>
--
--  <Detailed description including algorithm, business rules, formula, etc.>
--
--  Time Complexity: <If relevant>
--  Side Effects: <List any side effects>
--
--  **Preconditions:** <If relevant>
--    - <condition 1>
--    - <condition 2>
--
--  **Postconditions:** <If relevant>
--    - <guarantee>
--
--  **SPARK Verification:** <If relevant>
--    - <notes>
--
--  **Usage Example:**
--
--     <code>
--
--  @param <Parameter_Name> <Description of parameter>
--  @return <Description of return value>
--  @exception <Exception_Name> <When this exception is raised>
```

### Type Documentation (When Not Self-Evident)
Document complex types, especially records and enumerations:

```ada
-- <Brief description of the type>
-- <Usage context and constraints>
type <Type_Name> is record
   <Field_Name> : <Type>;  -- <Field description if not obvious>
   <Field_Name> : <Type>;  -- <Field description if not obvious>
end record;
```

### Function Naming
- **Boolean functions**: Must use predicate patterns
  - `Is_Valid` → `Is_Valid_[Context]`
  - `Check_Status` → `Has_Valid_Status` or `Is_Status_Valid`
  - `Validate` → `Is_Valid_[What]`

- **Non-boolean functions**: Should be descriptive nouns
  - `Get_Data` → `Current_[Specific_Data]` or `Calculate_[Result]`
  - `Process` → `Process_[What]_[How]`

### Procedure Naming
- Must follow `<Verb><Object><Context>` pattern:
  - `Setup` → `Initialize_[System/Component]`
  - `Handle_Request` → `Process_[Type]_Request`
  - `Update` → `Update_[What]_[Attribute]`

### Variable and Parameter Naming
- Avoid abbreviations and single letters (except standard loop counters)
- Use intention-revealing names:
  - `Data` → `[Specific_Data_Type]`
  - `Info` → `[Specific_Information]`
  - `Temp` → `Temporary_[Purpose]`

## Unit Visibility (ADR-0047)

Package and unit visibility rules live here; the policy and its rationale are in ADR-0047.

- **New internal library unit: born private.** Declare it a private child (`private package` or `private generic`)
  under a parent whose subtree holds all its withers (`Aclida` for withers in several crates, next bullet). The
  exception is a wither that cannot legally name a private child there (for example a unit outside `Aclida.*`); in
  that case, state the reason in the unit header.
- **Shared across crates.** An internal unit that several Aclida crates use is a private child of `Aclida`
  (example: `Aclida.UTF_8_Storage`), not an ordinary public child, when all its consumers can legally name it
  there: all are `Aclida.*` units and use it in a body, a private descendant, or a private part through
  `private with`. List it in the producer's `Library_Interface` only once that producer adopts a closed interface
  list: `libs/cli` in the PP-2 pilot (kept only on a go), the other crates in PP-4 after a go. A consumer outside
  `Aclida.*` cannot name a private child of `Aclida`: keep such a unit public and state the reason in its header.
  docgen's import of `Aclida.CLI.Diagnostics.Rendering` (from `Aclida_Docgen.*` units) stays governed by open
  question Q6 of ADR-0047.
- **`*.Internal` naming** only where a unit must be a public child for language reasons (shape of
  `Aclida.CLI.Commands.Root_Command.Internal`). Avoid mass renaming for visibility. Record any move justified by the
  per-unit audit.
- **Reserved namespace.** Units named `Aclida.*` belong to the framework. Examples and client code must not declare
  one: such units are unsupported and can reach private children.
- **Contracts and private units.** In a public descendant of the private child's parent, put `private with` in the
  specification's context clause. Use the private child only in the specification's private part or in the body. If a
  visible contract needs the helper, declare a visible query and complete it in the private part (see
  `libs/cli/src/aclida-cli-validation.ads:51-52,426-427`).
- **Reviewer check.** For each new internal unit, verify its private-child declaration, or the reason for public
  visibility in its header.
