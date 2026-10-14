# FUNC-HELP-012 -- Category Descriptions

**Status:** Implemented (roadmap CMD-CATEGORIES done)
**Priority:** Could
**Date:** 2026-03-20

> **Current state (Track 2 W5, 2026-10-14).** The API below is the original
> proposal and was not implemented as written. A category is a long-lived
> aliased `Aclida.CLI.Arguments.Category_Description` constant (`Name`,
> `Description`) referenced by a `Category_Access`: pass it as `Category =>`
> to an argument factory, or to `Root.Set_Category (Root, Command_Id,
> Category)` for a command. `Set_Command_Category_Description`,
> `Set_Option_Category_Description`, the description maps and the
> `String_Type` `Set_Category` overload do not exist. `Generate_Help_Internal`
> was replaced by `Aclida.CLI.Help.Builder` / `Renderer`
> (`help-pipeline-redesign.md`). The display-priority setters and the
> reserved option-bound environment category are documented in
> [`docs/guide/reference/api-help.md`](../guide/reference/api-help.md).

## Summary

This specification adds optional description strings to command categories and option categories in help output. Currently, categories are bare headers (e.g., `Package Commands:`). With this feature, each category can carry a short or long description that is rendered after the header. Short descriptions appear on the same line; long or multi-line descriptions appear on the next line, indented by the framework. Existing code that does not supply a description continues to work unchanged.

## Approach

### Current data model

Categories are plain `String_Type` values stored in two places:

1. **Command categories** -- the `Category` field on `Aclida.CLI.Command.Command` (set via `Set_Category`).
2. **Option/flag categories** -- the `Category` field on `Aclida.CLI.Arguments.Abstract_Argument` (set via `Set_Category` or passed to factory functions).

During help rendering (`Generate_Help_Internal` in `aclida-cli-commands-root_command.adb`), unique category names are collected into a local fixed-size array of `Category_Entry` / `Opt_Category_Entry` records. These records hold only the category `Name` (a `String_Type` from the `anystrings` library) and a `Used` flag. The renderer then iterates categories alphabetically, printing the name as a section header and listing the items that belong to it.

**Important:** All string values in this project use `String_Type` from the `anystrings` library (`with String_Types; use String_Types;`). Never use Ada's standard `String` for data storage or `Ada.Strings.Unbounded.Unbounded_String`.

### Proposed data model changes

Introduce a **category description map** that associates a category name with its description string. Two maps are needed -- one for command categories and one for option categories -- stored on the `Root_Command` record in the private part.

```ada
--  In the private part of Aclida.CLI.Commands.Root_Command

--  Map from category name to category description
package Category_Description_Maps is new
   SPARK.Containers.Formal.Ordered_Maps
      (Key_Type     => String_Type,
       Element_Type => String_Type);

Default_Category_Map_Capacity : constant := 32;
```

Add two new fields to the `Root_Command` tagged record:

```ada
type Root_Command is tagged record
   --  ... existing fields ...

   --  Category descriptions (FUNC-HELP-012)
   Command_Category_Descriptions : Category_Description_Maps.Map (Default_Category_Map_Capacity);
   Option_Category_Descriptions  : Category_Description_Maps.Map (Default_Category_Map_Capacity);
end record;
```

This approach keeps the `Command` record and `Abstract_Argument` record untouched -- descriptions are an application-level concern managed by `Root_Command`, not baked into each item.

### Why a map on Root_Command rather than a field on Command/Abstract_Argument

- A description is a property of the **category itself**, not of each command or option that belongs to it. Storing it on every item would create redundancy and potential inconsistency (different items in the same category could carry different descriptions).
- The `Command` record is a SPARK-verified formal type stored in a `SPARK.Containers.Formal.Vectors` vector. Adding fields increases the per-element size of the vector across all 256 slots. A central map avoids this cost.
- The `Abstract_Argument` type is heap-allocated and polymorphic, so adding a field there would affect all derived types. Since the description belongs to the category, not the argument, this would be semantically wrong.

