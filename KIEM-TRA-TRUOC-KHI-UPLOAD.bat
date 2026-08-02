@echo off
setlocal
set FAIL=0
if not exist pubspec.yaml echo THIEU pubspec.yaml & set FAIL=1
if not exist lib\main.dart echo THIEU lib\main.dart & set FAIL=1
if not exist .github\workflows\build.yml echo THIEU .github\workflows\build.yml & set FAIL=1
if not exist scripts\patch_ios.sh echo THIEU scripts\patch_ios.sh & set FAIL=1
if "%FAIL%"=="1" (
  echo PROJECT CHUA DU FILE.
  pause
  exit /b 1
)
echo PROJECT DU FILE DE UPLOAD LEN GITHUB.
pause
