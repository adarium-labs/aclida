@echo off
rem run-w4.bat - W4 check of the Windows ingress (lot U3w) on the native Windows host (tower pc-amd-wsl).
rem
rem Precondition: the tree under test is in %ROOT%\src (git archive of the commit; see the W4 runbook).
rem Scope: the tree, the sibling checkouts, the results, the probe work directory and the Alire settings
rem used by this run live under %ROOT% (C:\aclida-ci\u3w-w4). The shared Alire settings %ACI%\alr-settings
rem are only read: they are copied to %ROOT%\alr-settings and every alr command runs on that copy (-s).
rem The shared cache %ACI%\cache is read and reused. Nothing is installed; the only PATH change is local to
rem this script (setlocal); no registry value is written; CURL_* is not touched.
rem
rem Steps (each writes %RES%\<step>.log and %RES%\<step>.rc; %RES%\summary.txt lists them):
rem   settings, siblings, toolchain, build-common, test-common, build-cli, build-probe, build-launcher,
rem   launch-vectors, cmp-vectors, launch-no-color-set, cmp-no-color-set, launch-no-color-empty,
rem   cmp-no-color-empty, launch-fname-absent, cmp-fname-absent, launch-fname-utf8, cmp-fname-utf8,
rem   launch-env-block, cmp-env-block.
rem Exit status: 0 when every step returns 0, 1 otherwise, 2 when the setup cannot start.

setlocal EnableExtensions
set "ACI=C:\aclida-ci"
set "ROOT=%ACI%\u3w-w4"
set "SRC=%ROOT%\src"
set "RES=%ROOT%\results"
set "WORK=%ROOT%\work"
set "TOOLS=%SRC%\tools\ci\windows_w4"
set "PROBE=%SRC%\libs\common\tests\ingress_probe\bin\ingress_probe_main.exe"
set "ALR=%ACI%\bin\alr.exe"
if defined W4_ALR set "ALR=%W4_ALR%"
set "ALR_SRC=%ACI%\alr-settings"
set "ALR_SET=%ROOT%\alr-settings"
set "ALRS=-s "%ALR_SET%" -n"
set "GIT=C:\Program Files\Git\cmd\git.exe"
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
set "ALIRE_HOST_OS=windows"
set "FAILED=0"

if not exist "%SRC%\libs\common\aclida_common.gpr" (
  echo SETUP: the tree is missing: %SRC%
  exit /b 2
)
if not exist "%ALR%" (
  echo SETUP: alr not found: %ALR% ^(set W4_ALR^)
  exit /b 2
)
set "GNAT_BIN="
for /d %%D in ("%ACI%\cache\toolchains\gnat_native_16.1.0_*") do set "GNAT_BIN=%%~fD\bin"
if not defined GNAT_BIN (
  echo SETUP: no gnat_native 16.1.0 toolchain under %ACI%\cache\toolchains
  exit /b 2
)
set "PATH=%GNAT_BIN%;%PATH%"

if exist "%RES%" rd /s /q "%RES%"
mkdir "%RES%"
mkdir "%WORK%"
del /q "%RES%\summary.txt" 2>nul
rem private copy of the shared Alire settings (the source is only read); rebuilt at each run
if exist "%ALR_SET%" rd /s /q "%ALR_SET%"
if exist "%ALR_SRC%\" (
  xcopy "%ALR_SRC%" "%ALR_SET%\" /E /I /Q /Y > "%RES%\settings-copy.log" 2>&1
) else (
  mkdir "%ALR_SET%" > "%RES%\settings-copy.log" 2>&1
)
call :end settings-copy %errorlevel%

rem --- toolchain and siblings (the pins of tools\ci\siblings.txt, fetched into %ROOT%) ---
"%ALR%" %ALRS% settings --global --set dependencies.shared false > "%RES%\settings.log" 2>&1
call :end settings %errorlevel%

rem msys2 is never installed by alr (its installer is forbidden on the tower): the base archive is
rem extracted by hand under %ACI%\msys64 and declared here.
"%ALR%" %ALRS% settings --global --set msys2.do_not_install true > "%RES%\settings-msys2.log" 2>&1
call :end settings-msys2 %errorlevel%
"%ALR%" %ALRS% settings --global --set msys2.install_dir "%ACI%\msys64" >> "%RES%\settings-msys2.log" 2>&1
call :end settings-msys2-dir %errorlevel%

