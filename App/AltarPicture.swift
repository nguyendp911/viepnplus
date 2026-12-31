import PhotosUI
import SwiftUI

/// A worship picture for the altar of the memory house. The family chooses it; nothing is hung by itself.
/// The art is 800x1000, one imageset each. Faiths that do not picture the sacred have a sign, a place or a plain cloth.
struct AltarPicture:Identifiable {
    /// Name of the picture in the asset catalogue, also what is remembered.
    let id:String
    let name:String

    static let key="altar.picture",photoKey="altar.photo"
    /// A photo of the family's own begins with this, followed by when it was chosen, so a new one is noticed.
    private static let own="own."
    static func isOwn(_ id:String)->Bool {id.hasPrefix(own)}

    struct Faith:Identifiable {
        let id:String
        let pictures:[AltarPicture]
    }
    static let faiths=[
        Faith(id:"Phật giáo",pictures:[AltarPicture(id:"AltarBuddha",name:"Phật Thích Ca"),AltarPicture(id:"AltarQuanAm",name:"Quan Thế Âm")]),
        Faith(id:"Công giáo",pictures:[AltarPicture(id:"AltarSacredHeart",name:"Thánh Tâm Chúa Giêsu"),AltarPicture(id:"AltarMary",name:"Đức Mẹ La Vang")]),
        Faith(id:"Tin Lành",pictures:[AltarPicture(id:"AltarCross",name:"Thập tự và Kinh Thánh")]),
        Faith(id:"Cao Đài",pictures:[AltarPicture(id:"AltarCaoDai",name:"Thiên Nhãn")]),
        Faith(id:"Phật giáo Hòa Hảo",pictures:[AltarPicture(id:"AltarHoaHao",name:"Trần dà")]),
        Faith(id:"Đạo Mẫu",pictures:[AltarPicture(id:"AltarMothers",name:"Tam Tòa Thánh Mẫu")]),
        Faith(id:"Hồi giáo",pictures:[AltarPicture(id:"AltarIslam",name:"Hốc cầu nguyện Mihrab")]),
        Faith(id:"Ấn Độ giáo",pictures:[AltarPicture(id:"AltarHindu",name:"Nữ thần Lakshmi")])
    ]
    @MainActor static func image(_ id:String)->UIImage? {
        if id.isEmpty {return nil}
        if isOwn(id) {return UserDefaults.standard.data(forKey:photoKey).flatMap{UIImage(data:$0)}}
        // Redrawn in a plain colour format for the 3D house.
        return UIImage(named:id).map{HomePrint.plain($0)}
    }
    /// Keeps a smaller copy of a photo and returns what to remember.
    @MainActor static func keep(_ data:Data)->String? {
        guard let photo=UIImage(data:data),photo.size.width>0,photo.size.height>0 else{return nil}
        let k=min(1,1000/max(photo.size.width,photo.size.height))
        let size=CGSize(width:max(1,(photo.size.width*k).rounded()),height:max(1,(photo.size.height*k).rounded()))
        let format=UIGraphicsImageRendererFormat()
        format.scale=1;format.opaque=true;format.preferredRange = .standard
        let small=UIGraphicsImageRenderer(size:size,format:format).image{_ in photo.draw(in:CGRect(origin:.zero,size:size))}
        guard let bytes=small.jpegData(compressionQuality:0.85) else{return nil}
        UserDefaults.standard.set(bytes,forKey:photoKey)
        return own+String(Int(Date().timeIntervalSince1970*1000))
    }
}

struct AltarPicker:View {
    @AppStorage(AltarPicture.key) private var chosen=""
    @State private var picked:PhotosPickerItem?
    @State private var problem=""
    @Environment(\.dismiss) private var dismiss
    private let columns=[GridItem(.adaptive(minimum:104),spacing:12,alignment:.top)]
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                if !problem.isEmpty {Notice(problem,warning:true)}
                LazyVGrid(columns:columns,alignment:.leading,spacing:14) {
                    Button {pick("")} label:{
                        cell("Chỉ thờ gia tiên","Không treo tranh",on:chosen.isEmpty){PrintMark("Ancestor",70)}
                    }.accessibilityAddTraits(chosen.isEmpty ? .isSelected:[]).accessibilityIdentifier("altar.none")
                    PhotosPicker(selection:$picked,matching:.images) {
                        cell("Ảnh của gia đình","Chọn từ thư viện",on:AltarPicture.isOwn(chosen)) {
                            if AltarPicture.isOwn(chosen),let photo=AltarPicture.image(chosen) {Image(uiImage:photo).resizable().scaledToFill()}
                            else {Image(systemName:"photo.badge.plus").font(.title).foregroundStyle(jadeText)}
                        }
                    }.accessibilityAddTraits(AltarPicture.isOwn(chosen) ? .isSelected:[]).accessibilityIdentifier("altar.own")
                    ForEach(AltarPicture.faiths) {faith in
                        ForEach(faith.pictures) {picture in
                            Button {pick(picture.id)} label:{
                                cell(picture.name,faith.id,on:chosen==picture.id){Image(picture.id).resizable().scaledToFill()}
                            }.accessibilityAddTraits(chosen==picture.id ? .isSelected:[]).accessibilityIdentifier("altar."+picture.id)
                        }
                    }
                }.buttonStyle(PressDepth())
                Text("Tranh treo giữa bàn thờ, di ảnh người thân ở hai bên. Lựa chọn chỉ lưu trên máy này và trong bản sao lưu của bạn.").font(.footnote).foregroundStyle(Porcelain.quiet)
            }.padding(17)
        }.paper().navigationTitle("Tranh thờ").navigationBarTitleDisplayMode(.inline)
        .toolbar {ToolbarItem(placement:.confirmationAction){Button("Xong"){dismiss()}.accessibilityIdentifier("altar.done")}}
        .onChange(of:picked){_,item in
            guard let item=item else{return}
            Task {
                let data=try? await item.loadTransferable(type:Data.self)
                if let id=data.flatMap({AltarPicture.keep($0)}) {pick(id)} else {problem="Chưa đọc được ảnh này. Hãy thử ảnh khác."}
                picked=nil
            }
        }
    }
    private func pick(_ id:String) {
        problem=""
        chosen=id
        Feel.tick()
    }
    private func cell<Art:View>(_ name:String,_ faith:String,on:Bool,@ViewBuilder art:()->Art)->some View {
        VStack(spacing:6) {
            Color(uiColor:.secondarySystemGroupedBackground).aspectRatio(0.8,contentMode:.fit)
                .overlay {art()}
                .clipShape(RoundedRectangle(cornerRadius:12,style:.continuous))
                .slab(in:RoundedRectangle(cornerRadius:12,style:.continuous),depth:4)
            .overlay(RoundedRectangle(cornerRadius:12,style:.continuous).stroke(on ? vermilion:.clear,lineWidth:3).padding(.bottom,4))
                .overlay(alignment:.topTrailing) {
                    if on {Image(systemName:"checkmark.circle.fill").font(.title3).foregroundStyle(.white,vermilion).padding(6)}
                }
            VStack(spacing:1) {
                Text(name).font(.footnote.weight(.semibold)).foregroundStyle(.primary)
                Text(faith).font(.caption).foregroundStyle(Porcelain.quiet)
            }.multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
        }.frame(maxWidth:.infinity).contentShape(Rectangle()).accessibilityElement(children:.combine)
    }
}
