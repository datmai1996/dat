import SwiftUI
import PhotosUI
import ImageIO
import UniformTypeIdentifiers

@main
struct Lite: App {
    var body: some Scene {
        WindowGroup { Studio().preferredColorScheme(.dark) }
    }
}

struct Palette {
    let name: String
    let shades: [Color]
}
let themes = [
    Palette(name: "Đêm xanh", shades: [.black, Color(red:0.03, green:0.16, blue:0.21), .black]),
    Palette(name: "Tím khói", shades: [.black, Color(red:0.21, green:0.12, blue:0.32), .black]),
    Palette(name: "Hoàng hôn", shades: [.black, Color(red:0.37, green:0.14, blue:0.11), .black]),
    Palette(name: "Đen tuyền", shades: [.black,.black]),
    Palette(name:"Rừng đêm",shades:[.black,Color(red:0.01,green:0.22,blue:0.15),.black]),
    Palette(name:"Biển sâu",shades:[.black,Color.indigo,.black])
]

struct Paper: View {
    let index: Int
    let image: UIImage?
    var dim: Double = 0.28
    var zoom: Double = 1
    var body: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(colors:themes[index].shades, startPoint:.topLeading, endPoint:.bottomTrailing)
                if let image {
                    Image(uiImage:image).resizable().scaledToFill().scaleEffect(zoom)
                        .frame(width:geo.size.width,height:geo.size.height)
                    Color.black.opacity(dim)
                }
            }.frame(width:geo.size.width,height:geo.size.height).clipped()
        }
    }
}

func thumbnail(_ data: Data, limit: Int) -> Data? {
    guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache:false] as CFDictionary),
          let cg = CGImageSourceCreateThumbnailAtIndex(source,0,[
            kCGImageSourceCreateThumbnailFromImageAlways:true,
            kCGImageSourceCreateThumbnailWithTransform:true,
            kCGImageSourceThumbnailMaxPixelSize:limit
          ] as CFDictionary) else { return nil }
    return UIImage(cgImage:cg).jpegData(compressionQuality:0.95)
}


let symbols = ["phone.fill","message.fill","camera.fill","music.note","map.fill","heart.fill","cloud.fill","clock.fill","leaf.fill","star.fill","bolt.fill","moon.fill","safari.fill","envelope.fill","book.fill","gamecontroller.fill"]
let labels = ["Điện thoại","Tin nhắn","Máy ảnh","Nhạc","Bản đồ","Yêu thích","Mây","Đồng hồ","Lá","Sao","Tia chớp","Trăng","Trình duyệt","Thư","Sách","Trò chơi"]
let inks: [Color] = [.mint,.white,.yellow,.pink,.cyan,.orange]
let colors = ["Bạc hà","Trắng","Vàng","Hồng","Xanh","Cam"]

struct Design: Codable, Equatable {
    var base = 0
    var tint = 0
    var symbol = 0
    var initials = ""
    var dim = 0.28
    var zoom = 1.0
    var carrier = "5G"
    var battery = 85
    var badge = true
    var lock = false
    var status = true
    var caption = ""
    var valid: Bool {
        themes.indices.contains(base) && inks.indices.contains(tint) &&
        symbols.indices.contains(symbol) && initials.count <= 3 &&
        (0...0.9).contains(dim) && (1...2).contains(zoom) &&
        carrier.count <= 12 && (0...100).contains(battery) && caption.count <= 36
    }
}
struct Snapshot: Codable {
    let design: Design
    let photo: Data?
}
struct Tile: View {
    let d: Design
    var body: some View {
        GeometryReader { g in
            ZStack {
                Color(white:0.09)
                if d.initials.isEmpty {
                    Image(systemName:symbols[d.symbol]).resizable().scaledToFit().padding(g.size.width*0.23)
                } else {
                    Text(d.initials).bold().font(.system(size:g.size.width*0.48)).lineLimit(1).minimumScaleFactor(0.3).padding(g.size.width*0.08)
                }
            }.foregroundStyle(inks[d.tint])
        }
    }
}

