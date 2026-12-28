"""Validate the unsigned device bundle without executing it."""
import io
import plistlib
import struct
import sys
from pathlib import PurePosixPath
from zipfile import ZipFile


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def verify(path):
    root = 'Payload/SamaePreviewPhone.app/'
    with ZipFile(path) as package:
        names = package.namelist()
        require(len(names) == len(set(names)), 'Duplicate archive entry')
        require(all((n == 'Payload/' or n.startswith(root)) and chr(92) not in n
                    and '..' not in PurePosixPath(n).parts for n in names), 'Unexpected archive path')
        require(package.testzip() is None, 'Invalid ZIP data')
        plist = plistlib.loads(package.read(root + 'Info.plist'))
        exe = plist['CFBundleExecutable']
        require(exe == 'SamaePreviewPhone', 'Unexpected app executable')
        require(plist['CFBundleIdentifier'] == 'com.hitori.samae.preview', 'Unexpected bundle identifier')
        require(plist['CFBundlePackageType'] == 'APPL', 'Wrong bundle type')
        require(plist['MinimumOSVersion'] == '26.0', 'Wrong minimum iOS version')
        require(plist['CFBundleSupportedPlatforms'] == ['iPhoneOS'], 'Wrong target platform')
        require(root + 'Assets.car' in names, 'Missing compiled asset catalog')
        require(not any('embedded.mobileprovision' in n or '/_CodeSignature/' in n for n in names),
                'Unexpected embedded provisioning profile or signature directory')
        gif = package.read(root + 'sample.gif')
        require(gif[:6] in (b'GIF87a', b'GIF89a'), 'Missing GIF header')
        executable = package.getinfo(root + exe)
        require((executable.external_attr >> 16) & 0o111, 'Mach-O file has no executable permission')
        data = package.read(executable)
        header = struct.unpack_from('<8I', data)
        require(header[0] == 0xfeedfacf and header[1] == 0x0100000c and header[3] == 2,
                'Expected a thin arm64 Mach-O executable')
        commands_end = 32 + header[5]
        require(commands_end <= len(data), 'Truncated Mach-O load commands')
        commands = io.BytesIO(data[32:commands_end])
        platforms = []
        for _ in range(header[4]):
            cmd, size = struct.unpack('<II', commands.read(8))
            require(size >= 8 and commands.tell() + size - 8 <= header[5], 'Invalid Mach-O load command')
            payload = commands.read(size - 8)
            if cmd == 0x32:
                platforms.append(struct.unpack_from('<II', payload))
            # A linker ad hoc signature may exist. The user's signer replaces it.
        require(commands.tell() == header[5], 'Unexpected unparsed command bytes')
        require(platforms == [(2, 26 << 16)], 'Mach-O target must be iOS 26.0 for device')
        print('Verified iPhoneOS arm64, iOS 26.0+, bundle metadata, ZIP integrity and local resources')


if __name__ == '__main__':
    verify(sys.argv[1])
