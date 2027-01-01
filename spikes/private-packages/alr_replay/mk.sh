#!/bin/bash
# usage: bash mk.sh <crate>  -- writes the minimal alire.toml + .gpr of one replay client crate (pin ../../pp_lib)
here="$(cd "$(dirname "$0")" && pwd)"; n="$1"
mkdir -p "$here/$n/src"
cat > "$here/$n/alire.toml" <<EOF
name = "$n"
version = "0.1.0"
description = "alr replay client"
licenses = "Apache-2.0"
executables = ["main"]
[[depends-on]]
gnat_native = "=16.1.0"
pp_lib = "*"
[[pins]]
pp_lib = { path = "../../pp_lib" }
EOF
cat > "$here/$n/$n.gpr" <<EOF
with "config/${n}_config.gpr";
project ${n^} is
   for Source_Dirs use ("src");
   for Object_Dir use "obj";
   for Exec_Dir use "bin";
   for Main use ("main.adb");
   package Compiler is for Default_Switches ("Ada") use ("-gnat2022", "-gnatwa"); end Compiler;
end ${n^};
EOF