struct MockScreen: View {
    let d: Design
    let image: UIImage?
    var body: some View {
        ZStack {
            Paper(index:d.base,image:image,dim:d.dim,zoom:d.zoom)
            VStack(spacing:16) {
                if d.status {
                    HStack {
                        Text(d.carrier).lineLimit(1)
                        Spacer()
                        Image(systemName:"wifi")
                        Text("\(d.battery)%")
                        Image(systemName:"battery.\(min(4,(d.battery+12)/25)*25)")
                    }.font(.caption2.bold())
                }
                Text("09:41").font(.system(size:44,weight:.medium,design:.rounded))
                Spacer()
                if d.lock {
                    Image(systemName:"lock.fill").foregroundStyle(inks[d.tint])
                    Text(d.caption).multilineTextAlignment(.center).font(.footnote)
                } else {
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:4),spacing:12) {
                        ForEach(0..<8,id:\.self) { i in
                            Group {
                                if i == 0 { Tile(d:d) }
                                else {
                                    Image(systemName:symbols[i]).foregroundStyle(inks[d.tint])
                                        .frame(width:38,height:38).background(Color(white:0.09))
                                }
                            }.frame(width:38,height:38).clipShape(RoundedRectangle(cornerRadius:10))
                            .overlay(alignment:.topTrailing) {
                                if i == 1 && d.badge {
                                    Text("3").font(.caption2.bold()).padding(4).background(.red,in:Circle()).offset(x:5,y:-6)
                                }
                            }
                        }
                    }
                }
                Capsule().frame(width:68,height:4)
            }.padding(16).foregroundStyle(.white)
        }.frame(width:220,height:478).clipShape(RoundedRectangle(cornerRadius:30))
        .overlay(RoundedRectangle(cornerRadius:30).stroke(.gray))
    }
}

func folder() throws -> URL {
    let dir = URL.documentsDirectory.appendingPathComponent("ChuDe",isDirectory:true)
    try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
    return dir
}
func loadSnapshot(_ url: URL) throws -> Snapshot {
    let granted = url.startAccessingSecurityScopedResource()
    defer { if granted { url.stopAccessingSecurityScopedResource() } }
    let handle = try FileHandle(forReadingFrom:url)
    defer { try? handle.close() }
    guard let bytes = try handle.read(upToCount:16_000_001), bytes.count <= 16_000_000 else { throw CocoaError(.fileReadCorruptFile) }
    let item = try JSONDecoder().decode(Snapshot.self,from:bytes)
    guard item.design.valid else { throw CocoaError(.fileReadCorruptFile) }
    if let data = item.photo {
        guard let source = CGImageSourceCreateWithData(data as CFData,nil),
              CGImageSourceGetCount(source)==1,
              let meta = CGImageSourceCopyPropertiesAtIndex(source,0,nil) as? [String:Any],
              let w = meta[kCGImagePropertyPixelWidth as String] as? Int,
              let h = meta[kCGImagePropertyPixelHeight as String] as? Int,
              (1...4096).contains(w), (1...4096).contains(h),
              let clean = thumbnail(data,limit:3000) else { throw CocoaError(.fileReadCorruptFile) }
        return Snapshot(design:item.design,photo:clean)
    }
    return item
}

struct Studio: View {
    @State private var d = Design()
    @State private var picked: PhotosPickerItem?
    @State private var picture: UIImage?
    @State private var photo: Data?
    @State private var saved: [URL] = []
    @State private var name = ""
    @State private var importing = false
    @State private var selected = 0
    @State private var output: URL?
    @State private var icon: URL?
    @State private var busy = false
    @State private var note: String?
    @State private var removal: URL?
    @State private var clear = false
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    @Environment(\.scenePhase) private var phase

