@echo off
rem clean-w4.bat - removes the W4 tree, the sibling checkouts, the results and the probe work directory:
rem C:\aclida-ci\u3w-w4 and nothing else. The shared Alire sandbox (C:\aclida-ci\alr-settings, cache) is not touched.
setlocal EnableExtensions
set "ROOT=C:\aclida-ci\u3w-w4"
if not exist "%ROOT%\" (
  echo NOTHING-TO-CLEAN %ROOT%
  exit /b 0
)
rd /s /q "%ROOT%"
if exist "%ROOT%\" (
  echo CLEAN-FAILED %ROOT%
  exit /b 1
)
echo CLEANED %ROOT%
exit /b 0
