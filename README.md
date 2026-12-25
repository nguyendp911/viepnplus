# ViePN Plus • Lịch Việt
SwiftUI cho iPhone chạy iOS 17 trở lên. Dùng lịch âm Việt Nam UTC+7, lưu sự kiện và ảnh ngay trên máy. Không cần tài khoản trong ứng dụng.

## Giao diện 1.2

Ảnh chụp từ trình giả lập iPhone trong [lượt kiểm thử 51730226740](https://github.com/nguyendp911/viepnplus/actions/runs/51730226740).

| Hôm nay | Lịch | Sự kiện | Tiện ích | Cài đặt |
|---|---|---|---|---|
| ![Hôm nay](Preview/0.jpg) | ![Lịch](Preview/1.jpg) | ![Sự kiện](Preview/2.jpg) | ![Tiện ích](Preview/3.jpg) | ![Cài đặt](Preview/4.jpg) |

## Màn hình khóa

Mở **Cài đặt → Màn hình khóa** hoặc chạm biểu tượng ảnh phía trên mục Hôm nay. Chọn Tràng An, Mù Cang Chải hoặc Hội An, rồi chọn Chỉ tranh, Lịch tháng hoặc Lịch ngày. Dùng các thanh trượt đổi chiều rộng, chiều cao, vị trí và độ tối. Đồng hồ trong phần xem thử không được in lên ảnh.

| Thiết lập | Tràng An | Mù Cang Chải | Hội An |
|---|---|---|---|
| ![Thiết lập](Preview/5.jpg) | ![Tràng An](Preview/6.jpg) | ![Mù Cang Chải](Preview/7.jpg) | ![Hội An](Preview/8.jpg) |

Chạm **Lưu hình nền vào Ảnh** rồi vào Ảnh → Chia sẻ → Dùng làm hình nền. Ảnh tĩnh giữ nguyên ngày đã chọn. Để tự cập nhật, có thể tạo tự động hóa hằng ngày trong Phím tắt với tác vụ **Tạo hình nền Lịch Việt** rồi chuyển ảnh đầu ra sang tác vụ đặt hình nền của iOS. Tác vụ dùng ngày hiện tại và bố cục gần nhất.

Muốn có dữ liệu động dưới đồng hồ, nhấn giữ màn hình khóa → Tùy chỉnh và thêm hai widget chữ nhật **Lịch Việt** cùng **Tiết khí & ngày lễ**. Bản Core không có widget.

## Bộ tranh

Trong **Hôm nay**, chạm biểu tượng ảnh → Đổi tranh để chọn Tràng An, Hội An, Mù Cang Chải hoặc đổi tranh theo ngày. Chạm tên lịch để chuyển ngày. Vuốt ngang để xem ngày kế tiếp hoặc trước đó.

Trong **Sự kiện**, chọn một trong chín hình để tạo lời nhắc. Ngày giỗ mặc định lặp theo năm âm, sinh nhật theo năm dương. Chọn hình khác trong phần chỉnh sửa chỉ thay đổi hình đại diện.

[Hình sự kiện](Artwork/Occasions.png) · [Lễ âm lịch và lễ hội](Artwork/Festivals.png) · [Ngày kỷ niệm](Artwork/Solar.png) · [Con giáp](Artwork/Zodiac.png) · [Tra cứu](Artwork/Instruments.png) · [Xem ngày](Artwork/Fortune.png) · [Cá nhân hóa](Artwork/Studio.png)

Bộ hình sứ 3D được dựng sẵn. Cánh hoa trên trang Hôm nay được dựng theo thời gian thực bằng SceneKit. Có thể tắt trong Cài đặt → Hiệu ứng chuyển động.

## Cài đặt
Mở [Actions](../../actions), chọn lần build thành công, tải artifact ViePNPlus. Giải nén và ký ViePNPlus.ipa bằng công cụ của bạn. Giữ extension khi ký để sử dụng widget. Nếu công cụ ký không hỗ trợ extension, dùng ViePNPlus-Core.ipa. Hai bản dùng cùng mã ứng dụng. Giữ nguyên tài khoản và bundle ID khi ký lại. Sao lưu trong Cài đặt trước khi gỡ.
Không đưa mật khẩu, chứng chỉ hay Apple ID vào GitHub.

## Build
Trên macOS có Xcode và XcodeGen, chạy bash build.sh. GitHub Actions thực hiện cùng quy trình. Bảng tháng âm và tiết khí được tạo bởi Tests/generate.py theo công thức xấp xỉ của Jean Meeus, Astronomical Algorithms, chương 25 và 49. Dùng UTC+7 nhất quán cả giai đoạn 1900–2100. Kết quả gần ranh giới nửa đêm có thể khác lịch công bố. Tra cứu dân gian chỉ mang tính tham khảo.

## Dữ liệu
Sự kiện và cấu hình trên thiết bị. Bản sao JSON bao gồm cả ghi chú và ảnh. Có thể lưu vào iCloud Drive bằng bảng chia sẻ. Widget tự tính lịch, không đọc dữ liệu riêng của app. Chép một sự kiện vào Apple Calendar là thao tác một chiều.
