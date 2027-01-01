# ViePN Plus • Lịch Việt
SwiftUI cho iPhone chạy iOS 17 trở lên. Dùng lịch âm Việt Nam UTC+7, lưu sự kiện và ảnh ngay trên máy. Không cần tài khoản trong ứng dụng.

## ViePN Plus 2.0

- **Giao diện Sứ ngà**: thẻ và nút là khối sứ nổi có cạnh dày, bấm vào thì lún xuống; ô nhập và thanh chọn lõm vào trang. Danh sách và biểu mẫu dùng `SlabList`, `SlabForm`: mỗi dòng là một thẻ nổi. Mọi khối vẽ tĩnh, không tốn pin khi đứng yên. Màu và khối nằm trong `App/Porcelain.swift`, có cả chế độ tối.
- **Thanh dưới** dùng hình 3D, mục đang mở to hơn. Chạm lại mục đang mở để về trang đầu của mục đó. Thanh tự ẩn khi gõ chữ và trong Ngôi nhà ký ức.
- **Khám phá** xếp công cụ thành bốn nhóm, có ô tìm nhận cả chữ không dấu.
- **Hôm nay** đi từ tờ lịch, bốn lối tắt, việc trong ngày, trời và trăng (thời tiết Open-Meteo của thành phố đã chọn), ngày sắp tới, giờ tốt đến câu mỗi ngày. Vuốt ngang tờ lịch để chuyển ngày, vuốt dải tuần để chuyển tuần. Album, Ngôi nhà ký ức, Premium và Widget Studio mở từ **Khám phá**. Độ nghiêng là tùy chọn trong Cá nhân. Pha trăng là ước tính từ số ngày của tháng âm, không dùng cho quan sát thiên văn chính xác.
- **Hỏi ViePN** trả lời các dạng câu có sẵn ngay trên máy. Thử “Tháng này tôi rảnh ngày nào?” hoặc “Nhắc tôi đóng tiền điện ngày 15 hằng tháng lúc 8 giờ”. Xem lại nội dung trước khi lưu.
- **Khu vườn** đếm số lần hoàn thành còn lưu trong lịch. **Nhật ký** lưu ảnh và tâm trạng riêng trên iPhone. Nhớ lưu trước khi chuyển ngày.
- **Lịch** tìm ngày theo tiêu chí, so sánh ba ngày, xem mức bận theo năm và ước tính kỳ nghỉ. Mỗi lịch chưa có thời lượng được tính 30 phút. Giờ trống chỉ đối chiếu sự kiện trong ViePN.
- **Kế hoạch** quản lý việc lặp, thông báo, các lần hoàn thành (chạm vòng tròn để đánh dấu, nhấn giữ một việc để xóa) và đếm ngược trực tiếp trong tám giờ trước lịch hẹn. Không tự tải lịch cá nhân lên máy chủ.
- **Khám phá → Dấu Việt** có bản đồ tuyển chọn, câu chuyện ngắn luân phiên, tiết khí, món ăn và phong tục. Vị trí và mốc hội dùng để tham khảo.
- **Cá nhân → Gia phả** tạo nhánh theo cha hoặc mẹ. Nhấn vào ngày sinh hoặc giỗ để tạo lịch nhắc riêng. Xuất và gộp tệp gia phả qua Tệp. Để cùng chỉnh sửa sự kiện, mở Gia đình và kết nối một lịch Apple đã chia sẻ.
- **Khám phá → Chuyện ông bà kể** gợi mỗi tuần một câu hỏi cho từng người trong gia phả, ghi âm câu trả lời và ghép thành sách nói theo chương. Sách phát tiếp khi khóa máy, có thể gửi thành một tệp. Bản ghi chỉ nằm trên máy và đi cùng Sao lưu toàn bộ.
- **ViePN Premium → Màn hình khóa** có bốn phần. Widget **Khóa Premium** có mười bốn mẫu: việc kế tiếp, tập trung 25 phút, tiết khí, giờ hợp tuổi, hướng xuất hành, ngày nhớ kế tiếp, uống nước, thói quen, mặt trời, tiến độ năm, giờ hai nơi, bên nhau, tiếng Hàn và lời nhắn. **Hẹn giờ** đếm ngược trên màn hình khóa và Dynamic Island, có nút tạm dừng, thêm 5 phút và dừng. **Uống nước và thói quen** đếm chung với widget khi app và widget được ký cùng App Group. **Hình nền** có thêm bố cục Năm trong chấm, Lời hay, Ngày nhớ, tự đổi bố cục theo ngày và tối đa 12 ảnh gia đình thay phiên. Ảnh này chỉ nằm trên máy, không có trong bản sao lưu.
- **Màn hình khóa chuyển động.** Trang Màn hình khóa lưu hình nền thành Live Photo: hoa đào, hoa mai, pháo hoa, đom đóm, sao băng, mưa, nắng sớm, trôi nhẹ hoặc tự chọn theo mùa. Cảnh chạy khoảng 1,5 giây mỗi lần bật màn hình rồi dừng ở ảnh tĩnh. iOS không cho Live Photo tự đổi theo ngày, nên lịch chỉ in lên ảnh khi bạn bật. Muốn lịch tự cập nhật thì dùng Ảnh tĩnh và Phím tắt.
- **Kho hình nền** cho màn hình khóa (Khám phá, hoặc đầu mục Màn hình khóa trong Premium) có 90 mẫu dùng ngay: 66 lịch 3D, 6 tranh và 18 nền trơn. Mỗi lịch 3D đổi được giữa 18 phong cách: Sứ ngà, Sơn son, Ngọc bích, Men lam, Gỗ khảm trai, Đồng Đông Sơn, Pha lê, Đèn neon, Đất nặn, Giấy xếp, Trăng chàm, Mực tàu, Anh đào, Cà phê, Biển xanh, Hoàng hôn, Bạc hà, Than chì. Lưu thành ảnh tĩnh, ảnh động, hoặc đưa vào studio để chỉnh và tự đổi mỗi ngày.
- **Widget sống 3D**: thời tiết, việc hôm nay, uống nước, thói quen, ngày nhớ và mặt trời, cỡ nhỏ và vừa (việc có thêm cỡ lớn), cùng 18 phong cách. Chạm ngay trên widget để đánh dấu việc, thêm ly nước hoặc đánh dấu thói quen. Việc, ngày nhớ và số đếm chung với app cần app và widget ký cùng App Group.
- **Widget khối 3D**: mười sáu lịch cho màn hình chính (nhỏ, vừa, lớn) và **Lịch khóa 3D** với mười hai mẫu dưới đồng hồ. Giữ widget để chọn phong cách, Mỗi ngày một kiểu hoặc Đổi theo mùa. Đếm ngày 3D nhận tên và ngày riêng. Khối được vẽ một lần cho mỗi ngày, không chuyển động nên không tốn pin.
- Widget **Khóa Premium** cũng chuyển động: ngọn lửa, trái tim, mặt trời, la bàn và mực nước đổi mỗi giây một lần do đồng hồ của iOS lật, không cần app chạy. Cảnh sau chữ mặc định tắt cho đỡ nóng máy, bật ở mục Chuyển động khi sửa tiện ích. Hình đứng yên khi màn hình luôn bật mờ đi hoặc khi bật Giảm chuyển động.
- Trên iOS 18, góc màn hình khóa có thêm bốn nút: Tập trung, Tuần hương, Uống nước và Ngôi nhà ký ức.
- **Đón Tết** (Premium, Khám phá): **Xông đất** xếp người trong gia phả theo tuổi hợp với gia chủ và năm mới (can, chi, nạp âm), kèm giờ tốt và lời mời; đây là quan niệm dân gian, chỉ để tham khảo cho vui. **Mâm cúng và đi chợ** xếp mâm cho năm dịp lễ, cộng dồn nguyên liệu theo số người thành danh sách đi chợ. **Hái lộc** tặng mỗi người một lời chúc mỗi năm, gửi được thành ảnh.
- **Việc họ**: **Quỹ họ** ghi ai đã góp, còn thiếu, đã chi, gửi bảng dạng ảnh hoặc chữ; ViePN chỉ ghi sổ, không chuyển tiền. **Bản đồ mộ phần** ghim nơi an nghỉ, ảnh bia, lối vào, mở chỉ đường bằng Bản đồ của Apple.
- **Cả năm**: **Năm của nhà mình** dựng phim từ Album, chia đều các tháng. **Tủ giấy tờ** nhắc trước ngày hết hạn, mở bằng Face ID và tự khóa khi rời app. **Con lớn khôn** ghi chiều cao, cân nặng, cột mốc và ảnh; khoảng thường gặp lấy từ chuẩn tăng trưởng của WHO ([bảng LMS](https://github.com/WorldHealthOrganization/anthro)), chỉ để tham khảo.
- Dữ liệu của các mục trên nằm riêng trong `Application Support/NepNha`, mỗi mục một tệp JSON, và đi cùng Sao lưu toàn bộ. Mâm cúng nhận hình món ăn từ `App/Assets.xcassets/Dish*`; món chưa có hình thì hiện tên trên đĩa.
- **Ngôi nhà ký ức → Bàn thờ → Tranh thờ** treo tranh theo tôn giáo bạn chọn, hoặc ảnh của gia đình, giữa bàn thờ. Di ảnh người thân đứng hai bên. Tranh nằm trong `App/Assets.xcassets/Altar*`.
- **Lịch** có ba kiểu xem Tuần, Tháng và Năm. Lưới tháng ghi ngày âm dưới ngày dương, chấm màu là việc đã đặt, vuốt ngang để đổi tháng. Bên dưới là ngày đang chọn, lịch trình, các ngày lễ, rằm, tiết khí trong tháng và công cụ tìm ngày. Kiểu Năm vẽ mười hai tháng nhỏ, ngày tô đậm là ngày có lịch.
- **Cá nhân → Đối chiếu lịch** dùng tệp JSON qua iCloud Drive hoặc thư mục bạn chọn. Xem lại khác biệt trước khi gộp, sau đó xuất bản đã cập nhật. Tệp này không bao gồm gia phả, nhật ký hoặc mẫu Studio.

### Widget và chữ ký

Giữ LichViet.appex trong bản IPA đầy đủ. Thêm **Góc riêng**, nhấn giữ để chọn một trong tám chế độ. Việc và thói quen trên widget lưu độc lập theo tên và ngày. Đồng hồ dùng thời gian Việt Nam và lịch làm mới của iOS. Ảnh và nền ghép yêu cầu hai đích ký cùng App Group `group.vn.nguyendp911.viepnplus`. Nếu hồ sơ ký không hỗ trợ, bỏ entitlement này khi ký lại hoặc dùng bản Core. Bản Core không có widget và Dynamic Island.

### Tham khảo

[Apple ActivityKit](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities) · [Dữ liệu dùng chung](https://developer.apple.com/documentation/technologyoverviews/shared-data) · [Lịch sử Việt Nam](https://congbao.chinhphu.vn/tai-ve-van-ban-so-145-2013-nd-cp-5206-5333?format=pdf) · [Hội Gióng](https://ich.unesco.org/en/RL/giong-festival-of-phu-djong-and-soc-temples-00443) · [Vía Bà Chúa Xứ](https://ich.unesco.org/en/RL/festival-of-ba-chua-x-goddess-at-sam-mountain-01999) · [Tết Việt](https://vietnam.travel/things-to-do/tet-tradition-reunion-taste/)

## Widget Lịch & việc

Hiện lịch hẹn và việc của bạn trên màn hình chính (nhỏ, vừa, lớn) và dưới đồng hồ màn hình khóa. Chạm vòng tròn để đánh dấu xong ngay trên widget, lịch trong app cập nhật khi bạn mở lại. Widget giữ sẵn 14 ngày tới. Tên lịch chỉ hiện khi bạn bật quyền trong **Khám phá → Kho widget → Lịch & việc**, nếu không sẽ ghi “Nhắc việc” hoặc “Lịch cá nhân”. Cần ký ứng dụng và tiện ích cùng App Group.

**iOS 18 trở lên:** nhấn giữ màn hình khóa → Tùy chỉnh, bỏ nút đèn pin hoặc máy ảnh rồi thêm **Thêm việc**, **Thêm lịch hẹn**, **Âm lịch hôm nay** hoặc **Thăm thú cưng**. Các nút này cũng có trong Trung tâm điều khiển.

## Widget lịch Việt

Trong **Khám phá → Kho widget**, chọn nội dung để xem thử các cỡ nhỏ, vừa, lớn và hai dạng màn hình khóa. Đây là các bản xem trước từ cùng mã SwiftUI với widget. Ảnh minh họa sự kiện và thời tiết dùng dữ liệu mẫu. Màu của widget thực tế phụ thuộc cách hiển thị của iOS.

| Kho widget | Ngày, trăng, Tết và giờ tốt | Tháng, tiết khí và tuần |
|---|---|---|
| ![Kho](Preview/Widgets.jpg) | ![Hình minh họa](Preview/Cards.jpg) | ![Tháng](Preview/Grid.jpg) |

| Âm lịch, sự kiện, thời tiết, tục ngữ | Bản thu gọn dưới đồng hồ |
|---|---|
| ![Âm lịch](Preview/Almanac.jpg) | ![Khóa](Preview/Lock.jpg) |

| Lịch & việc | Hình nền Vòng trăng |
|---|---|
| ![Lịch và việc](Preview/Plan.jpg) | ![Vòng trăng](Preview/Moon.jpg) |

1. Ký **ViePNPlus.ipa** và giữ phần mở rộng LichViet. Mở ViePN Plus một lần trên iPhone.
2. Thêm tiện ích trên màn hình chính. Chọn **Lịch Việt** và kích thước, sau đó nhấn giữ widget → **Sửa tiện ích**. Chọn mục **Hiển thị** và **Phong cách**. Theo tranh dùng phong cảnh đã chọn, riêng mẫu Tết có tranh xuân. Tắt Hiện tranh để dùng giấy ngà khi chọn Theo tranh.
3. Ngoài Lịch Việt còn có các mẫu riêng **Âm lịch chi tiết**, **Nhị thập tứ tiết khí**, **Hẹn sóc vọng**, **Con giáp mỗi ngày**, **Sáu giờ hoàng đạo** với màu cố định. Nút chuyển tháng ở mẫu Lịch tháng cỡ vừa và lớn. Chạm vào tên tháng để về hiện tại.
4. Ở màn hình khóa, chọn Tùy chỉnh → thêm tiện ích dưới đồng hồ. Mỗi nội dung có hình riêng: pha trăng, dải bảy ngày, 12 khung giờ, tiến độ tiết khí, hoa đếm ngày Tết. Giờ hoàng đạo tự chuyển theo từng canh giờ. Mẫu chữ nhật hiển thị nhiều thông tin hơn mẫu tròn. Có thể đặt lịch một dòng ở vị trí ngày phía trên đồng hồ.

## Tờ lịch và hình nền

| Hôm nay | Màn hình khóa | Lịch tháng |
|---|---|---|
| ![Tờ lịch](Preview/0.jpg) | ![Hội An](Preview/Lunar.jpg) | ![Lịch tháng](Preview/6.jpg) |

Trên trang **Hôm nay**, chạm tờ lịch để xem ngày chi tiết. Vuốt ngang để chuyển ngày. Trong menu ảnh, chọn **Hiện lịch phong cảnh** nếu muốn quay lại mẫu cũ.

Mở **Khám phá → Màn hình khóa**. **Vòng trăng** vẽ đủ các pha trăng của tháng âm quanh ngày đang chọn, **Chữ lớn** để ngày âm cỡ lớn không khung. Hoặc chọn Âm lịch chi tiết, Lịch ngày, Lịch bloc hoặc Lịch tháng, sau đó chọn gáy Ngọc bích, Son đỏ hoặc Chàm. Màu này cũng áp dụng cho tờ lịch trong app. Để dễ đọc trên ảnh dọc, thử chiều rộng 90% và chiều cao 38%. Mục Nét tranh chỉnh độ đậm của tranh Tràng An trên giấy.

| Thiết lập | Mùng một Tết | Rằm tháng nhuận |
|---|---|---|
| ![Thiết lập](Preview/5.jpg) | ![Gáy son](Preview/Son.jpg) | ![Gáy chàm](Preview/Cham.jpg) |

[Ảnh xuất từ iPhone giả lập](https://github.com/nguyendp911/viepnplus/actions/runs/51749961761). Tờ lịch lớn nằm trong ảnh nền. Hai widget chữ nhật Lịch Việt và Âm lịch chi tiết dùng phiên bản thu gọn dưới đồng hồ.

Trong **Màn hình khóa → Sticker chữ**, chạm một trong 12 lời nhắn hoặc tự viết tối đa 32 ký tự. Chọn 10 kiểu chữ, 8 màu, cỡ, độ nghiêng, hiệu ứng nổi và vị trí. Có thể ghép một sticker hình với một sticker chữ. Tác vụ tạo ảnh dùng lại thiết lập này. Tránh để thông tin riêng trên màn hình khóa.

## Lịch và tiện ích

| Văn khấn | Tiết khí | Chia sẻ | Âm lịch chi tiết |
|---|---|---|---|
| ![Văn khấn](Preview/Rite.jpg) | ![Tiết khí](Preview/Terms.jpg) | ![Chia sẻ](Preview/Share.jpg) | ![Âm lịch](Preview/Lunar.jpg) |

- **Khám phá → Văn khấn** gồm 11 bài biên soạn theo từng lễ và đối tượng kính cáo. Mở mục điền lời khấn để thêm tên, địa chỉ, ngày âm của ngày đang xem và chỉnh cỡ chữ. Thông tin nhập chỉ dùng trong phiên đọc. Khi chia sẻ, nội dung có cả các thông tin đã điền. Hãy điều chỉnh theo gia phong.
- **Khám phá → Tiết khí** cho tra 24 mốc mỗi năm. Giờ chuyển tiết gần đúng theo UTC+7, có thể lệch vài phút hoặc sang ngày khác nếu sát nửa đêm. Lịch đánh dấu tiết mới từ đầu ngày chuyển tiết. [Cơ sở phân chia 24 tiết khí](https://www.hko.gov.hk/en/gts/time/24solarterms.htm).
- **Khám phá → Màn hình khóa → Âm lịch chi tiết** hiển thị ngày tháng âm, can chi, tiết khí, trực, giờ tốt và dịp lễ. Chọn một trong [9 sticker](Artwork/Stickers.png) rồi chỉnh kích thước, vị trí ngang và dọc. Sticker nằm trong ảnh nền và xuất lại cùng lịch.
- **Khám phá → Phím tắt → Chia sẻ phím tắt và lịch chạy** cho gửi liên kết iCloud đã sao chép hoặc tệp .shortcut đã xuất từ Phím tắt. Chọn các điều kiện để gửi kèm hướng dẫn thiết lập với liên kết. ViePN Plus không đọc trực tiếp lịch tự động hóa cá nhân. Người nhận kiểm tra tác vụ, chọn hình nền đích và xác nhận lịch chạy trên thiết bị. [Hướng dẫn của Apple](https://support.apple.com/guide/shortcuts/apdf01f8c054/ios).
- Bản đầy đủ thêm năm widget **Âm lịch chi tiết**, **Nhị thập tứ tiết khí**, **Hẹn sóc vọng**, **Con giáp mỗi ngày** và **Sáu giờ hoàng đạo**. Mỗi loại có bố cục nhỏ, vừa, tròn, chữ nhật và một dòng. Tùy diện tích, widget chỉ hiện một phần thông tin.

## Màn hình khóa

Mở **Cá nhân → Màn hình khóa** hoặc chạm biểu tượng ảnh trong Hôm nay. Vuốt hàng mẫu để chọn bố cục. Mỗi mẫu có thể kết hợp với Tràng An, Mù Cang Chải, Hội An hoặc tự đổi cảnh mỗi ngày. Đặt chiều rộng 65–100%, chiều cao 23–55%, vị trí và độ tối. Vị trí cao nhất phụ thuộc chiều cao khung. Đồng hồ chỉ hiện khi xem thử.

**Lưu hình nền vào Ảnh** xuất ngày đang xem. Trong Ảnh chọn Chia sẻ → Dùng làm hình nền. Phần lịch lớn là ảnh tĩnh. Để thay ảnh tự động, làm một lần trên iPhone theo các bước sau.

1. Chạm nút hai mũi tên vòng (**Tự cập nhật**) ở góc trên bên phải, sao chép tên **ViePN Lịch khóa**, mở trình tạo Phím tắt và đặt đúng tên vừa sao chép.
2. Thêm tác vụ **Tạo hình nền Lịch Việt** rồi **Đặt ảnh hình nền**. Chọn đầu ra của tác vụ đầu làm ảnh, chọn màn hình khóa dùng ảnh đã có, tắt xem trước nếu có và lưu.
3. Chạy thử khi iPhone mở khóa và kiểm tra màn hình đích. Tác vụ lấy ngày hiện tại ở Việt Nam và bố cục đã lưu. Mốc thời gian trong app chỉ xác nhận đã xuất ảnh.
4. Trong Phím tắt → Tự động hóa, chọn 00:01 hằng ngày hoặc Ứng dụng → Bị đóng rồi chọn ứng dụng. Chọn Chạy ngay lập tức và chọn **ViePN Lịch khóa**. Tạo hai tự động hóa riêng nếu muốn dùng cả hai cách.
5. Nếu lịch không đổi, xem hướng dẫn khắc phục trong **Tự cập nhật**. Sau khi đổi màn hình khóa, mở lại trình sửa để chọn đích mới.

Muốn có dữ liệu động dưới đồng hồ, nhấn giữ màn hình khóa → Tùy chỉnh và thêm hai widget chữ nhật **Lịch Việt** cùng **Tiết khí & ngày lễ**. Bản Core không có widget.

## Bộ tranh

Trong **Hôm nay**, chạm biểu tượng ảnh → Đổi tranh để chọn Tràng An, Hội An, Mù Cang Chải hoặc đổi tranh theo ngày. Chạm tên lịch để chuyển ngày. Vuốt ngang để xem ngày kế tiếp hoặc trước đó.

Trong **Kế hoạch**, chọn một trong chín hình để tạo lời nhắc. Ngày giỗ mặc định lặp theo năm âm, sinh nhật theo năm dương. Chọn hình khác trong phần chỉnh sửa chỉ thay đổi hình đại diện.

[Hình sự kiện](Artwork/Occasions.png) · [Lễ âm lịch và lễ hội](Artwork/Festivals.png) · [Ngày kỷ niệm](Artwork/Solar.png) · [Con giáp](Artwork/Zodiac.png) · [Tra cứu](Artwork/Instruments.png) · [Xem ngày](Artwork/Fortune.png) · [Cá nhân hóa](Artwork/Studio.png)

Bộ 66 hình 3D được dựng sẵn với nền trong suốt. **Cá nhân → Hiệu ứng** có công tắc riêng cho chín loại chuyển động. Lá rơi ở cây kỷ niệm, hoa nở trong Album, mưa ánh sáng khi xong việc và mưa quanh Ngôi nhà ký ức bật sẵn. Phong cảnh, cánh hoa trên tranh, lửa Tết, thú cưng bước đi và đom đóm tắt sẵn để máy không nóng. Cảnh 3D chạy tối đa 30 hình mỗi giây, 20 khi máy ấm lên hoặc pin yếu.

## Cài đặt
Mở [Actions](../../actions), chọn lần build thành công, tải artifact ViePNPlus. Giải nén và ký ViePNPlus.ipa bằng công cụ của bạn. Giữ extension khi ký để sử dụng widget. Nếu công cụ ký không hỗ trợ extension, dùng ViePNPlus-Core.ipa. Hai bản dùng cùng mã ứng dụng. Giữ nguyên tài khoản và bundle ID khi ký lại. Sao lưu trong Cài đặt trước khi gỡ.
Không đưa mật khẩu, chứng chỉ hay Apple ID vào GitHub.

## Build
Trên macOS có Xcode và XcodeGen, chạy bash build.sh. GitHub Actions thực hiện cùng quy trình. Bảng tháng âm và tiết khí được tạo bởi Tests/generate.py theo công thức xấp xỉ của Jean Meeus, Astronomical Algorithms, chương 25 và 49. Dùng UTC+7 nhất quán cả giai đoạn 1900–2100. Kết quả gần ranh giới nửa đêm có thể khác lịch công bố. Tra cứu dân gian chỉ mang tính tham khảo.

## Dữ liệu
Sự kiện và cấu hình trên thiết bị. Bản sao JSON bao gồm cả ghi chú và ảnh. Có thể lưu vào iCloud Drive bằng bảng chia sẻ. Widget tự tính lịch, không đọc dữ liệu riêng của app. Chép một sự kiện vào Apple Calendar là thao tác một chiều.
