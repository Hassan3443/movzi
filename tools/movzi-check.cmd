@echo off
setlocal EnableExtensions DisableDelayedExpansion
pushd "%~dp0.." || exit /b 1
set "ROOT=%CD%"
set "OUT=%TEMP%\movzi-report-%RANDOM%-%RANDOM%"
mkdir "%OUT%" || (popd & exit /b 1)
set "RESULT=0"
git rev-parse HEAD >"%OUT%\summary.txt" 2>&1
echo [1/4] TypeScript
pushd "%ROOT%\backend" || goto :broken
call node_modules\.bin\tsc.cmd --noEmit >"%OUT%\backend-analysis.txt" 2>&1
call :record backend-analysis %ERRORLEVEL%
echo [2/4] Backend tests
call npm.cmd test >"%OUT%\backend-tests.txt" 2>&1
call :record backend-tests %ERRORLEVEL%
popd
pushd "%ROOT%\apps\movzi_app" || goto :broken
echo [3/4] Flutter analysis
call flutter analyze >"%OUT%\flutter-analysis.txt" 2>&1
call :record flutter-analysis %ERRORLEVEL%
echo [4/4] All Flutter tests including golden comparisons
call flutter test --reporter expanded >"%OUT%\flutter-tests.txt" 2>&1
call :record flutter-tests %ERRORLEVEL%
popd
type "%OUT%\summary.txt"
set "ZIP=%ROOT%\movzi-results-%RANDOM%-%RANDOM%.zip"
powershell.exe -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop'; Compress-Archive -LiteralPath (Get-ChildItem -LiteralPath $env:OUT -File -Filter '*.txt').FullName -DestinationPath $env:ZIP"
if errorlevel 1 goto :broken
echo Saved "%ZIP%"
popd
exit /b %RESULT%

:record
>>"%OUT%\summary.txt" echo %1 exit=%2
if not "%2"=="0" set "RESULT=1"
exit /b 0

:broken
echo Could not finish. Available logs are in "%OUT%"
popd
exit /b 1
