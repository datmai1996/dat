"""Vietnamese language support for HuaSideload v1.5.4. AGPL-3.0. Modified 2026-12-28.
Run with: python3 localize.py /path/to/clean/upstream
"""
from pathlib import Path
import json, re, runpy, sys, hashlib
root = Path(sys.argv[1]).resolve()
app = root/'HuaSideload'
data = json.loads(Path(__file__).with_name('vi.json').read_text(encoding='utf-8'))
assert len(data)==578
for src, dst in data.items():
    spec = r'%(?:\d+\$)?[-0-9]*[@dXx%]?'
    assert re.findall(spec,src)==re.findall(spec,dst),src
    assert (len(src)-len(src.rstrip()),len(src)-len(src.lstrip())) == (len(dst)-len(dst.rstrip()),len(dst)-len(dst.lstrip())),src
    assert dst.strip()
def read(path,sha):
    assert hashlib.sha256(path.read_bytes()).hexdigest()==sha, str(path)
    return path.read_text(encoding='utf-8')
def sub(s,old,new):
    assert s.count(old)==1, old
    return s.replace(old,new)
header='// Vietnamese edition, modified 2026-12-28. AGPL-3.0. See VI-NOTICE.txt.\n'
loc = app/'Localization.swift'
s=read(loc,'3b8289ca34cb9ff1342322490fe99629b215fcf241475cfd32184eaf8e411d3a')
s=sub(s,'case english = "en"', 'case vietnamese = "vi"\n    case english = "en"')
s=sub(s,'case .english: return "English"', 'case .vietnamese: return "Tiếng Việt"\n        case .english: return "English"')
s=sub(s,'case .english: return english.english','case .vietnamese: return english.translated(Translations.vietnamese)\n    case .english: return english.english')
s=sub(s,'        let phone = Locale.preferredLanguages.first ?? "en"\n        return allCases.first { phone.hasPrefix($0.rawValue) } ?? .english','        return .vietnamese')
s=s.replace('// The first launch follows the phone\'s language; English is the default for everything else.','// First launch uses Vietnamese. The language menu choice persists.')
s=s.replace('language (English,','language (Vietnamese, English,')
loc.write_text(header+s,encoding='utf-8')
tpath = app/'Translations.swift'
s=read(tpath,'1fdf5bc803d2d0666957e12fc32531bca618c1605902870325fcd8828e87fbbc')
checker=runpy.run_path(str(root/'tools/check-translations.py'))
assert set(checker['tables']()['spanish']) <= data.keys()
assert set(checker['english_texts']()) <= data.keys()
dynamic=set(re.findall(r'^ +\(\d+, "([^"]+)",', (app/'PhotoFaceSettingsView.swift').read_text(), re.M))
assert len(dynamic)==11 and dynamic <= data.keys(), dynamic-data.keys()
def literal(v):
    return json.dumps(v,ensure_ascii=False)
block='    static let vietnamese: [String: String] = [\n'+''.join('        '+literal(k)+': '+literal(v)+',\n' for k,v in data.items())+'    ]\n'
s=sub(s,'enum Translations {\n','enum Translations {\n'+block+'\n')
tpath.write_text(header+s,encoding='utf-8')
assert checker['tables']()['vietnamese']==data
project = root/'project.yml'
s=read(project,'556135996b16de1a6d1d145912804713876e82b260770e571bb085772922601e')
s=sub(s,'CFBundleDisplayName: HuaSideload','CFBundleDisplayName: HuaSideload VI')
s=sub(s,'Needed to connect to your Huawei watch over Bluetooth.', 'HuaSideload VI cần Bluetooth để tìm, ghép đôi và truyền dữ liệu đến đồng hồ Huawei của bạn.')
s=sub(s,'CFBundleVersion: "15"', 'CFBundleVersion: "16"')
project.write_text('# Vietnamese edition, modified 2026-12-28.\n'+s,encoding='utf-8')
tests = root/'Tests/HuaSideloadParsingTests/LocalizationTests.swift'
s=tests.read_text(encoding='utf-8')
s=sub(s,'[("spanish", Translations.spanish)', '[("vietnamese", Translations.vietnamese), ("spanish", Translations.spanish)')
s=sub(s,'    func testEnglishAndTurkishUnchanged()',r'''    func testVietnameseInterface() {
        UserDefaults.standard.removeObject(forKey: AppLanguage.storageKey)
        XCTAssertEqual(AppLanguage.current, .vietnamese)
        XCTAssertEqual(AppLanguage.current.title, "Tiếng Việt")
        XCTAssertEqual(Translations.vietnamese.count, 578)
        XCTAssertEqual(L("Watch", ""), "Đồng hồ")
        XCTAssertEqual(L("Pair", ""), "Ghép đôi")
        XCTAssertEqual(L("Install from Files (.hwt)…", ""), "Cài từ Tệp (.hwt)…")
        let n = 42
        XCTAssertEqual(L("installing \(n)%", ""), "đang cài 42%")
        XCTAssertEqual(String(format: L("Bad magic byte: 0x%02X (expected 0x5A)", ""), 18), "Byte nhận dạng sai: 0x12 (cần 0x5A)")
        XCTAssertEqual(L(LocalizedText(stringLiteral: "Time on top"), ""), "Giờ ở trên")
        XCTAssertEqual(AppLanguage.inEnglish { L("Watch", "") }, "Watch")
        use(.english)
        XCTAssertEqual(L("Watch", ""), "Watch")
        use(.vietnamese)
        XCTAssertEqual(L("Language", ""), "Ngôn ngữ")
    }

    func testEnglishAndTurkishUnchanged()''')
tests.write_text(header+s,encoding='utf-8')
(root/'VI-NOTICE.txt').write_text("""HuaSideload VI 1.5.4 (16) — bản tiếng Việt độc lập, 28/12/2026
Dựa trên HuaSideload v1.5.4 của burak4arslan và các cộng tác viên.
https://github.com/burak4arslan/huawei-watch-sideload-ios/tree/651619d0da3bbbecad23f5912e3e05f76793737d
GNU AGPL phiên bản 3. Xem LICENSE, README.md và thông tin ghi công gốc.
Đã thêm tiếng Việt làm ngôn ngữ ban đầu và giữ lựa chọn ngôn ngữ trong ứng dụng.
Đã dịch nội dung xin quyền Bluetooth và bổ sung kiểm thử tiếng Việt. Nhật ký chẩn đoán vẫn dùng tiếng Anh.
Thay đổi nằm trong Localization.swift, Translations.swift, project.yml và LocalizationTests.swift.
Tạo dự án bằng lệnh HUASIDELOAD_BUNDLE_ID=com.huasideload.vi ./generate.sh sau khi cài XcodeGen trên macOS.
""",encoding='utf-8')
print('Vietnamese strings:',len(data),'including all',len(dynamic),'photo options')
