# Dot-source this file before running Flutter or Gradle manually:
#   . .\scripts\dev-env.ps1
# Paths match the development machine documented in README.md.
$env:MA_PROXY_FLUTTER = 'D:\tools\flutter'
$env:JAVA_HOME = 'D:\tools\android-jdk21'
$env:ANDROID_HOME = 'D:\tools\android-sdk'
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
$env:GRADLE_USER_HOME = 'D:\tools\android-gradle-home'
$env:Path = "$env:JAVA_HOME\bin;$env:MA_PROXY_FLUTTER\bin;$env:ANDROID_HOME\platform-tools;$env:ANDROID_HOME\build-tools\36.0.0;$env:Path"
