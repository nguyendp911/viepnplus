import Foundation
for n in Day.range {
    let d = Day(n)
    precondition(d.ld > 0 && d.ld <= 30 && d.hours.count == 6)
    precondition(Day(d.date).id == n)
    precondition(Day.from(d.ly,d.lm,d.ld,d.leap) == d)
}
let tet = Day.from(2024,1,1,false)!
precondition(tet.label=="10/2/2024" && tet.name=="Giáp Thìn")
let a = Day.from(2025,6,1,true)!
let anniversary = Reminder(start:a.id,mode:6)
precondition(anniversary.occurs(Day.from(2026,6,1,false)!))
precondition(!Reminder(start:Day.from(2025,6,1,false)!.id,mode:6).occurs(a))
print("Passed all", Day.range.count, "days and recurrence checks")