"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%TOOLS%\siblings_w4.ps1" -Root "%ROOT%" -Pins "%SRC%\tools\ci\siblings.txt" -Git "%GIT%" > "%RES%\siblings.log" 2>&1
call :end siblings %errorlevel%

"%ALR%" %ALRS% toolchain --select gnat_native=16.1.0 gprbuild > "%RES%\toolchain.log" 2>&1
call :end toolchain %errorlevel%

rem --- native builds and the AUnit suite of common (ingress tests included) ---
pushd "%SRC%\libs\common"
"%ALR%" %ALRS% build -- -j2 > "%RES%\build-common.log" 2>&1
set "RC=%errorlevel%"
popd
call :end build-common %RC%

pushd "%SRC%\libs\common\tests"
"%ALR%" %ALRS% build -- -j2 > "%RES%\build-common-tests.log" 2>&1
set "RC=%errorlevel%"
popd
call :end build-common-tests %RC%

"%SRC%\libs\common\tests\bin\aclida_common_tests.exe" > "%RES%\test-common.log" 2>&1
set "RC=%errorlevel%"
call :end test-common %RC%

pushd "%SRC%\libs\cli"
"%ALR%" %ALRS% build -- -j2 > "%RES%\build-cli.log" 2>&1
set "RC=%errorlevel%"
popd
call :end build-cli %RC%

rem --- the probe and its launcher ---
pushd "%SRC%\libs\common"
"%ALR%" %ALRS% exec -- gprbuild -P tests\ingress_probe\ingress_probe.gpr -j2 > "%RES%\build-probe.log" 2>&1
set "RC=%errorlevel%"
popd
call :end build-probe %RC%

"%GNAT_BIN%\gcc.exe" -municode -O2 -Wall -o "%RES%\launch_w4.exe" "%TOOLS%\launch_w4.c" -lkernel32 > "%RES%\build-launcher.log" 2>&1
set "RC=%errorlevel%"
call :end build-launcher %RC%

rem --- launches and comparisons (the expected files are in the repository) ---
"%RES%\launch_w4.exe" vectors "%PROBE%" "%WORK%" "%TOOLS%\vectors.txt" "%RES%\vectors.out" > "%RES%\launch-vectors.log" 2>&1
set "RC=%errorlevel%"
call :end launch-vectors %RC%
call :compare vectors

"%RES%\launch_w4.exe" no-color-set "%PROBE%" "%WORK%" - "%RES%\no-color-set.out" > "%RES%\launch-no-color-set.log" 2>&1
set "RC=%errorlevel%"
call :end launch-no-color-set %RC%
call :compare no-color-set

"%RES%\launch_w4.exe" no-color-empty "%PROBE%" "%WORK%" - "%RES%\no-color-empty.out" > "%RES%\launch-no-color-empty.log" 2>&1
set "RC=%errorlevel%"
call :end launch-no-color-empty %RC%
call :compare no-color-empty

"%RES%\launch_w4.exe" fname-absent "%PROBE%" "%WORK%" - "%RES%\fname-absent.out" > "%RES%\launch-fname-absent.log" 2>&1
set "RC=%errorlevel%"
call :end launch-fname-absent %RC%
call :compare fname-absent

"%RES%\launch_w4.exe" fname-utf8 "%PROBE%" "%WORK%" - "%RES%\fname-utf8.out" > "%RES%\launch-fname-utf8.log" 2>&1
set "RC=%errorlevel%"
call :end launch-fname-utf8 %RC%
call :compare fname-utf8

"%RES%\launch_w4.exe" env-block "%PROBE%" "%WORK%" - "%RES%\env-block.out" > "%RES%\launch-env-block.log" 2>&1
set "RC=%errorlevel%"
call :end launch-env-block %RC%
call :compare env-block

echo.
type "%RES%\summary.txt"
exit /b %FAILED%

rem ---------------------------------------------------------------------------
:compare
rem %1 = mode name: compares %RES%\<mode>.out (or vectors.out) with its expected file
set "OUT=%RES%\%~1.out"
if "%~1"=="vectors" set "OUT=%RES%\vectors.out"
"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%TOOLS%\compare_w4.ps1" -Actual "%OUT%" -Expected "%TOOLS%\expected\%~1.expected" > "%RES%\cmp-%~1.log" 2>&1
call :end cmp-%~1 %errorlevel%
goto :eof

:end
rem %1 = step name, %2 = return code
> "%RES%\%~1.rc" echo %~2
>> "%RES%\summary.txt" echo %~1 ^| %~2
if not "%~2"=="0" set "FAILED=1"
echo [%~1] rc=%~2
goto :eof
