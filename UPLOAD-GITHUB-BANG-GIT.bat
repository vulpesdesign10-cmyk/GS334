@echo off
chcp 65001 >nul
setlocal
where git >nul 2>nul
if errorlevel 1 (
  echo Chua co Git. Cai Git for Windows hoac dung GitHub Desktop.
  pause
  exit /b 1
)
echo.
set /p REPO=Dan URL repository GitHub moi vao day: 
if "%REPO%"=="" exit /b 1
if not exist .git git init
git branch -M main
git add -A
git commit -m "GS334 Print Hub iPhone ready build"
git remote remove origin >nul 2>nul
git remote add origin %REPO%
git push -u origin main --force
if errorlevel 1 (
  echo Push that bai. Hay dang nhap GitHub trong Git Credential Manager hoac dung GitHub Desktop.
) else (
  echo Da upload xong. Vao GitHub ^> Actions ^> Build GS334 Print Hub ^> Run workflow.
)
pause