## API Changes

### New procedures on Root_Command (public)

```ada
--  Set the description for a command category.
--  The category must match the name used in Set_Category calls.
--  If the description contains a newline (LF) or exceeds a framework-defined
--  threshold (e.g., 60 characters), it is rendered on the next line,
--  indented by the framework. Otherwise it appears on the same line.
--
--  @param Root The root command
--  @param Category The category name (must match Set_Category values)
--  @param Description The description text (plain text, no indentation)
procedure Set_Command_Category_Description
   (Root        : Root_Command_Access;
    Category    : String_Type;
    Description : String_Type);

--  Set the description for an option/flag category.
--  Same rendering rules as command category descriptions.
--
--  @param Root The root command
--  @param Category The category name (must match argument Category values)
--  @param Description The description text (plain text, no indentation)
procedure Set_Option_Category_Description
   (Root        : Root_Command_Access;
    Category    : String_Type;
    Description : String_Type);

--  Get the description for a command category.
--  Returns Empty_String if no description is set.
function Get_Command_Category_Description
   (Root     : Root_Command_Access;
    Category : String_Type) return String_Type;

--  Get the description for an option category.
--  Returns Empty_String if no description is set.
function Get_Option_Category_Description
   (Root     : Root_Command_Access;
    Category : String_Type) return String_Type;
```

### Modified Set_Category on Root_Command (convenience overload)

Add an optional `Description` parameter to the existing `Set_Category` procedure so that callers can set both in one call:

```ada
--  Set category for a command by ID, with optional description.
procedure Set_Category
   (Root        : Root_Command_Access;
    Command_Id  : Aclida.CLI.Command.Command_Id;
    Category    : String_Type;
    Description : String_Type := Empty_String);
```

This replaces the current signature. When `Description` is `Empty_String` (the default), behavior is identical to today.

### No changes to Aclida.CLI.Command or Aclida.CLI.Arguments

The `Set_Category` procedures on `Command` and `Abstract_Argument` remain unchanged. They continue to store only the category name. Descriptions are managed exclusively via `Root_Command`.

## Help Rendering Changes

The help renderer in `Generate_Help_Internal` (in `aclida-cli-commands-root_command.adb`) currently outputs category headers like this:

```
Package Commands:
  install             Install a package and its dependencies
  remove              Remove an installed package
```

With this feature, category headers gain an optional description. The rendering logic is:

### Short description (single line, fits within line width)

If the description is a single line and `Category_Name'Length + 1 + Description'Length <= 120` (the project line width), render on the same line separated by a space:

```
Package Commands: Modify your installed packages
  install             Install a package and its dependencies
  remove              Remove an installed package
```

### Long or multi-line description

If the description contains a line feed (ASCII.LF) or the combined length exceeds 120 characters, render the description on the next line indented by 2 spaces:

```
Package Commands:
  Operations that modify the set of installed packages,
  including installation, removal, and updates.
  install             Install a package and its dependencies
  remove              Remove an installed package
```

### No description (backward compatible)

If no description is registered for a category, output is identical to the current behavior:

```
Package Commands:
  install             Install a package and its dependencies
```

### Implementation sketch

Replace the current category header rendering:

```ada
--  Current code:
Append (Result, To_String (Categories (Cat_Idx).Name));
Append (Result, LF);
```

With:

```ada
declare
   Cat_Name : constant String_Type := Categories (Cat_Idx).Name;
   Cat_Desc : constant String_Type :=
      Get_Command_Category_Description (Root_Cmd, Cat_Name);
begin
   Append (Result, To_Latin_1 (Cat_Name));

   if Length (Cat_Desc) > 0 then
      if (not Contains_LF (Cat_Desc))
         and then Length (Cat_Name) + 1 + Length (Cat_Desc) <= 120
      then
         --  Short description: same line
         Append (Result, ' ');
         Append (Result, To_Latin_1 (Cat_Desc));
      else
         --  Long/multi-line description: next line, indented
         Append (Result, LF);
         Append_Indented (Result, To_Latin_1 (Cat_Desc), Indent => 2);
      end if;
   end if;

   Append (Result, LF);
end;
```

