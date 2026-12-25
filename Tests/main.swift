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

for year in 1900...2100 {
    let start = Day(vn.date(from:DateComponents(year:year,month:1,day:1))!)
    var d = start.followingTerm
    var ids = Set<Int>()
    while d.y == year {
        precondition(d.termStart == d && d.crossing.count == 5)
        precondition(d.followingTerm.id > d.id && d.followingTerm.termID == (d.termID+1)%24)
        ids.insert(d.termID)
        d = d.followingTerm
    }
    precondition(ids.count == 24)
}
print("All 24 solar terms verified for each year 1900-2100")

// Old exports omit leadMinutes. Preserve them and round-trip every supported lead.
let oldData = try JSONEncoder().encode(anniversary)
let restored = try JSONDecoder().decode(Reminder.self, from:oldData)
precondition(restored.leadMinutes == nil && restored == anniversary)
for minutes in [0,5,15,30,60] {
    var alert = restored
    alert.leadMinutes = minutes
    let encoded = try JSONEncoder().encode(alert)
    let decoded = try JSONDecoder().decode(Reminder.self, from:encoded)
    precondition(decoded == alert)
}
print("Reminder backup compatibility verified")
