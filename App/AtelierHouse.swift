import SwiftUI

struct AtelierHouse:View {
    @StateObject private var store=KinStore()
    @EnvironmentObject private var book:Book
    @State private var people=[AtelierPerson]()
    @State private var selected:AtelierPerson?
    private var upcoming:[AtelierMoment] {
        let names=AtelierMoment.agenda(book.events,on:Date(),privateNames:true)
        var d=AtelierData()
        d.agenda=names;d.family=people
        return d.familyDates(Date())
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:15){
                VStack(spacing:6){
                    PrintMark("AtHouse",160)
                    Text("\(people.count) thành viên · \(store.graph.generations) thế hệ").font(titleFace(19)).foregroundStyle(.white)
                }.frame(maxWidth:.infinity).padding().jadeCard(24)
                NavigationLink {Lineage()} label:{
                    Label(people.isEmpty ? "Thêm người thân vào Gia phả":"Quản lý gia phả",systemImage:"person.2.fill")
                }.buttonStyle(SolidAction())
                if store.busy {ProgressView()}
                if !store.problem.isEmpty {Text(store.problem).font(.footnote).foregroundStyle(Porcelain.quiet)}
                if !people.isEmpty {
                    Text("Chạm để chọn nhân vật").font(.subheadline.bold())
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:3),spacing:10){
                        ForEach(people){person in
                            Button {selected=person} label:{
                                VStack{
                                    PrintMark("Folk\(person.face)",71)
                                    Text(person.name).font(.footnote.bold()).lineLimit(2)
                                    if let d=person.next(.today) {Text(d.label+" \(d.day.d)/\(d.day.m)").font(.caption2).lineLimit(1).minimumScaleFactor(0.7)}
                                }.frame(maxWidth:.infinity).tile(6)
                            }.buttonStyle(PressDepth())
                        }
                    }
                }
                Text("Lịch gia đình").font(titleFace(21))
                if upcoming.isEmpty {Text("Thêm ngày sinh, ngày giỗ hoặc việc có tên người thân để xem ở đây.").font(.subheadline)}
                ForEach(Array(upcoming.prefix(12).enumerated()),id:\.offset){_,e in
                    HStack {
                        VStack(alignment:.leading,spacing:4){
                            Text(e.member).font(.headline)
                            Text(e.label).font(.subheadline)
                        }
                        Spacer()
                        Text(e.day==Day.today ? "Hôm nay":e.day.label).font(.subheadline.bold())
                    }.tile()
                }
                AtelierPrivacy()
            }.pageEdge()
        }.paper().navigationTitle("Nhà gia đình").navigationBarTitleDisplayMode(.inline)
            .task {
                await store.load()
                if store.loaded {
                    people=AtelierSync.people(store.graph)
                    AtelierSync.family(store.graph)
                }
            }
            .sheet(item:$selected){person in
                VStack(spacing:12) {
                    Text(person.name).font(titleFace(22))
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:3)){
                        ForEach(0..<9,id:\.self){i in
                            Button {
                                let db=UserDefaults.standard
                                var map=db.dictionary(forKey:"atelier.faces") as? [String:Int] ?? [:]
                                map[person.id.uuidString]=i
                                db.set(map,forKey:"atelier.faces")
                                people=AtelierSync.people(store.graph)
                                AtelierSync.family(store.graph)
                                selected=nil
                            } label:{
                                PrintMark("Folk\(i)",85).padding(5).keyFace(person.face==i,radius:20)
                            }.buttonStyle(PressDepth()).accessibilityLabel("Nhân vật \(i+1)")
                        }
                    }
                    Button("Đóng"){selected=nil}.buttonStyle(SoftAction(wide:true))
                }.padding().frame(maxHeight:.infinity).paper().presentationDetents([.height(460),.large])
            }
    }
}