    var body: some View {
        TabView(selection:$selected) {
            NavigationStack { wallpaper.navigationTitle("Hình nền") }
                .tabItem { Label("Hình nền",systemImage:"photo") }.tag(0)
            NavigationStack { icons.navigationTitle("Biểu tượng") }
                .tabItem { Label("Biểu tượng",systemImage:"square.grid.2x2") }.tag(1)
            NavigationStack { preview.navigationTitle("Xem thử") }
                .tabItem { Label("Xem thử",systemImage:"iphone") }.tag(2)
            NavigationStack { library.navigationTitle("Kho chủ đề") }
                .tabItem { Label("Kho",systemImage:"tray.full") }.tag(3)
            NavigationStack { preferences.navigationTitle("Cài đặt") }
                .tabItem { Label("Cài đặt",systemImage:"gearshape") }.tag(4)
        }.tint(.mint).disabled(busy)
        .overlay { if busy { ProgressView("Đang xử lý…").padding().background(.regularMaterial,in:RoundedRectangle(cornerRadius:16)) } }
        .onAppear { refresh() }
        .onChange(of:phase) { _, value in
            if value == .active { lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled }
        }
        .onChange(of:d) { old,new in
            if old.dim != new.dim || old.zoom != new.zoom || old.base != new.base { output=nil }
            if old.symbol != new.symbol || old.tint != new.tint || old.initials != new.initials { icon=nil }
        }
        .alert("Samae Lite",isPresented:Binding(get:{note != nil},set:{if !$0 {note=nil}})) {
            Button("Đóng") { note=nil }
        } message: { Text(note ?? "") }
        .fileImporter(isPresented:$importing,allowedContentTypes:[.json]) { result in
            if case let .success(url) = result { restore(url) }
        }
        .onChange(of:picked) { _,item in
            guard let item else { return }
            busy=true
            Task {
                defer { busy=false; picked=nil }
                let limit=min(3000,Int(UIScreen.main.nativeBounds.height))
                guard let data=try? await item.loadTransferable(type:Data.self),
                      let small=await Task.detached(priority:.userInitiated,operation:{ thumbnail(data,limit:limit) }).value,
                      let img=UIImage(data:small) else { note="Không đọc được ảnh. Hãy chọn ảnh khác."; return }
                picture=img; photo=small; output=nil; d.zoom=1
            }
        }
    }

