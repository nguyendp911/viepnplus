# ViePN Plus • Lịch Việt
SwiftUI cho iPhone chạy iOS 17 trở lên. Dùng lịch âm Việt Nam UTC+7, lưu sự kiện và ảnh ngay trên máy. Không cần tài khoản trong ứng dụng.

## Giao diện 1.3

Ảnh chụp từ trình giả lập iPhone trong [lượt kiểm thử 51733901997](https://github.com/nguyendp911/viepnplus/actions/runs/51733901997).

| Hôm nay | Lịch | Sự kiện | Tiện ích | Cài đặt |
|---|---|---|---|---|
| ![Hôm nay](Preview/0.jpg) | ![Lịch](Preview/1.jpg) | ![Sự kiện](Preview/2.jpg) | ![Tiện ích](Preview/3.jpg) | ![Cài đặt](Preview/4.jpg) |

## Màn hình khóa

Mở **Cài đặt → Màn hình khóa** hoặc chạm biểu tượng ảnh trong Hôm nay. Vuốt hàng mẫu để chọn bố cục. Mỗi mẫu có thể kết hợp với Tràng An, Mù Cang Chải, Hội An hoặc tự đổi cảnh mỗi ngày. Đặt chiều rộng 65–100%, chiều cao 23–55%, vị trí và độ tối. Vị trí cao nhất phụ thuộc chiều cao khung. Đồng hồ chỉ hiện khi xem thử.

| Thiết lập | Lịch tháng | Lịch bloc | Đón Tết |
|---|---|---|---|
| ![Thiết lập](Preview/5.jpg) | ![Tháng](Preview/6.jpg) | ![Bloc](Preview/7.jpg) | ![Tết](Preview/8.jpg) |

| Con giáp | Vạn niên | Phong thủy | Lịch ngày |
|---|---|---|---|
| ![Con giáp](Preview/9.jpg) | ![Vạn niên](Preview/10.jpg) | ![Phong thủy](Preview/11.jpg) | ![Ngày](Preview/12.jpg) |

**Lưu hình nền vào Ảnh** xuất ngày đang xem. Trong Ảnh chọn Chia sẻ → Dùng làm hình nền. Phần lịch lớn là ảnh tĩnh. Để thay ảnh tự động, làm một lần trên iPhone theo các bước sau.

1. Chạm **Tự cập nhật**, sao chép tên **ViePN Lịch khóa**, mở trình tạo Phím tắt và đặt đúng tên vừa sao chép.
2. Thêm tác vụ **Tạo hình nền Lịch Việt** rồi **Đặt ảnh hình nền**. Chọn đầu ra của tác vụ đầu làm ảnh, chọn màn hình khóa dùng ảnh đã có, tắt xem trước nếu có và lưu.
3. Chạy thử khi iPhone mở khóa và kiểm tra màn hình đích. Tác vụ lấy ngày hiện tại ở Việt Nam và bố cục đã lưu. Mốc thời gian trong app chỉ xác nhận đã xuất ảnh.
4. Trong Phím tắt → Tự động hóa, chọn 00:01 hằng ngày hoặc Ứng dụng → Bị đóng rồi chọn ứng dụng. Chọn Chạy ngay lập tức và chọn **ViePN Lịch khóa**. Tạo hai tự động hóa riêng nếu muốn dùng cả hai cách.
5. Nếu lịch không đổi, xem hướng dẫn khắc phục trong **Tự cập nhật**. Sau khi đổi màn hình khóa, mở lại trình sửa để chọn đích mới.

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