The same pattern applies to option category headers, using `Get_Option_Category_Description` instead.

A small helper `Append_Indented` is needed to prefix each line of a multi-line string with a given number of spaces. This helper is local to `Generate_Help_Internal`.

## Files to Modify

| File | Change |
|------|--------|
| `libs/cli/src/aclida-cli-commands-root_command.ads` | Add `Category_Description_Maps` package instantiation, two new map fields on `Root_Command`, four new public subprograms, modify `Set_Category` signature to add optional `Description` parameter. |
| `libs/cli/src/aclida-cli-commands-root_command.adb` | Implement new subprograms. Update `Generate_Help_Internal` to look up and render category descriptions for both command and option category headers. Add `Append_Indented` local helper. Update `Set_Category` implementation to store description when provided. |
| `libs/cli/examples/package_manager_app/src/package_manager_app.adb` | Update example to demonstrate category descriptions (optional but recommended for documentation). |
| `libs/cli/tests/src/` | Add test cases for category descriptions in help output (new descriptions displayed correctly, backward compatibility with no description, short vs. long rendering). |

## Files to Create

None. All changes fit within existing files.

## SPARK Impact

**Minimal.** The changes are confined to `Aclida.CLI.Commands.Root_Command`, which is a tagged type that already uses non-SPARK containers (e.g., `Ada.Containers.Indefinite_Vectors` for typed rules). The new `Category_Description_Maps` uses `SPARK.Containers.Formal.Ordered_Maps`, which is SPARK-compatible.

The SPARK-verified packages (`Aclida.CLI.Command`, `Aclida.CLI.Arguments`, `Aclida.CLI.Parsing.*`) are **not modified** by this feature. No existing SPARK proofs are affected.

The `Generate_Help_Internal` function is not under SPARK verification (it uses procedural string building). The new rendering logic is added within this existing non-SPARK scope.

## Backward Compatibility

This feature is fully backward compatible:

1. **API level**: The only existing signature that changes is `Set_Category` on `Root_Command`, which gains a `Description` parameter with a default value of `Empty_String`. All existing call sites compile and behave identically without modification.
2. **Data model**: The `Command` record and `Abstract_Argument` record are unchanged. No serialization or storage format is affected.
3. **Help output**: Categories without a registered description produce exactly the same output as before. Only categories that have been explicitly given a description via the new API show any difference.
4. **Existing examples and tests**: Continue to compile and produce the same output. The `package_manager_app` example can optionally be updated to showcase the feature but is not required for correctness.

## Risks

1. **Line-width threshold for short vs. long**: The proposed threshold of 120 characters (matching the project line width) is a reasonable default. However, if users expect terminal-width-aware wrapping, this may need to become configurable in a future enhancement. For now, a fixed threshold is sufficient for a "Could" priority feature.

2. **Category name matching**: Descriptions are keyed by the exact category name string. If a user sets a category as `"Package Commands:"` on some commands and `"Package Commands"` (without colon) on others, these are two distinct categories and would need separate descriptions. This is consistent with how category grouping already works -- it is based on exact string equality. Documentation should make this clear.

3. **Map capacity**: The default capacity of 32 entries per map matches the existing `Max_Categories` constant used in the renderer. If an application defines more than 32 distinct categories (unlikely), the map insertion will raise a capacity error. This matches the existing limitation and is acceptable.

4. **Ordering of description relative to items**: The specification requires that the description appear between the category header and the first item in the category. This is straightforward in the current rendering loop. No reordering risk exists.
