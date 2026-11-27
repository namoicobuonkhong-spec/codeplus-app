#!/usr/bin/env python3
"""Chạy SAU `flutter create .` – sửa tên app, mã ứng dụng, quyền Internet, ký Android, khai báo iOS."""
import pathlib
import re
import sys

APP_NAME = "CodePlus Sách"
APP_ID = "vn.codeplus.sach"
root = pathlib.Path(__file__).resolve().parent.parent


def edit(path, fn):
    p = root / path
    if not p.exists():
        print("  (bỏ qua, không có)", path)
        return
    s = p.read_text(encoding="utf-8")
    n = fn(s)
    if n != s:
        p.write_text(n, encoding="utf-8")
        print("  sửa", path)


# ---------- Android ----------
def manifest(s):
    s = re.sub(r'android:label="[^"]*"', f'android:label="{APP_NAME}"', s, count=1)
    if "android.permission.INTERNET" not in s:
        s = s.replace("<application", '<uses-permission android:name="android.permission.INTERNET"/>\n    <application', 1)
    if "<queries>" in s and "android.intent.action.VIEW" not in s.split("<queries>")[1]:
        s = s.replace("<queries>", """<queries>
        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent>
        <intent><action android:name="android.intent.action.DIAL"/><data android:scheme="tel"/></intent>
        <intent><action android:name="android.intent.action.SENDTO"/><data android:scheme="mailto"/></intent>""", 1)
    return s


SIGN_KTS = '''    signingConfigs {
        create("release") {
            val ks = System.getenv("CM_KEYSTORE_PATH")
            if (ks != null) {
                storeFile = file(ks)
                storePassword = System.getenv("CM_KEYSTORE_PASSWORD")
                keyAlias = System.getenv("CM_KEY_ALIAS")
                keyPassword = System.getenv("CM_KEY_PASSWORD")
            }
        }
    }

    buildTypes {'''

SIGN_GROOVY = '''    signingConfigs {
        release {
            if (System.getenv("CM_KEYSTORE_PATH") != null) {
                storeFile file(System.getenv("CM_KEYSTORE_PATH"))
                storePassword System.getenv("CM_KEYSTORE_PASSWORD")
                keyAlias System.getenv("CM_KEY_ALIAS")
                keyPassword System.getenv("CM_KEY_PASSWORD")
            }
        }
    }

    buildTypes {'''


def gradle_kts(s):
    s = re.sub(r'applicationId\s*=\s*"[^"]*"', f'applicationId = "{APP_ID}"', s)
    if 'create("release")' not in s:
        s = s.replace("    buildTypes {", SIGN_KTS, 1)
    s = s.replace('signingConfig = signingConfigs.getByName("debug")',
                  'signingConfig = if (System.getenv("CM_KEYSTORE_PATH") != null) signingConfigs.getByName("release") else signingConfigs.getByName("debug")')
    return s


def gradle_groovy(s):
    s = re.sub(r'applicationId\s*=?\s*"[^"]*"', f'applicationId "{APP_ID}"', s)
    if "signingConfigs {" not in s:
        s = s.replace("    buildTypes {", SIGN_GROOVY, 1)
    s = s.replace("signingConfig = signingConfigs.debug", "signingConfig System.getenv('CM_KEYSTORE_PATH') ? signingConfigs.release : signingConfigs.debug")
    s = s.replace("signingConfig signingConfigs.debug", "signingConfig System.getenv('CM_KEYSTORE_PATH') ? signingConfigs.release : signingConfigs.debug")
    return s


print("Android:")
edit("android/app/src/main/AndroidManifest.xml", manifest)
edit("android/app/build.gradle.kts", gradle_kts)
edit("android/app/build.gradle", gradle_groovy)


# ---------- iOS ----------
def plist(s):
    s = re.sub(r"(<key>CFBundleDisplayName</key>\s*<string>)[^<]*(</string>)", rf"\g<1>{APP_NAME}\g<2>", s)
    if "ITSAppUsesNonExemptEncryption" not in s:
        s = s.replace("<dict>", "<dict>\n\t<key>ITSAppUsesNonExemptEncryption</key>\n\t<false/>", 1)
    if "LSApplicationQueriesSchemes" not in s:
        s = s.replace("<dict>", "<dict>\n\t<key>LSApplicationQueriesSchemes</key>\n\t<array><string>https</string><string>tel</string><string>mailto</string></array>", 1)
    return s


def pbx(s):
    return re.sub(r"PRODUCT_BUNDLE_IDENTIFIER = [A-Za-z0-9_.\-]+?(\.RunnerTests)?;",
                  lambda m: f"PRODUCT_BUNDLE_IDENTIFIER = {APP_ID}{m.group(1) or ''};", s)


print("iOS:")
edit("ios/Runner/Info.plist", plist)
edit("ios/Runner.xcodeproj/project.pbxproj", pbx)

# test mặc định của flutter create tham chiếu MyApp → xoá để không lỗi
t = root / "test" / "widget_test.dart"
if t.exists():
    t.unlink()
    print("  xoá test/widget_test.dart mặc định")
print("Xong.")
sys.exit(0)
