import SwiftUI

private struct KinFork:Shape {
    let count:Int
    let root:CGFloat
    let above:Bool
    func path(in rect:CGRect)->Path {
        let n=CGFloat(max(1,count))
        let origin=root*rect.width
        let start:CGFloat=above ? rect.height:0
        let end:CGFloat=above ? 0:rect.height
        var path=Path()
        path.move(to:CGPoint(x:origin,y:start))
        path.addLine(to:CGPoint(x:origin,y:rect.midY))
        path.move(to:CGPoint(x:min(origin,rect.width/(2*n)),y:rect.midY))
        path.addLine(to:CGPoint(x:max(origin,rect.width*(1-1/(2*n))),y:rect.midY))
        for i in 0..<count {
            let x=(CGFloat(i)+0.5)*rect.width/n
            path.move(to:CGPoint(x:x,y:rect.midY))
            path.addLine(to:CGPoint(x:x,y:end))
        }
        return path
    }
}

struct KinBranch:View {
    let graph:KinGraph
    let member:Kin
    let choose:(Kin)->Void
    let edit:()->Void
    let add:()->Void
    @State private var more=false
    /// Those with something to hear in the audio book.
    @State private var voiced=Set<UUID>()
    private let gold=Color(red:0.77,green:0.54,blue:0.22)
    private var mate:Kin? {member.spouse.flatMap{graph.byID[$0]}}
    private var parents:[Kin] {member.parents.compactMap{graph.byID[$0.id]}}
    private var children:[Kin] {graph.sorted(graph.children[member.id] ?? [])}
    private var siblings:[Kin] {graph.siblings(of:member)}
    private func node(_ p:Kin,_ center:Bool=false)->some View {
        let selected=member.id==p.id
        return Button {
            if selected {edit()} else {choose(p)}
        } label:{
            VStack(spacing:4){
                KinPortrait(person:p,size:center ? 61:47,current:selected)
                    .overlay(alignment:.bottomTrailing) {
                        if voiced.contains(p.id) {
                            Image(systemName:"headphones").font(.system(size:10,weight:.bold)).foregroundStyle(.white)
                                .frame(width:20,height:20).background(vermilion,in:Circle()).overlay(Circle().stroke(.white,lineWidth:1.5))
                        }
                    }
                Text(p.name).font(.system(size:center ? 15:13,weight:.semibold)).multilineTextAlignment(.center)
                    .lineLimit(2).minimumScaleFactor(0.75)
                Text(selected ? "Đời "+String(graph.levels[p.id] ?? 1):graph.relation(from:member,to:p))
                    .font(.caption2.bold()).foregroundStyle(selected ? .white:Color.secondary)
                    .padding(.horizontal,8).padding(.vertical,2)
                    .background(selected ? pine:Color.clear,in:Capsule())
            }.padding(.horizontal,3).frame(maxWidth:.infinity).contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityLabel(p.name+", "+graph.relation(from:member,to:p)+(voiced.contains(p.id) ? ", có sách nói":""))
            .accessibilityIdentifier(selected ? "kin.focus":"kin.relative")
    }
    private func row(_ list:[Kin])->some View {
        HStack(alignment:.top,spacing:0){ForEach(list){p in node(p)}}
    }
    private func fork(_ n:Int,_ top:Bool,_ position:CGFloat)->some View {
        KinFork(count:n,root:position,above:top).stroke(gold.opacity(0.72),style:StrokeStyle(lineWidth:1.4,lineCap:.round))
            .frame(height:23).padding(.vertical,5)
    }
    private var couple:some View {
        HStack(alignment:.top,spacing:0){
            node(member,true)
            if let p=mate {node(p,true)}
        }.overlay(alignment:.top){
            if mate != nil {
                HStack(spacing:0){
                    Rectangle().fill(gold.opacity(0.6)).frame(height:1)
                    Image(systemName:"heart.fill").font(.caption).foregroundStyle(vermilion).padding(.horizontal,4)
                    Rectangle().fill(gold.opacity(0.6)).frame(height:1)
                }.frame(width:54,height:65).allowsHitTesting(false)
            }
        }
    }
    var body:some View {
        let top=parents
        let bottom=children
        let visible=Array(bottom.prefix(3))
        let root:CGFloat=mate==nil ? 0.5:0.25
        let shared=mate.map{partner in visible.allSatisfy{child in child.parents.contains{$0.id==partner.id}}} ?? false
        VStack(spacing:0) {
            if !top.isEmpty {
                row(Array(top.prefix(3)))
                fork(min(3,top.count),true,root)
            }
            couple
            if !visible.isEmpty {
                fork(visible.count,false,shared ? 0.5:root)
                row(visible)
            }
            if bottom.count>3 || top.count>3 {
                Button(more ? "Thu gọn":"Xem thêm người thân"){more.toggle()}.font(.footnote.bold()).padding(.top,10)
                if more {
                    ForEach(Array(top.dropFirst(3))+Array(bottom.dropFirst(3))){p in
                        Button {choose(p)} label:{KinRow(person:p,subtitle:graph.relation(from:member,to:p))}
                            .buttonStyle(.plain).padding(.top,8)
                    }
                }
            }
            if !siblings.isEmpty {
                Divider().padding(.vertical,12)
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack(spacing:12){
                        ForEach(siblings){p in
                            Button {choose(p)} label:{
                                HStack(spacing:7){
                                    KinPortrait(person:p,size:32)
                                    VStack(alignment:.leading,spacing:2){
                                        Text(graph.relation(from:member,to:p)).font(.caption2).foregroundStyle(.secondary)
                                        Text(p.name).font(.caption.bold())
                                    }
                                }.padding(.trailing,10)
                            }.buttonStyle(.plain)
                        }
                    }
                }
            }
            if top.isEmpty && bottom.isEmpty && mate==nil && siblings.isEmpty {
                Text("Thêm người thân để nối nhánh gia đình của "+member.name+".").font(.subheadline).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center).padding(.horizontal).padding(.top,12)
            }
            HStack(spacing:8){
                Button(action:add){
                    Label("Thêm người thân",systemImage:"person.badge.plus")
                        .frame(maxWidth:.infinity,minHeight:43).background(pine,in:RoundedRectangle(cornerRadius:14)).foregroundStyle(.white)
                }.accessibilityIdentifier("kin.addRelative")
                Button(action:edit){
                    Label("Sửa",systemImage:"pencil").padding(.horizontal,14).frame(minHeight:43)
                        .background(gold.opacity(0.13),in:RoundedRectangle(cornerRadius:14))
                }.accessibilityIdentifier("kin.edit")
            }.font(.subheadline.bold()).buttonStyle(.plain).lineLimit(1).minimumScaleFactor(0.75).padding(.top,15)
        }.tile(14).task {voiced=StoryShelf.tellers()}
    }
}

