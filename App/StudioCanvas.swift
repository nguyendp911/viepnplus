import Foundation

// The layered studio is gone. Its designs still belong to the user: they stay on the phone and in
// every full backup, so the shape of the file has to remain readable.

struct StudioLayer:Identifiable,Codable,Equatable {
    var id=UUID()
    var glyph:String?
    var words=""
    var art=0
    var photo:Data?
    var finish=0
    var font=0
    var effect=0
    var x=0.5,y=0.39,size=0.32,angle=0.0
}
struct StudioWork:Codable,Identifiable,Equatable {
    var id=UUID()
    var backdrop=0
    var frame=0
    var day=Day.today.id
    var layers:[StudioLayer]=[]
}
