import SwiftUI

struct Lettering:Codable {
    var phrase = ""
    var face = 0
    var ink = 0
    var scale = 0.104
    var tilt = -5.0
    var x = 0.5
    var y = 0.31
    var raised = true
    static let key = "lockLettering"
    static let faces = ["Tròn xinh","Nét bút","Thanh lịch","Phấn màu","Tạp chí","Nét đậm","Cổ điển","Máy chữ","Chữ nghiêng","Bút lông","Mảnh","Bản rộng","Tròn nghiêng","Chân đậm","Nét hẹp","Mã nghiêng"]
    static let swatches:[(name:String,color:Color)] = [
        ("Trắng",.white),
        ("Vàng",Color(red:1,green:0.84,blue:0.35)),
        ("Hồng",Color(red:1,green:0.62,blue:0.73)),
        ("Ngọc",Color(red:0.53,green:1,blue:0.86)),
        ("Xanh",Color(red:0.66,green:0.84,blue:1)),
        ("Tím",Color(red:0.86,green:0.72,blue:1)),
        ("Đỏ",Color(red:0.93,green:0.27,blue:0.16)),
        ("Mực",Color(red:0.02,green:0.14,blue:0.18)),
        ("Cam",.orange),
        ("Xanh lơ",.cyan),
        ("Chàm",.indigo),
        ("Xanh lá",.green),
        ("Hồng đậm",.pink),
        ("Nâu",.brown),
        ("Vàng tươi",.yellow),
        ("Đen",.black)
    ]
    static let palette = swatches.map { $0.color }
    static let samples = ["Bình an nhé ♡","Nắng trong tim","Vạn sự như ý","Thương mình hơn","Chào ngày mới!","An nhiên","Có hẹn với mùa xuân","Hôm nay thật xinh","Nhà là nơi để về","Mơ một giấc xanh","Tết về rồi!","Hẹn nhau ở Hội An",
        "Xuân sang ngõ",
        "Tết đoàn viên",
        "Lộc đầy nhà",
        "An khang thịnh vượng",
        "Vạn điều may",
        "Năm mới rạng rỡ",
        "Khai xuân đón lộc",
        "Phúc đến muôn nhà",
        "Tết này về nhé",
        "Bếp nhà đỏ lửa",
        "Mừng tuổi mới",
        "Hoa nở đón xuân",
        "Cứ bước tiếp",
        "Mình làm được",
        "Chậm thôi cũng được",
        "Bắt đầu từ hôm nay",
        "Tin vào mình",
        "Từng chút mỗi ngày",
        "Dám mơ lớn",
        "Vững lòng nhé",
        "Cứ đi rồi sẽ tới",
        "Học thêm một điều",
        "Hết mình hôm nay",
        "Ngày mai lại thử",
        "Có nhau là nhà",
        "Nhớ mẹ nấu cơm",
        "Ba là điểm tựa",
        "Mình về nhà thôi",
        "Để dành một cái ôm",
        "Yêu những điều nhỏ bé",
        "Nhà mình vui quá",
        "Cảm ơn vì có bạn",
        "Nắm tay thật lâu",
        "Thương từ cái nhìn đầu",
        "Hẹn nhau cuối tuần",
        "Bên nhau bình yên",
        "Hít thở thật sâu",
        "Một ngày dịu dàng",
        "Ngủ ngon nhé",
        "Dành giờ cho mình",
        "Ngồi nghe mưa rơi",
        "Nắng ghé bên thềm",
        "Trà thơm sáng sớm",
        "Hôm nay nghỉ chút",
        "Lòng nhẹ như mây",
        "Thả trôi âu lo",
        "Một góc yên tĩnh",
        "Đủ đầy trong tim",
        "Hà Nội vào thu",
        "Huế thương",
        "Sài Gòn thức giấc",
        "Đà Lạt sớm mai",
        "Hẹn mùa sen nở",
        "Gió về miền Tây",
        "Một thoáng Tràng An",
        "Biển xanh gọi mình",
        "Lên đường thôi",
        "Qua miền nắng gió",
        "Theo cánh én về",
        "Chạm mây Tây Bắc"]
    static func read(_ raw:String)->Self {
        guard let s = try? JSONDecoder().decode(Self.self,from:Data(raw.utf8)),faces.indices.contains(s.face),palette.indices.contains(s.ink) else {return Self()}
        return s
    }
    static var current:Self {read(UserDefaults.standard.string(forKey:key) ?? "")}
    static func font(_ i:Int,_ size:CGFloat)->Font {
        switch i {
        case 0:return .system(size:size,weight:.heavy,design:.rounded)
        case 1:return .custom("Noteworthy-Bold",fixedSize:size)
        case 2:return .custom("Georgia-BoldItalic",fixedSize:size)
        case 3:return .custom("ChalkboardSE-Bold",fixedSize:size)
        case 4:return .custom("Didot-Bold",fixedSize:size)
        case 5:return .system(size:size,weight:.black).width(.compressed)
        case 6:return .system(size:size,weight:.semibold,design:.serif)
        case 7:return .system(size:size,weight:.bold,design:.monospaced)
        case 8:return .custom("AvenirNext-BoldItalic",fixedSize:size)
        case 10:return .system(size:size,weight:.light)
        case 11:return .system(size:size,weight:.bold).width(.expanded)
        case 12:return .system(size:size,weight:.medium,design:.rounded).italic()
        case 13:return .system(size:size,weight:.black,design:.serif)
        case 14:return .system(size:size,weight:.medium).width(.condensed)
        case 15:return .system(size:size,weight:.regular,design:.monospaced).italic()
        default:return .custom("SnellRoundhand-Bold",fixedSize:size)
        }
    }
}