struct KinRoute:View {
    let graph:KinGraph
    let source:Kin
    let target:Kin
    let select:(Kin)->Void
    @Environment(\.dismiss) private var dismiss
    var body:some View {
        let path=graph.route(source,target)
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:14){
                    VStack(alignment:.leading,spacing:7){
                        Text(target.name+" với "+source.name).font(.subheadline).foregroundStyle(wheat)
                        Text(graph.summary(path)).font(titleFace(24)).foregroundStyle(.white)
                    }.frame(maxWidth:.infinity,alignment:.leading).padding().background(pine,in:RoundedRectangle(cornerRadius:20))
                    ForEach(Array(path.enumerated()),id:\.element.id){i,p in
                        if i>0 {
                            Label(graph.relation(from:path[i-1],to:p),systemImage:"arrow.down").font(.caption.bold()).foregroundStyle(.secondary).padding(.leading,16)
                        }
                        Button {select(p);dismiss()} label:{KinRow(person:p,subtitle:p.origin ?? "").tile(10)}.buttonStyle(PressDepth())
                    }
                    if path.isEmpty {Text("Mở hồ sơ trong sơ đồ, chọn Thêm người thân rồi chọn Đã có để liên kết hai nhánh.").font(.subheadline)}
                }.padding()
            }.paper().navigationTitle("Quan hệ họ hàng").navigationBarTitleDisplayMode(.inline)
                .toolbar{Button("Đóng"){dismiss()}}
        }
    }
}
