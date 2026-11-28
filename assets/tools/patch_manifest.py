"""AndroidManifest.xml me AdMob App ID aur INTERNET permission add karta hai."""
import re
import sys

PATH = "android/app/src/main/AndroidManifest.xml"

# Test AdMob App ID. Asli ID AdMob se milne ke baad yahan badlo.
ADMOB_APP_ID = "ca-app-pub-3940256099942544~3347511713"

with open(PATH, encoding="utf-8") as f:
    xml = f.read()

if "com.google.android.gms.ads.APPLICATION_ID" in xml:
    print("Already patched")
    sys.exit(0)

if "android.permission.INTERNET" not in xml:
    xml = xml.replace(
        "<application",
        '<uses-permission android:name="android.permission.INTERNET"/>\n    <application',
        1,
    )

meta = (
    '<meta-data android:name="com.google.android.gms.ads.APPLICATION_ID" '
    f'android:value="{ADMOB_APP_ID}"/>\n        '
)
xml, n = re.subn(r"(<activity)", meta + r"\1", xml, count=1)
if n == 0:
    sys.exit("Manifest me <activity> nahi mila")

with open(PATH, "w", encoding="utf-8") as f:
    f.write(xml)
print("Manifest patched")
