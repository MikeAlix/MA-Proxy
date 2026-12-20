@echo off
setlocal EnableExtensions
set "HERE=%~dp0"
set "APK="
if not "%~1"=="" (
  set "APK=%~1"
) else (
  for %%F in ("%HERE%MA-Proxy-android-*-arm64.apk") do set "APK=%%~fF"
)
if not defined APK (
  echo MA Proxy arm64 APK not found next to this script.
  exit /b 1
)
set "ADB="
where adb >nul 2>nul && set "ADB=adb"
if not defined ADB if defined ANDROID_HOME if exist "%ANDROID_HOME%\platform-tools\adb.exe" set "ADB=%ANDROID_HOME%\platform-tools\adb.exe"
if not defined ADB if exist "D:\tools\android-sdk\platform-tools\adb.exe" set "ADB=D:\tools\android-sdk\platform-tools\adb.exe"
if not defined ADB (
  echo adb not found. Install Android platform-tools or enable USB debugging and add adb to PATH.
  exit /b 1
)
echo Installing "%APK%" ...
"%ADB%" install -r "%APK%"
if errorlevel 1 (
  echo Installation failed. Check the USB connection, USB debugging and the phone's install prompt.
  exit /b 1
)
echo Installed.
