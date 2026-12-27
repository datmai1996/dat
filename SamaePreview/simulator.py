import json, subprocess, sys

def devices(kind):
    return json.loads(subprocess.check_output(['xcrun','simctl','list',kind,'-j']))[kind]

major = sys.argv[1] if len(sys.argv) > 1 else "27"
runtimes = [r for r in devices('runtimes') if r['isAvailable'] and '.iOS-' in r['identifier'] and r['version'].split('.')[0] == major]
if not runtimes:
    sys.exit(f'iOS {major} runtime unavailable')
runtime = min(runtimes, key=lambda r: tuple(map(int, r['version'].split('.'))))
model = next(d for d in devices('devicetypes') if d['name'] == 'iPhone 16 Pro')
print(model['name'], runtime['name'], file=sys.stderr)
print(subprocess.check_output(['xcrun','simctl','create','SamaePreviewTests',model['identifier'],runtime['identifier']],text=True).strip())
