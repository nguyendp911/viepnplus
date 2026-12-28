import Foundation

/// A day of worship with what to prepare. The list is a common starting point; every family has its own way.
struct Offering:Identifiable {
    let day:Int
    let title:String
    let art:String
    let items:[String]
    /// Position in Rite.all, when a prayer text fits.
    var rite:Int?
    var id:String {String(day)+title}

    static let monthly=["Hương, đèn hoặc nến","Hoa tươi","Nước sạch","Trái cây theo mùa","Trầu cau","Trà hoặc rượu"]
    private static let yearly:[Int:(String,String,[String],Int?)]=[
        115:("Rằm tháng Giêng","FullMoon",["Hương, hoa, đèn nến","Mâm cơm cúng gia tiên","Xôi hoặc bánh chưng","Trái cây","Trầu cau, trà rượu"],1),
        303:("Tết Hàn thực","Tea",["Bánh trôi","Bánh chay","Hương, hoa tươi","Nước sạch, trầu cau"],nil),
        505:("Tết Đoan ngọ","DoanNgo",["Rượu nếp hoặc cơm rượu","Bánh tro","Mận, vải và trái cây mùa hè","Hương, hoa tươi","Nước sạch"],nil),
        715:("Vu Lan · Rằm tháng Bảy","Rose",["Mâm cơm cúng gia tiên","Hương, hoa, đèn nến","Mâm chúng sinh: cháo loãng, gạo, muối","Bỏng ngô, khoai, bánh kẹo","Trái cây"],1),
        815:("Tết Trung thu","Lantern",["Bánh nướng, bánh dẻo","Mâm ngũ quả","Đèn lồng cho trẻ nhỏ","Hương, hoa tươi","Trà"],1),
        1223:("Ông Công Ông Táo","Carp",["Cá chép sống hoặc cá giấy","Mũ, áo ông Táo","Mâm cơm hoặc xôi, gà","Hoa tươi, trái cây","Hương, trầu cau, trà rượu"],6)]
    static func on(_ d:Day)->Offering? {
        if !d.leap,let special=yearly[d.lm*100+d.ld] {
            return Offering(day:d.id,title:special.0,art:special.1,items:special.2,rite:special.3)
        }
        // The last evening of the lunar year, whether the month has 29 or 30 days.
        let next=Day(d.id+1)
        if next.lm==1 && next.ld==1 && !next.leap {
            return Offering(day:d.id,title:"Tất niên · Giao thừa",art:"Tet",items:["Mâm cơm tất niên","Mâm ngũ quả","Bánh chưng hoặc bánh tét","Hoa đào, hoa mai hoặc hoa tươi","Mâm lễ giao thừa","Hương, đèn nến"],rite:5)
        }
        if d.lm==1 && d.ld==1 && !d.leap {
            return Offering(day:d.id,title:"Mùng một Tết",art:"Tet",items:["Mâm cơm đầu năm","Bánh chưng hoặc bánh tét","Mâm ngũ quả","Hoa tươi","Hương, đèn nến","Trầu cau, trà rượu"],rite:0)
        }
        if d.ld==1 {return Offering(day:d.id,title:"Mùng một tháng \(d.lm)",art:"Crescent",items:monthly,rite:0)}
        if d.ld==15 {return Offering(day:d.id,title:"Rằm tháng \(d.lm)",art:"FullMoon",items:monthly,rite:1)}
        return nil
    }
    static let memorial=["Món người đã khuất thích ăn","Mâm cơm cúng","Hương, hoa tươi, đèn nến","Trái cây","Trầu cau, trà rượu","Báo giờ cho họ hàng"]
    /// Fixed days and the family's own giỗ, in order.
    static func upcoming(_ from:Day,days:Int,events:[Reminder])->[Offering] {
        let deaths=events.filter{$0.money==nil && ($0.category==0 || ($0.category==nil && $0.title.localizedCaseInsensitiveContains("giỗ")))}
        return (from.id..<from.id+days).filter(Day.range.contains).flatMap{id->[Offering] in
            let d=Day(id)
            let family=deaths.filter{$0.occurs(d)}.map{Offering(day:id,title:$0.title.isEmpty ? "Ngày giỗ":$0.title,art:"Ancestor",items:memorial,rite:3)}
            return family+(on(d).map{[$0]} ?? [])
        }
    }
}
