-------------------------------------------------------------------------------
--  Doc Producer Demo Provider — a site-wide configuration value provider
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  A minimal Aclida.CLI.Value_Providers.Value_Provider: it stands for a site
--  configuration source that holds no entry yet, so every lookup is Absent and
--  the value resolution is unchanged.  Its only purpose here is documentation:
--  a registered provider lands in the dump (info.x-aclida-value-providers) and
--  the documentation tool states the value precedence on the root page
--  (REQ-MAN-015, REQ-MKDN-011).
--
-------------------------------------------------------------------------------

with Aclida.UTF_8;
with Aclida.CLI.Value_Providers;

package Doc_Producer_Demo_Provider is

   package VP renames Aclida.CLI.Value_Providers;

   type Site_Provider is new VP.Value_Provider with null record;

   --  The diagnostic (and documented) name of the provider.
   overriding
   function Name (Self : Site_Provider) return Aclida.UTF_8.UTF_8_String;

   --  Every argument is declined: the chain continues with the defaults.
   overriding
   function Lookup
     (Self : Site_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path) return VP.Lookup_Result;

   --  Library-level instance (the framework keeps a non-owning reference).
   Instance     : aliased Site_Provider;
   Instance_Ref : constant VP.Value_Provider_Access := Instance'Access;

end Doc_Producer_Demo_Provider;
