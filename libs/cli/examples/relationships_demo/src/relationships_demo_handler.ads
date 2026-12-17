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

package Relationships_Demo_Handler is

   package Args renames Aclida.CLI.Arguments;
   package Ctx renames Aclida.CLI.Context;

   ---------------------------------------------------------------------------
   --  Captured Flag Handles — Mutually Exclusive Output Mode
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Verbose_Flag : constant Args.Flag_Access :=
     Args.New_Flag (Long_Name => "verbose", Short_Name => 'v', Description => "Enable verbose output");

   Quiet_Flag : constant Args.Flag_Access :=
     Args.New_Flag (Long_Name => "quiet", Short_Name => 'q', Description => "Enable quiet mode");

   ---------------------------------------------------------------------------
   --  Captured Flag Handles — Output Format Conflicts
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Json_Flag : constant Args.Flag_Access :=
     Args.New_Flag (Long_Name => "json", Short_Name => 'j', Description => "Output in JSON format");

   Xml_Flag : constant Args.Flag_Access :=
     Args.New_Flag (Long_Name => "xml", Short_Name => 'x', Description => "Output in XML format");

   ---------------------------------------------------------------------------
   --  Captured Flag Handles — At-Least-One Input Source
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   From_File_Flag : constant Args.Flag_Access :=
     Args.New_Flag (Long_Name => "from-file", Short_Name => 'f', Description => "Read from file");

   From_Stdin_Flag : constant Args.Flag_Access :=
     Args.New_Flag (Long_Name => "from-stdin", Short_Name => 's', Description => "Read from stdin");

   ---------------------------------------------------------------------------
   --  Captured Flag Handles — Co-Occurring Security Options
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Encrypt_Flag : constant Args.Flag_Access :=
     Args.New_Flag (Long_Name => "encrypt", Short_Name => 'e', Description => "Enable encryption");

   Sign_Flag : constant Args.Flag_Access :=
     Args.New_Flag (Long_Name => "sign", Short_Name => 'S', Description => "Enable signing");

   ---------------------------------------------------------------------------
   --  Captured Flag Handles — Requires (compress -> output-file)
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Output_File_Flag : constant Args.Flag_Access :=
     Args.New_Flag (Long_Name => "output-file", Short_Name => 'o', Description => "Write to output file");

   Compress_Flag : constant Args.Flag_Access :=
     Args.New_Flag (Long_Name => "compress", Short_Name => 'c', Description => "Enable compression");

   ---------------------------------------------------------------------------
   --  Captured Flag Handles — Value-Based Constraints (credentials)
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Username_Flag : constant Args.Flag_Access :=
     Args.New_Flag (Long_Name => "username", Short_Name => 'u', Description => "Provide username");

   Password_Flag : constant Args.Flag_Access :=
     Args.New_Flag (Long_Name => "password", Short_Name => 'p', Description => "Provide password");

   Admin_Flag : constant Args.Flag_Access :=
     Args.New_Flag (Long_Name => "admin", Short_Name => 'A', Description => "Enable admin mode");

   Nightclub_Flag : constant Args.Flag_Access :=
     Args.New_Flag (Long_Name => "nightclub", Short_Name => 'n', Description => "Access nightclub feature");

   ---------------------------------------------------------------------------
   --  Captured Flag Handles — VCAR Demo
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Ssl_Flag : constant Args.Flag_Access :=
     Args.New_Flag (Long_Name => "ssl", Short_Name => 'T', Description => "Enable TLS/SSL (requires --cert and --key)");

   Cert_Flag : constant Args.Flag_Access :=
     Args.New_Flag (Long_Name => "cert", Short_Name => 'C', Description => "Use a TLS cert (required with --ssl)");

   Key_Flag : constant Args.Flag_Access :=
     Args.New_Flag (Long_Name => "key", Short_Name => 'K', Description => "Use a TLS key (required with --ssl)");

   Debug_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name => "debug", Short_Name => 'd', Description => "Enable debug mode (cannot combine with --quiet)");

   ---------------------------------------------------------------------------
   --  Handler
   --
   --  Reads all captured handles — zero Ctx.Get_Flag calls.
   --  @relation(FUNC-HCAA-003)
   --  @relation(FUNC-HCAA-005)
   ---------------------------------------------------------------------------

   procedure Handle_Command (Context : in out Ctx.Execution_Context);

end Relationships_Demo_Handler;
