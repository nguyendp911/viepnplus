import Foundation
import WidgetKit

enum AtelierStore {
    private static let key="atelier.v1"
    static func read(widget:Bool=false)->AtelierData {
        let db=widget ? PetHome.shared:PetHome.store
        var data=AtelierData()
        if let raw=db?.data(forKey:key),let decoded=try? JSONDecoder().decode(AtelierData.self,from:raw),decoded.style.valid {
            data=decoded
        }
        data.linked = !widget || db?.data(forKey:key) != nil
        data.pet=PetHome.read(PetHome.selected)
        return data
    }
    @MainActor static func edit(_ kinds:[AtelierKind],change:(inout AtelierData)->Void) {
        let old=read()
        var data=old
        change(&data)
        guard data != old,let encoded=try? JSONEncoder().encode(data) else{return}
        PetHome.store.set(encoded,forKey:key)
        for k in kinds {WidgetCenter.shared.reloadTimelines(ofKind:k.key)}
    }
}
