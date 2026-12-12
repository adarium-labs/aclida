@echo off
set "PATH=C:\aclida-ci\cache\toolchains\gnat_native_16.1.0_bbd69633\bin;%PATH%"
cd /d C:\aclida-ci\u3w-probe
gnatmake -q -gnat2022 mkname.adb || exit /b 1
mkname.exe || exit /b 1
powershell -NoProfile -Command "Get-ChildItem -LiteralPath globdir | ForEach-Object { $_.Name + ' :: ' + (($_.Name.ToCharArray() | ForEach-Object { [int]$_ }) -join ' ') }"
echo LIST_DONE
