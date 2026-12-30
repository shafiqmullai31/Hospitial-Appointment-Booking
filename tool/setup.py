#!/usr/bin/env python3
"""Run once from the project root: generates android/ios/web folders and applies
the Android settings required by flutter_local_notifications."""
import pathlib
import re
import shutil
import subprocess

root = pathlib.Path(__file__).resolve().parent.parent


def run(*cmd):
    subprocess.run([shutil.which(cmd[0]) or cmd[0], *cmd[1:]], cwd=root, check=True)


run("flutter", "create", "--project-name", "hospital_app", "--org", "com.example",
    "--platforms", "android,ios,web", ".")
(root / "test" / "widget_test.dart").unlink(missing_ok=True)  # template counter test

gradle = root / "android" / "app" / "build.gradle.kts"
text = gradle.read_text()
if "isCoreLibraryDesugaringEnabled" not in text:
    text = text.replace("compileOptions {", "compileOptions {\n        isCoreLibraryDesugaringEnabled = true", 1)
    text += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
    gradle.write_text(text)

manifest = root / "android" / "app" / "src" / "main" / "AndroidManifest.xml"
text = manifest.read_text()
if "ScheduledNotificationReceiver" not in text:
    pkg = "com.dexterous.flutterlocalnotifications"
    permissions = "".join(
        f'    <uses-permission android:name="android.permission.{p}"/>\n'
        for p in ("INTERNET", "POST_NOTIFICATIONS", "RECEIVE_BOOT_COMPLETED"))
    receivers = f'''    <receiver android:exported="false" android:name="{pkg}.ScheduledNotificationReceiver" />
        <receiver android:exported="false" android:name="{pkg}.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
            </intent-filter>
        </receiver>
    </application>'''
    text = re.sub(r"(\s*)<application", "\n" + permissions + r"\1<application", text, count=1)
    manifest.write_text(text.replace("</application>", receivers, 1))

debug = root / "android" / "app" / "src" / "debug" / "AndroidManifest.xml"
text = debug.read_text()
if "usesCleartextTraffic" not in text:  # local emulators use plain HTTP
    debug.write_text(text.replace("</manifest>", '    <application android:usesCleartextTraffic="true"/>\n</manifest>'))

run("flutter", "pub", "get")
print("Setup complete.")
