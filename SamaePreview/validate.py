from pathlib import Path
import json, re, collections

root = Path(__file__).resolve().parent / 'Sources'
pattern = re.compile(r'("(?:[^"\\]|\\.)*")\s*=\s*("(?:[^"\\]|\\.)*");')
extra = {'Portrait Layer Background', 'Installed version',
         'This snapshot could not be rendered, but the original .atx file can still be downloaded.',
         'Some files or snapshots couldn’t be read or decoded.', 'Download PNG', 'Download .atx',
         'Download', 'Samae is developed and modified by Mikasa-san', '· Depth', '· Duo Dual', 'Duration'}

def read(file, duplicate_count=0):
    result = {}
    duplicates = collections.Counter()
    for line, text in enumerate(file.read_text('utf-8-sig').splitlines(), 1):
        if not text.strip() or text.startswith('//') or (text.startswith('/*') and text.endswith('*/')):
            continue
        match = pattern.fullmatch(text)
        assert match, (file, line)
        key, value = map(json.loads, match.groups())
        if key in result:
            assert result[key] == value, (file, key)
            duplicates[key] += 1
        assert value.strip() and value.count('“') == value.count('”'), (file, key)
        result[key] = value
    assert len(duplicates) == sum(duplicates.values()) == duplicate_count, file
    return result

def compare(folder, filename, count, additional=frozenset(), duplicates=0):
    en = read(root / folder / 'en.lproj' / filename, duplicates)
    vi = read(root / folder / 'vi.lproj' / filename)
    assert len(en) == count and vi.keys() == en.keys() | additional
    for key, value in vi.items():
        source = en.get(key, key)
        for regex in [r'%(?:\d+\$)?[0-9.]*[a-zA-Z@%]+|\$\{[^}]+\}|%', r'^\s+|\s+$|\n',
                      r'https?://[^\s)]+|[\w-]*\.(?:atx|tendies|ca|gif|jpeg|png|heic|jpg|plist|zip|db|mp4|mov|json|webp)\b']:
            assert re.findall(regex, source) == re.findall(regex, value), (key, value, regex)
    print(folder, filename, len(vi), 'Vietnamese keys verified')
    return vi

app = compare('Resources', 'Localizable.strings', 2973, extra, 21)
widget = compare('Widgets/Resources', 'Localizable.strings', 15)
assert all(app[k] == v for k, v in widget.items())
photos = compare('Resources', 'InfoPlist.strings', 2)
assert photos['NSPhotoLibraryAddUsageDescription'].startswith('Lưu ')
assert photos['NSPhotoLibraryUsageDescription'].startswith('Chọn ')
