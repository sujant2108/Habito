@echo off
REM Run once on Windows: generates the Android project files around the Dart code.
cd /d "%~dp0"

xcopy lib .lib_backup\ /E /I /Y >nul
copy /Y pubspec.yaml pubspec.yaml.bak >nul

call flutter create . --project-name habit_buddy --org com.habitbuddy --platforms android

REM make sure flutter create did not replace our code
rmdir /S /Q lib
xcopy .lib_backup lib\ /E /I /Y >nul
rmdir /S /Q .lib_backup
copy /Y pubspec.yaml.bak pubspec.yaml >nul
del pubspec.yaml.bak
if exist test\widget_test.dart del test\widget_test.dart

REM Release APKs need the INTERNET permission to reach Supabase
powershell -NoProfile -ExecutionPolicy Bypass -File tool\patch_manifest.ps1

call flutter pub get
echo.
echo Done. Now edit lib\config.dart, then run:  flutter run
pause
