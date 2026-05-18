-------------------------------------------------------------------------------
--  Relationships Demo Handler - Command Handler Specification
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This package provides the handler for the relationships_demo example,
--  demonstrating how to access validated options using the captured-handle
--  pattern (FUNC-HCAA-001, FUNC-HCAA-003, ADR-0015).
--
--  All Flag_Access handles are declared here so that:
--    - relationships_demo.adb can register them with Add_Flag and pass them
--      to constraint helpers.
--    - This handler body can read their state without any Ctx.Get_Flag call.
--
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with String_Types; use String_Types;

package Relationships_Demo_Handler is

   package Args renames Aclida.CLI.Arguments;
   package Ctx renames Aclida.CLI.Context;

   ---------------------------------------------------------------------------
   --  Captured Flag Handles — Mutually Exclusive Output Mode
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Verbose_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("verbose"),
        Short_Name  => 'v',
        Description => To_String_Type ("Enable verbose output"));

   Quiet_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name => To_String_Type ("quiet"), Short_Name => 'q', Description => To_String_Type ("Enable quiet mode"));

   ---------------------------------------------------------------------------
   --  Captured Flag Handles — Output Format Conflicts
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Json_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("json"),
        Short_Name  => 'j',
        Description => To_String_Type ("Output in JSON format"));

   Xml_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name => To_String_Type ("xml"), Short_Name => 'x', Description => To_String_Type ("Output in XML format"));

   ---------------------------------------------------------------------------
   --  Captured Flag Handles — At-Least-One Input Source
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   From_File_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name => To_String_Type ("from-file"), Short_Name => 'f', Description => To_String_Type ("Read from file"));

   From_Stdin_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("from-stdin"),
        Short_Name  => 's',
        Description => To_String_Type ("Read from stdin"));

   ---------------------------------------------------------------------------
   --  Captured Flag Handles — Co-Occurring Security Options
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Encrypt_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("encrypt"),
        Short_Name  => 'e',
        Description => To_String_Type ("Enable encryption"));

   Sign_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name => To_String_Type ("sign"), Short_Name => 'S', Description => To_String_Type ("Enable signing"));

   ---------------------------------------------------------------------------
   --  Captured Flag Handles — Requires (compress -> output-file)
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Output_File_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("output-file"),
        Short_Name  => 'o',
        Description => To_String_Type ("Write to output file"));

   Compress_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("compress"),
        Short_Name  => 'c',
        Description => To_String_Type ("Enable compression"));

   ---------------------------------------------------------------------------
   --  Captured Flag Handles — Value-Based Constraints (credentials)
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Username_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("username"),
        Short_Name  => 'u',
        Description => To_String_Type ("Provide username"));

   Password_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("password"),
        Short_Name  => 'p',
        Description => To_String_Type ("Provide password"));

   Admin_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name => To_String_Type ("admin"), Short_Name => 'A', Description => To_String_Type ("Enable admin mode"));

   Nightclub_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("nightclub"),
        Short_Name  => 'n',
        Description => To_String_Type ("Access nightclub feature"));

   ---------------------------------------------------------------------------
   --  Captured Flag Handles — VCAR Demo
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Ssl_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("ssl"),
        Short_Name  => 'T',
        Description => To_String_Type ("Enable TLS/SSL (requires --cert and --key)"));

   Cert_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("cert"),
        Short_Name  => 'C',
        Description => To_String_Type ("Path to TLS certificate (required with --ssl)"));

   Key_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("key"),
        Short_Name  => 'K',
        Description => To_String_Type ("Path to TLS key (required with --ssl)"));

   Debug_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("debug"),
        Short_Name  => 'd',
        Description => To_String_Type ("Enable debug mode (cannot combine with --quiet)"));

   ---------------------------------------------------------------------------
   --  Handler
   --
   --  Reads all captured handles — zero Ctx.Get_Flag calls.
   --  @relation(FUNC-HCAA-003)
   --  @relation(FUNC-HCAA-005)
   ---------------------------------------------------------------------------

   procedure Handle_Command (Context : in out Ctx.Execution_Context);

end Relationships_Demo_Handler;
