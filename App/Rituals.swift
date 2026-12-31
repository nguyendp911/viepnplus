import SwiftUI

struct Rite {
    let title, icon, note, detail, verse: String
    init(_ title:String,_ icon:String,_ note:String,_ detail:String,_ verse:String) {
        self.title = title
        self.icon = icon
        self.note = note
        self.detail = detail
        self.verse = verse
    }
    static let all = [
        Rite("Mùng một · Gia tiên","Crescent","Ngày sóc, đầu tháng âm lịch","","""
        Con kính lạy tổ tiên, ông bà, cha mẹ đã khuất cùng chư vị hương linh nội ngoại hai bên.

        Nhân lễ đầu tháng, hôm nay là {ngày}. Con là {tên}, cùng gia quyến tại {nơi}, kính sửa hương hoa, nước sạch, dâng lên trước án.

        Tháng mới mở đầu, con cháu tề tựu nơi đây, một lòng tưởng nhớ công sinh thành và đức vun bồi của các bậc đi trước. Kính mời ông bà tổ tiên về ngự trước bàn thờ, chứng lòng hiếu kính, thụ hưởng lễ đầu tháng.

        Xin phù trì cho người xa được bình an, người gần được mạnh khỏe, trên dưới thuận hòa. Chúng con nguyện kính già yêu trẻ, lấy nghĩa tình mà đối đãi với nhau.

        Con cháu thành tâm kính lễ.
        """),
        Rite("Ngày rằm · Gia tiên","FullMoon","Ngày vọng, 15 âm lịch","","""
        Kính thưa các cụ cao tằng tổ khảo, cao tằng tổ tỷ, cùng ông bà và người thân đã khuất trong hai họ.

        Nhân ngày vọng, {ngày}, con là {tên}, thay mặt người nhà ở {nơi}, kính dâng tuần trà, nén hương, hoa quả lên bàn thờ gia tiên.

        Giữa tháng trăng tròn, chúng con nhớ những người từng chung mái nhà, nay đã khuất bóng. Kính mời chư vị hương linh về sum họp cùng con cháu, nhận chút lễ nhà, soi xét tấm lòng tưởng niệm.

        Nguyện cho cha mẹ hiện tiền được an vui, anh em biết nhường nhịn, con trẻ chăm ngoan. Điều gì còn thiếu sót, xin các bậc tiền nhân rộng lòng dung thứ.

        Trước án, chúng con cúi đầu kính bái.
        """),
        Rite("Sóc vọng · Thần linh","Bronze","Dùng tại nhà vào mùng một hoặc rằm","","""
        Con kính lạy Hoàng thiên Hậu thổ, chư vị Tôn thần.
        Con kính lạy ngài Bản cảnh Thành hoàng, ngài Bản xứ Thổ địa, ngài Bản gia Táo quân cùng các vị cai quản nơi này.

        Tín chủ con là {tên}, hiện ở {nơi}. Hôm nay, {ngày}, nhân tuần sóc vọng, gia đình chúng con sửa lễ hương đăng, hoa quả, kính dâng trước án.

        Nhờ ơn chư vị che chở đất này, gia đình có nơi ăn chốn ở, sớm tối được yên. Nay xin kính mời chư vị giáng lâm, chứng minh lễ mọn. Cúi xin gìn giữ trong ngoài yên ổn, công việc được hanh thông, láng giềng hòa thuận.

        Chúng con xin giữ gìn nhà cửa sạch sẽ, sống có trước có sau. Cẩn cáo.
        """),
        Rite("Giỗ người thân","Ancestor","Ngày húy nhật, đọc theo vai vế","Vai vế và tên người được giỗ","""
        Con kính lạy hương linh {việc}.
        Kính thưa liệt vị gia tiên nội ngoại.

        Hôm nay là {ngày}, nhằm ngày húy nhật của {việc}. Con là {tên}, cùng gia quyến tại {nơi}, kính cẩn dâng cơm canh, hương hoa, trà quả.

        Ngày này năm xưa, người thân từ biệt gia đình. Đến kỳ giỗ, nhìn chỗ ngồi xưa, nhớ lời ăn tiếng nói, chúng con càng biết ơn những tháng ngày được ở bên nhau.

        Kính mời hương linh {việc} về trước linh án, cùng hưởng bữa cơm tưởng niệm. Chúng con cũng kính mời ông bà tổ tiên và các bậc thân quyến đã khuất cùng về phối hưởng.

        Mong người an nghỉ. Con cháu xin gìn giữ tình nhà, thương yêu đùm bọc lẫn nhau. Kính cẩn nghiêng mình tưởng niệm.
        """),
        Rite("Giao thừa · Ngoài trời","Fireworks","Lễ trừ tịch, kính cáo chư thần","","""
        Con kính lạy trời đất, chư vị Tôn thần.
        Kính tiễn đương niên Hành khiển, kính nghênh tân niên Hành khiển cùng chư vị thuộc quan.
        Con kính lạy Thành hoàng bản cảnh, Thổ địa sở tại.

        Nay vừa tới giờ giao thừa, năm cũ khép lại, năm mới bắt đầu. Tín chủ {tên} cùng gia đình tại {nơi} kính bày lễ vật ngoài trời, đốt nén tâm hương, hướng về chư vị.

        Chúng con biết ơn sự che chở trong năm qua, kính tiễn quan cũ mãn nhiệm, cung nghênh quan mới giáng lâm, chứng lễ đầu xuân.

        Cúi cầu mưa thuận gió hòa, dân cư an lạc, nhà nhà no ấm. Chúng con xin sửa mình, làm điều lành trong năm mới.

        Kính dâng lễ trừ tịch, cúi xin chứng giám.
        """),
        Rite("Giao thừa · Trong nhà","Tet","Mời gia tiên về ăn Tết","","""
        Kính lạy ông bà tổ tiên và chư vị hương linh trong gia tộc.

        Phút giao thừa đã đến. Trước bàn thờ tại {nơi}, con là {tên}, thay mặt con cháu kính dâng mâm lễ đón xuân, xin thưa cùng ông bà.

        Suốt năm qua, con cháu dù làm ăn xa hay ở gần vẫn nhớ ngày đoàn tụ. Nay nhà cửa đã sửa soạn, hương đèn đã thắp, chúng con kính rước các bậc tiền nhân về ăn Tết, cùng vui bữa cơm đầu năm.

        Xin ông bà chứng cho lòng hiếu thuận, phù hộ người đi xa trở về bình an, người ở nhà khỏe mạnh. Con cháu xin nối tiếp nếp tốt của gia đình, giữ trọn tình thân.

        Đầu xuân năm mới, chúng con đồng kính lễ.
        """),
        Rite("Ông Công Ông Táo","Carp","Ngày 23 tháng Chạp","","""
        Con kính lạy Đông trù Tư mệnh Táo phủ Thần quân cùng chư vị thần linh trong nhà.

        Hôm nay, {ngày}, tín chủ {tên} cùng gia đình tại {nơi} sửa soạn hương hoa, lễ vật, thành kính làm lễ tiễn Táo quân về chầu trời.

        Một năm bếp lửa sớm chiều, nhờ ơn ngài trông coi việc nhà. Những lời nói, việc làm chưa phải, chúng con xin tự xét và sửa đổi. Kính xin ngài chứng lòng thành, tâu trình việc nhà theo lẽ công minh.

        Kính tiễn ngài lên đường, mong ngày cuối năm lại được nghênh đón ngài về coi sóc bếp nhà. Xin cho bữa ăn đầm ấm, gia đạo yên vui.

        Tín chủ cúi đầu bái tạ.
        """),
        Rite("Khai trương","Shop","Kính cáo thần linh tại cơ sở","Tên cơ sở và ngành nghề","""
        Con kính lạy ngài Thành hoàng bản cảnh, Thổ địa, Thần Tài cùng chư vị Tôn thần cai quản khu vực này.

        Tín chủ con là {tên}. Hôm nay, {ngày}, tại {nơi}, chúng con kính cáo việc khai trương {việc}.

        Cơ sở đã sửa soạn xong, nay mở cửa đón khách. Trước giờ bắt đầu công việc, chúng con kính bày hương hoa trà quả, xin phép chư vị cho được kinh doanh tại đây.

        Cúi xin chư vị chứng lễ, phù trì cho việc làm ăn thuận lợi, đối tác giữ tín, người làm đồng lòng, khách đến hài lòng. Chúng con nguyện bán mua ngay thật, giữ chữ tín, làm tròn bổn phận với cộng đồng.

        Kính trình ngày mở nghiệp, xin chư vị chứng minh.
        """),
        Rite("Động thổ","Shovel","Khởi công tại khu đất","Hạng mục dự định xây hoặc sửa","""
        Con kính lạy Hoàng thiên Hậu thổ, ngài Thổ công, Thổ địa, Long mạch cùng chư vị Tôn thần sở tại.

        Hôm nay là {ngày}. Con là {tên}, đứng lễ tại khu đất {nơi}, xin kính trình việc {việc}.

        Vì công việc phải đào đất, đặt móng, dựng xây, chúng con kính dâng hương lễ, xin phép chư vị được động thổ và tiến hành công trình. Kính cáo các bậc tiền chủ, hậu chủ từng cư ngụ nơi đây, xin cùng chứng biết.

        Cúi mong công trình từ buổi khởi đầu đến ngày hoàn tất được thuận hòa, thợ thuyền bình an. Chúng con xin giữ gìn an toàn, không làm tổn hại nhà cửa và sinh hoạt của lân cận.

        Việc khởi công đã kính trình, cúi xin chấp thuận.
        """),
        Rite("Nhập trạch · Thần linh","House","Trình việc về ở nhà mới","","""
        Con kính lạy chư vị Thần linh, Thổ địa và Táo quân cai quản ngôi nhà này.

        Hôm nay, {ngày}, con là {tên}, cùng gia đình chuyển đến {nơi}. Nay kính dâng lễ nhập trạch, xin được vào nhà mới, nhóm bếp, an cư và phụng thờ tiên tổ tại đây.

        Nhờ công sức của nhiều người, gia đình đã có mái nhà để sớm tối sum vầy. Chúng con xin kính cáo chư vị từ nay gia quyến về ở, mong được che chở, trong nhà êm ấm, ra vào bình an.

        Xin cho chúng con biết quý nơi ở mới, giữ nếp nhà và hòa hiếu với xóm giềng. Kính xin chư vị thụ hưởng và chứng lễ nhập trạch.
        """),
        Rite("Nhập trạch · Gia tiên","Tea","Kính rước tổ tiên về nơi thờ mới","","""
        Kính thưa ông bà tổ tiên, các bậc sinh thành đã khuất cùng chư vị hương linh nội ngoại.

        Hôm nay, {ngày}, con cháu chúng con do {tên} đại diện đã chuyển về nhà mới tại {nơi}. Bàn thờ gia tiên đã được an trí, nay chúng con kính dâng hương hoa, trà nước, xin rước tổ tiên về nơi thờ tự mới.

        Dẫu đổi chỗ ở, con cháu không quên gốc tích quê nhà. Xin ông bà về chứng cho lòng thành, từ nay đến những tuần hương, ngày giỗ và lễ Tết, con cháu lại được kính mời sum họp tại đây.

        Chúng con nguyện giữ gìn gia phong, để đời sau còn biết công đức người đi trước. Kính mời gia tiên an vị.
        """)
    ]
}

