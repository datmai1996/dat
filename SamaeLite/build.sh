#!/bin/bash
set -euo pipefail
app=Payload/SamaeLite.app
mkdir -p "$app"
sdk=$(xcrun --sdk iphoneos --show-sdk-path)
xcrun --sdk iphoneos swiftc -sdk "$sdk" -target arm64-apple-ios17.0 -swift-version 5 -parse-as-library -Osize -whole-module-optimization -module-name SamaeLite Lite.swift -o "$app/SamaeLite"
cat > "$app/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>SamaeLite</string>
<key>CFBundleName</key><string>Samae Lite</string>
<key>CFBundleDisplayName</key><string>Samae Lite</string>
<key>CFBundleIdentifier</key><string>com.datmai.samaevilight</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
<key>CFBundleVersion</key><string>2</string>
<key>CFBundleShortVersionString</key><string>2.0</string>
<key>CFBundleDevelopmentRegion</key><string>vi</string>
<key>CFBundleLocalizations</key><array><string>vi</string></array>
<key>UIDeviceFamily</key><array><integer>1</integer></array>
<key>CFBundleSupportedPlatforms</key><array><string>iPhoneOS</string></array>
<key>LSRequiresIPhoneOS</key><true/>
<key>MinimumOSVersion</key><string>17.0</string>
<key>UILaunchScreen</key><dict/>
<key>UISupportedInterfaceOrientations</key><array><string>UIInterfaceOrientationPortrait</string></array>
<key>NSPhotoLibraryAddUsageDescription</key><string>Lưu ảnh nền khi bạn chọn lưu.</string>
<key>CFBundleIcons</key><dict><key>CFBundlePrimaryIcon</key><dict><key>CFBundleIconFiles</key><array><string>Icon60</string></array></dict></dict>
</dict></plist>
PLIST
python3 - <<'PY'
import struct,zlib,math
u=lambda i:struct.pack('>I',i)
def chunk(t,b):return u(len(b))+t+b+u(zlib.crc32(t+b))
for scale in (2,3):
 n=60*scale
 data=bytearray()
 for y in range(n):
  data.append(0)
  for x in range(n):
   a=x/n-.5;b=y/n-.5
   r=math.hypot(a,b)
   c=(6,17,26)
   if r<.32 and math.hypot(a-.12,b+.12)>.29:c=(98,237,197)
   if abs(a-.17)+abs(b+.15)*.7<.07:c=(240,255,255)
   data.extend(c)
 png=bytes.fromhex('89504e470d0a1a0a')+chunk(b'IHDR',u(n)*2+bytes([8,2,0,0,0]))+chunk(b'IDAT',zlib.compress(data))+chunk(b'IEND',b'')
 open(f'Payload/SamaeLite.app/Icon60@{scale}x.png','wb').write(png)
PY
test "$(plutil -extract CFBundleVersion raw "$app/Info.plist")" = 2
plutil -lint "$app/Info.plist"
file "$app/SamaeLite" | grep arm64
zip -qr Samae-VI-Lite.ipa Payload
unzip -t Samae-VI-Lite.ipa
