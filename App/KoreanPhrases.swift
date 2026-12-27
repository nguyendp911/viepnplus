import Foundation

struct KoreanPhrase:Identifiable,Equatable {
    let topic:String
    let hangul:String
    let reading:String
    let translation:String
    var id:String {hangul}
    static let all:[KoreanPhrase]=source.split(separator:"\n").compactMap{row in
        let words=row.split(separator:"|").map(String.init)
        guard words.count==4 else{return nil}
        return KoreanPhrase(topic:words[0],hangul:words[1],reading:words[2],translation:words[3])
    }
    static func forDay(_ day:Day)->Self {
        // Use Vietnamese civil days, including dates before the first lesson.
        let offset=(day.id-20814)%all.count
        return all[(offset+all.count)%all.count]
    }
    func matches(_ query:String)->Bool {
        let q=query.trimmingCharacters(in:.whitespacesAndNewlines)
        return q.isEmpty || [hangul,reading,translation,topic].contains {
            $0.range(of:q,options:[.caseInsensitive,.diacriticInsensitive],locale:Locale(identifier:"vi_VN")) != nil
        }
    }
    private static let source="""
Động viên|오늘도 힘내세요!|Oneuldo himnaeseyo!|Hôm nay cũng cố lên nhé!
Hỏi đường|공항 어디예요?|Gonghang eodiyeyo?|Sân bay ở đâu vậy?
Chào hỏi|안녕하세요?|Annyeonghaseyo?|Xin chào!
Ở quán|아이스커피 한 잔 주세요.|Aiseukeopi han jan juseyo.|Cho tôi một ly cà phê đá.
Giao tiếp|감사합니다.|Gamsahamnida.|Cảm ơn bạn.
Lên kế hoạch|오늘 오후에 시간 되세요?|Oneul ohue sigan doeseyo?|Chiều nay bạn có rảnh không?
Ăn uống|식사하셨어요?|Siksahasyeosseoyo?|Bạn ăn cơm chưa?
Sở thích|수영 좋아하세요?|Suyeong joahaseyo?|Bạn có thích bơi không?
Đi lại|길을 잃었어요.|Gireul ireosseoyo.|Tôi bị lạc đường rồi.
Du lịch|서울에 가 보고 싶어요.|Seoule ga bogo sipeoyo.|Mình muốn thử đến Seoul.
Mua sắm|이거 얼마예요?|Igeo eolmayeyo?|Cái này bao nhiêu tiền?
Tiện ích|이 근처에 편의점 있어요?|I geuncheoe pyeonuijeom isseoyo?|Gần đây có cửa hàng tiện lợi không?
Hẹn gặp|오늘 시간 있어요?|Oneul sigan isseoyo?|Hôm nay bạn có thời gian không?
Ẩm thực|비빔밥 먹어 봤어요?|Bibimbap meogeo bwasseoyo?|Bạn đã thử cơm trộn chưa?
Gia đình|보고 싶어요.|Bogo sipeoyo.|Mình nhớ bạn.
Thời tiết|오늘은 날씨가 좋아요.|Oneureun nalssiga joayo.|Hôm nay thời tiết đẹp.
Học tập|한국어를 배우고 있어요.|Hangugeoreul baeugo isseoyo.|Mình đang học tiếng Hàn.
Việc hằng ngày|지금 책을 읽고 있어요.|Jigeum chaegeul ikgo isseoyo.|Bây giờ mình đang đọc sách.
Công việc|오늘도 수고하셨어요.|Oneuldo sugohasyeosseoyo.|Hôm nay bạn đã vất vả rồi.
Động viên|잘하고 있어요.|Jalhago isseoyo.|Bạn đang làm tốt lắm.
Hỏi đường|시청 어디예요?|Sicheong eodiyeyo?|Tòa thị chính ở đâu vậy?
Chào hỏi|만나서 반가워요.|Mannaseo bangawoyo.|Rất vui được gặp bạn.
Ở quán|따뜻한 우유 한 잔 주세요.|Ttatteuthan uyu han jan juseyo.|Cho tôi một ly sữa ấm.
Giao tiếp|정말 고마워요.|Jeongmal gomawoyo.|Mình thật sự cảm ơn bạn.
Lên kế hoạch|내일 아침에 시간 되세요?|Naeil achime sigan doeseyo?|Sáng mai bạn có rảnh không?
Ăn uống|배가 고파요.|Baega gopayo.|Mình đói rồi.
Sở thích|등산 좋아하세요?|Deungsan joahaseyo?|Bạn có thích leo núi không?
Đi lại|지금 어디예요?|Jigeum eodiyeyo?|Bây giờ bạn đang ở đâu?
Du lịch|부산에 가 보고 싶어요.|Busane ga bogo sipeoyo.|Mình muốn thử đến Busan.
Mua sắm|좀 더 싼 거 있어요?|Jom deo ssan geo isseoyo?|Có loại nào rẻ hơn không?
Tiện ích|이 근처에 약국 있어요?|I geuncheoe yakguk isseoyo?|Gần đây có hiệu thuốc không?
Hẹn gặp|내일 뭐 해요?|Naeil mwo haeyo?|Ngày mai bạn làm gì?
Ẩm thực|불고기 먹어 봤어요?|Bulgogi meogeo bwasseoyo?|Bạn đã thử thịt nướng bulgogi chưa?
Gia đình|많이 사랑해요.|Mani saranghaeyo.|Mình yêu bạn nhiều lắm.
Thời tiết|오늘은 바람이 많이 불어요.|Oneureun barami mani bureoyo.|Hôm nay gió thổi mạnh.
Học tập|이건 무슨 뜻이에요?|Igeon museun tteusieyo?|Cái này nghĩa là gì?
Việc hằng ngày|지금 아침을 먹고 있어요.|Jigeum achimeul meokgo isseoyo.|Bây giờ mình đang ăn sáng.
Công việc|내일 회의가 있어요.|Naeil hoeuiga isseoyo.|Ngày mai có cuộc họp.
Động viên|걱정하지 마세요.|Geokjeonghaji maseyo.|Đừng lo nhé.
Hỏi đường|기차역 어디예요?|Gichayeok eodiyeyo?|Ga tàu ở đâu vậy?
Chào hỏi|잘 지냈어요?|Jal jinaesseoyo?|Dạo này bạn vẫn khỏe chứ?
Ở quán|오렌지 주스 한 잔 주세요.|Orenji juseu han jan juseyo.|Cho tôi một ly nước cam.
Giao tiếp|미안해요.|Mianhaeyo.|Mình xin lỗi.
Lên kế hoạch|이번 주말에 시간 되세요?|Ibeon jumare sigan doeseyo?|Cuối tuần này bạn có rảnh không?
Ăn uống|같이 점심 먹어요.|Gachi jeomsim meogeoyo.|Cùng ăn trưa nhé.
Sở thích|요리 좋아하세요?|Yori joahaseyo?|Bạn có thích nấu ăn không?
Đi lại|여기서 멀어요?|Yeogiseo meoreoyo?|Từ đây có xa không?
Du lịch|제주도에 가 보고 싶어요.|Jejudoe ga bogo sipeoyo.|Mình muốn thử đến đảo Jeju.
Mua sắm|조금만 깎아 주세요.|Jogeumman kkakka juseyo.|Bớt cho tôi một chút nhé.
Tiện ích|이 근처에 화장실 있어요?|I geuncheoe hwajangsil isseoyo?|Gần đây có nhà vệ sinh không?
Hẹn gặp|언제 만날까요?|Eonje mannalkkayo?|Khi nào mình gặp nhau?
Ẩm thực|김치찌개 먹어 봤어요?|Gimchijjigae meogeo bwasseoyo?|Bạn đã thử canh kim chi chưa?
Gia đình|오늘 하루 어땠어요?|Oneul haru eottaesseoyo?|Hôm nay của bạn thế nào?
Thời tiết|오늘은 비가 와요.|Oneureun biga wayo.|Hôm nay trời mưa.
Học tập|한국어로 뭐라고 해요?|Hangugeoro mworago haeyo?|Tiếng Hàn nói thế nào?
Việc hằng ngày|지금 음악을 듣고 있어요.|Jigeum eumageul deutgo isseoyo.|Bây giờ mình đang nghe nhạc.
Công việc|잠시 통화 가능하세요?|Jamsi tonghwa ganeunghaseyo?|Bạn tiện nghe điện thoại một lát không?
Động viên|다 잘될 거예요.|Da jaldoel geoyeyo.|Mọi chuyện rồi sẽ ổn thôi.
Hỏi đường|호텔 어디예요?|Hotel eodiyeyo?|Khách sạn ở đâu vậy?
Chào hỏi|오랜만이에요.|Oraenmanieyo.|Lâu rồi không gặp!
Ở quán|녹차 한 잔 주세요.|Nokcha han jan juseyo.|Cho tôi một ly trà xanh.
Giao tiếp|기다려 주셔서 감사해요.|Gidaryeo jusyeoseo gamsahaeyo.|Cảm ơn bạn đã chờ.
Lên kế hoạch|다음 주 월요일에 시간 되세요?|Daeum ju woryoire sigan doeseyo?|Thứ Hai tuần sau bạn có rảnh không?
Ăn uống|뭐 먹고 싶어요?|Mwo meokgo sipeoyo?|Bạn muốn ăn gì?
Sở thích|운동 좋아하세요?|Undong joahaseyo?|Bạn có thích tập thể dục không?
Đi lại|걸어서 갈 수 있어요?|Georeoseo gal su isseoyo?|Có thể đi bộ đến đó không?
Du lịch|경주에 가 보고 싶어요.|Gyeongjue ga bogo sipeoyo.|Mình muốn thử đến Gyeongju.
Mua sắm|카드로 결제할 수 있어요?|Kadeuro gyeoljehal su isseoyo?|Tôi có thể thanh toán bằng thẻ không?
Tiện ích|이 근처에 은행 있어요?|I geuncheoe eunhaeng isseoyo?|Gần đây có ngân hàng không?
Hẹn gặp|몇 시가 편하세요?|Myeot siga pyeonhaseyo?|Mấy giờ thì tiện cho bạn?
Ẩm thực|떡볶이 먹어 봤어요?|Tteokbokki meogeo bwasseoyo?|Bạn đã thử bánh gạo cay chưa?
Gia đình|다녀왔어요.|Danyeowasseoyo.|Con về rồi ạ.
Thời tiết|오늘은 눈이 와요.|Oneureun nuni wayo.|Hôm nay tuyết rơi.
Học tập|어떻게 읽어요?|Eotteoke ilgeoyo?|Đọc thế nào vậy?
Việc hằng ngày|지금 버스를 기다리고 있어요.|Jigeum beoseureul gidarigo isseoyo.|Bây giờ mình đang đợi xe buýt.
Công việc|지금은 회의 중이에요.|Jigeumeun hoeui jungieyo.|Giờ tôi đang họp.
Động viên|천천히 해도 돼요.|Cheoncheonhi haedo dwaeyo.|Cứ từ từ làm cũng được.
Hỏi đường|백화점 어디예요?|Baekhwajeom eodiyeyo?|Trung tâm thương mại ở đâu vậy?
Chào hỏi|좋은 아침이에요.|Joeun achimieyo.|Chào buổi sáng!
Ở quán|딸기 스무디 한 잔 주세요.|Ttalgi seumudi han jan juseyo.|Cho tôi một ly sinh tố dâu.
Giao tiếp|실례합니다.|Sillyehamnida.|Xin phép làm phiền một chút.
Lên kế hoạch|점심시간에 시간 되세요?|Jeomsimsigane sigan doeseyo?|Vào giờ nghỉ trưa bạn có rảnh không?
Ăn uống|여기 메뉴 좀 주세요.|Yeogi menyu jom juseyo.|Cho tôi xin thực đơn với.
Sở thích|축구 좋아하세요?|Chukgu joahaseyo?|Bạn có thích đá bóng không?
Đi lại|얼마나 걸려요?|Eolmana geollyeoyo?|Mất bao lâu vậy?
Du lịch|전주에 가 보고 싶어요.|Jeonjue ga bogo sipeoyo.|Mình muốn thử đến Jeonju.
Mua sắm|현금으로 낼게요.|Hyeongeumeuro naelgeyo.|Tôi sẽ trả tiền mặt.
Tiện ích|이 근처에 환전소 있어요?|I geuncheoe hwanjeonso isseoyo?|Gần đây có quầy đổi tiền không?
Hẹn gặp|어디서 볼까요?|Eodiseo bolkkayo?|Mình gặp ở đâu nhỉ?
Ẩm thực|냉면 먹어 봤어요?|Naengmyeon meogeo bwasseoyo?|Bạn đã thử mì lạnh chưa?
Gia đình|다녀올게요.|Danyeoolgeyo.|Con đi rồi sẽ về ạ.
Thời tiết|오늘은 아주 더워요.|Oneureun aju deowoyo.|Hôm nay trời rất nóng.
Học tập|여기에 써 주세요.|Yeogie sseo juseyo.|Viết vào đây giúp tôi nhé.
Việc hằng ngày|지금 집에 가고 있어요.|Jigeum jibe gago isseoyo.|Bây giờ mình đang về nhà.
Công việc|나중에 다시 전화할게요.|Najunge dasi jeonhwahalgeyo.|Lát nữa tôi sẽ gọi lại.
Động viên|포기하지 마세요.|Pogihaji maseyo.|Đừng bỏ cuộc nhé.
Hỏi đường|도서관 어디예요?|Doseogwan eodiyeyo?|Thư viện ở đâu vậy?
Chào hỏi|어제 잘 잤어요?|Eoje jal jasseoyo?|Tối qua bạn ngủ ngon không?
Ở quán|카페라테 한 잔 주세요.|Kaperate han jan juseyo.|Cho tôi một ly latte.
Giao tiếp|잠깐만요.|Jamkkanmanyo.|Chờ một chút nhé.
Lên kế hoạch|퇴근 후에 시간 되세요?|Toegeun hue sigan doeseyo?|Sau giờ làm bạn có rảnh không?
Ăn uống|뭐가 제일 맛있어요?|Mwoga jeil masisseoyo?|Món nào ngon nhất vậy?
Sở thích|테니스 좋아하세요?|Teniseu joahaseyo?|Bạn có thích chơi quần vợt không?
Đi lại|이 버스가 서울역에 가요?|I beoseuga Seoulyeoge gayo?|Xe buýt này có đến ga Seoul không?
Du lịch|하노이에 가 보고 싶어요.|Hanoie ga bogo sipeoyo.|Mình muốn thử đến Hà Nội.
Mua sắm|영수증 주세요.|Yeongsujeung juseyo.|Cho tôi xin hóa đơn.
Tiện ích|이 근처에 주차장 있어요?|I geuncheoe juchajang isseoyo?|Gần đây có bãi đỗ xe không?
Hẹn gặp|일곱 시에 만나요.|Ilgop sie mannayo.|Hẹn gặp lúc bảy giờ.
Ẩm thực|김밥 먹어 봤어요?|Gimbap meogeo bwasseoyo?|Bạn đã thử cơm cuộn rong biển chưa?
Gia đình|먼저 자요.|Meonjeo jayo.|Bạn ngủ trước đi.
Thời tiết|오늘은 조금 추워요.|Oneureun jogeum chuwoyo.|Hôm nay trời hơi lạnh.
Học tập|발음이 어려워요.|Bareumi eoryeowoyo.|Phát âm khó quá.
Việc hằng ngày|지금 저녁을 준비하고 있어요.|Jigeum jeonyeogeul junbihago isseoyo.|Bây giờ mình đang chuẩn bị bữa tối.
Công việc|메일을 보냈어요.|Meireul bonaesseoyo.|Tôi gửi email rồi.
Động viên|저는 당신을 믿어요.|Jeoneun dangsineul mideoyo.|Tôi tin bạn.
Hỏi đường|박물관 어디예요?|Bangmulgwan eodiyeyo?|Bảo tàng ở đâu vậy?
Chào hỏi|처음 뵙겠습니다.|Cheoeum boepgetseumnida.|Rất hân hạnh được làm quen.
Ở quán|레몬차 한 잔 주세요.|Remoncha han jan juseyo.|Cho tôi một ly trà chanh.
Giao tiếp|괜찮아요.|Gwaenchanayo.|Không sao đâu.
Lên kế hoạch|저녁 여덟 시에 시간 되세요?|Jeonyeok yeodeol sie sigan doeseyo?|Lúc tám giờ tối bạn có rảnh không?
Ăn uống|너무 맵지 않게 해 주세요.|Neomu maepji anke hae juseyo.|Làm ơn đừng nấu cay quá.
Sở thích|산책 좋아하세요?|Sanchaek joahaseyo?|Bạn có thích đi dạo không?
Đi lại|어디에서 갈아타요?|Eodieseo garatayo?|Tôi đổi tuyến ở đâu?
Du lịch|다낭에 가 보고 싶어요.|Danange ga bogo sipeoyo.|Mình muốn thử đến Đà Nẵng.
Mua sắm|봉투는 필요 없어요.|Bongtuneun piryo eopseoyo.|Tôi không cần túi.
Tiện ích|이 근처에 지하철역 있어요?|I geuncheoe jihacheolyeok isseoyo?|Gần đây có ga tàu điện ngầm không?
Hẹn gặp|역 앞에서 기다릴게요.|Yeok apeseo gidarilgeyo.|Mình sẽ đợi trước ga.
Ẩm thực|쌀국수 먹어 봤어요?|Ssalguksu meogeo bwasseoyo?|Bạn đã thử phở chưa?
Gia đình|좋은 꿈 꿔요.|Joeun kkum kkwoyo.|Chúc bạn có những giấc mơ đẹp.
Thời tiết|오늘은 날씨가 흐려요.|Oneureun nalssiga heuryeoyo.|Hôm nay trời nhiều mây.
Học tập|한 번 더 들려주세요.|Han beon deo deullyeojuseyo.|Cho mình nghe lại một lần nữa.
Việc hằng ngày|지금 방을 청소하고 있어요.|Jigeum bangeul cheongsohago isseoyo.|Bây giờ mình đang dọn phòng.
Công việc|확인 부탁드려요.|Hwagin butakdeuryeoyo.|Nhờ bạn kiểm tra giúp.
Động viên|언제나 응원할게요.|Eonjena eungwonhalgeyo.|Mình sẽ luôn cổ vũ bạn.
Hỏi đường|우체국 어디예요?|Ucheguk eodiyeyo?|Bưu điện ở đâu vậy?
Chào hỏi|어떻게 불러 드릴까요?|Eotteoke bulleo deurilkkayo?|Tôi nên gọi bạn là gì?
Ở quán|밀크티 한 잔 주세요.|Milkeuti han jan juseyo.|Cho tôi một ly trà sữa.
Giao tiếp|네, 알겠어요.|Ne, algesseoyo.|Vâng, tôi hiểu rồi.
Lên kế hoạch|모레 시간 되세요?|More sigan doeseyo?|Ngày kia bạn có rảnh không?
Ăn uống|물 좀 더 주세요.|Mul jom deo juseyo.|Cho tôi xin thêm nước.
Sở thích|쇼핑 좋아하세요?|Syoping joahaseyo?|Bạn có thích đi mua sắm không?
Đi lại|다음 역에서 내려요.|Daeum yeogeseo naeryeoyo.|Xuống ở ga tiếp theo nhé.
Du lịch|호이안에 가 보고 싶어요.|Hoiane ga bogo sipeoyo.|Mình muốn thử đến Hội An.
Mua sắm|다른 색도 있어요?|Dareun saekdo isseoyo?|Có màu khác nữa không?
Tiện ích|이 근처에 충전소 있어요?|I geuncheoe chungjeonso isseoyo?|Gần đây có trạm sạc không?
Hẹn gặp|오늘 저녁에 약속이 있어요.|Oneul jeonyeoge yaksogi isseoyo.|Tối nay mình có hẹn.
Ẩm thực|반미 먹어 봤어요?|Banmi meogeo bwasseoyo?|Bạn đã thử bánh mì Việt Nam chưa?
Gia đình|밥은 꼭 챙겨 먹어요.|Babeun kkok chaenggyeo meogeoyo.|Nhớ ăn uống đầy đủ nhé.
Thời tiết|오늘은 안개가 껴요.|Oneureun angaega kkyeoyo.|Hôm nay có sương mù.
Học tập|예를 들어 주세요.|Yereul deureo juseyo.|Bạn cho mình một ví dụ nhé.
Việc hằng ngày|지금 친구를 기다리고 있어요.|Jigeum chingureul gidarigo isseoyo.|Bây giờ mình đang đợi bạn.
Công việc|언제까지 해야 해요?|Eonjekkaji haeya haeyo?|Phải làm xong trước khi nào?
Động viên|혼자가 아니에요.|Honjaga anieyo.|Bạn không cô đơn đâu.
Hỏi đường|버스 터미널 어디예요?|Beoseu teomineol eodiyeyo?|Bến xe khách ở đâu vậy?
Chào hỏi|저는 베트남에서 왔어요.|Jeoneun Beteunameseo wasseoyo.|Tôi đến từ Việt Nam.
Ở quán|생강차 한 잔 주세요.|Saenggangcha han jan juseyo.|Cho tôi một ly trà gừng.
Giao tiếp|잘 모르겠어요.|Jal moreugesseoyo.|Tôi cũng không rõ lắm.
Lên kế hoạch|한 시간 뒤에 시간 되세요?|Han sigan dwie sigan doeseyo?|Một tiếng nữa bạn có rảnh không?
Ăn uống|잘 먹겠습니다.|Jal meokgetseumnida.|Cảm ơn vì bữa ăn, mình xin phép dùng bữa.
Sở thích|낚시 좋아하세요?|Naksi joahaseyo?|Bạn có thích câu cá không?
Đi lại|여기서 세워 주세요.|Yeogiseo sewo juseyo.|Cho tôi dừng ở đây.
Du lịch|나트랑에 가 보고 싶어요.|Nateurange ga bogo sipeoyo.|Mình muốn thử đến Nha Trang.
Mua sắm|입어 봐도 돼요?|Ibeo bwado dwaeyo?|Tôi mặc thử được không?
Tiện ích|이 근처에 빵집 있어요?|I geuncheoe ppangjip isseoyo?|Gần đây có tiệm bánh mì không?
Hẹn gặp|이번 주는 좀 바빠요.|Ibeon juneun jom bappayo.|Tuần này mình hơi bận.
Ẩm thực|만두 먹어 봤어요?|Mandu meogeo bwasseoyo?|Bạn đã thử bánh mandu chưa?
Gia đình|따뜻하게 입어요.|Ttatteutage ibeoyo.|Nhớ mặc ấm nhé.
Thời tiết|오늘은 날씨가 따뜻해요.|Oneureun nalssiga ttatteutaeyo.|Hôm nay trời ấm.
Học tập|제가 맞게 말했어요?|Jega matge malhaesseoyo?|Mình nói đúng chưa?
Việc hằng ngày|지금 짐을 싸고 있어요.|Jigeum jimeul ssago isseoyo.|Bây giờ mình đang xếp hành lý.
Công việc|시간이 좀 더 필요해요.|Sigani jom deo piryohaeyo.|Tôi cần thêm chút thời gian.
Động viên|무슨 일 있어요?|Museun il isseoyo?|Có chuyện gì vậy?
Hỏi đường|한강 공원 어디예요?|Hangang gongwon eodiyeyo?|Công viên sông Hàn ở đâu vậy?
Chào hỏi|어디에 사세요?|Eodie saseyo?|Bạn sống ở đâu?
Ở quán|복숭아 아이스티 한 잔 주세요.|Boksunga aiseuti han jan juseyo.|Cho tôi một ly trà đào đá.
Giao tiếp|도와드릴까요?|Dowadeurilkkayo?|Tôi giúp bạn nhé?
Lên kế hoạch|회의가 끝나고 시간 되세요?|Hoeuiga kkeunnago sigan doeseyo?|Sau cuộc họp bạn có rảnh không?
Ăn uống|맛있게 드세요.|Masitge deuseyo.|Chúc bạn ngon miệng.
Sở thích|배드민턴 좋아하세요?|Baedeuminteon joahaseyo?|Bạn có thích chơi cầu lông không?
Đi lại|택시를 불러 주세요.|Taeksireul bulleo juseyo.|Gọi giúp tôi một chiếc taxi.
Du lịch|하롱베이에 가 보고 싶어요.|Harongbeie ga bogo sipeoyo.|Mình muốn thử đến vịnh Hạ Long.
Mua sắm|신어 봐도 돼요?|Sineo bwado dwaeyo?|Tôi mang thử đôi này được không?
Tiện ích|이 근처에 세탁소 있어요?|I geuncheoe setakso isseoyo?|Gần đây có tiệm giặt là không?
Hẹn gặp|금요일은 어때요?|Geumyoireun eottaeyo?|Thứ Sáu thì sao?
Ẩm thực|삼계탕 먹어 봤어요?|Samgyetang meogeo bwasseoyo?|Bạn đã thử gà hầm sâm chưa?
Gia đình|부모님은 잘 지내세요?|Bumonimeun jal jinaeseyo?|Bố mẹ bạn vẫn khỏe chứ?
Thời tiết|오늘은 공기가 맑아요.|Oneureun gonggiga malgayo.|Hôm nay không khí trong lành.
Học tập|틀리면 고쳐 주세요.|Teullimyeon gochyeo juseyo.|Nếu mình sai thì sửa giúp nhé.
Việc hằng ngày|지금 강아지와 산책하고 있어요.|Jigeum gangajiwa sanchaekhago isseoyo.|Bây giờ mình đang đi dạo cùng cún.
Công việc|제가 할게요.|Jega halgeyo.|Để tôi làm cho.
Động viên|제가 들어 줄게요.|Jega deureo julgeyo.|Mình sẽ lắng nghe bạn.
Hỏi đường|공항까지 가 주세요.|Gonghangkkaji ga juseyo.|Đưa tôi đến sân bay nhé.
Chào hỏi|요즘 어떻게 지내세요?|Yojeum eotteoke jinaeseyo?|Dạo này bạn thế nào?
Ở quán|아이스커피도 있어요?|Aiseukeopido isseoyo?|Ở đây có cả cà phê đá không?
Giao tiếp|부탁이 하나 있어요.|Butagi hana isseoyo.|Mình có một việc muốn nhờ.
Lên kế hoạch|오늘 오후에 다시 연락할게요.|Oneul ohue dasi yeollakalgeyo.|Tôi sẽ liên lạc lại chiều nay.
Ăn uống|정말 맛있어요!|Jeongmal masisseoyo!|Ngon thật đấy!
Sở thích|주말에 같이 수영 할까요?|Jumare gachi suyeong halkkayo?|Cuối tuần mình cùng bơi nhé?
Đi lại|이 주소로 가 주세요.|I jusoro ga juseyo.|Xin đưa tôi đến địa chỉ này.
Du lịch|서울에 가 본 적 있어요?|Seoule ga bon jeok isseoyo?|Bạn đã từng đến Seoul chưa?
Mua sắm|저한테 잘 어울려요?|Jeohante jal eoullyeoyo?|Mình mặc có hợp không?
Tiện ích|편의점 찾고 있어요.|Pyeonuijeom chatgo isseoyo.|Tôi đang tìm cửa hàng tiện lợi.
Hẹn gặp|시간을 바꿀 수 있을까요?|Siganeul bakkul su isseulkkayo?|Mình đổi giờ hẹn được không?
Ẩm thực|오늘은 비빔밥 먹고 싶어요.|Oneureun bibimbap meokgo sipeoyo.|Hôm nay mình muốn ăn cơm trộn.
Gia đình|가족이 몇 명이에요?|Gajogi myeot myeongieyo?|Gia đình bạn có mấy người?
Thời tiết|내일도 날씨가 좋아요?|Naeildo nalssiga joayo?|Ngày mai thời tiết đẹp nữa không?
Học tập|이제 이해했어요.|Ije ihaehaesseoyo.|Giờ mình hiểu rồi.
Việc hằng ngày|아직도 책을 읽고 있어요?|Ajikdo chaegeul ikgo isseoyo?|Bạn vẫn đang đọc sách à?
Công việc|벌써 끝났어요.|Beolsseo kkeunnasseoyo.|Đã xong rồi.
Động viên|많이 힘들었죠?|Mani himdeureotjyo?|Chắc bạn đã rất mệt mỏi, phải không?
Hỏi đường|시청까지 가 주세요.|Sicheongkkaji ga juseyo.|Đưa tôi đến tòa thị chính nhé.
Chào hỏi|다음에 또 봐요.|Daeume tto bwayo.|Hẹn gặp lại nhé.
Ở quán|따뜻한 우유도 있어요?|Ttatteuthan uyudo isseoyo?|Ở đây có cả sữa ấm không?
Giao tiếp|먼저 하세요.|Meonjeo haseyo.|Bạn làm trước đi.
Lên kế hoạch|내일 아침에 다시 연락할게요.|Naeil achime dasi yeollakalgeyo.|Tôi sẽ liên lạc lại sáng mai.
Ăn uống|이거 직접 만드셨어요?|Igeo jikjeop mandeusyeosseoyo?|Bạn tự làm món này à?
Sở thích|주말에 같이 등산 할까요?|Jumare gachi deungsan halkkayo?|Cuối tuần mình cùng leo núi nhé?
Đi lại|왼쪽으로 도세요.|Oenjjogeuro doseyo.|Hãy rẽ trái.
Du lịch|부산에 가 본 적 있어요?|Busane ga bon jeok isseoyo?|Bạn đã từng đến Busan chưa?
Mua sắm|조금 커요.|Jogeum keoyo.|Hơi rộng một chút.
Tiện ích|약국 찾고 있어요.|Yakguk chatgo isseoyo.|Tôi đang tìm hiệu thuốc.
Hẹn gặp|다음 주로 미룰까요?|Daeum juro mirulkkayo?|Mình dời sang tuần sau nhé?
Ẩm thực|오늘은 불고기 먹고 싶어요.|Oneureun bulgogi meokgo sipeoyo.|Hôm nay mình muốn ăn thịt nướng bulgogi.
Gia đình|저는 동생이 한 명 있어요.|Jeoneun dongsaengi han myeong isseoyo.|Tôi có một người em.
Thời tiết|내일도 바람이 많이 불어요?|Naeildo barami mani bureoyo?|Ngày mai gió thổi mạnh nữa không?
Học tập|질문이 있어요.|Jilmuni isseoyo.|Tôi có câu hỏi.
Việc hằng ngày|아직도 아침을 먹고 있어요?|Ajikdo achimeul meokgo isseoyo?|Bạn vẫn đang ăn sáng à?
Công việc|문제가 생겼어요.|Munjega saenggyeosseoyo.|Có vấn đề phát sinh rồi.
Động viên|푹 쉬세요.|Puk swiseyo.|Nghỉ ngơi thật tốt nhé.
Hỏi đường|기차역까지 가 주세요.|Gichayeokkkaji ga juseyo.|Đưa tôi đến ga tàu nhé.
Chào hỏi|조심히 가세요.|Josimhi gaseyo.|Bạn về cẩn thận nhé.
Ở quán|오렌지 주스도 있어요?|Orenji juseudo isseoyo?|Ở đây có cả nước cam không?
Giao tiếp|물어봐도 돼요?|Mureobwado dwaeyo?|Cho mình hỏi chút được không?
Lên kế hoạch|이번 주말에 다시 연락할게요.|Ibeon jumare dasi yeollakalgeyo.|Tôi sẽ liên lạc lại cuối tuần này.
Ăn uống|한 입 먹어 볼래요?|Han ip meogeo bollaeyo?|Bạn muốn nếm thử một miếng không?
Sở thích|주말에 같이 요리 할까요?|Jumare gachi yori halkkayo?|Cuối tuần mình cùng nấu ăn nhé?
Đi lại|오른쪽에 있어요.|Oreunjjoge isseoyo.|Ở bên phải đấy.
Du lịch|제주도에 가 본 적 있어요?|Jejudoe ga bon jeok isseoyo?|Bạn đã từng đến đảo Jeju chưa?
Mua sắm|딱 맞아요.|Ttak majayo.|Vừa khít luôn.
Tiện ích|화장실 찾고 있어요.|Hwajangsil chatgo isseoyo.|Tôi đang tìm nhà vệ sinh.
Hẹn gặp|십 분 정도 늦을 것 같아요.|Sip bun jeongdo neujeul geot gatayo.|Chắc mình sẽ trễ khoảng mười phút.
Ẩm thực|오늘은 김치찌개 먹고 싶어요.|Oneureun gimchijjigae meokgo sipeoyo.|Hôm nay mình muốn ăn canh kim chi.
Gia đình|우리 같이 사진 찍어요.|Uri gachi sajin jjigeoyo.|Mình cùng chụp ảnh nhé.
Thời tiết|내일도 비가 와요?|Naeildo biga wayo?|Ngày mai trời mưa nữa không?
Học tập|같이 연습해요.|Gachi yeonseuphaeyo.|Cùng luyện tập nhé.
Việc hằng ngày|아직도 음악을 듣고 있어요?|Ajikdo eumageul deutgo isseoyo?|Bạn vẫn đang nghe nhạc à?
Công việc|함께 해결해 봐요.|Hamkke haegyeolhae bwayo.|Cùng tìm cách giải quyết nhé.
Động viên|무리하지 마세요.|Murihaji maseyo.|Đừng cố quá sức.
Hỏi đường|호텔까지 가 주세요.|Hotelkkaji ga juseyo.|Đưa tôi đến khách sạn nhé.
Chào hỏi|내일 만나요.|Naeil mannayo.|Hẹn gặp bạn ngày mai.
Ở quán|녹차도 있어요?|Nokchado isseoyo?|Ở đây có cả trà xanh không?
Giao tiếp|다시 한번 말씀해 주세요.|Dasi hanbeon malsseumhae juseyo.|Xin hãy nói lại một lần nữa.
Lên kế hoạch|다음 주 월요일에 다시 연락할게요.|Daeum ju woryoire dasi yeollakalgeyo.|Tôi sẽ liên lạc lại thứ Hai tuần sau.
Ăn uống|저는 다 먹었어요.|Jeoneun da meogeosseoyo.|Mình ăn xong rồi.
Sở thích|주말에 같이 운동 할까요?|Jumare gachi undong halkkayo?|Cuối tuần mình cùng tập thể dục nhé?
Đi lại|쭉 가세요.|Jjuk gaseyo.|Bạn cứ đi thẳng.
Du lịch|경주에 가 본 적 있어요?|Gyeongjue ga bon jeok isseoyo?|Bạn đã từng đến Gyeongju chưa?
Mua sắm|이걸로 할게요.|Igeollo halgeyo.|Tôi lấy cái này.
Tiện ích|은행 찾고 있어요.|Eunhaeng chatgo isseoyo.|Tôi đang tìm ngân hàng.
Hẹn gặp|늦어서 죄송해요.|Neujeoseo joesonghaeyo.|Xin lỗi vì tôi đến muộn.
Ẩm thực|오늘은 떡볶이 먹고 싶어요.|Oneureun tteokbokki meokgo sipeoyo.|Hôm nay mình muốn ăn bánh gạo cay.
Gia đình|생일 축하해요!|Saengil chukahaeyo!|Chúc mừng sinh nhật!
Thời tiết|내일도 눈이 와요?|Naeildo nuni wayo?|Ngày mai tuyết rơi nữa không?
Học tập|매일 조금씩 공부해요.|Maeil jogeumssik gongbuhaeyo.|Mỗi ngày mình học một chút.
Việc hằng ngày|아직도 버스를 기다리고 있어요?|Ajikdo beoseureul gidarigo isseoyo?|Bạn vẫn đang đợi xe buýt à?
Công việc|자료를 공유해 주세요.|Jaryoreul gongyuhae juseyo.|Chia sẻ tài liệu giúp tôi nhé.
Động viên|실수해도 괜찮아요.|Silsuhaedo gwaenchanayo.|Mắc lỗi cũng không sao đâu.
Hỏi đường|백화점까지 가 주세요.|Baekhwajeomkkaji ga juseyo.|Đưa tôi đến trung tâm thương mại nhé.
Chào hỏi|잘 부탁드립니다.|Jal butakdeurimnida.|Mong bạn giúp đỡ.
Ở quán|딸기 스무디도 있어요?|Ttalgi seumudido isseoyo?|Ở đây có cả sinh tố dâu không?
Giao tiếp|천천히 말씀해 주세요.|Cheoncheonhi malsseumhae juseyo.|Bạn nói chậm lại giúp tôi nhé.
Lên kế hoạch|점심시간에 다시 연락할게요.|Jeomsimsigane dasi yeollakalgeyo.|Tôi sẽ liên lạc lại vào giờ nghỉ trưa.
Ăn uống|배가 불러요.|Baega bulleoyo.|Mình no rồi.
Sở thích|주말에 같이 축구 할까요?|Jumare gachi chukgu halkkayo?|Cuối tuần mình cùng đá bóng nhé?
Đi lại|길을 건너세요.|Gireul geonneoseyo.|Hãy sang bên kia đường.
Du lịch|전주에 가 본 적 있어요?|Jeonjue ga bon jeok isseoyo?|Bạn đã từng đến Jeonju chưa?
Mua sắm|그냥 구경하는 중이에요.|Geunyang gugyeonghaneun jungieyo.|Tôi chỉ đang xem thôi.
Tiện ích|환전소 찾고 있어요.|Hwanjeonso chatgo isseoyo.|Tôi đang tìm quầy đổi tiền.
Hẹn gặp|저 먼저 도착했어요.|Jeo meonjeo dochakaesseoyo.|Mình đến trước rồi.
Ẩm thực|오늘은 냉면 먹고 싶어요.|Oneureun naengmyeon meokgo sipeoyo.|Hôm nay mình muốn ăn mì lạnh.
Gia đình|새해 복 많이 받으세요.|Saehae bok mani badeuseyo.|Chúc mừng năm mới, chúc bạn nhiều may mắn.
Thời tiết|내일도 아주 더워요?|Naeildo aju deowoyo?|Ngày mai trời rất nóng nữa không?
Học tập|이 단어를 기억해요.|I daneoreul gieokaeyo.|Mình nhớ từ này.
Việc hằng ngày|아직도 집에 가고 있어요?|Ajikdo jibe gago isseoyo?|Bạn vẫn đang về nhà à?
Công việc|좋은 의견 감사합니다.|Joeun uigyeon gamsahamnida.|Cảm ơn bạn đã góp ý hay.
Động viên|정말 자랑스러워요.|Jeongmal jarangseureowoyo.|Mình thật sự rất tự hào.
Hỏi đường|도서관까지 가 주세요.|Doseogwankkaji ga juseyo.|Đưa tôi đến thư viện nhé.
Chào hỏi|들어오세요.|Deureooseyo.|Mời bạn vào.
Ở quán|카페라테도 있어요?|Kaperatedo isseoyo?|Ở đây có cả latte không?
Giao tiếp|제 말 들리세요?|Je mal deulliseyo?|Bạn nghe thấy tôi nói không?
Lên kế hoạch|퇴근 후에 다시 연락할게요.|Toegeun hue dasi yeollakalgeyo.|Tôi sẽ liên lạc lại sau giờ làm.
Ăn uống|잘 먹었습니다.|Jal meogeotseumnida.|Cảm ơn vì bữa ăn ngon.
Sở thích|주말에 같이 테니스 할까요?|Jumare gachi teniseu halkkayo?|Cuối tuần mình cùng chơi quần vợt nhé?
Đi lại|차가 많이 막혀요.|Chaga mani makyeoyo.|Đường đang tắc lắm.
Du lịch|하노이에 가 본 적 있어요?|Hanoie ga bon jeok isseoyo?|Bạn đã từng đến Hà Nội chưa?
Mua sắm|선물로 포장해 주세요.|Seonmullo pojanghae juseyo.|Gói quà giúp tôi nhé.
Tiện ích|주차장 찾고 있어요.|Juchajang chatgo isseoyo.|Tôi đang tìm bãi đỗ xe.
Hẹn gặp|지금 가는 중이에요.|Jigeum ganeun jungieyo.|Mình đang trên đường đến.
Ẩm thực|오늘은 김밥 먹고 싶어요.|Oneureun gimbap meokgo sipeoyo.|Hôm nay mình muốn ăn cơm cuộn rong biển.
Gia đình|항상 건강하세요.|Hangsang geonganghaseyo.|Chúc bạn luôn mạnh khỏe.
Thời tiết|내일도 조금 추워요?|Naeildo jogeum chuwoyo?|Ngày mai trời hơi lạnh nữa không?
Học tập|잊어버렸어요.|Ijeobeoryeosseoyo.|Mình quên mất rồi.
Việc hằng ngày|아직도 저녁을 준비하고 있어요?|Ajikdo jeonyeogeul junbihago isseoyo?|Bạn vẫn đang chuẩn bị bữa tối à?
Công việc|잠깐 쉬었다 해요.|Jamkkan swieotda haeyo.|Mình nghỉ một lát rồi làm tiếp nhé.
Động viên|해낼 수 있어요.|Haenael su isseoyo.|Bạn làm được mà.
Hỏi đường|박물관까지 가 주세요.|Bangmulgwankkaji ga juseyo.|Đưa tôi đến bảo tàng nhé.
Chào hỏi|편하게 앉으세요.|Pyeonhage anjeuseyo.|Bạn cứ ngồi tự nhiên nhé.
Ở quán|레몬차도 있어요?|Remonchado isseoyo?|Ở đây có cả trà chanh không?
Giao tiếp|맞아요, 바로 그거예요.|Majayo, baro geugeoyeyo.|Đúng rồi, chính là cái đó.
Lên kế hoạch|저녁 여덟 시에 다시 연락할게요.|Jeonyeok yeodeol sie dasi yeollakalgeyo.|Tôi sẽ liên lạc lại lúc tám giờ tối.
Ăn uống|남은 음식은 포장해 주세요.|Nameun eumsigeun pojanghae juseyo.|Cho tôi gói phần còn lại mang về.
Sở thích|주말에 같이 산책 할까요?|Jumare gachi sanchaek halkkayo?|Cuối tuần mình cùng đi dạo nhé?
Đi lại|거의 다 왔어요.|Geoui da wasseoyo.|Sắp đến nơi rồi.
Du lịch|다낭에 가 본 적 있어요?|Danange ga bon jeok isseoyo?|Bạn đã từng đến Đà Nẵng chưa?
Mua sắm|교환할 수 있나요?|Gyohwanhal su innayo?|Tôi đổi hàng được không?
Tiện ích|지하철역 찾고 있어요.|Jihacheolyeok chatgo isseoyo.|Tôi đang tìm ga tàu điện ngầm.
Hẹn gặp|급하지 않으니까 천천히 오세요.|Geuphaji aneunikka cheoncheonhi oseyo.|Không vội đâu, bạn cứ thong thả đến nhé.
Ẩm thực|오늘은 쌀국수 먹고 싶어요.|Oneureun ssalguksu meokgo sipeoyo.|Hôm nay mình muốn ăn phở.
Gia đình|옆에 있어 줘서 고마워요.|Yeope isseo jwoseo gomawoyo.|Cảm ơn vì đã ở bên mình.
Thời tiết|내일도 날씨가 흐려요?|Naeildo nalssiga heuryeoyo?|Ngày mai trời nhiều mây nữa không?
Học tập|다시 해 볼게요.|Dasi hae bolgeyo.|Mình sẽ thử lại.
Việc hằng ngày|아직도 방을 청소하고 있어요?|Ajikdo bangeul cheongsohago isseoyo?|Bạn vẫn đang dọn phòng à?
Công việc|몇 시에 퇴근해요?|Myeot sie toegeunhaeyo?|Bạn tan làm lúc mấy giờ?
Động viên|오늘은 여기까지 해요.|Oneureun yeogikkaji haeyo.|Hôm nay mình dừng ở đây nhé.
Hỏi đường|우체국까지 가 주세요.|Uchegukkkaji ga juseyo.|Đưa tôi đến bưu điện nhé.
Chào hỏi|좋은 하루 보내세요.|Joeun haru bonaeseyo.|Chúc bạn một ngày tốt lành.
Ở quán|밀크티도 있어요?|Milkeutido isseoyo?|Ở đây có cả trà sữa không?
Giao tiếp|저도 그렇게 생각해요.|Jeodo geureoke saenggakaeyo.|Mình cũng nghĩ vậy.
Lên kế hoạch|모레 다시 연락할게요.|More dasi yeollakalgeyo.|Tôi sẽ liên lạc lại ngày kia.
Ăn uống|계산해 주세요.|Gyesanhae juseyo.|Cho tôi thanh toán nhé.
Sở thích|주말에 같이 쇼핑 할까요?|Jumare gachi syoping halkkayo?|Cuối tuần mình cùng đi mua sắm nhé?
Đi lại|지금 출발해요.|Jigeum chulbalhaeyo.|Mình xuất phát ngay đây.
Du lịch|호이안에 가 본 적 있어요?|Hoiane ga bon jeok isseoyo?|Bạn đã từng đến Hội An chưa?
Mua sắm|몇 시에 문을 닫아요?|Myeot sie muneul dadayo?|Mấy giờ cửa hàng đóng cửa?
Tiện ích|충전소 찾고 있어요.|Chungjeonso chatgo isseoyo.|Tôi đang tìm trạm sạc.
Hẹn gặp|같이 갈래요?|Gachi gallaeyo?|Bạn muốn đi cùng không?
Ẩm thực|오늘은 반미 먹고 싶어요.|Oneureun banmi meokgo sipeoyo.|Hôm nay mình muốn ăn bánh mì Việt Nam.
Gia đình|주말에 고향에 가요.|Jumare gohyange gayo.|Cuối tuần mình về quê.
Thời tiết|내일도 안개가 껴요?|Naeildo angaega kkyeoyo?|Ngày mai có sương mù nữa không?
Học tập|천천히 읽어 주세요.|Cheoncheonhi ilgeo juseyo.|Bạn đọc chậm giúp mình nhé.
Việc hằng ngày|아직도 친구를 기다리고 있어요?|Ajikdo chingureul gidarigo isseoyo?|Bạn vẫn đang đợi bạn à?
Công việc|저 먼저 퇴근할게요.|Jeo meonjeo toegeunhalgeyo.|Tôi xin phép về trước.
Động viên|내일 다시 시작해요.|Naeil dasi sijakaeyo.|Ngày mai mình bắt đầu lại nhé.
Hỏi đường|버스 터미널까지 가 주세요.|Beoseu teomineolkkaji ga juseyo.|Đưa tôi đến bến xe khách nhé.
Chào hỏi|안녕히 주무세요.|Annyeonghi jumuseyo.|Chúc bạn ngủ ngon.
Ở quán|생강차도 있어요?|Saenggangchado isseoyo?|Ở đây có cả trà gừng không?
Giao tiếp|좋은 생각이에요.|Joeun saenggagieyo.|Ý kiến hay đấy.
Lên kế hoạch|한 시간 뒤에 다시 연락할게요.|Han sigan dwie dasi yeollakalgeyo.|Tôi sẽ liên lạc lại một tiếng nữa.
Ăn uống|오늘은 제가 살게요.|Oneureun jega salgeyo.|Hôm nay để mình mời.
Sở thích|주말에 같이 낚시 할까요?|Jumare gachi naksi halkkayo?|Cuối tuần mình cùng câu cá nhé?
Đi lại|도착하면 연락해 주세요.|Dochakamyeon yeollakae juseyo.|Đến nơi thì báo mình nhé.
Du lịch|나트랑에 가 본 적 있어요?|Nateurange ga bon jeok isseoyo?|Bạn đã từng đến Nha Trang chưa?
Mua sắm|배달도 돼요?|Baedaldo dwaeyo?|Có giao hàng không?
Tiện ích|빵집 찾고 있어요.|Ppangjip chatgo isseoyo.|Tôi đang tìm tiệm bánh mì.
Hẹn gặp|오늘 정말 즐거웠어요.|Oneul jeongmal jeulgeowosseoyo.|Hôm nay mình vui lắm.
Ẩm thực|오늘은 만두 먹고 싶어요.|Oneureun mandu meokgo sipeoyo.|Hôm nay mình muốn ăn bánh mandu.
Gia đình|저녁은 같이 먹을까요?|Jeonyeogeun gachi meogeulkkayo?|Mình ăn tối cùng nhau nhé?
Thời tiết|내일도 날씨가 따뜻해요?|Naeildo nalssiga ttatteutaeyo?|Ngày mai trời ấm nữa không?
Học tập|한국어로 이야기해 볼까요?|Hangugeoro iyagihae bolkkayo?|Mình thử trò chuyện bằng tiếng Hàn nhé?
Việc hằng ngày|아직도 짐을 싸고 있어요?|Ajikdo jimeul ssago isseoyo?|Bạn vẫn đang xếp hành lý à?
Công việc|내일은 쉬는 날이에요.|Naeireun swineun narieyo.|Ngày mai là ngày nghỉ.
Động viên|작은 것부터 시작해요.|Jageun geotbuteo sijakaeyo.|Bắt đầu từ những việc nhỏ nhé.
Hỏi đường|한강 공원까지 가 주세요.|Hangang gongwonkkaji ga juseyo.|Đưa tôi đến công viên sông Hàn nhé.
Chào hỏi|주말 잘 보내세요.|Jumal jal bonaeseyo.|Chúc bạn cuối tuần vui vẻ.
Ở quán|복숭아 아이스티도 있어요?|Boksunga aiseutido isseoyo?|Ở đây có cả trà đào đá không?
Giao tiếp|신경 쓰지 마세요.|Singyeong sseuji maseyo.|Bạn đừng bận tâm nhé.
Lên kế hoạch|회의가 끝나고 다시 연락할게요.|Hoeuiga kkeunnago dasi yeollakalgeyo.|Tôi sẽ liên lạc lại sau cuộc họp.
Ăn uống|커피 한잔할까요?|Keopi hanjan halkkayo?|Mình uống cà phê nhé?
Sở thích|주말에 같이 배드민턴 할까요?|Jumare gachi baedeuminteon halkkayo?|Cuối tuần mình cùng chơi cầu lông nhé?
Đi lại|집에 잘 도착했어요.|Jibe jal dochakaesseoyo.|Mình về đến nhà an toàn rồi.
Du lịch|하롱베이에 가 본 적 있어요?|Harongbeie ga bon jeok isseoyo?|Bạn đã từng đến vịnh Hạ Long chưa?
Mua sắm|좀 더 생각해 볼게요.|Jom deo saenggakae bolgeyo.|Để tôi suy nghĩ thêm một chút.
Tiện ích|세탁소 찾고 있어요.|Setakso chatgo isseoyo.|Tôi đang tìm tiệm giặt là.
Hẹn gặp|다음에는 제가 초대할게요.|Daeumeneun jega chodaehalgeyo.|Lần tới mình sẽ mời bạn.
Ẩm thực|오늘은 삼계탕 먹고 싶어요.|Oneureun samgyetang meokgo sipeoyo.|Hôm nay mình muốn ăn gà hầm sâm.
Gia đình|가끔 전화해 주세요.|Gakkeum jeonhwahae juseyo.|Thỉnh thoảng gọi cho mình nhé.
Thời tiết|내일도 공기가 맑아요?|Naeildo gonggiga malgayo?|Ngày mai không khí trong lành nữa không?
Học tập|오늘도 많이 배웠어요.|Oneuldo mani baewosseoyo.|Hôm nay mình lại học được nhiều điều.
Việc hằng ngày|아직도 강아지와 산책하고 있어요?|Ajikdo gangajiwa sanchaekhago isseoyo?|Bạn vẫn đang đi dạo cùng cún à?
Công việc|덕분에 잘 끝났어요.|Deokbune jal kkeunnasseoyo.|Nhờ bạn mà mọi việc đã xong xuôi.
"""
}
