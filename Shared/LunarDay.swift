import Foundation

extension Day {
    /// Length of this lunar month, 29 or 30 days.
    var monthDays:Int {max(29,Almanac.shared.months[row+1][0]-month[0])}
    var phase:Double {Day.phase(ld,of:monthDays)}
    static func phase(_ n:Int,of length:Int)->Double {2*Double.pi*Double(n-1)/Double(max(1,length))}
    var moonName:String {
        switch ld {
        case 1:return "Trăng mới"
        case 2...6:return "Trăng lưỡi liềm"
        case 7,8:return "Trăng thượng huyền"
        case 9...13:return "Trăng sắp tròn"
        case 14...16:return "Trăng tròn"
        case 17...21:return "Trăng sau rằm"
        case 22,23:return "Trăng hạ huyền"
        default:return "Trăng cuối tháng"
        }
    }
    /// Today counts, so on the first or the fifteenth this is the day itself.
    var nextMoon:Day {(0...16).map{Day(id+$0)}.first{$0.ld==1 || $0.ld==15} ?? self}
    var tetDay:Day {Day(id+tet)}
    static func chi(_ hour:Int)->Int {((hour+1)/2)%12}
    static func span(_ chi:Int)->String {"\((chi*2+23)%24)–\(chi*2+1)h"}
    /// The next lucky two-hour period after the current one, today or tomorrow.
    func luckyAfter(_ hour:Int)->(chi:Int,tomorrow:Bool) {
        let now=Day.chi(hour)
        if hour<23,let i=hours.first(where:{$0>now}) {return (i,false)}
        return (Day(id+1).safe.hours.first ?? 0,true)
    }
}
