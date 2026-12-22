#!/usr/bin/env bash
# Run once (macOS / Linux / Git Bash): generates the Android project files around the Dart code.
set -e
cd "$(dirname "$0")"

cp -r lib .lib_backup
cp pubspec.yaml pubspec.yaml.bak

flutter create . --project-name habit_buddy --org com.habitbuddy --platforms android

# make sure flutter create did not replace our code
rm -rf lib && cp -r .lib_backup lib && rm -rf .lib_backup
cp pubspec.yaml.bak pubspec.yaml && rm pubspec.yaml.bak
rm -f test/widget_test.dart

# Release APKs need the INTERNET permission to reach Supabase
M=android/app/src/main/AndroidManifest.xml
if ! grep -q "android.permission.INTERNET" "$M"; then
  sed -i.bak '0,/<manifest[^>]*>/s//&\n    <uses-permission android:name="android.permission.INTERNET"\/>/' "$M"
  rm -f "$M.bak"
fi

flutter pub get
echo ""
echo "Done. Now edit lib/config.dart, then run:  flutter run"
