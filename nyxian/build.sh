#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
base=$PWD
[ "$(uname)" = Darwin ] || { echo "Cần macOS và Xcode."; exit 1; }
xcrun --sdk iphoneos --show-sdk-path
xcrun -sdk iphoneos metal --version
for t in dpkg-deb git python3 cmake ninja pkg-config; do command -v "$t"; done
work=$(mktemp -d "$base/work.XXXXXXXX")
cd "$work"
git clone https://github.com/gdufe-GMTech/nyxian-rom-builder.git builder
git -C builder checkout --detach 82d81ea9cf7871b7a338b3e17f98cc8fc5d72e9a
git clone --filter=blob:none https://github.com/emexlab/Nyxian.git host
git -C host checkout --detach 0d573db99dca
git -C host submodule update --init --recursive
R=$work/builder/NyxianROM
curl --fail --location --retry 3 -o sileo.deb https://github.com/Sileo/Sileo/releases/download/2.5.1/org.coolstar.sileo_2.5.1_iphoneos-arm64.deb
echo '8e3c90e5a7d32f4ca207a0ac30d3cfa8a13dca86a2b4e11cb3f9e5c68d7bc97a  sileo.deb' | shasum -a 256 -c -
curl -fsSL --retry 3 https://apt.procurs.us/bootstraps/1900/bootstrap-iphoneos-arm64.tar.zst -o boot.zst
echo '8354c3aa1ecdad8ebc47d9a76dfca6f830a2b757278068bd33b98bf1d638a9cb  boot.zst' | shasum -a 256 -c -
mkdir guest
zstd -dc boot.zst | tar -xf - -C guest
dpkg-deb -f sileo.deb Depends > dependencies.txt
dpkg-deb -x sileo.deb unpacked
python3 "$base/prepare.py" "$R" unpacked
python3 "$base/seed.py" guest/var/jb "$R/tools/Sileo.app" sileo.deb
make -C host/LLVM-On-iOS -j"$(sysctl -n hw.ncpu)"
libs=host/Frameworks/CoreCompiler/CoreCompilerSupportLibs
mkdir -p "$libs"
cp -R host/LLVM-On-iOS/CoreCompilerSupportLibs/. "$libs/"
cp -R host/LLVM-On-iOS/LLVM.xcframework "$libs/"
make -C host CHECK_DEPS=0
export NXROM_NAME=Nyxian-Sileo-Lab NXROM_IDENTIFIER=local.nyxian.sileolab
chmod +x "$R/tools/fetch_kexts.sh"
sh "$R/build.sh" "$work/host" --ipa
python3 "$base/check.py" "$R/Nyxian-baked.ipa" "$R/rom.zip"
cp "$R/Nyxian-baked.ipa" Nyxian-Sileo-Lab-unsigned.ipa
cp "$R/rom.zip" .
echo "Output: $work"
