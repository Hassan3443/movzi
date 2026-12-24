@echo off
setlocal EnableExtensions DisableDelayedExpansion
pushd "%~dp0.." || exit /b 1
set "ROOT=%CD%"
set "OUT=%TEMP%\movzi-report-%RANDOM%-%RANDOM%"
mkdir "%OUT%" || (popd & exit /b 1)
set "RESULT=0"
git rev-parse HEAD >"%OUT%\summary.txt" 2>&1
echo [1/5] TypeScript
pushd "%ROOT%\backend" || goto :broken
call node_modules\.bin\tsc.cmd --noEmit >"%OUT%\backend-analysis.txt" 2>&1
call :record backend-analysis %ERRORLEVEL%
echo [2/5] Backend build
call npm.cmd run build >"%OUT%\backend-build.txt" 2>&1
call :record backend-build %ERRORLEVEL%
echo [3/5] Backend tests
call npm.cmd test >"%OUT%\backend-tests.txt" 2>&1
call :record backend-tests %ERRORLEVEL%
popd
pushd "%ROOT%\apps\movzi_app" || goto :broken
echo [4/5] Flutter analysis
call flutter analyze --no-fatal-infos >"%OUT%\flutter-analysis.txt" 2>&1
call :record flutter-analysis %ERRORLEVEL%
set "MOVZI_GOLDEN_CANDIDATES="
call flutter test --reporter expanded test\fleet_controls_test.dart >"%OUT%\fleet-controls.txt" 2>&1
call :record fleet-controls %ERRORLEVEL%
dir /s /b /a-d "test\goldens\*.png" >nul 2>&1
if errorlevel 1 goto :capture
echo [5/5] Flutter tests and strict golden comparisons
call flutter test --reporter expanded >"%OUT%\flutter-tests.txt" 2>&1
call :record flutter-tests %ERRORLEVEL%
goto :collect

:capture
echo [5/5] Flutter tests and candidate rendering - no approved reference images
set "MOVZI_GOLDEN_CANDIDATES=%OUT%\review"
mkdir "%MOVZI_GOLDEN_CANDIDATES%" || goto :broken
call flutter test --reporter expanded --update-goldens >"%OUT%\flutter-tests.txt" 2>&1
call :record flutter-tests-and-render %ERRORLEVEL%
dir /s /b /a-d "%MOVZI_GOLDEN_CANDIDATES%\goldens\*.png" >"%OUT%\candidates.txt" 2>nul
if errorlevel 1 call :record candidate-output 1
if not exist "%MOVZI_GOLDEN_CANDIDATES%\goldens\auth\06b_login_ar_text200_filled.png" call :record missing-large-phone 1
for %%F in (fleet_booking_tricycle fleet_booking_dabbaba fleet_driver_tricycle fleet_driver_dabbaba) do (
  if not exist "%MOVZI_GOLDEN_CANDIDATES%\goldens\screens\%%F.png" call :record missing-%%F 1
)
>>"%OUT%\summary.txt" echo golden-comparison=PENDING - review candidates before approving references
echo Candidate folder "%MOVZI_GOLDEN_CANDIDATES%\goldens"
if "%RESULT%"=="0" set "RESULT=2"

:collect
popd
findstr /C:"would not hit test" "%OUT%\flutter-tests.txt" >"%OUT%\missed-gestures.txt"
if errorlevel 2 goto :broken
if errorlevel 1 (
  >>"%OUT%\summary.txt" echo gesture-check=OK
) else (
  >>"%OUT%\summary.txt" echo gesture-check=REVIEW - see missed-gestures.txt and flutter-tests.txt
  if "%RESULT%"=="0" set "RESULT=2"
)
type "%OUT%\summary.txt"
set "ZIP=%ROOT%\movzi-results-%RANDOM%-%RANDOM%.zip"
powershell.exe -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop'; Compress-Archive -LiteralPath (Get-ChildItem -LiteralPath $env:OUT).FullName -DestinationPath $env:ZIP"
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
