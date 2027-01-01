import Foundation
setvbuf(stdout,nil,_IONBF,0)
/// Optimised builds drop the words of a failed check, so this one says where it stopped.
func precondition(_ ok:@autoclosure ()->Bool,_ note:@autoclosure ()->String="",line:Int=#line) {
    if ok() {return}
    print("FAILED Tests/main.swift:\(line) \(note())")
    exit(1)
}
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

let reference = Day.from(2026,1,1,false)!
let now = reference.date.addingTimeInterval(10*3600)
let parsed = VietDraft.parse("Nhắc tôi đóng tiền điện ngày 15 hằng tháng lúc 8 giờ",now:now)!
precondition(parsed.title=="đóng tiền điện" && parsed.mode==3 && Day(parsed.start).d==15 && parsed.hour==8)
precondition(VietDraft.parse("Họp ngày mai lúc 3 giờ chiều",now:now)?.hour==15)
precondition(VietDraft.parse("Gọi nhà ngày mai lúc 19:35",now:now)?.minute==35)
precondition(VietDraft.parse("Họp ngày 31/02/2026 lúc 9h",now:now)==nil)
precondition(VietDraft.parse("Họp ngày mai lúc 25h",now:now)==nil)
var firstTask = Reminder(start:reference.id,hour:9)
firstTask.duration = 60
var secondTask = Reminder(start:reference.id,hour:9,minute:45)
let busyDay = DayPlan(reference,[firstTask,secondTask])
precondition(busyDay.clashes.count==2 && busyDay.slots(from:540,length:30).first==615)
secondTask.completed = [reference.id]
precondition(DayPlan(reference,[firstTask,secondTask]).clashes.isEmpty)
precondition(secondTask.nextOpen(reference)==nil)
let overnight = Reminder(start:reference.id-1,hour:23,minute:50)
precondition(!DayPlan(reference,[overnight]).free(0,15))
precondition(LeavePlan.suggestions(reference,budget:2).allSatisfy{$0.leave.count<=2 && $0.total>=3})
print("Planner: Vietnamese input, recurring dates, conflicts, completion and leave checked")

precondition(lunarYearName(1992) == "Nhâm Thân")
precondition(lunarYearName(1996) == "Bính Tý")
precondition(lunarYearName(1984) == "Giáp Tý")
for year in 1900...2100 {
    precondition(lunarYearName(year) == stems[(year+6)%10]+" "+animals[(year+8)%12])
}
let nhamThan = Day.from(1992,1,1,false)!
precondition(nhamThan.label=="4/2/1992" && nhamThan.yearName=="Nhâm Thân")
precondition(Day(nhamThan.id-1).yearName=="Tân Mùi")
print("Can chi 1900-2100 checked, including 1992 and its lunar new year boundary")

let meeting=VietDraft.parse("Họp thứ hai hằng tuần lúc 9h trong 45 phút nhắc trước 15 phút",now:now)!
precondition(meeting.title=="Họp" && meeting.mode==2 && Day(meeting.start).week==0 && meeting.minutes==45 && meeting.leadMinutes==15)
let late=VietDraft.parse("Tưới cây sau 30 phút",now:reference.date.addingTimeInterval(23*3600+45*60))!
precondition(late.start==reference.id+1 && late.clock==15)
let lunarTask=VietDraft.parse("Chuẩn bị lễ rằm hằng tháng lúc 7h",now:now)!
precondition(lunarTask.mode==5 && Day(lunarTask.start).ld==15 && lunarTask.title=="Chuẩn bị lễ")
precondition(VietDraft.parse("Họp mai lúc 9h trong 25 giờ",now:now)==nil)
precondition(VietDraft.parse("Họp mai lúc 9h nhắc trước 7 phút",now:now)==nil)
let laterBlock=Reminder(start:meeting.start+7,hour:9)
let advice=ScheduleAdvice(meeting,events:[meeting,laterBlock],now:now)
precondition(advice.checked==5 && advice.conflicts.map{$0.id}==[laterBlock.start] && !advice.alternatives.isEmpty)
precondition(advice.alternatives.allSatisfy{$0+45<=540 || $0>=570})
precondition(ScheduleAdvice(meeting,events:[meeting],now:now).conflicts.isEmpty)
print("Planner: lunar recurrence, advance alerts, relative times and alternative slots passed")

var careTest=TreeCare()
careTest.visit(100)
careTest.visit(100)
precondition(careTest.days==1 && careTest.blooms==1)
for task in [0,0,1,2,2,7] {careTest.finish(task,on:100)}
precondition(careTest.completed(100)==3 && careTest.blooms==2)
careTest.visit(102)
precondition(careTest.completed(102)==0 && careTest.blooms==3)
for d in 103...118 {careTest.visit(d)}
let savedCare=try! JSONEncoder().encode(careTest)
let restoredCare=try! JSONDecoder().decode(TreeCare.self,from:savedCare)
precondition(restoredCare==careTest && restoredCare.species==6 && restoredCare.blooms==19)
print("Tree care visits, daily tasks, rewards, unlocks and persistence passed")

for kind in 0..<3 {
    var buddy=ViePet(kind:kind)
    let t=buddy.touched
    precondition(buddy.care(0,t) && !buddy.care(0,t))
    precondition(buddy.care(1,t) && buddy.art=="VieBuddy"+String(kind*3+1))
    precondition(buddy.care(2,t) && !buddy.care(1,t))
    precondition(buddy.asleep && buddy.at(t.addingTimeInterval(1800)).energy==100)
    precondition(buddy.at(t.addingTimeInterval(86400)).food==0)
    let data=try! JSONEncoder().encode(buddy)
    let copy=try! JSONDecoder().decode(ViePet.self,from:data)
    precondition(copy==buddy && copy.points==3 && copy.art=="VieBuddy"+String(kind*3+2))
    for i in 1...7 {precondition(buddy.care(0,t.addingTimeInterval(Double(i)*1800)))}
    precondition(buddy.level==2)
}
print("Pet care, cooldowns, naps, poses, levels and saved state passed")

var companion=ViePet(kind:2)
let greeted=companion.touched
precondition(companion.stroke(greeted))
precondition(companion.displayPose=="BuddyFace7" && companion.joy==73)
precondition(!companion.stroke(greeted))
precondition(companion.stroke(greeted.addingTimeInterval(2)) && companion.joy==73)
precondition(companion.at(greeted.addingTimeInterval(1802)).greeting==nil)
precondition(companion.care(2,greeted.addingTimeInterval(10)))
precondition(!companion.stroke(greeted.addingTimeInterval(20)))
print("Pet care gestures and affection cooldown passed")

var regular=Reminder(start:reference.id,title:"Đón bé",mode:1,hour:7)
regular.completed=[reference.id]
regular.member="Bố"
var early=Reminder(start:reference.id,title:"Đặt xe",hour:6)
early.priority=true
let archive=Reminder(start:reference.id-1,title:"Hôm qua")
let pool=[archive,regular,early]
let planRows=PlanEntry.rows(pool,today:reference,filter:0,query:"")
precondition(planRows.map{$0.id}==[early.id,regular.id,archive.id])
precondition(planRows[1].due==reference.id+1 && planRows[2].due==nil)
precondition(PlanEntry.rows(pool,today:reference,filter:1,query:"").count==2)
precondition(PlanEntry.rows(pool,today:reference,filter:2,query:"").first?.id==early.id)
precondition(PlanEntry.rows(pool,today:reference,filter:3,query:"Bố").first?.id==regular.id)
precondition(regular.next(Day.range.upperBound+1)==nil)
print("Planner: next unfinished date, filtering, ordering and end of calendar passed")

let boundary=Day.range.upperBound
let boundaryTask=Reminder(start:boundary,mode:6)
precondition(boundaryTask.next(boundary)==boundary)
precondition(boundaryTask.next(boundary+1)==nil)
var finished=Reminder(start:reference.id,title:"Đã trả tiền",hour:8)
finished.completed=[reference.id]
precondition(PlanEntry.rows([finished],today:reference,filter:0,query:"").first?.due==nil)
precondition(PlanEntry.rows([finished],today:reference,filter:1,query:"").first?.due==reference.id)
print("Planner: completed one-off events and final supported date passed")

var paws=PawMotion()
paws.trigger(4,target:1,back:0.25)
for _ in 0..<45 {paws.advance(1/30,asleep:false,still:false,rabbit:false)}
precondition(abs(paws.x-paws.radius)<0.03 && abs(paws.z-0.25)<0.03)
paws.trigger(5)
var peakJump=0.0
for _ in 0..<35 {paws.advance(1/30,asleep:false,still:false,rabbit:false);peakJump=max(peakJump,paws.height)}
precondition(peakJump>0.6 && paws.height==0)
paws.trigger(2)
for _ in 0..<65 {paws.advance(1/30,asleep:false,still:false,rabbit:true)}
precondition(abs(paws.x)<0.03 && paws.action==0)
paws.trigger(5)
paws.advance(0.03,asleep:true,still:false,rabbit:true)
precondition(paws.height==0 && paws.action==0)
print("Pet care 3D locomotion, jump, return and sleep passed")

for k in 0..<3 {
    let now=Date()
    var sample=ViePet(kind:k)
    let prefix="Pal3D\(k)_"
    precondition(sample.lockAsset==prefix+"0")
    precondition(sample.stroke(now) && sample.lockAsset==prefix+"1")
    precondition(sample.stroke(now.addingTimeInterval(2)) && sample.lockAsset==prefix+"5")
    precondition(sample.care(0,now.addingTimeInterval(3)) && sample.lockAsset==prefix+"2")
    precondition(sample.care(1,now.addingTimeInterval(4)) && sample.lockAsset==prefix+"3")
    precondition(sample.at(now.addingTimeInterval(1804)).lockAsset==prefix+"0")
    precondition(sample.care(2,now.addingTimeInterval(5)) && sample.lockAsset==prefix+"4")
}

for k in 0..<3 {
    var pal=ViePet(kind:k)
    let now=Date()
    for j in 0..<8 {
        let t=now.addingTimeInterval(Double(j)*2)
        precondition(pal.leap(t) && pal.leapRight==(j%2==0))
        precondition(!pal.leap(t) && pal.points==0 && pal.joy==68)
        precondition(pal.lockAsset=="Pal3D"+String(k)+"_5")
    }
    precondition(!pal.at(now.addingTimeInterval(1814)).leaping)
    precondition(pal.care(2,now.addingTimeInterval(20)) && !pal.leaping)
    precondition(!pal.leap(now.addingTimeInterval(25)))
    precondition(pal.leap(now.addingTimeInterval(1820)) && !pal.asleep)
}
print("Pet care: repeat hops, cooldowns, rest and waking passed")

