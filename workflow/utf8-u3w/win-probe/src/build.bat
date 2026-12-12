@echo off
set "PATH=C:\aclida-ci\cache\toolchains\gnat_native_16.1.0_bbd69633\bin;%PATH%"
cd /d C:\aclida-ci\u3w-probe
gnat --version
gnatmake -q -gnat2022 ada_probe.adb || exit /b 1
gcc -municode -o c_probe.exe c_probe.c -lshell32 || exit /b 1
gcc -o launch.exe launch.c -lkernel32 || exit /b 1
if not exist globdir mkdir globdir
type nul > globdir\1.txt
type nul > globdir\2.txt
echo BUILD_OK
