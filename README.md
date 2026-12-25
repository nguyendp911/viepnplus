# ViePN Plus • Lịch Việt
SwiftUI cho iPhone chạy iOS 17 trở lên. Dùng lịch âm Việt Nam UTC+7, lưu sự kiện và ảnh ngay trên máy. Không cần tài khoản trong ứng dụng.

![Tràng An](Shared/Art.xcassets/TrangAn.imageset/TrangAn.png)

## Cài đặt
Mở [Actions](../../actions), chọn lần build thành công, tải artifact ViePNPlus. Giải nén và ký ViePNPlus.ipa bằng công cụ của bạn. Giữ extension khi ký để sử dụng widget. Nếu công cụ ký không hỗ trợ extension, dùng ViePNPlus-Core.ipa. Hai bản dùng cùng mã ứng dụng. Giữ nguyên tài khoản và bundle ID khi ký lại. Sao lưu trong Cài đặt trước khi gỡ.
Không đưa mật khẩu, chứng chỉ hay Apple ID vào GitHub.

## Build
Trên macOS có Xcode và XcodeGen, chạy bash build.sh. GitHub Actions thực hiện cùng quy trình. Bảng tháng âm và tiết khí được tạo bởi Tests/generate.py theo công thức xấp xỉ của Jean Meeus, Astronomical Algorithms, chương 25 và 49. Dùng UTC+7 nhất quán cả giai đoạn 1900–2100. Kết quả gần ranh giới nửa đêm có thể khác lịch công bố. Tra cứu dân gian chỉ mang tính tham khảo.

## Dữ liệu
Sự kiện và cấu hình trên thiết bị. Bản sao JSON bao gồm cả ghi chú và ảnh. Có thể lưu vào iCloud Drive bằng bảng chia sẻ. Widget tự tính lịch, không đọc dữ liệu riêng của app. Chép một sự kiện vào Apple Calendar là thao tác một chiều.
