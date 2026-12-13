#!/usr/bin/env bash
# Adds the Google Services Gradle plugin to the Android build template so
# Firebase (Analytics) reads google-services.json. Runs in CI right after the
# build template is unzipped. Without google-services.json it does nothing
# (Firebase then simply stays off in the game).
set -e
G=android/build/build.gradle
if [ ! -f google-services.json ]; then
  echo "[firebase] no google-services.json: analytics stays off"
  exit 0
fi
if grep -q "com.google.gms.google-services" "$G"; then
  exit 0
fi
tmp=$(mktemp)
cat > "$tmp" <<'GR'
buildscript {
    repositories {
        google()
        mavenCentral()
    }
    dependencies {
        classpath 'com.google.gms:google-services:4.4.2'
    }
}
GR
cat "$G" >> "$tmp"
echo "" >> "$tmp"
echo "apply plugin: 'com.google.gms.google-services'" >> "$tmp"
mv "$tmp" "$G"
cp google-services.json android/build/google-services.json
echo "[firebase] google-services plugin added to $G"
