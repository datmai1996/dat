# Kiểm thử xem trước Samae 55b9758 R2

Gói Swift độc lập chỉ biên dịch AnimatedImageView và MotionTiltManager. Các bảng tiếng Anh, tiếng Việt của ứng dụng và widget được kiểm tra riêng. Giữ giấy phép GPL-3.0 của Samae trong LICENSE. Nguồn gốc của hai thành phần là Mikasa-san/Samae, phiên bản 55b97587938ab93d108bb52458a44f98e407a459, có chỉnh sửa cho bản R2.

Khi nhánh samae-preview-55b9758 thay đổi thư mục này hoặc tệp workflow tương ứng, GitHub Actions kiểm tra các bảng chuỗi, chạy mô hình Python, biên dịch thư viện iOS và chạy XCTest trên trình mô phỏng iPhone 16 Pro với iOS 27. Nhật ký và kết quả nằm trong Samae-preview-reports. Workflow không tạo ứng dụng hay IPA.

Chạy trong thư mục này với Xcode 27 và môi trường mô phỏng iOS 27 đã cài đặt.

~~~bash
python3 validate.py
python3 model.py
xcodebuild -scheme SamaePreview -configuration Release -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
device=$(python3 simulator.py)
xcodebuild -scheme SamaePreview -destination "platform=iOS Simulator,id=$device" -parallel-testing-enabled NO test
~~~

Các kiểm thử tạo GIF trong bộ nhớ và dùng thông báo vòng đời giả lập. Mô hình Python kiểm tra số học độc lập. Cần máy thật để đo pin và tần số màn hình, đánh giá cảm biến, kiểm tra kéo nghiêng và cỡ chữ lớn. Không suy ra mức điện năng từ các báo cáo này.

Lượt kiểm tra tương thích riêng dùng iOS 26, phiên bản tối thiểu của dự án. Báo cáo Samae-preview-iOS26-reports chỉ áp dụng cho lượt đó.
