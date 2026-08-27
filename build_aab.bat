@echo off
set "JAVA_HOME=C:\Program Files\Android\Android Studio\jbr"
set "PATH=%JAVA_HOME%\bin;%PATH%"

echo === Step 1: Accept SDK Licenses ===
echo y| "C:\Users\ASUS\AppData\Local\Android\Sdk\cmdline-tools\latest\bin\sdkmanager.bat" --licenses >nul 2>&1
echo y| "C:\Users\ASUS\AppData\Local\Android\Sdk\cmdline-tools\latest\bin\sdkmanager.bat" --licenses >nul 2>&1
echo y| "C:\Users\ASUS\AppData\Local\Android\Sdk\cmdline-tools\latest\bin\sdkmanager.bat" --licenses >nul 2>&1

echo === Step 2: Build Flutter assets ===
call C:\flutter\flutter\bin\flutter.bat build apk --flavor prod -t lib/main_prod.dart --release >nul 2>&1

echo === Step 3: Build AAB via Gradle directly ===
call android\gradlew.bat -p android bundleProdRelease

echo.
echo === DONE! Check for AAB file: ===
dir /s /b build\app\outputs\bundle\*.aab 2>nul
echo.
pause
