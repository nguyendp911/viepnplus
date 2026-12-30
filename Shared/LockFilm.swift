import Foundation

/// Ten pictures in a font, one for every last digit of a timer. Tests/LockFilm.py draws them.
enum LockFilm:String,CaseIterable {
    case flame="Flame",wave="Wave",rays="Rays",heart="Heart",orbit="Orbit",needle="Needle",petals="Petals",stars="Stars",rain="Rain",flies="Flies"
    var font:String {"VieLock"+rawValue}
    /// Width of a picture for a height of one.
    var wide:CGFloat {
        switch self {
        case .wave:return 2
        case .petals,.stars,.rain,.flies:return 2.35
        default:return 1
        }
    }
    /// What drifts behind the words in this season, as on the moving wallpaper.
    static func season(_ d:Day)->LockFilm {
        if d.tet<=1 || (14...16).contains(d.ld) {return .stars}
        if d.tet<=30 || (d.lm==1 && !d.leap) {return .petals}
        return (3...11).contains(d.m) ? .flies:.stars
    }
    /// The moment a picture counts down to. Whole tens keep the pictures in step when iOS turns to the next entry.
    static func goal(_ now:Date,_ shift:Double=0)->Date {
        Date(timeIntervalSinceReferenceDate:(now.timeIntervalSinceReferenceDate/10).rounded(.up)*10+93_600+shift)
    }
}