func verifyFamily() throws {
    let dad=Kin(name:"Sơn",sex:.male)
    let mom=Kin(name:"Hà",sex:.female)
    let old=Data(#"[{"id":"31935123-BFB3-4714-BF17-A78662E4810E","name":"Lan","parent":"\#(mom.id.uuidString)"}]"#.utf8)
    let lan=try JSONDecoder().decode([Kin].self,from:old)[0]
    var g=try KinGraph([lan,dad,mom])
    precondition(g.relation(from:lan,to:mom)=="Mẹ")
    g=try KinGraph(g.joining(lan,dad,.father))
    g=try KinGraph(g.joining(dad,mom,.partner))
    let son=Kin(name:"Con",birthday:300,sex:.male)
    var daughter=Kin(name:"Diệp",birthday:900,sex:.female)
    daughter.portrait=Data([1,2,3,4])
    g=try KinGraph(g.joining(lan,son,.child))
    g=try KinGraph(g.joining(lan,daughter,.child))
    var edited=g.byID[lan.id]!
    edited.sex = .female
    g=try KinGraph(g.changing(edited))
    let first=g.byID[son.id]!,second=g.byID[daughter.id]!
    precondition(g.levels[son.id]==3 && g.siblings(of:first).count==1)
    precondition(g.summary(g.route(first,g.byID[dad.id]!))=="Ông ngoại")
    precondition(g.summary(g.route(first,second))=="Em gái")
    precondition(g.byID[mom.id]?.spouse==dad.id)
    let roundtrip=try JSONDecoder().decode([Kin].self,from:JSONEncoder().encode(g.people))
    precondition(roundtrip==g.people)
    var blank=second;blank.portrait=nil
    let merged=try g.merging([blank])
    precondition(merged.byID[second.id]?.portrait==daughter.portrait)
    func invalid(_ operation:()throws->[Kin]) {
        do { _=try KinGraph(operation());fatalError("Invalid kin accepted") } catch {}
    }
    invalid {try g.joining(mom,first,.parent)}
    invalid {try g.joining(lan,lan,.partner)}
    invalid {try g.joining(lan,dad,.father)}
    invalid {try g.joining(first,second,.partner)}
    invalid {try g.joining(first,g.byID[lan.id]!,.sibling)}
    invalid {[lan]}
    invalid {[dad,dad]}
    let unlinked=try KinGraph(g.unlink(g.byID[dad.id]!,g.byID[mom.id]!))
    precondition(unlinked.byID[mom.id]?.spouse==nil && unlinked.byID[dad.id]?.spouse==nil)
    let after=try KinGraph(g.removing(mom.id))
    precondition(after.byID[lan.id]?.parent==dad.id && after.byID[lan.id]?.firstRole == .father)
    precondition(after.byID[dad.id]?.spouse==nil)
    let sibling=Kin(name:"Hùng")
    let joined=try KinGraph(g.joining(edited,sibling,.sibling))
    precondition(joined.byID[sibling.id]?.siblings?.contains(lan.id)==true)
    print("Kin: legacy data, dual parents, sibling, spouse, generations, route, portrait, cycle, unlink and removal passed")
}
try verifyFamily()

func dailyLearningChecks(){
    let sentences=KoreanPhrase.all
    precondition(sentences.count==380 && Set(sentences.map(\.id)).count==380)
    precondition(Set(sentences.map(\.topic)).count==19)
    precondition(sentences.allSatisfy{!$0.reading.isEmpty && !$0.translation.isEmpty && $0.hangul.unicodeScalars.contains{(0xAC00...0xD7A3).contains(Int($0.value))}})
    for start in [Day.range.lowerBound,-1000,0,20814,Day.range.upperBound-380] {
        precondition(Set((0..<380).map{KoreanPhrase.forDay(Day(start+$0)).id}).count==380)
    }
    let local=Day(20814)
    let next=Day(local.date.addingTimeInterval(86400))
    precondition(KoreanPhrase.forDay(local).matches("힘내세요"))
    precondition(KoreanPhrase.forDay(local).matches("co len"))
    precondition(KoreanPhrase.forDay(local) != KoreanPhrase.forDay(next))
    precondition(KoreanPhrase.forDay(local)==KoreanPhrase.forDay(Day(local.date.addingTimeInterval(86399))))
    print("Korean: 380 distinct daily sentences, 19 topics, rollover and search passed")
    let stages:[(Int,LeafAge)]=[(-1,.spring),(0,.spring),(29,.spring),(30,.green),(179,.green),(180,.gold),(364,.gold),(365,.amber),(1094,.amber),(1095,.copper),(8000,.copper)]
    for (n,expected) in stages {precondition(LeafAge.at(20814-n,on:20814)==expected)}
    print("Leaf age: all five palettes and aging boundaries passed")
}
dailyLearningChecks()

func deskDates() {
    func day(_ y:Int,_ m:Int,_ d:Int)->Day {Day(vn.date(from:DateComponents(year:y,month:m,day:d))!)}
    let now=day(2026,12,28)
    let week=DeskModel(kind:.coast,today:now).focus
    precondition(week==day(2027,1,2))
    precondition(DeskModel(kind:.coast,today:Day(week.id+1)).focus.id==week.id+1)
    precondition(DeskModel(kind:.tet,today:now).focus==day(2027,2,6))
    precondition(DeskModel(kind:.lanterns,today:now).focus==day(2027,1,1))
    let leap=day(2000,2,29)
    precondition(DeskModel.nextBirthday(leap,from:now)==day(2027,2,28))
    precondition(DeskModel.nextBirthday(leap,from:day(2027,3,1))==day(2028,2,29))
    precondition(DeskModel.nextBirthday(now,from:now)==now)
    for i in 0..<390 {
        let d=Day(now.id+i)
        let moon=DeskModel(kind:.moon,today:d).focus
        precondition(moon.ld==15 && (0...29).contains(moon.id-d.id))
        for h in 0...23 {
            let slot=DeskModel.goodHour(d,h)
            precondition(slot.day.hours.contains(slot.branch))
            precondition(slot.active==d.hours.contains(((h+1)/2)%12))
        }
    }
    let last=now.date.addingTimeInterval(86399)
    for hourly in [true,false] {
        let dates=DeskModel.dates(now:last,hourly:hourly)
        precondition(dates[0]==last && dates[1]==Day(now.id+1).date)
        precondition(dates==dates.sorted() && Set(dates).count==dates.count)
    }
    precondition(DeskKind.allCases.count==9 && Set(DeskKind.allCases.map(\.art)).count==9)
    print("Desk: dates, midnight, leap birthday, weekend, holidays and 9360 hourly slots passed")
}
deskDates()

func atelierChecks(){
    let day=Day(20814)
    var gifts=AtelierRewards()
    for i in 0..<12 {
        let d=day.id+i
        gifts.visit(d,done:i,flowers:i,hearts:i)
        gifts.visit(d,done:0,flowers:0,hearts:0)
        precondition(gifts.claim(d)==i && gifts.claim(d)==nil && gifts.claim(d-1)==nil)
    }
    precondition(gifts.earned.count==8 && gifts.streak==12 && gifts.visits==12)
    gifts.visit(day.id+13,done:0,flowers:0,hearts:0)
    precondition(gifts.streak==1 && gifts.longest==12 && gifts.claim(day.id+13)==0)
    precondition(AtelierKind.allCases.count==9 && AtelierStyle.art.count==AtelierStyle.objects.count)
    var d=AtelierData()
    let morning=day.date.addingTimeInterval(7*3600)
    let test=Reminder(start:day.id,title:"Birthday",mode:1,hour:8,member:"Test")
    let hidden=AtelierMoment.agenda([test],on:morning,privateNames:false)
    precondition(hidden.allSatisfy{$0.member.isEmpty && $0.label != test.title})
    d.agenda=AtelierMoment.agenda([test],on:morning,privateNames:true)
    precondition(d.upcoming(morning)?.day==day && d.upcoming(day.date.addingTimeInterval(20*3600))?.day==Day(day.id+1))
    d.style.started=morning;d.style.destination=morning.addingTimeInterval(100)
    precondition(d.clock(morning).2==1 && d.clock(morning.addingTimeInterval(50)).2==0.5 && d.clock(morning.addingTimeInterval(120)).2==0)
    precondition(Set((0...365).map{AtelierData.season(Day(day.id+$0))})==Set([0,1,2,3]))
    for kind in AtelierKind.allCases {
        let dates=d.dates(kind,now:morning)
        precondition(dates.first==morning && dates==dates.sorted() && Set(dates).count==dates.count)
    }
    print("Atelier: 9 kinds, 12 gifts, 8 medals, privacy, timing and seasons passed")
}
atelierChecks()

func checkLife() {
    let d=Day(20815)
    var sample=Reminder(start:d.id,title:"Coffee",money:-35000,leaveBefore:30,lifeArea:1)
    precondition(sample.validPremiumFields)
    sample.leaveBefore=1500
    precondition(!sample.validPremiumFields)
    sample.leaveBefore=nil
    sample.money=Int.min
    precondition(!sample.validPremiumFields)
    let rows=LifePlanner.rotation(day:d.id,pattern:[3,0,1],hours:[0,6,14,22],span:6,length:8,extra:30)
    precondition(rows.count==4 && rows[0].minutes==510 && rows.first?.shiftBatch==rows.last?.shiftBatch)
    precondition(LifePlanner.summary([rows[0]],from:d.id+1)[0]==390)
    let requests=[WorkRequest(title:"A",minutes:30,urgent:false,deadline:d.id),WorkRequest(title:"B",minutes:30,urgent:true,deadline:d.id)]
    let proposal=LifePlanner.pack(requests,around:[Reminder(start:d.id,title:"busy",hour:8,duration:60)],from:d.date)
    precondition(proposal.0.map(\.title)==["B","A"] && proposal.0.map(\.clock)==[540,570])
    let scanned=LifePlanner.scan("Tiệc cưới\nNgày 07 tháng 02 năm 2027 lúc 17:30",base:d)
    precondition(scanned.clock==1050 && LifePlanner.korea(Day(scanned.start))=="Seollal · 설날")
    let a=CloudChange(id:scanned.id,stamp:d.date,source:"a",row:scanned)
    let b=CloudChange(id:a.id,stamp:d.date.addingTimeInterval(2),source:"b",row:nil)
    precondition(CloudChange.merge([a],[b])==[b] && CloudChange.merge([b],[a])==[b])
    print("Vie3: agenda, midnight shifts, priority, text extraction, Korea and iCloud reconciliation passed")
}
checkLife()

for species in 0..<3 {
    for fps in [15,30,60] {
        var walk=PawMotion()
        var minX=0.0,maxX=0.0,peak=0.0
        var seen=Set<Int>()
        for frame in 0..<(fps*16) {
            walk.advance(1.0/Double(fps),asleep:false,still:false,rabbit:species==2,dog:species==1)
            if frame==fps/2 {precondition(abs(walk.x)>0.45)}
            minX=min(minX,walk.x);maxX=max(maxX,walk.x);peak=max(peak,walk.height)
            seen.insert(walk.beat.rawValue)
            precondition(abs(walk.x)<=walk.radius+0.001 && walk.height>=0 && walk.height<1)
        }
        precondition(minX < -1 && maxX>1 && peak>0.48 && seen.count==PawMotion.Beat.allCases.count)
        walk.trigger(6)
        precondition(walk.dancing)
        walk.advance(0.05,asleep:true,still:false,rabbit:species==2)
        precondition(walk.x==0 && walk.height==0 && !walk.dancing)
        for _ in 0..<180 {walk.advance(1.0/30,asleep:false,still:true,rabbit:species==2)}
        precondition(walk.x==0 && walk.height==0 && walk.speed==0)
    }
}
print("Autoplay: 3 species at 15, 30 and 60 Hz, sleep and reduced motion passed")

// Public holidays: the announced 2027 breaks, days in lieu and the new holidays.
do {
    func id(_ y:Int,_ m:Int,_ d:Int)->Int {Day(vn.date(from:DateComponents(year:y,month:m,day:d))!).id}
    let y27=PublicHoliday.offs(2027)
    for d in 4...10 {precondition(y27[id(2027,2,d)] != nil || Day(id(2027,2,d)).week>=5)}
    precondition(y27[id(2027,2,3)]==nil && y27[id(2027,2,11)]==nil)
    precondition(y27[id(2027,9,2)] != nil && y27[id(2027,9,3)] != nil && y27[id(2027,9,1)]==nil && y27[id(2027,9,6)]==nil)
    precondition(y27[id(2027,4,16)]=="Giỗ Tổ Hùng Vương" && y27[id(2027,5,3)]=="Nghỉ bù Quốc tế Lao động")
    precondition(y27[id(2027,7,27)] != nil && y27[id(2027,11,24)] != nil && PublicHoliday.offs(2026)[id(2026,7,27)]==nil)
    let breaks=LeavePlan.suggestions(Day(id(2027,1,2)),budget:0)
    precondition(breaks.first!.total==7 && breaks.first!.id==id(2027,2,4))
    precondition(breaks.contains{$0.id==id(2027,4,30) && $0.total==4} && breaks.contains{$0.id==id(2027,9,2) && $0.total==4})
    for y in 2025...2099 {
        let list=PublicHoliday.offs(y)
        precondition(list.count>=11 && list.values.filter{$0=="Quốc khánh"}.count==2)
    }
    print("Public holidays: 2027 notice, days in lieu and 2025-2099 passed")
}
// Alerts: a daily chore must not crowd out a memorial months away.
do {
    let start=Date(timeIntervalSince1970:1_800_000_000)
    let chore=UUID(),giỗ=UUID(),bill=UUID()
    var slots=(0..<68).map{AlertSlot(time:start.addingTimeInterval(Double($0)*86400),item:chore,day:$0,vital:false)}
    for lead in [0,1,7] {slots.append(AlertSlot(time:start.addingTimeInterval(Double(200-lead)*86400),item:giỗ,day:200,vital:true))}
    slots.append(AlertSlot(time:start.addingTimeInterval(120*86400),item:bill,day:120,vital:false))
    let result=AlertQueue.pick(slots,limit:20)
    let items=result.chosen.map{slots[$0].item}
    precondition(items.count==20 && items.filter{$0==giỗ}.count==3 && items.filter{$0==bill}.count==1)
    precondition(result.missed==start.addingTimeInterval(16*86400))
    precondition(zip(result.chosen,result.chosen.dropFirst()).allSatisfy{slots[$0].time<=slots[$1].time})
    precondition(AlertQueue.pick(Array(slots.prefix(5)),limit:20).missed==nil)
    let many=(0..<100).map{AlertSlot(time:start.addingTimeInterval(Double($0)*60),item:UUID(),day:0,vital:true)}
    precondition(AlertQueue.pick(many,limit:56).chosen.count==56 && AlertQueue.pick([],limit:56).chosen.isEmpty)
    print("Alert queue: memorials kept, every item represented, first gap reported")
}
// Wallet: weekly entries count each time, groups and older data.
do {
    let first=Day.from(2027,1,1,false)!.first
    var weekly=Reminder(start:first-30,title:"Đi chợ",mode:2);weekly.money = -500_000;weekly.spend=3
    var rent=Reminder(start:first-200,title:"Tiền nhà",mode:3);rent.money = -6_000_000;rent.spend=1
    var pay=Reminder(start:first+4,title:"Lương");pay.money=20_000_000
    let lines=Wallet.month([weekly,rent,pay,Reminder(start:first)],of:Day(first))
    precondition(Wallet.earned(lines)==20_000_000 && [8_000_000,8_500_000].contains(Wallet.spent(lines)))
    precondition(Wallet.byGroup(lines).map(\.group)==[1,3] && Set(lines.map(\.id)).count==lines.count)
    precondition(weekly.validPremiumFields)
    weekly.spend=99
    precondition(!weekly.validPremiumFields && Wallet.icons.count==Wallet.groups.count)
    print("Wallet: repeats, groups and limits passed")
}
// Offerings: each lunar month has both days, Tết eve is found in short and long months.
do {
    let from=Day.from(2027,1,1,false)!
    let list=Offering.upcoming(from,days:384,events:[Reminder(start:from.id-300,title:"Giỗ ông",mode:6,category:0)])
    precondition(list.contains{$0.title=="Giỗ ông"} && list.first!.title=="Mùng một Tết")
    precondition(list.filter{$0.title.hasPrefix("Tất niên")}.count==1 && list.filter{$0.title=="Ông Công Ông Táo"}.count==1)
    precondition(Set(list.map(\.id)).count==list.count && list.allSatisfy{!$0.items.isEmpty})
    for y in 1901...2099 {precondition(Offering.on(Day(Day.from(y,1,1,false)!.id-1))?.title=="Tất niên · Giao thừa")}
    print("Offerings: monthly days, festivals, Tết eve and family memorials passed")
}
// Full backup: round trip, large file, damage, truncation and unsafe names.
do {
    let fm=FileManager.default
    let dir=fm.temporaryDirectory.appendingPathComponent(UUID().uuidString,isDirectory:true)
    try fm.createDirectory(at:dir,withIntermediateDirectories:true)
    defer{try? fm.removeItem(at:dir)}
    precondition(BackupPack.crc(Data("123456789".utf8))==0xCBF43926)
    let movie=dir.appendingPathComponent("a.mov"),pack=dir.appendingPathComponent("x.viepn"),out=dir.appendingPathComponent("out")
    let bytes=Data((0..<2_500_000).map{UInt8(truncatingIfNeeded:$0 &* 31)})
    try bytes.write(to:movie)
    let w=try BackupPack.Writer(pack)
    try w.add("lich/ViePN.json",data:Data("[]".utf8))
    try w.add("album/ABC-1.mov",file:movie)
    try w.add("giong/empty.m4a",data:Data())
    try w.finish()
    let list=try BackupPack.scan(pack)
    precondition(list.map(\.path)==["lich/ViePN.json","album/ABC-1.mov","giong/empty.m4a"] && list[1].size==2_500_000)
    for (i,want) in [Data("[]".utf8),bytes,Data()].enumerated() {
        try BackupPack.extract(list[i],from:pack,to:out)
        let got=try Data(contentsOf:out)
        precondition(got==want)
    }
    var damaged=try Data(contentsOf:pack)
    let good=damaged
    damaged[damaged.count/2]^=1
    try damaged.write(to:pack)
    var refused=false
    do {try BackupPack.extract(list[1],from:pack,to:out)} catch {refused=true}
    precondition(refused && !fm.fileExists(atPath:out.path))
    for cut in [0,5,40,good.count/2,good.count-1] {
        try good.prefix(cut).write(to:pack)
        precondition((try? BackupPack.scan(pack))==nil || cut==good.count)
    }
    for bad in ["../x.json","album/../x.jpg","album/.hidden.jpg","album/a/b.jpg","album/x.exe","/etc/a.json","khac/a.json","album/","lich/a.jpg"] {precondition(BackupPack.parse(bad)==nil)}
    print("Full backup: round trip, checksum, truncation and unsafe names passed")
}
// Film music: right length, no clipping, audible throughout, silent ending, story length.
do {
    let film=FilmMusic.blend(seconds:20,voice:nil,music:true)
    precondition(film.count==20*FilmMusic.rate && film.allSatisfy{$0.isFinite && abs($0)<=0.98})
    for s in 0..<18 {
        let part=film[(s*FilmMusic.rate)..<((s+1)*FilmMusic.rate)]
        precondition((part.reduce(Float(0)){$0+$1*$1}/Float(part.count)).squareRoot()>0.01)
    }
    precondition(abs(film.last!)<0.001 && FilmMusic.render(seconds:0).isEmpty)
    let voice=[Float](repeating:0.1,count:FilmMusic.rate*3)
    precondition(FilmMusic.blend(seconds:2,voice:voice,music:true).count==2*FilmMusic.rate)
    precondition(FilmMusic.pace(scenes:10,voice:nil)==2 && FilmMusic.pace(scenes:10,voice:35)==4 && FilmMusic.pace(scenes:3,voice:400)==6 && FilmMusic.pace(scenes:0,voice:9)==2)
    print("Film music: length, loudness, ending and pacing passed")
}

do {
    let today=Day.from(2026,11,20,false)!
    precondition(today.label=="28/12/2026" && today.monthDays==30 && today.nextMoon.lunar=="1/12" && today.nextMoon.id-today.id==11)
    precondition(today.tet==40 && today.tetDay.lunar=="1/1" && today.name=="Bính Tý")
    precondition(Day.chi(23)==0 && Day.chi(0)==0 && Day.chi(1)==1 && Day.chi(9)==5 && Day.chi(12)==6 && Day.span(0)=="23–1h" && Day.span(6)=="11–13h")
    precondition(today.hours==[0,1,3,6,8,9])
    precondition(today.luckyAfter(9)==(6,false) && today.luckyAfter(11)==(8,false))
    let late=today.luckyAfter(20)
    precondition(late.tomorrow && late.chi==Day(today.id+1).hours[0] && today.luckyAfter(23).tomorrow)
    for i in 0..<400 {
        let d=Day(today.id+i)
        precondition(d.ld<=d.monthDays && (29...30).contains(d.monthDays) && [1,15].contains(d.nextMoon.ld))
    }
    let task=Reminder(start:today.id-7,title:"Tưới cây",mode:1,hour:8,category:7)
    var meeting=Reminder(start:today.id,title:"Họp nhóm",hour:10,minute:30)
    meeting.completed=[today.id]
    let far=Reminder(start:today.id+3,title:"Khám răng",hour:9)
    let events=[far,meeting,task]
    var board=PlanBoard.make(events,from:today,names:true)
    let now=today.date.addingTimeInterval(9*3600)
    precondition(board.on(today).map(\.title)==["Tưới cây","Họp nhóm"] && board.on(today).map(\.done)==[false,true])
    precondition(board.until==today.id+13 && board.rows.count==16 && board.on(today)[1].clock=="10:30")
    precondition(board.upcoming(now).first?.day==today.id+1)
    precondition(board.upcoming(now).filter{!$0.task}.map(\.title)==["Khám răng"])
    let hidden=PlanBoard.make(events,from:today,names:false)
    precondition(Set(hidden.rows.map(\.title))==["Nhắc việc","Lịch cá nhân"])
    let first=board.on(today)[0].id
    precondition(board.flip(first)==true && board.on(today)[0].done && board.flip("không có")==nil)
    let merged=PlanBoard.apply([first:true,board.on(today)[1].id:false,"rác|1":true,far.id.uuidString+"|\(today.id)":true],to:events)
    precondition(merged[2].completed==[today.id] && merged[1].completed==[] && merged[0]==far)
    precondition(PlanBoard.make(merged,from:today,names:true).on(today).map(\.done)==[true,false])
    precondition(PlanBoard.apply([:],to:events)==events && PlanBoard.apply([first:false],to:events)==events)
    let crowd=(0..<30).map{Reminder(start:today.id,title:"Việc \($0)",mode:1,hour:$0%24)}
    let full=PlanBoard.make(crowd,from:today,names:true)
    precondition(full.rows.count==150 && full.until==today.id+4)
    precondition(full.today(now,3).count==3 && full.ticks(now).count<=40 && full.ticks(now)==full.ticks(now).sorted())
    let coded=try! JSONDecoder().decode(PlanBoard.self,from:JSONEncoder().encode(board))
    precondition(coded==board)
    print("Widgets: lucky hours, moon days, plan rows, privacy, ticks and merge passed")
}

// Tet book: seasons, sums, notes, wallet lines and the way back, restore.
do {
    let first=TetBook.first(2027)!,today=first.id-39
    precondition(first.label=="6/2/2027" && TetBook.season(Day(today))==2027 && TetBook.season(Day(first.id+14))==2027 && TetBook.season(Day(first.id+31))==2028)
    for y in 1901...2099 {
        let list=TetBook.starter(y)
        precondition(list.count==18 && Set(list.map(\.id)).count==18)
        let kitchen=Day(TetBook.first(y)!.id-list.first{$0.title.hasPrefix("Cúng ông Công")}!.before)
        precondition(kitchen.ld==23 && kitchen.lm==12)
    }
    precondition(TetBook.starter(2027,today:first.id-5).allSatisfy{(1...5).contains($0.before)})
    let need=TetBook.change([200_000,200_000,100_000,1_000_000,50_000,30_500])
    precondition(need.notes.map{"\($0.note)x\($0.count)"}==["500000x2","200000x2","100000x1","50000x1","20000x1","10000x1"] && need.rest==500)
    var book=TetBook()
    var na=Lixi(year:2027,name:"Bé Na",amount:200_000)
    let tom=Lixi(year:2026,name:"Bé Tôm",amount:100_000,done:true,day:today-330)
    let hai=Lixi(year:2027,name:"Bác Hai",amount:300_000,received:true,done:true,day:first.id)
    book.gifts=[na,tom,hai,Lixi(year:2026,name:" bé na ",amount:150_000,done:true,day:today-330)]
    precondition(book.carried(to:2027).map(\.name)==["Bé Tôm"] && book.before("BÉ NA",2027,received:false)?.amount==150_000)
    let other=Reminder(start:today,title:"Khám răng")
    var events=book.written([na.id,hai.id],into:[other],today:today)
    precondition(events.count==2 && events[0]==other && events[1].money==300_000 && events[1].spend==nil && events[1].id==hai.id)
    na.done=true;na.day=first.id;book.gifts[0]=na
    events=book.written([na.id],into:events,today:today)
    precondition(events.count==3 && events[2].money == -200_000 && events[2].spend==7 && events[2].validPremiumFields && events[2].alerts.isEmpty)
    precondition(Wallet.spent(Wallet.month(events,of:first))==200_000 && Wallet.earned(Wallet.month(events,of:first))==300_000)
    events[2].money = -250_000;events[2].start=first.id+1
    book=book.following(events)
    precondition(book.gifts[0].amount==250_000 && book.gifts[0].day==first.id+1 && book.given(2027)==250_000 && book.received(2027)==300_000)
    book.gifts.removeFirst()
    events=book.written([na.id],into:events,today:today)
    precondition(!events.contains{$0.id==na.id})
    // A chore: reminded, ticked in the plan, paid, undone.
    var tree=TetTask(year:2027,title:"Mua đào",group:1,before:5,cost:400_000,remind:true)
    book.tasks=[tree]
    events=book.written([tree.id],into:events,today:today)
    var row=events.firstIndex{$0.id==tree.id}!
    precondition(events[row].start==first.id-5 && events[row].money==nil && events[row].alerts==[0] && events[row].category==7)
    events[row].completed=[first.id-5]
    book=book.following(events)
    precondition(book.tasks[0].done && book.tasks[0].day==first.id-5)
    events=book.written([tree.id],into:events,today:first.id-5)
    row=events.firstIndex{$0.id==tree.id}!
    precondition(events[row].money == -400_000 && events[row].spend==8 && events[row].alerts.isEmpty && book.shopping(2027,done:true)==400_000)
    precondition(book.following(events)==book)
    book.tasks[0].done=false;book.tasks[0].day=nil
    events=book.written([tree.id],into:events,today:today)
    precondition(events.first{$0.id==tree.id}!.money==nil && events.first{$0.id==tree.id}!.start==first.id-5 && events.first{$0.id==tree.id}!.alerts==[0])
    events.removeAll{$0.id==tree.id}
    precondition(!book.following(events).tasks[0].remind)
    tree=book.tasks[0];book.wallet=false
    precondition(book.written([hai.id],into:events,today:today).allSatisfy{$0.id != hai.id})
    let copy=try! JSONDecoder().decode(TetBook.self,from:JSONEncoder().encode(book))
    precondition(copy==book && TetBook().adding(book).gifts==book.gifts && book.adding(book)==book)
    precondition((try? JSONDecoder().decode(TetBook.self,from:Data(#"{"gifts":[{"id":"\#(UUID().uuidString)","year":2027,"name":"x","group":9,"amount":1,"received":false,"done":false}]}"#.utf8)))==nil)
    precondition((try? JSONDecoder().decode(TetBook.self,from:Data("{}".utf8)))==TetBook())
    print("Tet book: seasons, notes, wallet, plan, undo and restore passed")
}
// Tet card: every second can be drawn, the same second is the same picture, the music fits.
do {
    for photos in 0...6 {
        let show=TetShow(photos:photos)
        precondition(show.bursts.allSatisfy{$0.time>TetShow.Burst.rise && $0.time<show.length-1} && show.cues(3).allSatisfy{$0.time<show.length})
        var seen=Set<Int>()
        for n in 0...Int(show.length*20) {
            let t=Double(n)/20
            for p in [show.title(t),show.year(t),show.frame(t),show.wish(t),show.branch(t),show.lantern(t)] {
                precondition([p.x,p.y,p.scale,p.turn].allSatisfy(\.isFinite) && (0...1).contains(p.alpha))
            }
            let now=show.photo(t)
            precondition((0...1).contains(now.mix) && now.next<max(1,photos) && now.now<=now.next)
            if show.frame(t).alpha==1 {seen.insert(now.now)}
            precondition(show.fireworks(t).allSatisfy{$0.x.isFinite && $0.y.isFinite && $0.r>=0 && $0.wide>0})
        }
        precondition(seen.count==photos)
        precondition(show.fireworks(2).count==show.fireworks(2).count && show.fireworks(show.length).count<900)
        precondition(show.wish(show.length).alpha==1 && show.title(show.length).alpha==1 && show.frame(show.length).alpha==0)
    }
    let show=TetShow(photos:1)
    let tune=FilmMusic.festive(seconds:show.length,bursts:show.bursts.map{($0.time,$0.reach/380)})
    precondition(tune.count==Int(show.length*Double(FilmMusic.rate)) && tune.allSatisfy{$0.isFinite && abs($0)<=0.87} && abs(tune.last!)<0.001)
    for s in 0..<Int(show.length)-1 {
        let part=tune[(s*FilmMusic.rate)..<((s+1)*FilmMusic.rate)]
        precondition((part.reduce(Float(0)){$0+$1*$1}/Float(part.count)).squareRoot()>0.05)
    }
    print("Tet card: running order, photos, fireworks and music passed")
}

// Printed pages. Real fonts live on the phone; here letters have a rough width.
let ruler:PrintMeasure={text,l,width in
    let letter=l.size*0.52+l.track
    var lines=0,widest:CGFloat=0
    for part in text.components(separatedBy:"\n") {
        var used:CGFloat=0;lines+=1
        for word in part.split(separator:" ") {
            let w=CGFloat(word.count)*letter
            if used>0 && used+letter+w>width {widest=max(widest,used);used=w;lines+=1} else {used+=(used>0 ? letter:0)+w}
        }
        widest=max(widest,used)
    }
    return CGSize(width:widest,height:CGFloat(lines)*l.size*1.2+CGFloat(max(0,lines-1))*l.lead)
}
do {
    func at(_ m:Int,_ d:Int,_ y:Int=2026)->Int {Day(vn.date(from:DateComponents(year:y,month:m,day:d))!).id}
    let long=String(repeating:"Một ngày rất dài với nhiều chuyện để kể. ",count:120)
    var photos=[BookPhoto]()
    for i in 0..<73 {photos.append(BookPhoto(key:.album(UUID()),day:at(1+i%11,1+i%27),caption:i%4==0 ? String(long.prefix(180)):"",aspect:[0.45,0.75,1,1.33,1.78,2.4][i%6],favorite:i%9==0))}
    photos.append(BookPhoto(key:.album(UUID()),day:at(5,5,2025)))
    let notes=(0..<9).map{BookNote(day:at(3,1+$0),title:"Ngày thứ \($0)",body:$0==4 ? long:"Ghi chú ngắn")}+[BookNote(day:at(12,24),title:"Chỉ có ghi chú")]
    let letters=[BookLetter(who:"",body:long+"\n\n"+long,day:at(6,1)),BookLetter(who:"Bắp",body:"Một dòng",day:at(1,1,2027))]
    for size in BookSize.allCases {
        let plan=MemoryBookPlan(year:2026,options:BookOptions(title:String(repeating:"Tên sách dài ",count:6),owner:"Nhà An",preface:String(long.prefix(900)),size:size),photos:photos,notes:notes,letters:letters,measure:ruler)
        let pages=plan.pages(),sheet=CGRect(origin:.zero,size:size.points)
        precondition(pages.count%4==0)
        var shown=[PictureKey:Int](),words=""
        for (n,page) in pages.enumerated() {
            for op in page.ops {
                if case .picture(let key,let box,_)=op {
                    if n>0 {shown[key,default:0]+=1;precondition(sheet.contains(box) && box.width>20 && box.height>20)}
                }
                if case .text(let text,_,_,let box,_)=op {
                    precondition(sheet.insetBy(dx:-0.6,dy:-0.6).contains(box),"Chữ ra ngoài trang \(n): "+text.prefix(40))
                    words+=text+" "
                }
            }
        }
        // Every photo of the year once, none from another year, and no letter loses a sentence.
        precondition(shown.count==73 && shown.values.allSatisfy{$0==1})
        precondition(words.components(separatedBy:"nhiều chuyện").count-1>=3*120-3)
        precondition(!words.contains("Một dòng") && words.contains("Chỉ có ghi chú"))
    }
    let empty=MemoryBookPlan(year:2026,options:BookOptions(),photos:[],notes:[],letters:[],measure:ruler).pages()
    precondition(empty.count%4==0)
    print("Memory book: every photo once, text inside the page, pages in fours passed")
}
do {
    var people=[UUID:Kin](),order=[UUID]()
    func person(_ name:String,_ year:Int,_ sex:KinSex)->UUID {
        let p=Kin(name:name,birthday:Day(vn.date(from:DateComponents(year:year,month:3,day:4))!).id,sex:sex);people[p.id]=p;order.append(p.id);return p.id
    }
    func wed(_ a:UUID,_ b:UUID) {people[a]!.spouse=b;people[b]!.spouse=a}
    func grow(_ a:UUID,_ b:UUID,_ year:Int,_ depth:Int) {
        guard depth>0 else{return}
        for i in 0..<(2+(order.count*7)%5) {
            let boy=(order.count+i)%2==0,c=person("Nguyễn \(order.count)",year+25+i,boy ? .male:.female)
            people[c]!.parents=[KinParent(id:a,role:.father),KinParent(id:b,role:.mother)]
            if (order.count+i)%3 != 0 {let w=person("Lê \(order.count)",year+26+i,boy ? .female:.male);wed(c,w);grow(boy ? c:w,boy ? w:c,year+25+i,depth-1)}
        }
    }
    let first=person("Nguyễn Cả",1902,.male),wife=person("Trần Hai",1904,.female)
    wed(first,wife);grow(first,wife,1902,4)
    let lone=person("Người chưa nối",1950,.unspecified)
    _=lone
    let graph=try KinGraph(order.map{people[$0]!})
    for options in [TreeOptions(),TreeOptions(paper:.a1,portraits:false,couplet:false),TreeOptions(style:.jade,paper:.roll)] {
        let plan=TreePlan(graph,options:options,measure:ruler)
        precondition(plan.cards.count==graph.people.count && Set(plan.cards.map{$0.person.id}).count==graph.people.count)
        for (i,a) in plan.cards.enumerated() {for b in plan.cards.dropFirst(i+1) where abs(a.y-b.y)<20 {precondition(abs(a.x-b.x)>=TreePlan.cardWidth,"Hai thẻ chồng nhau")}}
        let level=Dictionary(uniqueKeysWithValues:plan.cards.map{($0.person.id,$0.y)})
        for p in graph.people {for q in p.parents {precondition(level[q.id]!<level[p.id]!)}}
        let sheet=plan.sheet(),size=sheet.page.size,edge=TreePlan.tileEdge
        precondition(max(size.width,size.height)<=14_400)
        let t=TreePlan.tiles(size),paper=t.turned ? CGSize(width:TreePlan.tilePaper.height,height:TreePlan.tilePaper.width):TreePlan.tilePaper
        precondition(t.list.count==t.rows*t.columns)
        precondition(t.scale>=0.88 && t.scale<=1)
        precondition(t.list.map{$0.origin.x}.max()!+paper.width-2*edge>=size.width*t.scale-0.01 && t.list.map{$0.origin.y}.max()!+paper.height-2*edge>=size.height*t.scale-0.01)
    }
    let wall=TreePlan.tiles(CGSize(width:mm(594),height:mm(420)))
    precondition(wall.list.count==4 && wall.scale<0.9)
    let part=TreePlan.branch(graph,graph.children[first]!.first!)!
    precondition(part.people.count<graph.people.count && !part.people.contains{$0.id==first})
    print("Family sheet: \(graph.people.count) people, no overlap, parents above children, A4 tiles cover it")
}
do {
    let now=Day(vn.date(from:DateComponents(year:2026,month:12,day:29))!).date.addingTimeInterval(20*3600)
    let today=Day(now).id
    var rite=Reminder(start:Day.from(1999,11,22,false)!.id,title:"Giỗ ông",mode:6,hour:8,category:0)
    rite.alarm=2
    var daily=Reminder(start:today-3,title:"Uống thuốc",mode:1,hour:21);daily.alarm=1
    var once=Reminder(start:today,title:"Đã qua",hour:7);once.alarm=1
    let plain=Reminder(start:today+1,title:"Không báo",hour:7)
    let list=AlarmPlan.slots([rite,daily,once,plain],now:now,hide:false)
    // 22/11 âm is 30/12/2026: the evening before has just passed, so only the morning rings this year.
    precondition(list.filter{$0.event==rite.id}.map(\.eve)==[false,true,false,true,false])
    precondition(list.filter{$0.event==daily.id}.count==8 && !list.contains{$0.event==once.id || $0.event==plain.id})
    precondition(list==AlarmPlan.slots([rite,daily,once,plain],now:now,hide:false) && Set(list.map(\.id)).count==list.count)
    precondition(AlarmPlan.slots([rite],now:now,hide:true).allSatisfy{!$0.title.contains("ông")})
    var done=daily;done.completed=[today]
    precondition(AlarmPlan.slots([done],now:now,hide:false).first?.day==today+1)
    let ringing=UUID(),stale=UUID()
    let step=AlarmPlan.change(held:[list[0].id,ringing,stale],busy:[ringing],wanted:list)
    precondition(step.cancel==[stale] && step.add.count==list.count-1)
    precondition(AlarmPlan.slots((0..<50).map{var r=Reminder(start:today+1+$0,title:"\($0)");r.alarm=1;return r},now:now,hide:false).count==AlarmPlan.limit)
    let old=try JSONDecoder().decode(Reminder.self,from:JSONEncoder().encode(plain))
    precondition(old.alarm==nil && old==plain)
    print("Alarms: lunar days, evening before, limit, repeat setting and old files passed")
}
do {
    func at(_ y:Int,_ m:Int,_ d:Int,_ h:Double)->HomeMoment {HomeMoment(Day(vn.date(from:DateComponents(year:y,month:m,day:d))!).date.addingTimeInterval(h*3600))}
    let eve=at(2027,2,5,23.9),first=at(2027,2,6,0.01)
    precondition(eve.newYear<0 && eve.newYear > -400 && !eve.fireworks && first.fireworks && !at(2027,2,6,0.3).fireworks)
    precondition(eve.festive && first.festive && at(2027,2,12,9).festive && !at(2027,2,13,9).festive && !at(2027,1,20,9).festive)
    precondition(at(2027,2,4,20).cooking && at(2027,2,5,5).cooking && !at(2027,2,5,20).cooking && !at(2027,1,4,20).cooking)
    precondition(at(2026,12,29,9).bloom==0 && at(2027,1,20,9).bloom<0.5 && at(2027,2,5,9).bloom>0.9 && at(2027,2,6,9).bloom==1 && at(2027,3,20,9).bloom==0)
    // Blossoms only ever open further until the first day.
    let opening=(0...40).map{at(2026,12,29+$0,8).bloom}
    precondition(zip(opening,opening.dropFirst()).allSatisfy{$0<=$1+0.0001})
    precondition(at(2027,3,1,12).height>55 && at(2027,3,1,0).height < -35 && abs(at(2027,3,1,6).height)<0.1)
    // The day has no jump in its light, not even around sunrise and sunset.
    for i in 0..<1439 {
        let a=at(2027,3,1,Double(i)/60).light,b=at(2027,3,1,Double(i+1)/60).light
        precondition(abs(a.lamp-b.lamp)<0.03 && ((a.top-b.top)*(a.top-b.top)).sum()<0.001)
    }
    let full=(0..<30).map{Day(Day.from(2027,8,15,false)!.id-14+$0)}
    precondition(HomeMoment(full[14].date).moon != nil && HomeMoment(full[0].date.addingTimeInterval(3600)).moon==nil)
    precondition(abs(HomeMoment(full[14].date.addingTimeInterval(86_000)).moon!-0.5)<0.08)
    let granddad=Kin(name:"Ông Nội",memorial:Day.from(2015,11,21,false)!.id),other=Kin(name:"Bà",memorial:nil)
    let rite=HomeRite([granddad,other],Day.from(2026,11,21,false)!)
    precondition(rite.today==[granddad.id] && rite.tomorrow.isEmpty && HomeRite([granddad],Day.from(2026,11,20,false)!).tomorrow==[granddad.id])
    precondition(!HomeRite([granddad],Day(granddad.memorial!)).lit)
    for i in 0..<9000 {
        let t=Double(i)*0.1,list=HomeFire.bursts(t)
        precondition(list.count<14 && list.allSatisfy{(0...1080).contains($0.x) && (0...600).contains($0.y)} && HomeFire.flash(t).max()<4)
    }
    precondition(TetShow.sparks(HomeFire.bursts(60),60).count>100 && HomeFire.bursts(910).isEmpty)
    let words=HomeWords.line(at(2026,12,29,9),rite:HomeRite([],.today),names:[:],letters:0,weather:HomeWeather(0),degrees:21)
    precondition(words=="Còn 39 ngày nữa là Tết")
    precondition(HomeLight.at(50).under(HomeWeather(95)).sun.max()<0.1 && HomeWeather(95).storm && HomeWeather(nil).rain==0)
    print("Memory house: light, moon, blossoms, New Year's Eve, memorial days and fireworks passed")
}
do {
    precondition(StoryAsk.all.count==70 && StoryAsk.byKey.count==70 && Set(StoryAsk.all.map(\.ask)).count==70)
    precondition(StoryAsk.chapters.count==StoryAsk.icons.count && StoryAsk.all.allSatisfy{$0.ask.hasSuffix("?") && $0.hint.hasSuffix("?") && !$0.text("bà").contains("{")})
    func date(_ y:Int,_ m:Int,_ d:Int)->Int {Day(vn.date(from:DateComponents(year:y,month:m,day:d))!).id}
    var ong=Kin(name:"Trần Văn Sơn",birthday:date(1950,3,1),sex:.male),ba=Kin(name:"Nguyễn Thu Hà",birthday:date(1954,3,1),sex:.female)
    var con=Kin(name:"Trần Minh An",birthday:date(1985,3,1),sex:.male),chau=Kin(name:"Bảo",birthday:date(2018,3,1))
    ong.spouse=ba.id;ba.spouse=ong.id
    con.parents=[KinParent(id:ong.id,role:.father),KinParent(id:ba.id,role:.mother)]
    chau.parents=[KinParent(id:con.id,role:.father)]
    let graph=try KinGraph([con,ong,ba,chau]),today=date(2026,9,29),week=StoryBook.week(today)
    precondition(Day(StoryBook.monday(week)).week==0 && (0..<7).contains(today-StoryBook.monday(week)))
    var book=StoryBook()
    precondition(book.asked(graph,today:today)==[ong.id,ba.id])
    precondition([ong,ba,con].map{book.call($0,graph,today:today)}==["ông","bà","ba"] && book.call(chau,graph,today:today)=="Bảo")
    book.setCall(ba.id," bà nội ");precondition(book.call(ba,graph,today:today)=="bà nội");book.setCall(ba.id,"");precondition(book.calls.isEmpty)
    // Everybody can be asked for a year without hearing a question twice, spread over all chapters.
    var seen=Set<String>(),chapters=[Int]()
    for w in week..<week+70 {
        let q=book.prompt(ba,graph,week:w)!
        precondition(q==book.prompt(ba,graph,week:w) && !seen.contains(q.key))
        seen.insert(q.key);chapters.append(q.chapter)
        book.add(StoryTake(file:StoryTake.name(ba.id,Int(Day(StoryBook.monday(w)).date.timeIntervalSince1970)+90_000),person:ba.id,key:q.key,ask:q.ask,title:q.title,seconds:60))
        precondition(book.told(ba.id,in:w))
    }
    precondition(seen.count==70 && Set(chapters.prefix(10)).count>=8 && book.prompt(ba,graph,week:week+80)==nil)
    precondition(StoryBook.ordered(book.takes.shuffled()).map{$0.key!}==StoryAsk.all.map(\.key))
    // Tết questions come up before and during Tết.
    let tet=StoryBook().prompt(ong,graph,week:StoryBook.week(date(2027,2,4)))!
    precondition(StoryAsk.byKey[tet.key]!.season.contains(12) || StoryAsk.byKey[tet.key]!.season.contains(1))
    var skip=StoryBook()
    var heard=[skip.prompt(ong,graph,week:week)!.key]
    for _ in 0..<5 {skip.pass(ong.id,heard.last!,week:week);heard.append(skip.prompt(ong,graph,week:week)!.key)}
    precondition(Set(heard).count==6)
    precondition(StoryBook().prompt(chau,graph,week:week).map{!StoryAsk.byKey[$0.key]!.parent}==true)
    skip.own=[.init(person:ong.id,ask:"Con trâu tên gì?")]
    precondition(skip.prompt(ong,graph,week:week)!.key=="own")
    skip.add(StoryTake(file:StoryTake.name(ong.id,1_790_000_000),person:ong.id,key:"own",ask:"Con trâu tên gì?"))
    precondition(skip.own.isEmpty && skip.prompt(ong,graph,week:week)!.key != "own")
    skip.add(StoryTake(file:StoryTake.name(ong.id,1_790_000_100),person:ong.id))
    skip.mark(skip.takes[0].file,true);skip.mark(skip.takes[1].file,true)
    precondition(skip.takes.map(\.keepsake)==[false,true] && StoryBook.keepsake(skip.takes)?.file==skip.takes[1].file)
    // Reminders take turns, name the same question the page will show, and skip a week that is done.
    let now=Day(today).date.addingTimeInterval(8*3600)
    let list=StoryBook().nudges(graph,now:now,weekday:6,hour:9)
    precondition(list.count==6 && list.allSatisfy{$0.time>now && Day($0.time).week==6} && Set(list.map(\.person)).count==2 && list[0].person != list[1].person)
    for n in list {precondition(StoryBook().prompt(graph.byID[n.person]!,graph,week:StoryBook.week(Day(n.time).id))!.ask==n.ask)}
    var told=StoryBook();told.add(StoryTake(file:StoryTake.name(list[0].person,Int(now.timeIntervalSince1970)),person:list[0].person))
    precondition(told.nudges(graph,now:now,weekday:6,hour:9)[0].time>list[0].time)
    told.tellers=[];precondition(told.nudges(graph,now:now,weekday:6,hour:9).isEmpty)
    for bad in ["x.m4a",ong.id.uuidString+".m4a",ong.id.uuidString+"-.m4a",ong.id.uuidString+"-12.mp3",ong.id.uuidString+"-1a.m4a"] {precondition(StoryTake.owner(bad)==nil)}
    let old=ong.id.uuidString+"-1700000000.m4a"
    precondition(skip.shelf([old,skip.takes[0].file,"rác.m4a"]).map(\.ask)==["","Con trâu tên gì?"])
    let copy=try JSONDecoder().decode(StoryBook.self,from:JSONEncoder().encode(skip))
    precondition(copy==skip && skip.adding(copy)==skip && StoryBook().adding(skip).takes==skip.takes)
    precondition(BackupPack.parse("chuyen/ChuyenKe.json")?.part == .stories && BackupPack.parse("chuyen/a.m4a")==nil)
    precondition((try? JSONDecoder().decode(StoryBook.self,from:Data("{}".utf8)))==StoryBook())
    print("Stories: 70 questions, one a week, own questions, reminders, audio book order and restore passed")
}
do {
    let fs=FileManager.default,root=fs.temporaryDirectory.appendingPathComponent("hop-"+UUID().uuidString)
    defer{try? fs.removeItem(at:root)}
    // 1/1 Đinh Mùi is 6/2/2027; the box opens at 0:00 in Vietnam, 17:00 UTC the day before.
    let opening=CapsuleBox.opening(2027)!
    precondition(opening==ISO8601DateFormatter().date(from:"2027-02-05T17:00:00Z")!)
    precondition(!CapsuleBox.isOpen(2027,opening.addingTimeInterval(-1)) && CapsuleBox.isOpen(2027,opening))
    precondition(CapsuleBox.season(opening.addingTimeInterval(-1))==2027 && CapsuleBox.season(opening)==2027 && CapsuleBox.season(opening.addingTimeInterval(40*86400))==2028)
    precondition(CapsuleBox.left(2027,opening.addingTimeInterval(-90061))==(1,1,1,1) && CapsuleBox.left(2027,opening.addingTimeInterval(5))==(0,0,0,0))
    precondition(CapsuleBox.left(2027,opening.addingTimeInterval(-0.4))==(0,0,0,1))
    let jpg=Data([0xFF,0xD8,0xFF,0xE0,1,2,3,4])
    let mum=CapsuleShelf(folder:root.appendingPathComponent("me")),son=CapsuleShelf(folder:root.appendingPathComponent("con"))
    var a=CapsuleNote(year:2027,who:"Mẹ",words:"Năm mới bình an",photos:["AAAAAAAA","BBBBBBBB"],edited:Date(timeIntervalSince1970:1000))
    try mum.write(a,adding:["AAAAAAAA":jpg,"BBBBBBBB":jpg+jpg])
    let b=CapsuleNote(year:2027,who:"Đặng Bảo",words:"",photos:["CCCCCCCC"],edited:Date(timeIntervalSince1970:2000))
    try son.write(b,adding:["CCCCCCCC":jpg])
    // Both send what they have; both end with the same box, and a file opened twice changes nothing.
    let fromMum=try mum.pack(mum.read(),named:CapsuleBox.fileName(2027,"Mẹ"))
    precondition(fromMum.lastPathComponent=="HopTet-2027-Me.viepnhop" && CapsuleBox.fileName(2027,"Đặng Bảo & 🐱")=="HopTet-2027-Dang-Bao.viepnhop")
    let first=try son.take(fromMum),again=try son.take(fromMum)
    precondition(first==[a] && again.isEmpty)
    let all=root.appendingPathComponent("ca-nha.viepnhop");try fs.moveItem(at:son.pack(son.read(),named:"x.viepnhop"),to:all)
    let back=try mum.take(all)
    precondition(back==[b] && mum.read()==son.read() && mum.read().count==2)
    let second=try Data(contentsOf:son.pictures(a)[1])
    precondition(second==jpg+jpg)
    // A newer version replaces the old one with its pictures, an older one is ignored.
    let old=try mum.pack([a],named:"old.viepnhop"),kept=root.appendingPathComponent("old");try fs.moveItem(at:old,to:kept)
    a.words="Sửa lại";a.photos=["BBBBBBBB"];a.edited=CapsuleNote.after(a.edited,Date(timeIntervalSince1970:5));precondition(a.edited.timeIntervalSince1970==1001)
    try mum.write(a)
    precondition(!fs.fileExists(atPath:mum.url(a.file("AAAAAAAA")).path))
    let edit=try son.take(mum.pack([a],named:"n.viepnhop")),stale=try son.take(kept)
    precondition(edit==[a] && stale.isEmpty && son.read().contains(a) && !fs.fileExists(atPath:son.url(a.file("AAAAAAAA")).path))
    // Taking a wish back reaches the other phone.
    let none=a.taken(Date());try mum.write(none)
    let gone=try son.take(mum.pack([none],named:"n.viepnhop"))
    precondition(gone==[none] && !fs.fileExists(atPath:son.url(a.file("BBBBBBBB")).path))
    // Bad files leave the box alone.
    let before=son.read()
    func refused(_ name:String,_ fill:(BackupPack.Writer)throws->Void)throws {
        let f=root.appendingPathComponent(name),w=try BackupPack.Writer(f);try fill(w);try w.finish()
        do {_=try son.take(f);preconditionFailure(name)} catch is BackupPack.Problem {}
        precondition(son.read()==before)
    }
    let c=CapsuleNote(year:2027,who:"Lạ",words:"x",photos:["DDDDDDDD"])
    try refused("backup"){try $0.add("lich/ViePN.json",data:Data("[]".utf8))}
    try refused("no-picture"){try $0.add("hop/"+c.file,data:JSONEncoder().encode(c))}
    try refused("not-jpeg"){try $0.add("hop/"+c.file("DDDDDDDD"),data:Data("<html>".utf8));try $0.add("hop/"+c.file,data:JSONEncoder().encode(c))}
    try refused("other-name"){try $0.add("hop/khac.json",data:JSONEncoder().encode(b))}
    try refused("empty"){_ in}
    let cut=root.appendingPathComponent("cut");try Data(contentsOf:all).dropLast(9).write(to:cut)
    precondition((try? son.take(cut))==nil && son.read()==before)
    for bad in [CapsuleNote(year:2027,who:" ",words:"x"),CapsuleNote(year:2027,who:"A"),CapsuleNote(year:1700,who:"A",words:"x"),CapsuleNote(year:2027,who:"A",photos:["../../ab"]),CapsuleNote(year:2027,who:"A",words:String(repeating:"x",count:1201))] {precondition(!bad.valid)}
    print("Time capsule: opens at Tet midnight, parts from two phones merge both ways, edits, taking back and bad files passed")
}

// Lock screen extras: hours by age, the sun, the year, water, habits, family days and timers.
do {
    let d=Day(vn.date(from:DateComponents(year:2026,month:12,day:30))!)
    precondition(d.yearSpan.day==364 && d.yearSpan.total==365)
    precondition(Day(vn.date(from:DateComponents(year:2028,month:1,day:1))!).yearSpan == (1,366))
    for n in d.id..<(d.id+400) {
        let day=Day(n)
        for birth in 1980..<1992 {
            let good=personalHours(day,birth)
            precondition(good.count>=5 && !good.contains((birth-4+6)%12))
            for hour in 0..<24 {
                let next=LockSpot.next(day,hour,birth)!
                precondition(next.tomorrow ? personalHours(Day(n+1),birth).contains(next.chi):good.contains(next.chi) && next.chi>Day.chi(hour))
            }
        }
        for p in LockSpot.points {let s=day.sun(p.0,p.1);precondition(s.rise>290 && s.rise<400 && s.set>1020 && s.set<1130)}
        precondition(LockSpot.angle(day.joy).truncatingRemainder(dividingBy:45)==0 && LockSpot.angle(day.direction)>=0)
    }
    precondition(LockSpot.angle("Bắc")==0 && LockSpot.angle("Nam")==180 && LockSpot.angle("Tây Bắc")==315)
    // 23:30 in Vietnam is already the next day in Seoul and still the same morning in California.
    let late=d.date.addingTimeInterval(23.5*3600)
    precondition(LockCity.seoul.clock(late)=="01:30" && LockCity.seoul.dayGap(late)==1)
    precondition(LockCity.california.clock(late)=="08:30" && LockCity.california.dayGap(late)==0)
    precondition(LockCity.california.dayGap(d.date.addingTimeInterval(3600))==(-1))
    var c=LockCounts()
    c.drink(-1,on:d.id);precondition(c.cups[d.id]==0)
    for _ in 0..<40 {c.drink(1,on:d.id)}
    precondition(c.cups[d.id]==LockCounts.most)
    c.drink(1,on:d.id+61);precondition(c.cups[d.id]==nil && c.cups[d.id+61]==1)
    for n in [3,2,1] {c.tick(" Đi bộ ",on:d.id-n)}
    precondition(c.streak("Đi bộ",on:d.id)==3 && !c.done("Đi bộ",on:d.id))
    c.tick("Đi bộ",on:d.id);precondition(c.streak("Đi bộ",on:d.id)==4)
    c.tick("Đi bộ",on:d.id-2);precondition(c.streak("Đi bộ",on:d.id)==2 && c.streak("Khác",on:d.id)==0)
    precondition(try! JSONDecoder().decode(LockCounts.self,from:JSONEncoder().encode(c))==c)
    let kin=[Reminder(start:d.id-700,title:"Giỗ bà",mode:6,category:0),Reminder(start:d.id+3,title:"Sinh nhật",mode:4,category:1),Reminder(start:d.id+1,title:"Họp",category:3)]
    let shown=LockMoment.make(kin,from:d,names:true){$0.category ?? 9},hidden=LockMoment.make(kin,from:d,names:false){$0.category ?? 9}
    precondition(shown.count==2 && shown[0].title=="Sinh nhật" && shown[0].day==d.id+3 && shown[1].day>=d.id && Day(shown[1].day).lm==Day(d.id-700).lm)
    precondition(hidden.allSatisfy{LockMoment.names.contains($0.title)})
    let now=Date(timeIntervalSince1970:1_800_000_000)
    var t=TimerClock(begin:now,end:now.addingTimeInterval(1500))
    t.pause(now.addingTimeInterval(600));precondition(t.paused && t.left==900 && t.leftText=="15:00" && abs(t.share-0.4)<0.001)
    precondition(!t.over(now.addingTimeInterval(9000)))
    t.add(5,now.addingTimeInterval(700));precondition(t.left==1200)
    t.resume(now.addingTimeInterval(3600));precondition(!t.paused && t.end==now.addingTimeInterval(4800) && t.total==1800)
    t.pause(now.addingTimeInterval(9999));precondition(!t.paused && t.over(now.addingTimeInterval(9999)))
    t.add(5,now.addingTimeInterval(9999));precondition(t.end==now.addingTimeInterval(10299) && !t.over(now.addingTimeInterval(9999)))
    for _ in 0..<200 {t.add(5,now.addingTimeInterval(9999))}
    precondition(t.end==now.addingTimeInterval(9999+TimerClock.longest))
    precondition(TimerPreset.all.enumerated().allSatisfy{$0.offset==$0.element.id && Double($0.element.minutes)*60<=TimerClock.longest})
    // The Live Photo: time never runs back, comes to rest at the still, and the lock screen's half second is full of motion.
    let seconds=stride(from:0.0,through:LockMotion.length,by:1/Double(LockMotion.rate)).map{LockMotion.scene($0)}
    precondition(zip(seconds,seconds.dropFirst()).allSatisfy{$0<=$1+1e-9} && seconds[0]==0)
    precondition(abs(LockMotion.scene(LockMotion.still)-LockMotion.end)<1e-9 && LockMotion.scene(LockMotion.length)==LockMotion.end)
    precondition(LockMotion.film(0)==1 && LockMotion.film(1.5)==LockMotion.still && LockMotion.film(60)==LockMotion.still && LockMotion.film(-1)==1)
    precondition(LockMotion.scene(LockMotion.still)-LockMotion.scene(LockMotion.film(0))>1.5 && LockMotion.stillFrame==90 && LockMotion.frames==120)
    for m in LockMotion.allCases {
        for t in seconds {let p=m.pose(t);precondition(p.scale>=1 && p.shift<=(p.scale-1)/2+1e-9)}
        precondition(m.pose(LockMotion.end).scale==1 && m.pose(LockMotion.end).shift==0)
        for n in 0..<900 {precondition(m == .season ? m.on(Day(Day.from(2026,1,1,false)!.id+n)) != .season:m.on(.today)==m)}
    }
    let eve=Day(Day.from(2027,1,1,false)!.id-1)
    precondition(eve.tet==1 && LockMotion.season.on(eve) == .fireworks && LockMotion.season.on(Day(eve.id-10)) == .peach && LockMotion.season.on(Day(eve.id+8)) == .apricot)
    precondition(LockFilm.season(eve) == .stars && LockFilm.season(Day(eve.id-10)) == .petals && Set(LockFilm.allCases.map{$0.font}).count==10)
    for second in stride(from:0.0,to:86_400,by:977.3) {
        let from=Date(timeIntervalSinceReferenceDate:820_000_000+second),goal=LockFilm.goal(from)
        // More than a day ahead, and always on a whole ten: every entry shows the same picture at the same moment.
        precondition(goal.timeIntervalSince(from)>=93_600 && goal.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy:10)==0)
    }
    precondition(LockMotion.sunshine.night(1) != nil && LockMotion.sunshine.night(0.6)==nil)
    precondition(LivePair.fit(1290,2796)==(886,1920) && LivePair.fit(900,1950)==(886,1920) && LivePair.fit(750,1334)==(750,1334))
    print("Lock screen extras: hours by age, sun, cities, water, habits, family days and timers passed")
}
do {
    // Lettering can be read in every style.
    for style in CraftStyle.allCases {
        let s=style.skin,far=s.ground[0],near=s.ground[1],mid=far.mix(near,0.5)
        for ground in [far,mid,near] {
            precondition(Tone.contrast(s.on,ground)>=4.5,"\(style) on ground")
            precondition(Tone.contrast(s.label,ground)>=3,"\(style) label")
        }
        precondition(Tone.contrast(s.accentInk,s.accent[1].over(mid))>=4,"\(style) accent")
        for i in 0..<5 {precondition(Tone.contrast(s.ink,s.tile(i)[0].over(mid))>=4,"\(style) face \(i)")}
        precondition(s.face.count==3 && s.accent.count==3 && s.mix.allSatisfy{$0.count==3})
        precondition(s.bare.on == .white)
    }
    precondition(CraftSkin.mono.accentInk.cut && !CraftSkin.mono.ink.cut)
    // Facts of the day.
    func sun(_ y:Int,_ m:Int,_ d:Int)->Day {Day(vn.date(from:DateComponents(year:y,month:m,day:d))!)}
    let a=CraftFacts(sun(2027,1,31))
    precondition(a.d==31 && a.m==1 && a.y==2027 && a.count==31 && a.lunar.count==31 && a.lunar[30]==a.ld && a.elapsed==31)
    precondition((a.blanks+a.d-1)%7==a.week && a.row.count==7 && a.row[a.week].day==31 && a.row[a.week].lunar==a.ld)
    precondition(a.event=="Tết" && a.left==a.day.tet && a.tiles.joined()==String(a.day.tet))
    precondition(a.period == -1 && CraftFacts(a.day,hour:23).period==0 && CraftFacts(a.day,hour:0).period==0 && CraftFacts(a.day,hour:9).period==5)
    precondition(CraftFacts.span(0)=="23–1 giờ" && CraftFacts.span(5)=="9–11 giờ")
    for id in stride(from:a.day.id,to:a.day.id+800,by:13) {
        let day=Day(id).safe,f=CraftFacts(day),late=CraftFacts(day,hour:22)
        precondition(!f.soon.isEmpty && !late.soon.isEmpty && !f.soon.contains("Tý") && !f.soon.contains("Sửu"))
        precondition(f.lunar.allSatisfy{(1...30).contains($0)} && f.blanks<7 && !f.moonNote.isEmpty)
        for form in CraftForm.allCases {precondition(!f.spoken(form).isEmpty)}
        precondition(CraftStyle.allCases.contains(.daily(day)) && CraftStyle.allCases.contains(.season(day)))
    }
    precondition(CraftStyle.daily(Day(5))==CraftStyle.daily(Day(23)) && CraftStyle.daily(Day(-1)) == .graphite)
    precondition(CraftStyle.sakura.rawValue==12 && CraftForm.moon.index==11 && CraftForm.newest.count==16 && Set(CraftForm.newest).count==16)
    // The winding road: 31 squares, each next to the one before.
    for d in 2...31 {
        let p=CraftFacts.step(d-1),q=CraftFacts.step(d)
        precondition(abs(p.across-q.across)+abs(p.down-q.down)==1 && (0..<7).contains(q.across) && (0..<7).contains(q.down),"step \(d)")
    }
    // Solar terms follow each other after fourteen to sixteen days.
    for id in stride(from:a.day.id,to:a.day.id+730,by:1) {
        let day=Day(id).safe,next=day.nextTerm,whole=day.termDay-1+next.days
        precondition(next.days>=1 && (14...16).contains(whole) && next.name != day.term && Day(id+next.days).term==next.name,"term \(id) \(whole)")
    }
    // A day of one's own: still ahead, today, and long ago.
    let own=CraftFacts(a.day,event:" Sinh nhật mẹ ",target:Day(a.day.id+12))
    precondition(own.left==12 && own.event=="Sinh nhật mẹ" && own.tiles==["1","2"] && own.caption=="ngày nữa tới Sinh nhật mẹ")
    precondition(CraftFacts(a.day,target:a.day).tiles==["Hôm nay"] && CraftFacts(a.day,target:a.day).event=="ngày hẹn")
    let past=CraftFacts(a.day,event:"Ngày cưới",target:sun(2019,2,3))
    precondition(past.left==3,"anniversary \(past.left)")
    // Every shelf has something, and all numbers fit what the studio understands.
    let all=LockPreset.all
    precondition(all.count==90 && Set(all.map(\.id)).count==90 && Set(all.map(\.name)).count==90)
    precondition(Set(LockPreset.Shelf.order)==Set(LockPreset.Shelf.allCases) && LockPreset.Shelf.order.count==LockPreset.Shelf.allCases.count)
    for shelf in LockPreset.Shelf.allCases {precondition(all.filter{$0.on(shelf)}.count>=6,shelf.title)}
    precondition(Set(all.compactMap{LockPreset.form($0.mode)}).count==CraftForm.allCases.count)
    precondition(Set(all.filter{$0.mode>=LockPreset.layout}.compactMap{LockPreset.style($0.art)}).count==CraftStyle.allCases.count)
    precondition(all.allSatisfy{LockPreset.form($0.mode) != nil || (0..<LockPreset.layout).contains($0.mode)})
    precondition(LockPreset.form(14)==nil && LockPreset.form(15) == .plain && LockPreset.form(25) == .bloc && LockPreset.form(30) == .shelf && LockPreset.form(31)==nil && LockPreset.style(3)==nil && LockPreset.style(117) == .graphite && LockPreset.style(118)==nil)
    print("3D calendars: 18 styles read well, day facts, solar terms, countdowns and 90 lock screens passed")
}
do {
    func sun(_ y:Int,_ m:Int,_ d:Int)->Int {Day(vn.date(from:DateComponents(year:y,month:m,day:d))!).id}
    // First guest: 2027 is Đinh Mùi with water.
    precondition(YearMatch.elementNames[YearMatch.element(2027)]=="Thủy")
    precondition(YearMatch.elementNames[YearMatch.element(1990)]=="Thổ")
    precondition(YearMatch.element(1984)==3)
    precondition(YearMatch.element(2044)==3)
    precondition(YearMatch.branches(1990,2027) == .six)
    precondition(YearMatch.branches(1997,2027) == .clash)
    precondition(YearMatch.branches(1996,2027) == .harm)
    precondition(YearMatch.branches(1999,2027) == .three)
    precondition(YearMatch.branches(2015,2027) == .same)
    for a in 1930...2029 {for b in 1930...2029 {precondition(YearMatch.branches(a,b)==YearMatch.branches(b,a) && YearMatch.compare(a,b,"x").score==YearMatch.compare(b,a,"x").score)}}
    let guest=FirstGuest(born:1997,host:1962,year:2027)
    precondition(guest.level==3,"a clash is never recommended")
    precondition(guest.notes.contains{$0.side<0},"a clash is never recommended")
    for host in 1940...2005 {
        let best=FirstGuest.best(host:host,year:2027,count:9)
        precondition(best.count>=5,"host \(host) \(best.count)")
        precondition(best.allSatisfy{$0.level<2 && YearMatch.branches($0.born,host) != .clash})
        precondition(zip(best,best.dropFirst()).allSatisfy{$0.score>=$1.score})
    }
    let tet=Day(sun(2027,2,6))
    precondition(tet.tet==0)
    precondition(FirstGuest.hours(tet).allSatisfy{tet.hours.contains($0)})
    precondition(FirstGuest.hours(tet).count>=2)
    print("First guest: 100 years in pairs passed")

    // Tray and market list.
    precondition(Set(Dish.all.map(\.id)).count==Dish.all.count)
    for f in Feast.allCases {
        for south in [false,true] {
            let list=f.start(south:south)
            precondition(Set(list).count==list.count,f.title)
            precondition(list.count<=12,f.title)
            precondition(list.allSatisfy{Dish.byID[$0] != nil},f.title)
            if f == .plain {precondition(list.allSatisfy{Dish.byID[$0]!.plain})}
            let plan=TrayPlan(people:12,south:south,dishes:list)
            precondition(plan.valid,"\(f.title) \(plan.shopping.map(\.name))")
            precondition(Set(plan.shopping.map(\.name)).count==plan.shopping.count,"\(f.title) \(plan.shopping.map(\.name))")
            precondition(plan.left==plan.shopping.count,"\(f.title) \(plan.shopping.map(\.name))")
        }
        precondition(f == .memorial || f.next(Day(sun(2027,1,1)),events:[]) != nil,f.title)
    }
    precondition(Feast.kitchen.next(Day(sun(2027,1,1)),events:[])!.day.id==sun(2027,1,30))
    precondition(Feast.midnight.next(Day(sun(2027,1,1)),events:[])!.day.id==sun(2027,2,5))
    let both=TrayPlan(people:12,dishes:["nem","mien"])
    precondition(both.shopping.first{$0.name=="Miến"}!.amount=="500 g","\(both.shopping)")
    precondition(both.shopping.first{$0.name=="Trứng"}!.amount=="4 quả","\(both.shopping)")
    precondition(TrayPlan.written(1000,"g")=="1 kg")
    precondition(TrayPlan.written(1210,"g")=="1,2 kg")
    precondition(TrayPlan.written(0.33,"con")=="1 con")
    precondition(TrayPlan.written(10,"g")=="50 g")
    precondition(TrayPlan.written(2.5,"con")=="3 con")
    precondition(TrayPlan.written(960,"g")=="950 g")
    var tray=TrayBook();tray.plans[1]=both
    precondition(tray.adding(TrayBook(plans:[1:TrayPlan(),2:both])).plans[1]==both)
    precondition(tray.adding(TrayBook(plans:[2:both])).plans.count==2)
    precondition(try! JSONDecoder().decode(TrayBook.self,from:JSONEncoder().encode(tray))==tray)
    precondition(LuckyWish.all.count==24)
    precondition(Set(LuckyWish.all.map(\.word)).count==24)
    var luck=LuckBook()
    for i in 0..<24 {luck.picks.append(LuckyPick(year:2027,name:"Người \(i)",wish:luck.open(2027).first!.id,day:tet.id))}
    precondition(Set(luck.picks.map(\.wish)).count==24)
    precondition(luck.open(2027).count==24)
    precondition(luck.pick(" người 3 ",2027) != nil)
    precondition(luck.pick("Người 3",2028)==nil)
    precondition(luck.valid)
    precondition(luck.adding(LuckBook(picks:[LuckyPick(year:2027,name:"người 3",wish:0,day:tet.id)])).picks.count==24)
    print("Trays, market lists and wishes passed")

    // The purse of the clan.
    precondition(plainDong(1234567)=="1.234.567 đ")
    precondition(plainDong(0)=="0 đ")
    precondition(plainDong(-50000)=="-50.000 đ")
    precondition(plainDong(999)=="999 đ")
    var fund=ClanFund(name:"Giỗ tổ",share:500_000,due:tet.id,made:tet.id-30)
    fund.members=[FundMember(name:"A",shares:2,paid:1_000_000),FundMember(name:"B",paid:200_000),FundMember(name:"C"),FundMember(name:"D",paid:700_000)]
    fund.costs=[FundCost(title:"Cỗ",amount:900_000,day:tet.id)]
    precondition(fund.goal==2_500_000)
    precondition(fund.collected==1_900_000)
    precondition(fund.waiting==800_000)
    precondition(fund.left==1_000_000)
    precondition(fund.sorted.map(\.name)==["B","C","A","D"])
    precondition(abs(fund.part-0.68)<0.001)
    precondition(fund.message().contains("• B: còn 300.000 đ"))
    precondition(!fund.message(names:false).contains("• B"))
    precondition(fund.nudge(fund.members[2]).contains("500.000 đ"))
    let next=fund.again(tet.id+300)
    precondition(next.collected==0)
    precondition(next.members.map(\.shares)==[2,1,1,1])
    precondition(next.due==nil)
    precondition(next.id != fund.id)
    precondition(next.valid)
    precondition(fund.valid)
    fund.members[0].paid = -1
    precondition(!fund.valid)
    let seasons=GraveBook.seasons(Day(sun(2027,1,1)))
    precondition(seasons.contains{$0.title=="Tiết Thanh minh" && abs($0.day.id-sun(2027,4,5))<=1},"\(seasons)")
    precondition(seasons.contains{$0.day.lm==12 && $0.day.ld==20},"\(seasons)")
    let person=UUID(),grave=Grave(name:"Ông",kin:person,latitude:15.88,longitude:108.31)
    precondition(grave.valid)
    precondition(grave.message.contains("ll=15.880000,108.310000"))
    precondition(!Grave(name:"x",latitude:1).valid)
    precondition(GraveBook(graves:[grave]).adding(GraveBook(graves:[Grave(name:"Ông",kin:person),Grave(name:"Bà")])).graves.count==2)
    print("Clan funds and graves passed")

    // Papers stand in the plan once, and leave it again.
    let today=sun(2027,1,1)
    var paper=HomePaper(kind:0,owner:"An",expires:today+300,lead:210)
    precondition(paper.state(today)==2)
    precondition(paper.state(today+90)==1)
    precondition(paper.state(today+301)==0)
    precondition(HomePaper().state(today)==3)
    precondition(paper.left(today+300)=="Hết hạn hôm nay")
    precondition(paper.left(today+301)=="Hết hạn hôm qua")
    precondition(paper.left(today+290)=="Còn 10 ngày")
    let other=Reminder(start:today,title:"Việc khác")
    var cabinet=PaperBook(papers:[paper])
    var plan=cabinet.written(paper.id,into:[other],today:today)
    precondition(plan.count==2)
    precondition(plan[1].start==today+90)
    precondition(plan[1].id==paper.id)
    precondition(plan[0]==other)
    plan[1].completed=[today+90]
    paper.expires=today+400;cabinet.papers=[paper]
    plan=cabinet.written(paper.id,into:plan,today:today+10)
    precondition(plan.count==2)
    precondition(plan[1].start==today+190)
    let late=cabinet.written(paper.id,into:[other],today:today+350)
    precondition(late[1].start==today+350)
    cabinet.papers[0].remind=false
    precondition(cabinet.written(paper.id,into:plan,today:today)==[other])
    precondition(PaperBook(papers:[HomePaper(expires:nil),HomePaper(expires:today+9),HomePaper(expires:today+3)]).sorted.map(\.expires)==[today+3,today+9,nil])

    // Ages, and the WHO lines.
    let child=HomeChild(name:"Vy",birthday:sun(2026,1,31))
    precondition(child.months(sun(2026,2,28))==1)
    precondition(child.months(sun(2026,3,30))==1)
    precondition(child.months(sun(2026,3,31))==2)
    precondition(child.months(sun(2027,1,30))==11)
    precondition(child.months(sun(2027,1,31))==12)
    precondition(child.age(sun(2026,2,10))=="10 ngày tuổi")
    precondition(child.age(sun(2028,1,31))=="2 tuổi")
    precondition(child.age(sun(2028,3,31))=="2 tuổi 2 tháng")
    precondition(child.age(sun(2026,1,1))=="Chưa chào đời")
    for girl in [false,true] {for height in [false,true] {
        let line=GrowthChart.line(girl:girl,height:height)
        precondition(line.count==23)
        precondition(line.allSatisfy{$0.low<$0.middle && $0.middle<$0.high})
        precondition(zip(line,line.dropFirst()).allSatisfy{$0.low<$1.low && $0.middle<$1.middle && $0.high<$1.high})
    }}
    precondition(abs(GrowthChart.at(13.5,girl:false,height:true)!.middle-77.45)<0.01)
    precondition(GrowthChart.at(61,girl:true,height:true)==nil)
    precondition(GrowthChart.at(60,girl:true,height:true)!.middle==109.4)
    precondition(GrowthChart.words(75,month:12,girl:false,height:true)!.hasPrefix("Trong"))
    precondition(GrowthChart.words(60,month:12,girl:false,height:true)!.hasPrefix("Ngoài"))
    var grown=child;grown.measures=[ChildMeasure(day:today,height:70),ChildMeasure(day:today-30,height:68.5,weight:8)]
    precondition(abs(grown.gain(\.height)!-1.5)<0.001)
    precondition(grown.gain(\.weight)==nil)
    precondition(grown.latest(\.height)!.value==70)
    var twin=child;twin.measures=[ChildMeasure(day:today,weight:9)]
    precondition(ChildBook(children:[grown]).adding(ChildBook(children:[twin])).children[0].measures.count==3)
    print("Papers, ages and growth lines passed")

    // A film touches every month that has pictures before it takes a second one.
    var shots=[YearStory.Shot]()
    for i in 0..<200 {shots.append(YearStory.Shot(id:UUID(),day:sun(2026,7,1)+i%5,liked:false))}
    for m in [1,3,12] {shots.append(YearStory.Shot(id:UUID(),day:sun(2026,m,2),liked:m==3))}
    shots.append(YearStory.Shot(id:UUID(),day:sun(2025,12,31),liked:true))
    let events=[Reminder(start:sun(2020,5,4),title:"Giỗ ông",mode:6,category:0),Reminder(start:sun(2020,5,4),title:"Hằng ngày",mode:1,category:2),Reminder(start:sun(2027,5,4),title:"Năm sau",category:2)]
    let story=YearStory(year:2026,shots:shots,events:events)
    precondition(story.photos==203)
    precondition(story.counts.reduce(0,+)==203)
    precondition(story.busiest==7)
    precondition(story.chosen.count==24)
    precondition(Set(story.chosen.map{Day($0.day).m})==[1,3,7,12])
    precondition(zip(story.chosen,story.chosen.dropFirst()).allSatisfy{$0.day<=$1.day})
    precondition(Set(story.chosen.map(\.id)).count==24)
    precondition(story.days.map(\.title)==["Giỗ ông"])
    precondition(YearStory(year:2024,shots:[],events:[]).chosen.isEmpty)
    precondition(YearStory(year:2024,shots:[],events:[]).busiest==nil)
    precondition(YearStory.bounds(2024).count==366)
    print("The year of the family passed")
}
