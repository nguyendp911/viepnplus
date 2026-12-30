import SwiftUI
import WidgetKit

@MainActor enum AtelierSync {
    static var care:TreeCare {
        guard let raw=UserDefaults.standard.data(forKey:"timeline.care.v1"),
              let decoded=try? JSONDecoder().decode(TreeCare.self,from:raw) else{return TreeCare()}
        return decoded
    }
    static func agenda(_ events:[Reminder]) {
        let now=Date()
        let flowers=care.blooms
        let points=ViePet.species.indices.map{PetHome.read($0).points}.reduce(0,+)
        let done=events.map{Set($0.completed ?? []).count}.reduce(0,+)
        let names=AtelierStore.read().personal && !UserDefaults.standard.bool(forKey:"hideReminderTitles")
        PlanStore.publish(events,names:names)
        LockStore.publish(events,names:names)
        AtelierStore.edit([.today,.family,.sand,.reward,.tree]){data in
            let readable=data.personal && !UserDefaults.standard.bool(forKey:"hideReminderTitles")
            let moments=AtelierMoment.agenda(events,on:now,privateNames:readable)
            let next=Array(moments.filter{$0.time>=now}.prefix(128))
            if data.agenda != next || Day(data.savedAt) != Day(now) {
                data.savedAt=now
                data.agenda=next
            }
            data.days=care.days
            data.flowers=flowers
            data.rewards.visit(Day(now).id,done:done,flowers:flowers,hearts:points)
        }
        LifeWorld.collect(AtelierStore.read())
    }
    static func people(_ graph:KinGraph)->[AtelierPerson] {
        let choices=UserDefaults.standard.dictionary(forKey:"atelier.faces") as? [String:Int] ?? [:]
        return graph.people.map{person in
            let age=person.birthday.map{Day.today.y-Day($0).y} ?? 30
            let male=person.gender == .male
            let automatic=age<3 ? 8 : age<16 ? (male ? 7:6) : age>=60 ? (male ? 1:0) : age>=35 ? (male ? 3:2) : (male ? 5:4)
            let face=choices[person.id.uuidString] ?? automatic
            return AtelierPerson(id:person.id,name:String(person.name.prefix(35)),face:min(8,max(0,face)),
                birthday:person.birthday,memorial:person.memorial)
        }
    }
    static func family(_ graph:KinGraph) {
        let rows=people(graph)
        AtelierStore.edit([.family]){data in data.family=data.personal ? rows:[]}
    }
    static func tree(_ care:TreeCare) {
        AtelierStore.edit([.tree,.reward]){data in
            data.days=care.days
            data.flowers=care.blooms
            data.rewards.blooms=max(data.rewards.blooms,care.blooms)
        }
    }
    static func album(_ items:[TreePhoto],files:AlbumFiles) async {
        var prints=[Data]()
        if AtelierStore.read().personal {
            let chosen=items.filter(\.favorite)+items.filter{!$0.favorite}
            for p in chosen.prefix(4) {
                if let jpeg=try? await files.display(p,large:false,pixels:122){prints.append(jpeg)}
            }
        }
        guard !Task.isCancelled else{return}
        AtelierStore.edit([.tree]){data in
            data.photoCount=items.count
            data.photos=data.personal ? prints:[]
        }
    }
    static func setPersonal(_ enabled:Bool,events:[Reminder]) async {
        AtelierStore.edit(AtelierKind.allCases){data in
            data.personal=enabled
            data.photos=[]
            data.family=[]
            data.agenda=[]
        }
        agenda(events)
        guard enabled else{return}
        if let graph=try? await Task.detached(operation:{try KinStorage.load()}).value { family(graph) }
        let files=AlbumFiles()
        if let pair=try? await files.list(){await album(pair.0,files:files)}
    }
}