    var wallpaper: some View {
        Form {
            Section {
                MockScreen(d:d,image:picture).frame(maxWidth:.infinity)
                Picker("Kiểu xem",selection:$d.lock) {
                    Text("Màn hình chính").tag(false)
                    Text("Màn hình khóa").tag(true)
                }.pickerStyle(.segmented)
            } footer: { Text("Chỉ ảnh nền được xuất. Đồng hồ và các biểu tượng dùng để xem thử.") }
            Section {
                LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:3)) {
                    ForEach(themes.indices,id:\.self) { i in
                        Button {
                            picture=nil; photo=nil; d.base=i; output=nil
                        } label: {
                            VStack {
                                Paper(index:i,image:nil).frame(height:50).clipShape(RoundedRectangle(cornerRadius:12))
                                    .overlay(RoundedRectangle(cornerRadius:12).stroke(picture == nil && i == d.base ? Color.mint : Color.gray,lineWidth:2))
                                Text(themes[i].name).font(.caption).foregroundStyle(.white)
                            }
                        }.buttonStyle(.plain)
                    }
                }
                PhotosPicker(selection:$picked,matching:.images) { Label("Chọn ảnh cá nhân",systemImage:"photo.badge.plus") }
                if picture != nil {
                    Text("Giảm sáng · \(Int(d.dim*100))%")
                    Slider(value:$d.dim,in:0...0.9,step:0.05)
                    Text("Thu phóng · \(Int(d.zoom*100))%")
                    Slider(value:$d.zoom,in:1...2,step:0.05)
                }
                if let output { ShareLink(item:output) { Label("Lưu hoặc chia sẻ hình nền",systemImage:"square.and.arrow.up") } }
                else { Button("Tạo ảnh nền JPG") { render(false) } }
            } header: { Text("Nền tĩnh") } footer: { Text("Lưu ảnh rồi mở Cài đặt của iPhone → Hình nền → Thêm hình nền mới → Ảnh.") }
        }
    }

    var icons: some View {
        Form {
            Section {
                Tile(d:d).frame(width:128,height:128).clipShape(RoundedRectangle(cornerRadius:29)).frame(maxWidth:.infinity)
                TextField("Chữ riêng (tối đa 3 ký tự)",text:$d.initials)
                    .onChange(of:d.initials) { _,s in d.initials=String(s.prefix(3)) }
                Picker("Màu chủ đạo",selection:$d.tint) {
                    ForEach(inks.indices,id:\.self) { i in Text(colors[i]).tag(i) }
                }
                LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:4),spacing:12) {
                    ForEach(symbols.indices,id:\.self) { i in
                        Button { d.symbol=i; d.initials="" } label: {
                            Image(systemName:symbols[i]).font(.title2).frame(width:48,height:48)
                                .foregroundStyle(inks[d.tint]).background(Color.black,in:RoundedRectangle(cornerRadius:12))
                                .overlay(RoundedRectangle(cornerRadius:12).stroke(i == d.symbol && d.initials.isEmpty ? Color.mint : Color.clear))
                        }.buttonStyle(.plain).accessibilityLabel(labels[i])
                    }
                }
                if let icon { ShareLink(item:icon) { Label("Lưu hoặc chia sẻ biểu tượng",systemImage:"square.and.arrow.up") } }
                else { Button("Tạo PNG 1024 × 1024") { render(true) } }
            } footer: { Text("Ảnh PNG là hình vuông. iPhone tự bo góc khi thêm vào màn hình chính.") }
            Section("Dùng với Phím tắt") {
                Text("1. Lưu biểu tượng vào Ảnh.\n2. Mở Phím tắt, bấm +, chọn tác vụ Mở ứng dụng và chọn ứng dụng cần mở.\n3. Chọn Thêm vào Màn hình chính, chạm biểu tượng và chọn ảnh vừa lưu.")
            }
        }
    }

    var preview: some View {
        Form {
            Section {
                MockScreen(d:d,image:picture).frame(maxWidth:.infinity)
            } footer: { Text("Các tùy chọn dưới đây chỉ thay đổi bản xem thử trong Samae Lite.") }
            Section("Bố cục") {
                Toggle("Màn hình khóa",isOn:$d.lock)
                if d.lock {
                    TextField("Chú thích màn hình khóa",text:$d.caption)
                        .onChange(of:d.caption) { _,s in d.caption=String(s.prefix(36)) }
                } else { Toggle("Huy hiệu thông báo",isOn:$d.badge) }
                Toggle("Thanh trạng thái",isOn:$d.status)
                if d.status {
                    TextField("Tên nhà mạng",text:$d.carrier)
                        .onChange(of:d.carrier) { _,s in d.carrier=String(s.prefix(12)) }
                    Stepper("Pin mẫu · \(d.battery)%",value:$d.battery,in:0...100,step:5)
                }
                Button("Chụp bản xem thử") { renderPreview() }
                if let screenshot { ShareLink(item:screenshot) { Text("Chia sẻ ảnh chụp gần nhất") } }
            }
        }
    }
    @State private var screenshot: URL?

    var library: some View {
        Form {
            Section {
                TextField("Tên chủ đề",text:$name)
                Button("Lưu chủ đề hiện tại") { save() }
                Button("Nhập bản sao lưu JSON") { importing=true }
            } header: { Text("Lưu trên máy") } footer: { Text("Mỗi bản sao lưu gồm thiết lập xem thử, biểu tượng và ảnh nền cá nhân nếu có. Chỉ chia sẻ khi bạn muốn gửi cả ảnh.") }
            Section("Chủ đề đã lưu · \(saved.count)") {
                if saved.isEmpty { Text("Chưa có chủ đề nào.").foregroundStyle(.secondary) }
                ForEach(saved,id:\.self) { url in
                    VStack(alignment:.leading,spacing:10) {
                        Text(url.deletingPathExtension().lastPathComponent).font(.headline)
                        HStack {
                            Button("Mở") { restore(url) }
                            Spacer()
                            ShareLink(item:url) { Text("Chia sẻ") }
                            Spacer()
                            Button("Xóa",role:.destructive) { removal=url }
                        }.buttonStyle(.borderless)
                    }
                }
            }
        }.confirmationDialog("Xóa chủ đề này khỏi máy?",isPresented:Binding(get:{ removal != nil },set:{if !$0 { removal=nil }}),presenting:removal) { url in
            Button("Xóa chủ đề",role:.destructive) {
                do { try FileManager.default.removeItem(at:url); refresh() }
                catch { note="Không xóa được chủ đề." }
            }
            Button("Hủy",role:.cancel) {}
        }
    }

    var preferences: some View {
        Form {
            Section("Tiết kiệm pin") {
                Label("Chỉ dùng hình nền tĩnh",systemImage:"leaf.fill")
                Text("Chế độ nguồn điện thấp của iPhone khi mở ứng dụng: " + (lowPower ? "Bật" : "Tắt"))
                Text("Không tự làm mới, không chạy đồng hồ trực tiếp, không đồng bộ qua máy chủ. Ảnh được thu nhỏ khi nhập và chỉ xuất khi bạn yêu cầu.")
                Button("Dùng nền đen tuyền") {
                    picture=nil; photo=nil; output=nil; d.base=3; selected=0
                }
            }
            Section {
                Button("Xóa ảnh xuất tạm",role:.destructive) { clear=true }
                Button("Đặt lại bản đang sửa",role:.destructive) {
                    d=Design(); picture=nil; photo=nil; output=nil; icon=nil; screenshot=nil; name=""
                }
            } header: { Text("Dữ liệu") } footer: { Text("Không ảnh hưởng tới chủ đề đã lưu hoặc ảnh trong thư viện Ảnh.") }
            Section("Samae Lite · 2.0") {
                Text("Bản tiếng Việt độc lập. Không chỉnh tệp hệ thống, thay đổi độ phân giải, sửa thẻ Ví hay can thiệp vào mật mã iPhone.")
            }
        }.confirmationDialog("Xóa các ảnh xuất tạm của Samae Lite?",isPresented:$clear) {
            Button("Xóa ảnh tạm",role:.destructive) {
                do {
                    let dir=FileManager.default.temporaryDirectory
                    for file in ["Hinh-nen.jpg","Bieu-tuong.png","Xem-thu.png","Samae-Lite.jpg"] {
                        let url=dir.appendingPathComponent(file)
                        if FileManager.default.fileExists(atPath:url.path) { try FileManager.default.removeItem(at:url) }
                    }
                    output=nil; icon=nil; screenshot=nil; note="Đã xóa ảnh tạm."
                } catch { note="Không thể xóa hết ảnh tạm." }
            }
            Button("Hủy",role:.cancel) {}
        }
    }

    func refresh() {
        do {
            saved=try FileManager.default.contentsOfDirectory(at:folder(),includingPropertiesForKeys:nil)
                .filter { $0.pathExtension=="json" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        } catch { note="Không đọc được kho chủ đề." }
    }

    func save() {
        let title=name.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !title.isEmpty,title.count<=48,!title.hasPrefix("."),!title.contains("/"),!title.contains(":") else {
            note="Đặt tên từ 1 đến 48 ký tự, không bắt đầu bằng dấu chấm và không chứa / hoặc :."; return
        }
        guard d.valid else { note="Kiểm tra lại các thiết lập."; return }
        let item=Snapshot(design:d,photo:photo)
        busy=true
        Task {
            defer { busy=false }
            do {
                try await Task.detached(priority:.utility) {
                    let url=try folder().appendingPathComponent(title+".json")
                    let bytes=try JSONEncoder().encode(item)
                    guard bytes.count<=16_000_000 else { throw CocoaError(.fileWriteOutOfSpace) }
                    try bytes.write(to:url,options:.withoutOverwriting)
                }.value
                name=""; refresh(); note="Đã lưu chủ đề."
            } catch { note="Không lưu được. Kiểm tra dung lượng hoặc chọn tên chưa dùng." }
        }
    }

    func restore(_ url: URL) {
        busy=true
        Task {
            defer { busy=false }
            do {
                let item=try await Task.detached(priority:.userInitiated) { try loadSnapshot(url) }.value
                d=item.design; photo=item.photo; picture=item.photo.flatMap { UIImage(data:$0) }
                output=nil; icon=nil; screenshot=nil; selected=0
            } catch { note="Không thể mở. Hãy dùng bản sao lưu JSON của Samae Lite 2.0, tối đa 16 MB." }
        }
    }

    @MainActor func render(_ isIcon: Bool) {
        if isIcon {
            let r=ImageRenderer(content:Tile(d:d).frame(width:1024,height:1024))
            r.scale=1
            icon=write(r.uiImage?.pngData(),"Bieu-tuong.png")
        } else {
            let size=UIScreen.main.nativeBounds.size
            let r=ImageRenderer(content:Paper(index:d.base,image:picture,dim:d.dim,zoom:d.zoom).frame(width:size.width,height:size.height))
            r.scale=1
            output=write(r.uiImage?.jpegData(compressionQuality:0.95),"Hinh-nen.jpg")
        }
    }
    @MainActor func renderPreview() {
        let r=ImageRenderer(content:MockScreen(d:d,image:picture).environment(\.colorScheme,.dark))
        r.scale=3
        screenshot=write(r.uiImage?.pngData(),"Xem-thu.png")
    }
    func write(_ data: Data?,_ filename: String) -> URL? {
        guard let data else { note="Không thể tạo ảnh."; return nil }
        let url=FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        do { try data.write(to:url,options:.atomic); return url }
        catch { note="Không ghi được ảnh. Kiểm tra dung lượng trống."; return nil }
    }
}
