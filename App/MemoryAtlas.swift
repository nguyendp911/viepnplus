import SwiftUI
import MapKit

struct MemoryAtlas:View {
    private let files=AlbumFiles()
    @State private var list=[TreePhoto]()
    @State private var opened:TreePhoto?
    @State private var focus:TreePhoto?
    @State private var point:CLLocationCoordinate2D?
    @State private var issue=""
    @State private var ready=false
    private var located:[TreePhoto]{list.filter{$0.latitude != nil && $0.longitude != nil}}
    private func reload() async {
        do {
            list=try await files.list().0.sorted{$0.stamp>$1.stamp}
        } catch {issue=error.localizedDescription}
        ready=true
    }
    private func pin(_ mark:CLLocationCoordinate2D?) {
        guard var item=focus else{return}
        item.latitude=mark?.latitude;item.longitude=mark?.longitude
        Task {
            do {
                try await files.update(item)
                focus=nil;point=nil;await reload()
            } catch {issue=error.localizedDescription}
        }
    }
    var body:some View {
        VStack(spacing:10) {
            if ready && list.isEmpty {
                ToolHero("WorldGlobe","Địa cầu ký ức","Ghim ảnh gia đình lên những nơi đã đi qua.")
                VStack(spacing:4) {
                    EmptyHint(art:"Frame",title:"Chưa có ảnh",note:"Thêm ảnh hoặc video trong Album Timeline, rồi quay lại đặt ghim.")
                    NavigationLink("Mở Album Timeline"){AlbumTimeline()}.buttonStyle(SolidAction())
                }.tile()
                Spacer(minLength:0)
            } else {
                GlobeMap(photos:located,pending:point,selected:focus,open:{opened=$0},pin:{point=$0})
                    .clipShape(RoundedRectangle(cornerRadius:22,style:.continuous)).slab(in:RoundedRectangle(cornerRadius:22,style:.continuous),depth:5).frame(minHeight:220)
                if !issue.isEmpty {Notice(issue,warning:true)}
                if let item=focus {
                    VStack(spacing:10) {
                        Label(point==nil ? "Nhấn giữ trên bản đồ để đặt ghim · "+Day(item.day).label:"Đã chọn vị trí · Bấm Lưu ghim",systemImage:"mappin.and.ellipse").font(.subheadline)
                        HStack{
                            Button("Hủy"){focus=nil;point=nil}.buttonStyle(SoftAction(wide:true))
                            if item.latitude != nil {Button("Bỏ ghim"){pin(nil)}.buttonStyle(SoftAction(tone:.red,wide:true))}
                            Button("Lưu ghim"){pin(point)}.buttonStyle(SoftAction(tone:vermilion,wide:true)).disabled(point==nil)
                        }
                    }.tile(12)
                } else {
                    HStack(spacing:10) {
                        Chip("\(located.count)/\(list.count) đã ghim")
                        Text("Chọn ảnh bên dưới rồi nhấn giữ trên bản đồ.").font(.footnote).foregroundStyle(Porcelain.quiet)
                        Spacer(minLength:0)
                    }
                }
                ScrollView(.horizontal,showsIndicators:false){
                    LazyHStack {
                        ForEach(list){p in
                            Button {focus=p;point=nil} label:{
                                VStack {
                                    MemoryImage(photo:p,files:files).frame(width:94,height:82).clipShape(RoundedRectangle(cornerRadius:13))
                                    Label(shortDate(Day(p.day)),systemImage:p.latitude==nil ? "plus":"mappin").labelStyle(.titleAndIcon).font(.caption.weight(.medium)).foregroundStyle(p.latitude==nil ? Porcelain.quiet:jadeText)
                                }.padding(4).keyFace(focus?.id==p.id,radius:17)
                            }.buttonStyle(PressDepth())
                        }
                    }
                }.frame(height:125)
            }
        }.padding(.horizontal,12).paper().navigationTitle("Địa cầu ký ức").navigationBarTitleDisplayMode(.inline)
            .task{await reload()}
            .sheet(item:$opened){item in
                VStack {
                    if let url=files.movieURL(item){AlbumPlayer(url:url)}
                    else {MemoryImage(photo:item,files:files,large:true)}
                    Text(Day(item.day).label).font(titleFace(21))
                    Text(item.caption)
                    Button("Đóng"){opened=nil}
                }.padding()
            }
    }
}

