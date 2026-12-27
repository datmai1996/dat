"""Pack Procursus as a guest-only, indexed filesystem. Never run maintainer scripts on the host."""
import hashlib, os, plistlib, subprocess, sys
from pathlib import Path
src, target, deb = map(Path,sys.argv[1:])
db = src/'Library/dpkg'
status = (db/'status').read_text()
for pkg in ['apt','dpkg','coreutils','libzstd1']:
    record = next(s for s in status.split('\n\n') if s.startswith('Package: '+pkg+'\n'))
    print(pkg,next(line for line in record.splitlines() if line.startswith('Version:')))
for path in ['usr/bin/apt','usr/bin/apt-get','usr/bin/dpkg','usr/bin/dpkg-deb','usr/lib/libapt-pkg.6.0.dylib','etc/apt/sources.list.d/procursus.sources']:
    if not (src/path).is_file(): raise SystemExit('Missing '+path)
for d in ['var/lib/apt/lists/partial','var/cache/apt/archives/partial','var/log/apt','var/tmp','Library/dpkg/updates']:
    (src/d).mkdir(parents=True,exist_ok=True)
# Keep a copy of the original package for guest-side package registration.
cache=src/'var/cache/apt/archives/sileo.deb'
cache.write_bytes(deb.read_bytes())
index=[]
with (target/'GuestFS.bin').open('wb') as out:
    for p in sorted(src.rglob('*')):
        name=p.relative_to(src).as_posix()
        if p.is_symlink():
            link=os.readlink(p)
            if link.startswith('/var/jb/'):
                link=os.path.relpath(src/link[8:],p.parent)
            if link.startswith('/') or not Path(os.path.abspath(p.parent/link)).is_relative_to(src.absolute()): continue
            index.append(dict(path=name,link=link))
        elif p.is_dir(): index.append(dict(path=name,directory=True))
        elif p.is_file():
            data=p.read_bytes()
            index.append(dict(path=name,offset=out.tell(),size=len(data),mode=0o755 if p.stat().st_mode & 0o111 else 0o644))
            out.write(data)
(target/'GuestFS.plist').write_bytes(plistlib.dumps(index,fmt=plistlib.FMT_BINARY))
print(len(index),'guest entries')
