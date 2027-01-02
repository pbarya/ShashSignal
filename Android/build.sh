#!/bin/bash
set -eu
cd "$(dirname "$0")"
SDK_TOOLS=${SHASHSIGNAL_ANDROID_TOOLS:?Set SHASHSIGNAL_ANDROID_TOOLS to the Android SDK build directory}
: "${SHASHSIGNAL_SIGNING_DIR:?Set SHASHSIGNAL_SIGNING_DIR to the local signing directory}"
T=$SDK_TOOLS/tools/android-14
J=$SDK_TOOLS/platform/android-34/android.jar
if [ "${1:-phone}" != phone ]; then
 echo "Usage: build.sh [phone]" >&2
 exit 2
fi
MANIFEST=phone/AndroidManifest.xml
SOURCES=(phone/Home.java src/RadioService.java src/Quality.java)
PLATFORM_LIBS=(--lib "$J")
CLASSPATH="$T/core-lambda-stubs.jar"
OUT=../Builds/ShashSignal-v0-Beta-Android.apk
mkdir -p ../Builds assets
D=$(mktemp -d "${TMPDIR:-/tmp}/shash-android-XXXXXXXX")
trap 'rm -rf "$D"' EXIT
mkdir "$D/classes" "$D/dex"
python3 catalog.py
"$T/aapt2" compile --dir res -o "$D/resources.zip"
"$T/aapt2" link -I "$J" --manifest "$MANIFEST" -A assets -o "$D/base.apk" "$D/resources.zip"
javac -source 8 -target 8 -encoding UTF-8 -bootclasspath "$J" -cp "$CLASSPATH" -d "$D/classes" "${SOURCES[@]}"
jar cf "$D/code.jar" -C "$D/classes" .
"$T/d8" --min-api 26 "${PLATFORM_LIBS[@]}" --release --output "$D/dex" "$D/code.jar"
(cd "$D/dex" && zip -q -0 ../base.apk classes.dex)
"$T/zipalign" -f 4 "$D/base.apk" "$D/aligned.apk"
K=$SHASHSIGNAL_SIGNING_DIR
umask 077
if [ ! -f "$K/drive.p12" ];then
 mkdir -p "$K"
 openssl rand -hex 32 > "$K/pass"
 keytool -genkeypair -keystore "$K/drive.p12" -storetype PKCS12 -alias drive -storepass:file "$K/pass" -keyalg RSA -keysize 3072 -validity 10000 -dname "CN=ShashSignal Drive"
fi
"$T/apksigner" sign --v4-signing-enabled false --ks "$K/drive.p12" --ks-pass file:"$K/pass" --out "$OUT" "$D/aligned.apk"
"$T/apksigner" verify --verbose "$OUT"
chmod 644 "$OUT"
"$T/zipalign" -c 4 "$OUT"
"$T/aapt" dump badging "$OUT" | head -20
