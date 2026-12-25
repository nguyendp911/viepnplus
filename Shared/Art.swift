import SwiftUI
let landscapes = ["TrangAn","Rice","HoiAn"]
let places = ["Tràng An","Mù Cang Chải","Hội An"]
let occasionNames = ["Ngày giỗ","Sinh nhật","Kỷ niệm","Lịch hẹn","Ngày rằm","Mùng một","Quà tặng","Nhắc việc","Ghi chú"]
let marks = ["Ancestor","Cake","Rings","Booking","FullMoon","Crescent","Gift","Bell","Journal"]
let jobArt = ["Tea","Shop","Shovel","House","Car","Boat","Contract","Boxes","Scissors"]
let zodiacArt = ["Rat","Buffalo","Tiger","Cat","Dragon","Snake","Horse","Goat","Monkey","Rooster","Dog","Pig"]
extension Day {
    var sign:String { zodiacArt[branch] }
    var yearSign:String { zodiacArt[(ly-4)%12] }
    var festival:String? {
        let traditional = [101:"Tet",102:"Tet",103:"Tet",115:"FullMoon",310:"Drum",415:"Vesak",505:"DoanNgo",715:"Rose",815:"Lantern",1223:"Carp"]
        let solar = [101:"Fireworks",214:"Hearts",308:"Tulips",430:"Palace",501:"Labour",601:"Kite",727:"Medal",902:"Flag",1020:"AoDai",1120:"Teacher",1225:"Christmas"]
        if !leap, let pic = traditional[lm*100+ld] { return pic }
        return solar[m*100+d] ?? (ld==1 ? "Crescent" : ld==15 ? "FullMoon" : nil)
    }
    var scene:Int { (id+90000)%3 }
}
extension Reminder {
    var badge:Int {
        if let category, marks.indices.contains(category) {return category}
        let keys = ["giỗ","sinh nhật","kỷ niệm","hẹn","rằm","mùng","quà","nhắc","ghi chú"]
        return keys.firstIndex(where:{title.localizedCaseInsensitiveContains($0)}) ?? 3
    }
    var art:String { marks[badge] }
}
struct PrintMark:View {
    let name:String
    let size:CGFloat
    init(_ name:String,_ size:CGFloat = 44){self.name = name;self.size = size}
    var body:some View {
        Image(name).resizable().scaledToFit().frame(width:size,height:size).shadow(color:.black.opacity(0.17),radius:size*0.036,y:size*0.029).accessibilityHidden(true)
    }
}
struct Paper:ViewModifier {
    @Environment(\.colorScheme) var scheme
    func body(content:Content)->some View {
        content.scrollContentBackground(.hidden).background((scheme == .dark ? Color(red:0.065,green:0.105,blue:0.1) : Color(red:0.978,green:0.963,blue:0.923)).ignoresSafeArea())
    }
}
extension View {
    func paper()->some View {modifier(Paper())}
    func tile(_ inset:CGFloat = 14)->some View {
        padding(inset).background(Color(uiColor:.secondarySystemGroupedBackground),in:RoundedRectangle(cornerRadius:21,style:.continuous))
    }
}
