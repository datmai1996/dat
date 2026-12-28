# Samae Preview cho iPhone

Ứng dụng xem GIF mẫu và thử hiệu ứng nghiêng bằng cảm biến, thao tác kéo hoặc chế độ tự động. Dùng nguyên hai tệp Swift từ job GitHub Actions 52154801841, commit 78ce7ad9744bce3772fa5b49e19c7b8876b6edac. Giao diện, biểu tượng và GIF mẫu chạy cục bộ. Đây là bản Preview dành cho iPhone chạy iOS 26.0 trở lên.

## Tạo IPA chưa ký

Trên macOS với Xcode 27.2 và XcodeGen, chạy lệnh sau từ thư mục gốc của repo.

    bash scripts/package-preview-ipa.sh

Dùng tệp preview-output/Samae-Preview-78ce7ad-Unsigned.ipa để tự ký trước khi cài. Giữ nguyên bundle identifier com.hitori.samae.preview hoặc đổi cùng lúc trong công cụ ký nếu hồ sơ cấp phép yêu cầu. Bản Preview không dùng widget, App Group hay hồ sơ cấp phép nhúng sẵn.

Hai thành phần Swift của Samae được cấp phép GPL-3.0. Xem SamaePreview/LICENSE.
