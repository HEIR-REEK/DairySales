#!/usr/bin/env bash
# Run once after `flutter create --platforms=android .`
# Makes the generated Android project compatible with local_auth,
# flutter_secure_storage and the DairyTrack app name.
set -euo pipefail
cd "$(dirname "$0")/.."

# minSdk 23 (secure storage / biometrics)
for f in android/app/build.gradle android/app/build.gradle.kts; do
  [ -f "$f" ] && sed -i -E 's/minSdk(Version)?( =|) *flutter\.minSdkVersion/minSdk = 23/; s/minSdkVersion +flutter\.minSdkVersion/minSdkVersion 23/' "$f"
done

# local_auth requires FlutterFragmentActivity
KT=$(find android/app/src/main -name MainActivity.kt | head -1)
if [ -n "$KT" ]; then
  sed -i 's/import io.flutter.embedding.android.FlutterActivity/import io.flutter.embedding.android.FlutterFragmentActivity/; s/: FlutterActivity()/: FlutterFragmentActivity()/' "$KT"
fi

# Permission + app label
M=android/app/src/main/AndroidManifest.xml
grep -q USE_BIOMETRIC "$M" || sed -i 's#<application#<uses-permission android:name="android.permission.USE_BIOMETRIC"/>\n    <application#' "$M"
sed -i -E 's/android:label="[^"]*"/android:label="DairyTrack"/' "$M"
echo "Android project patched."
