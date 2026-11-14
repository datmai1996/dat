import SwiftUI
import UIKit
import UniformTypeIdentifiers
import QuickLook

@main
struct VietFilesApp: App {
    var body: some Scene {
        WindowGroup {
            PortableWorkspaceView()
                .environment(\.locale, Locale(identifier: "vi"))
        }
    }
}
struct PortableWorkspaceView: View {
    @State private var files: [URL] = []
    @State private var previewURL: URL?
    @State private var searchText = ""
    @State private var importing = false
    @State private var composing = false
    @State private var cleaning = false
    @State private var note = ""
    @State private var message: String?

    private var workspace: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("PortableWorkspace", isDirectory: true)
    }

    var body: some View {
        TabView {
            NavigationStack {
                List {
                    Section {
                        Text("Bạn có thể quản lý các tệp tự nhập vào app. Chức năng sửa dữ liệu ứng dụng khác, Patch hệ thống và thay Dialer chưa được hỗ trợ trên bản iOS này.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    Section("Tệp của bạn") {
                        if files.isEmpty {
                            Text("Chưa có tệp. Nhấn dấu + để nhập từ ứng dụng Tệp.")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(visibleFiles, id: \.self) { file in
                            HStack {
                                Button { previewURL = file } label: {
                                    Label(file.lastPathComponent, systemImage: "doc")
                                        .lineLimit(2)
                                }
                                Spacer()
                                ShareLink(item: file) {
                                    Image(systemName: "square.and.arrow.up")
                                }
                                .accessibilityLabel("Xem hoặc chia sẻ \(file.lastPathComponent)")
                            }
                        }
                        .onDelete(perform: deleteFiles)
                    }
                }
                .navigationTitle("Tệp của tôi")
                .searchable(text: $searchText, prompt: "Tìm tên tệp")
                .quickLookPreview($previewURL)
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button("Ghi chú") {
                            note = ""
                            composing = true
                        }
                    }
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button { importing = true } label: {
                            Image(systemName: "plus")
                        }
                        .accessibilityLabel("Nhập tệp")
                    }
                }
                .refreshable { reload() }
            }
            .tabItem { Label("Tệp", systemImage: "folder") }

            NavigationStack {
                List {
                    Section("Thiết bị") {
                        LabeledContent("Dòng máy", value: UIDevice.current.model)
                        LabeledContent("iOS", value: UIDevice.current.systemVersion)
                        LabeledContent("Hệ điều hành", value: ProcessInfo.processInfo.operatingSystemVersionString)
                    }
                    Section("Khả năng hiện tại") {
                        Label("Quản lý tệp và ghi chú trong app", systemImage: "checkmark.circle")
                        Label("Không yêu cầu key kích hoạt", systemImage: "checkmark.circle")
                        Text("Chế độ giới hạn dùng các chức năng thông thường của iOS. Chưa kiểm thử trên thiết bị của bạn; không xác nhận hỗ trợ đầy đủ như bản 2.2.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    Section("Dọn dẹp") {
                        Button("Xóa tệp tạm của chế độ giới hạn", role: .destructive) {
                            cleaning = true
                        }
                        Text("Chỉ xóa thư mục tạm riêng của chế độ này. Tệp đã nhập và dữ liệu ứng dụng khác được giữ nguyên.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .navigationTitle("Thông tin")
            }
            .tabItem { Label("Thông tin", systemImage: "info.circle") }
        }
        .onAppear(perform: reload)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            do {
                let selected = try result.get()
                try FileManager.default.createDirectory(at: workspace, withIntermediateDirectories: true)
                var failures: [String] = []
                for source in selected {
                    let granted = source.startAccessingSecurityScopedResource()
                    defer { if granted { source.stopAccessingSecurityScopedResource() } }
                    do {
                        let destination = workspace.appendingPathComponent(UUID().uuidString + "-" + source.lastPathComponent)
                        try FileManager.default.copyItem(at: source, to: destination)
                    } catch {
                        failures.append("\(source.lastPathComponent): \(error.localizedDescription)")
                    }
                }
                if !failures.isEmpty { message = failures.joined(separator: "\n") }
                reload()
            } catch {
                message = error.localizedDescription
            }
        }
        .sheet(isPresented: $composing) {
            NavigationStack {
                TextEditor(text: $note)
                    .padding()
                    .navigationTitle("Ghi chú mới")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Hủy") { composing = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Lưu") { saveNote() }
                                .disabled(note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }
            }
        }
        .confirmationDialog("Xóa tệp tạm của chế độ giới hạn?", isPresented: $cleaning, titleVisibility: .visible) {
            Button("Xóa tệp tạm", role: .destructive) {
                let temporary = FileManager.default.temporaryDirectory
                    .appendingPathComponent("PortableWorkspace", isDirectory: true)
                do {
                    if FileManager.default.fileExists(atPath: temporary.path) {
                        try FileManager.default.removeItem(at: temporary)
                    }
                    message = "Đã dọn tệp tạm của chế độ giới hạn."
                } catch { message = error.localizedDescription }
            }
        }
        .alert("Thông báo", isPresented: Binding(
            get: { message != nil },
            set: { if !$0 { message = nil } }
        )) {
            Button("Đóng") { message = nil }
        } message: {
            Text(message ?? "")
        }
    }

    private var visibleFiles: [URL] {
        searchText.isEmpty ? files : files.filter {
            $0.lastPathComponent.localizedCaseInsensitiveContains(searchText)
        }
    }

    private func reload() {
        do {
            try FileManager.default.createDirectory(at: workspace, withIntermediateDirectories: true)
            files = try FileManager.default.contentsOfDirectory(at: workspace, includingPropertiesForKeys: nil)
                .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        } catch { message = error.localizedDescription }
    }

    private func saveNote() {
        do {
            try FileManager.default.createDirectory(at: workspace, withIntermediateDirectories: true)
            let destination = workspace.appendingPathComponent("Ghi-chu-\(UUID().uuidString).txt")
            try note.write(to: destination, atomically: true, encoding: .utf8)
            composing = false
            reload()
        } catch { message = error.localizedDescription }
    }

    private func deleteFiles(at offsets: IndexSet) {
        let selected = offsets.map { visibleFiles[$0] }
        for file in selected {
            do { try FileManager.default.removeItem(at: file) }
            catch { message = error.localizedDescription }
        }
        reload()
    }
}
