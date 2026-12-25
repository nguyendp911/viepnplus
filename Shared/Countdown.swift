import ActivityKit
import Foundation
struct CountdownAttributes:ActivityAttributes {
    struct ContentState:Codable,Hashable {let end:Date}
    let title:String
    let begin:Date
}
enum WidgetFiles {
    static var folder:URL? { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:"group.vn.nguyendp911.viepnplus") }
}