struct WordMark:View {
    let style:Lettering
    let size:CGSize
    var body:some View {
        if !style.phrase.isEmpty {
            let fs = size.width*style.scale
            let angle = abs(style.tilt)*Double.pi/180
            let width = size.width*0.85*(1-abs(style.x-0.5)*0.94)
            let margin = width*sin(angle)/2+fs*0.82+8
            let color = Lettering.palette[style.ink]
            Text(style.phrase).font(Lettering.font(style.face,fs)).lineLimit(1)
                .minimumScaleFactor(0.24).allowsTightening(true)
                .foregroundStyle(LinearGradient(colors:[style.raised ? .white : color,color,color],startPoint:.top,endPoint:.bottom))
                .frame(width:width)
                .shadow(color:style.raised ? color.opacity(0.78) : .clear,radius:0,y:1)
                .shadow(color:.black.opacity(0.6),radius:style.raised ? 2 : 1,y:style.raised ? 3 : 1)
                .shadow(color:style.raised ? color.opacity(0.48) : .clear,radius:8)
                .rotationEffect(.degrees(style.tilt))
                .position(x:width/2+fs*0.22+(size.width-width-fs*0.44)*style.x,y:margin+(size.height-2*margin)*style.y)
        }
    }
}
struct LetterStudio:View {
    @Binding var style:Lettering
    @Binding var typing:Bool
    @State private var topic = 0
    private let topics = ["Gợi ý","Tết","Động lực","Yêu thương","Thư giãn","Việt Nam"]
    @FocusState private var writing:Bool
    var body:some View {
        VStack(alignment:.leading,spacing:13) {
            HStack {
                Label("Sticker chữ",systemImage:"textformat").font(.headline)
                Spacer()
                if !style.phrase.isEmpty { Button("Gỡ chữ") { style.phrase = ""; writing = false } }
            }
            HStack {
                TextField("Viết lời nhắn của bạn",text:$style.phrase)
                    .textFieldStyle(.roundedBorder).focused($writing).submitLabel(.done)
                    .onChange(of:style.phrase) { _,s in
                        let clean = String(s.replacingOccurrences(of:"\n",with:" ").prefix(32))
                        if s != clean {style.phrase = clean}
                    }
                if writing { Button("Xong") { writing = false } }
            }
            Picker("Chủ đề câu chữ",selection:$topic) {
                ForEach(topics.indices,id:\.self) { i in Text(topics[i]).tag(i) }
            }.pickerStyle(.menu)
            ScrollView(.horizontal,showsIndicators:false) {
                HStack {
                    ForEach(Lettering.samples.indices.filter { $0 / 12 == topic },id:\.self) { i in
                        Button { style.phrase = Lettering.samples[i]; style.face = i % Lettering.faces.count; writing = false } label: {
                            Text(Lettering.samples[i]).font(Lettering.font(i % Lettering.faces.count,18)).padding(.horizontal,14).frame(height:42)
                                .foregroundStyle(wheat).background(pine,in:Capsule())
                        }.buttonStyle(.plain)
                    }
                }
            }.id(topic)
            if !style.phrase.isEmpty {
                fonts
                colors
                Toggle("Chữ nổi ánh sáng",isOn:$style.raised)
                line("Cỡ chữ",$style.scale,0.055...0.20)
                line("Độ nghiêng",$style.tilt,-30...30)
                line("Ngang",$style.x,0...1)
                line("Dọc",$style.y,0...1)
                Button("Đặt lại kiểu chữ") { style = Lettering(phrase:style.phrase) }
            }
        }.padding(.vertical,6).onChange(of:writing) { _,isEditing in typing = isEditing }
    }
    var fonts:some View {
        ScrollView(.horizontal,showsIndicators:false) {
            HStack {
                ForEach(Lettering.faces.indices,id:\.self) { i in
                    Button { style.face = i } label: {
                        VStack {
                            Text("Việt").font(Lettering.font(i,24)).frame(height:36)
                            Text(Lettering.faces[i]).font(.caption2)
                        }.frame(width:92,height:68)
                        .background(style.face == i ? vermilion.opacity(0.16) : Color.secondary.opacity(0.08),in:RoundedRectangle(cornerRadius:14))
                    }.buttonStyle(.plain)
                }
            }
        }
    }
    var colors:some View {
        ScrollView(.horizontal,showsIndicators:false) {
            HStack(spacing:7) {
                ForEach(Lettering.palette.indices,id:\.self) { i in
                    Button {style.ink = i} label: {
                        Circle().fill(Lettering.palette[i]).overlay(Circle().stroke(.gray.opacity(0.35)))
                            .frame(width:32,height:32).padding(4)
                            .overlay(Circle().stroke(style.ink == i ? vermilion : Color.clear,lineWidth:2))
                    }.accessibilityLabel(Lettering.swatches[i].name)
                }
            }.padding(2)
        }
    }
    func line(_ name:String,_ binding:Binding<Double>,_ range:ClosedRange<Double>)->some View {
        HStack {
            Text(name).frame(width:84,alignment:.leading)
            Slider(value:binding,in:range).accessibilityLabel(name)
        }.font(.subheadline)
    }
}