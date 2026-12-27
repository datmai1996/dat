import sys,zipfile,plistlib
from pathlib import Path
with zipfile.ZipFile(sys.argv[1]) as ipa,zipfile.ZipFile(sys.argv[2]) as rom:
    if ipa.testzip() or rom.testzip(): sys.exit('Bad CRC')
    slot,=[p for p in ipa.namelist() if p.endswith('.app/Frameworks/SuperSlot.dylib')]
    prefix=slot[:-len('Frameworks/SuperSlot.dylib')]
    if ipa.read(slot)!=rom.read('ROM/main') or ipa.read(prefix+'BakedROM.zip')!=Path(sys.argv[2]).read_bytes():
        sys.exit('Wrong ROM')
    if not any(n.startswith(prefix+'PlugIns/') and '.appex/' in n for n in ipa.namelist()):
        sys.exit('Missing extension')
    app='Application/Sileo.app/'
    info=plistlib.loads(rom.read('ROM/'+app+'Info.plist'))
    for item in ['Info.plist',info['CFBundleExecutable']]:
        f=app+item
        if not rom.read('ROM/'+f) or ipa.read(prefix+'Frameworks/'+f)!=rom.read('ROM/'+f):
            sys.exit('Missing or inconsistent Sileo bundle')
    print('Package layout OK. Runtime, dependencies and signing untested.')
with zipfile.ZipFile(sys.argv[1]) as ipa:
    folder=prefix+'Frameworks/'+app
    idx={x['path']:x for x in plistlib.loads(ipa.read(folder+'GuestFS.plist'))}
    payload=ipa.read(folder+'GuestFS.bin')
    for f in ['usr/bin/apt','usr/bin/apt-get','usr/bin/dpkg','usr/bin/dpkg-deb','Library/dpkg/status','etc/apt/sources.list.d/procursus.sources']:
        e=idx[f]
        if not e['size'] or e['offset']+e['size']>len(payload): sys.exit('Broken entry: '+f)
    if idx['var/lib/dpkg'].get('link','').startswith('/'): sys.exit('Non-relative dpkg link')
