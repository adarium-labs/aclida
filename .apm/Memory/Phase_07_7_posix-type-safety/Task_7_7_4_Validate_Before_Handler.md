# Task 7.7.4 - Validate Before Handler Invocation

## Status: COMPLETED

## Execution Summary

Implemented a validation gate (Step 7.6) in `Run()` that:
1. Catches type conversion errors during parsing (Add_Value_From_String)
2. Calls `Validate` on all registered typed arguments
3. Aggregates all errors (doesn't stop at first failure)
4. Blocks handler execution when validation fails
5. Returns `Exit_Usage_Error` (exit code 2) on validation failure

## Changes Made

### Core Implementation

#### `libs/cli/src/aclida-cli-commands-root_command.adb`

1. Added imports:
   - `with Ada.Exceptions;`
   - `with Aclida.CLI.Validation;`
   - `package Val renames Aclida.CLI.Validation;`

2. Added `Validation_Errors : Val.Aggregate_Result` in Step 7 declaration block

3. Wrapped `Add_Value_From_String` call in exception handler (Step 7.4):
   ```ada
   if Matched_Arg /= null then
      begin
         Args.Add_Value_From_String (Matched_Arg.all, ...);
         Ctx.Add_Typed_Arg_Ref (Context, ...);
      exception
         when E : Constraint_Error =>
            Val.Add_Error (Validation_Errors,
              "--" & Arg_Name & ": " & Exception_Message (E));
      end;
   end if;
   ```

4. Added Step 7.6 - Validation gate before handler:
   ```ada
   --  Step 7.6: Validate all registered typed arguments
   for J in 1 .. Root_Cmd.Custom_Args.Count loop
      declare
         Reg_Arg : constant Args.Argument_Access := ...;
         Arg_Name : constant String := ...;
      begin
         begin
            Args.Validate (Reg_Arg);
         exception
            when E : Constraint_Error =>
               Val.Add_Error (Validation_Errors,
                 "--" & Arg_Name & ": " & Exception_Message (E));
         end;
      end;
   end loop;

   --  Block handler execution if validation failed
   if Val.Has_Errors (Validation_Errors) then
      Put_Line (Standard_Error, "Validation failed:");
      Put_Line (Standard_Error, Get_All_Errors (Validation_Errors));
      return Exit_Usage_Error;
   end if;
   ```

### Example Updates

#### `libs/cli/examples/validation_app/src/validation_app_types.ads`
- Added `Register_Validators` procedure declaration
- Updated option descriptions to reflect validators

#### `libs/cli/examples/validation_app/src/validation_app_types.adb`
- Implemented `Register_Validators` to register custom validators:
  ```ada
  procedure Register_Validators is
  begin
     Age_Options.Add_Validator (Age_Option, Validate_Adult_Age'Access);
     Port_Options.Add_Validator (Port_Option, Validate_Non_Privileged_Port'Access);
  end Register_Validators;
  ```

#### `libs/cli/examples/validation_app/src/validation_app.adb`
- Added call to `Types.Register_Validators` at startup

## Validation Flow (After This Task)

```
Step 7.4: Populate options from parse tree
         - Add_Value_From_String (catches type conversion errors)
         - Errors collected in Validation_Errors aggregate
              ↓
Step 7.4.1: Ensure all registered args have references
              ↓
Step 7.5: Check for --help flag
              ↓
Step 7.6: VALIDATION GATE (NEW)
         - Call Validate on each registered typed argument
         - Custom validators via Add_Validator are invoked
         - Errors collected in Validation_Errors aggregate
         - If errors: print all, return Exit_Usage_Error
              ↓
Step 8: Execute_Command (handler dispatch)
         - Handler ONLY called if validation passed
```

## Verification Results

### Test Scenarios

1. **Out of range value**:
   ```
   $ validation_app --age=200
   Validation failed:
   --age: Invalid integer value: '200'. Expected value in range 0 .. 150
   Exit code: 2
   ```

2. **Multiple invalid values (aggregation)**:
   ```
   $ validation_app --age=200 --port=0
   Validation failed:
   --age: Invalid integer value: '200'. Expected value in range 0 .. 150;
   --port: Invalid integer value: '0'. Expected value in range 1 .. 65535
   Exit code: 2
   ```

3. **Custom validator failures**:
   ```
   $ validation_app --age=15 --port=80
   Validation failed:
   --age: Validation failed: Age must be at least 18 for registration;
   --port: Validation failed: Ports 1-1024 require root privileges
   Exit code: 2
   ```

4. **Valid values (handler executes)**:
   ```
   $ validation_app --age=25 --port=8080
   === Validating Input ===
   Age:   25 (valid, range 0..150)
   Port:  8080 (valid, range 1..65_535)
   ...
   Exit code: 0
   ```

### Test Results
- All 509 tests pass
- validation_app example verified for all scenarios

## Files Modified

1. `libs/cli/src/aclida-cli-commands-root_command.adb` - Validation gate
2. `libs/cli/examples/validation_app/src/validation_app_types.ads` - Register_Validators declaration
3. `libs/cli/examples/validation_app/src/validation_app_types.adb` - Register_Validators implementation
4. `libs/cli/examples/validation_app/src/validation_app.adb` - Call Register_Validators

## Notes

- Handler is guaranteed to never receive invalid values
- Type conversion errors (during parsing) and custom validator errors (during validation) are both caught
- All errors are aggregated before display (user sees all issues at once)
- Exit code 2 (Exit_Usage_Error) for validation failures
- Backward compatible: existing code that doesn't use Add_Validator continues to work