struct RiteShelf: View {
    let x: Day
    var body:some View {
        SlabList {
            NavigationLink {OfferingCalendar()} label:{ArtRow(art:"Ancestor",title:"Lịch cúng",subtitle:"Ngày sắp tới và đồ cần chuẩn bị")}
            Section {
                ForEach(Rite.all.indices,id:\.self) { i in
                    let r = Rite.all[i]
                    NavigationLink { RiteReader(r:r,x:x) } label: {
                        ArtRow(art:r.icon,title:r.title,subtitle:r.note)
                    }
                }
            } header:{PartTitle("Lễ gia đình · Âm lịch "+x.lunar)}
            footer: { Text("Lời khấn tham khảo biên soạn theo phong tục gia đình Việt. Cách xưng hô và thứ tự hành lễ tùy từng nhà, từng vùng.") }
        }.paper().navigationTitle("Văn khấn")
    }
}

struct RiteReader: View {
    let r:Rite
    let x:Day
    @State private var name = ""
    @State private var place = ""
    @State private var work = ""
    @State private var dated = false
    @State private var size = 20.0
    var words:String {
        let date = dated ? "ngày \(x.ld) tháng \(x.lm)\(x.leap ? " nhuận" : "") năm "+x.yearName : "ngày … tháng … năm …"
        return r.verse.replacingOccurrences(of:"{ngày}",with:date)
            .replacingOccurrences(of:"{việc}",with:work.isEmpty ? "…" : work)
            .replacingOccurrences(of:"{tên}",with:name.isEmpty ? "…" : name)
            .replacingOccurrences(of:"{nơi}",with:place.isEmpty ? "…" : place)
    }
    var ornament:some View {
        HStack(spacing:10) {
            Rectangle().frame(height:1)
            ForEach(0..<3,id:\.self) { i in
                let side:CGFloat = i == 1 ? 10 : 5
                Rectangle().frame(width:side,height:side).rotationEffect(.degrees(45))
            }
            Rectangle().frame(height:1)
        }.foregroundStyle(Color(red:0.67,green:0.45,blue:0.16))
    }
    var body:some View {
        ScrollView {
            VStack(spacing:16) {
            DisclosureGroup {
                VStack(spacing:12) {
                    TextField("Họ và tên người khấn",text:$name)
                    TextField("Địa chỉ hành lễ",text:$place)
                    if !r.detail.isEmpty { TextField(r.detail,text:$work) }
                    if r.verse.contains("{ngày}") { Toggle("Dùng ngày âm "+x.lunar+" năm "+x.yearName,isOn:$dated) }
                    Stepper("Cỡ chữ \(Int(size))",value:$size,in:16...34,step:2)
                    Text("Chỉ dùng trong lần đọc này. Kiểm tra thông tin cá nhân trước khi chia sẻ.").font(.footnote).foregroundStyle(Porcelain.quiet).frame(maxWidth:.infinity,alignment:.leading)
                }.textFieldStyle(WellField()).padding(.top,14)
            } label:{Text("Điền tên và chỉnh cỡ chữ").font(.headline).foregroundStyle(.primary)}.tile()
            VStack(spacing:16) {
                PrintMark(r.icon,64)
                Text(r.title).font(titleFace(26)).multilineTextAlignment(.center).foregroundStyle(Color(red:0.5,green:0.09,blue:0.05))
                ornament
                Text(words).font(.system(size:size,design:.serif)).lineSpacing(7).frame(maxWidth:.infinity,alignment:.leading).textSelection(.enabled)
                ornament
            }.foregroundStyle(Color(red:0.22,green:0.13,blue:0.08)).padding(24)
            .background(LinearGradient(colors:[Color(red:1,green:0.97,blue:0.86),Color(red:0.97,green:0.91,blue:0.76)],startPoint:.top,endPoint:.bottom))
            .overlay {
                RoundedRectangle(cornerRadius:18).strokeBorder(Color(red:0.51,green:0.13,blue:0.08),lineWidth:3)
                RoundedRectangle(cornerRadius:12).strokeBorder(Color(red:0.7,green:0.49,blue:0.17),lineWidth:1).padding(7)
            }.clipShape(RoundedRectangle(cornerRadius:18)).slab(in:RoundedRectangle(cornerRadius:18),depth:6)
            }.pageEdge()
        }.paper().scrollDismissesKeyboard(.interactively)
        .navigationTitle("Văn khấn").navigationBarTitleDisplayMode(.inline)
        .toolbar { ShareLink(item:r.title+"\n\n"+words) }
    }
}