private class PhotoPoint:MKPointAnnotation {
    var photo:TreePhoto?
}
private struct GlobeMap:UIViewRepresentable {
    let photos:[TreePhoto]
    let pending:CLLocationCoordinate2D?
    let selected:TreePhoto?
    let open:(TreePhoto)->Void
    let pin:(CLLocationCoordinate2D)->Void
    class Coordinator:NSObject,MKMapViewDelegate {
        var parent:GlobeMap
        var last:UUID?
        var signature=""
        init(_ value:GlobeMap){parent=value}
        @objc func hold(_ gesture:UILongPressGestureRecognizer){
            guard gesture.state == .began,let map=gesture.view as? MKMapView,parent.selected != nil else{return}
            let p=map.convert(gesture.location(in:map),toCoordinateFrom:map)
            if CLLocationCoordinate2DIsValid(p){parent.pin(p)}
        }
        func mapView(_ mapView:MKMapView,didSelect view:MKAnnotationView){
            guard let pin=view.annotation as? PhotoPoint,let photo=pin.photo else{return}
            mapView.deselectAnnotation(pin,animated:false)
            parent.open(photo)
        }
        func mapView(_ map:MKMapView,viewFor annotation:MKAnnotation)->MKAnnotationView? {
            guard let pin=annotation as? PhotoPoint,let photo=pin.photo else{return nil}
            let view=(map.dequeueReusableAnnotationView(withIdentifier:"leaf") as? MKMarkerAnnotationView) ?? MKMarkerAnnotationView(annotation:pin,reuseIdentifier:"leaf")
            view.annotation=pin
            view.markerTintColor=UIColor(pine)
            view.glyphImage=UIImage(systemName:photo.isMovie ? "video.fill":"photo.fill")
            Task {@MainActor [weak view] in
                if let data=try? await AlbumFiles().display(photo,large:false,pixels:88),
                   let image=UIImage(data:data),(view?.annotation as? PhotoPoint)?.photo?.id==photo.id {
                    view?.glyphImage=image.withRenderingMode(.alwaysOriginal)
                }
            }
            return view
        }
    }
    func makeCoordinator()->Coordinator {Coordinator(self)}
    func makeUIView(context:Context)->MKMapView {
        let map=MKMapView()
        map.preferredConfiguration=MKImageryMapConfiguration(elevationStyle:.realistic)
        map.isPitchEnabled=true;map.isRotateEnabled=true;map.delegate=context.coordinator
        map.camera=MKMapCamera(lookingAtCenter:CLLocationCoordinate2D(latitude:16,longitude:106),fromDistance:22_000_000,pitch:0,heading:0)
        map.addGestureRecognizer(UILongPressGestureRecognizer(target:context.coordinator,action:#selector(Coordinator.hold(_:))))
        return map
    }
    func updateUIView(_ map:MKMapView,context:Context){
        let c=context.coordinator
        c.parent=self
        let signature=photos.map{"\($0.id)-\($0.latitude ?? 0)-\($0.longitude ?? 0)"}.joined()+String(describing:pending)
        if signature != c.signature {
            c.signature=signature
            map.removeAnnotations(map.annotations)
            for item in photos {
                guard let lat=item.latitude,let lon=item.longitude else{continue}
                let p=PhotoPoint()
                p.coordinate=CLLocationCoordinate2D(latitude:lat,longitude:lon)
                guard CLLocationCoordinate2DIsValid(p.coordinate) else{continue}
                p.title=Day(item.day).label;p.photo=item;map.addAnnotation(p)
            }
            if let point=pending {let p=MKPointAnnotation();p.coordinate=point;map.addAnnotation(p)}
        }
        if c.last != selected?.id {
            c.last=selected?.id
            if let item=selected,let lat=item.latitude,let lon=item.longitude {
                let point=CLLocationCoordinate2D(latitude:lat,longitude:lon)
                if CLLocationCoordinate2DIsValid(point) {map.setCamera(MKMapCamera(lookingAtCenter:point,fromDistance:8000,pitch:35,heading:0),animated:true)}
            }
        }
    }
}
