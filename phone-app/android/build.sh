# builds and signs private/thalia.apk with the Android SDK alone (no gradle)
# "build.sh public" makes out/Thalia.apk to share: without the address of your box, it finds one on the home network
set -e; cd "$(dirname "$0")"; V="$PWD/../../private"; . "$V/box.env"; [ -f "$V/keystore.pass" ] || { mkdir -p "$V"; head -c 18 /dev/urandom | base64 | tr -d "/+=\n" > "$V/keystore.pass"; }; PW=$(cat "$V/keystore.pass"); APK="$V/thalia.apk"; [ "${1:-}" != public ] || { BOX=; mkdir -p ../../out; APK="$PWD/../../out/Thalia.apk"; }; S="$LOCALAPPDATA/Android/Sdk"; T="$S/build-tools/35.0.1"; J="$S/platforms/android-34/android.jar"; B="/c/Program Files/Android/Android Studio/jbr/bin"; export JAVA_HOME="C:/Program Files/Android/Android Studio/jbr"
rm -rf out; mkdir -p out/classes; "$T/aapt2" compile --dir res -o out/res.zip; "$T/aapt2" link -o out/base.apk -I "$J" --manifest AndroidManifest.xml out/res.zip
mkdir -p out/src; sed "s/@BOX@/$BOX/" src/box/tv/phone/Main.java > out/src/Main.java   # the box address stays out of the repo
"$B/javac" -Xlint:-options -Xlint:-deprecation --release 11 -classpath "$J" -d out/classes out/src/Main.java
"$B/java" -cp "$T/lib/d8.jar" com.android.tools.r8.D8 --release --min-api 26 --lib "$J" --output out out/classes/box/tv/phone/*.class
cp out/base.apk out/u.apk; (cd out; "$B/jar" uf u.apk classes.dex); "$T/zipalign" -f 4 out/u.apk out/a.apk
[ -f "$V/tvbox.keystore" ] || "$B/keytool" -genkeypair -keystore "$V/tvbox.keystore" -storepass "$PW" -keypass "$PW" -alias tv -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=TV Box" 2>/dev/null
"$B/java" -jar "$T/lib/apksigner.jar" sign --ks "$V/tvbox.keystore" --ks-pass "pass:$PW" --out "$APK" out/a.apk; "$B/java" -jar "$T/lib/apksigner.jar" verify "$APK" && ls -l "$APK"; rm -rf out "$APK.idsig"
