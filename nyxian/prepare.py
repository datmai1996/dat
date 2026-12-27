from pathlib import Path
import plistlib,sys,shutil
root,deb=map(Path,sys.argv[1:])
app,=deb.rglob('Sileo.app')
info=plistlib.loads((app/'Info.plist').read_bytes())
exe=info['CFBundleExecutable']
if Path(exe).name!=exe or not (app/exe).is_file() or 'sileo' not in info['CFBundleIdentifier'].lower():
    sys.exit('Unexpected Sileo bundle')
for p in app.rglob('*'):
    if p.is_symlink() and app.resolve() not in p.resolve().parents:
        sys.exit('External symlink: '+str(p))
def patch(path,old,new):
    s=path.read_text()
    if s.count(old)!=1: sys.exit('Unexpected builder version: '+str(path))
    path.write_text(s.replace(old,new))
shutil.copytree(app,root/'tools'/'Sileo.app')
marker='python3 tools/mkrom.py .stage'
patch(root/'Makefile',marker,'cp -R tools/Sileo.app .stage/Application/\n\t'+marker)
patch(root/'build.sh','--rom "$WORK/rom.zip"','--stage-guests --rom "$WORK/rom.zip"')
patch(root/'tools/bake_ipa.py','out.writestr(app_prefix + "Frameworks/" + relative, rom.read(name))',
      'import copy\n                        info = copy.copy(info)\n                        info.filename = app_prefix + "Frameworks/" + relative\n                        out.writestr(info, rom.read(name))')
slot=root/'overlay/rom/src/NXMainSlot.m'
entry='UIViewController *NXROMBootAndMakeRootViewController(void)'
patch(slot,entry,Path(__file__).with_name('Seed.m').read_text()+'\n'+entry)
mark='BOOL loadKexts ='
patch(slot,mark,'if (!NXInstallGuestPackages()) NSLog(@"Guest package setup incomplete");\n    '+mark)
patch(slot.parent/'NXROM/NXROMAppRegistry.m','@"PEEnvironment": @{},','@"PEEnvironment": @{@"PATH": @"/var/jb/usr/bin:/var/jb/bin:/usr/bin:/bin", @"LANG": @"C"},')
