import SwiftUI
import PhotosUI
import ImageIO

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
    Palette(name: "Đen tuyền", shades: [.black,.black])
]

struct Paper: View {
    let index: Int
    let image: UIImage?
    var body: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(colors:themes[index].shades, startPoint:.topLeading, endPoint:.bottomTrailing)
                if let image {
                    Image(uiImage:image).resizable().scaledToFill()
                        .frame(width:geo.size.width,height:geo.size.height)
                    Color.black.opacity(0.28)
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

struct Studio: View {
    @AppStorage("palette") var index = 0
    @AppStorage("mono") var mono = true
    @State private var picked: PhotosPickerItem?
    @State private var picture: UIImage?
    @State private var file: URL?
    @State private var error = false
    @State private var loading = false
    let icons = ["phone.fill","message.fill","camera.fill","music.note","map.fill","heart.fill","cloud.fill","clock.fill"]
    var body: some View {
        ScrollView {
            VStack(alignment:.leading, spacing:18) {
                Label("SAMAE  /  LITE",systemImage:"leaf.fill").font(.caption.bold()).foregroundStyle(.mint)
                Text("Màn hình chính").font(.largeTitle.bold())
                ZStack {
                    Paper(index:index,image:picture)
                    VStack(spacing:16) {
                        Capsule().frame(width:65,height:16).foregroundStyle(.black)
                        Text("09:41").font(.system(size:44,weight:.medium,design:.rounded))
                        Spacer()
                        LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:4),spacing:14) {
                            ForEach(icons.indices,id:\.self) { i in
                                Image(systemName:icons[i]).frame(width:38,height:38)
                                    .background(mono ? Color(white:0.16) : [Color.green,.blue,.orange,.pink][i%4],in:RoundedRectangle(cornerRadius:11))
                            }
                        }
                        Capsule().frame(width:70,height:4)
                    }.padding(12)
                }.frame(width:232,height:504).clipShape(RoundedRectangle(cornerRadius:32))
                .overlay(RoundedRectangle(cornerRadius:32).stroke(.white.opacity(0.26)))
                .frame(maxWidth:.infinity)
                Text(picture == nil ? themes[index].name : "Ảnh của bạn").font(.headline)
                HStack(spacing:12) {
                    ForEach(themes.indices,id:\.self) { i in
                        Button {
                            picked=nil; picture=nil; index=i; file=nil
                        } label: {
                            Paper(index:i,image:nil).frame(height:54).clipShape(RoundedRectangle(cornerRadius:14))
                                .overlay(RoundedRectangle(cornerRadius:14).stroke(picture == nil && i == index ? Color.mint : Color.gray,lineWidth:2))
                        }.accessibilityLabel(themes[i].name)
                    }
                }.disabled(loading)
                PhotosPicker(selection:$picked, matching:.images) {
                    Label(loading ? "Đang xử lý…" : "Chọn ảnh nền", systemImage:"photo")
                }.disabled(loading)
                Toggle("Biểu tượng đơn sắc",isOn:$mono)
                Text("Đồng hồ và biểu tượng chỉ để xem trước. Ảnh xuất ra chỉ gồm nền tĩnh.").font(.footnote).foregroundStyle(.secondary)
                if let file {
                    ShareLink(item:file) { Label("Chia sẻ hoặc lưu ảnh",systemImage:"square.and.arrow.up").frame(maxWidth:.infinity) }.buttonStyle(.borderedProminent)
                } else {
                    Button(action:render) { Label("Tạo hình nền",systemImage:"arrow.down.to.line").frame(maxWidth:.infinity) }.buttonStyle(.borderedProminent).disabled(loading)
                }
                Text("Sau khi lưu ảnh, vào Cài đặt → Hình nền → Thêm hình nền mới → Ảnh.").font(.footnote).foregroundStyle(.secondary)
            }.padding(22)
        }.background(Color.black).tint(.mint)
        .alert("Không thể xử lý ảnh. Hãy thử lại.",isPresented:$error) { Button("Đóng") {} }
        .task(id:picked) {
            guard let item = picked else { return }
            loading=true
            defer { loading=false }
            do {
                guard let data = try await item.loadTransferable(type:Data.self) else { error=true; return }
                let limit = Int(UIScreen.main.nativeBounds.height)
                let small = await Task.detached(priority:.userInitiated) { thumbnail(data,limit:limit) }.value
                guard !Task.isCancelled else { return }
                guard let small, let img=UIImage(data:small) else { error=true; return }
                picture=img; file=nil
            } catch { if !Task.isCancelled { self.error=true } }
        }
    }

    @MainActor func render() {
        let size = UIScreen.main.nativeBounds.size
        let renderer = ImageRenderer(content:Paper(index:index,image:picture).frame(width:size.width,height:size.height))
        renderer.scale=1
        let url=FileManager.default.temporaryDirectory.appendingPathComponent("Samae-Lite.jpg")
        do {
            guard let bytes=renderer.uiImage?.jpegData(compressionQuality:0.96) else { error=true; return }
            try bytes.write(to:url,options:.atomic)
            file=url
        } catch { self.error=true }
    }
}
