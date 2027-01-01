import SwiftUI

struct SeasonGuide:View {
    let x:Day
    @State private var chosen:Day?
    @State private var shift = 0
    private var year:Int { x.y+shift }
    private var yearTerms:[Day] {
        let start = Day(vn.date(from:DateComponents(year:year,month:1,day:1))!)
        let i = start.seasonIndex+1
        return Almanac.shared.terms[i..<(i+24)].map{ Day($0[0]) }
    }
    private var focus:Day { chosen ?? (shift == 0 ? x : yearTerms[0]) }
    private let notes = [
        "Mặt Trời đi qua xích đạo trời về phía bắc. Ngày và đêm gần bằng nhau, sau mốc này ban ngày dài dần ở Bắc bán cầu.",
        "Tên gọi gợi bầu trời sáng trong, cây cỏ xanh trở lại. Nhiều gia đình Việt đi tảo mộ, sửa sang phần mộ tổ tiên vào dịp này.",
        "Tên gọi chỉ mưa giúp hạt ngũ cốc phát triển. Đây là tiết cuối mùa xuân theo lịch tiết khí, gắn với việc chăm mạ và cây non.",
        "Mốc mở đầu mùa hạ theo lịch cổ. Nắng tăng dần và cây cối bước vào giai đoạn sinh trưởng mạnh ở nhiều vùng.",
        "Chữ mãn chỉ hạt đang vào chắc nhưng chưa đầy. Người làm ruộng theo dõi nước và sự phát triển của bông lúa, bông ngũ cốc.",
        "Mang là râu hạt, chủng là gieo trồng. Tên tiết gợi thời điểm vừa thu hoạch cây có râu hạt vừa chuẩn bị gieo vụ khác.",
        "Mặt Trời lên cao nhất về phía bắc trên thiên cầu. Bắc bán cầu có ngày dài nhất trong năm, nhưng đợt nóng nhất có thể đến muộn hơn.",
        "Tiểu thử nghĩa là nóng nhẹ so với thời kỳ tiếp theo. Đây là giai đoạn thường có nắng gắt xen mưa dông ở nhiều nơi.",
        "Đại thử là cái nóng lớn, tiết cuối mùa hạ theo lịch cổ. Nhiệt độ thực tế tùy địa hình, gió mùa và mưa từng vùng.",
        "Mở đầu mùa thu theo lịch tiết khí. Độ dài ban ngày tiếp tục giảm ở Bắc bán cầu dù thời tiết nhiều nơi vẫn nóng.",
        "Xử thử gợi lúc cái nóng dần rút. Nhiều vùng ôn đới bắt đầu có buổi tối mát hơn, chênh lệch nhiệt độ ngày đêm tăng.",
        "Bạch lộ là sương trắng. Khi bề mặt lá lạnh đi trong đêm, hơi nước có thể ngưng tụ thành những hạt sương sáng sớm.",
        "Mặt Trời qua xích đạo trời về phía nam. Ngày đêm gần bằng nhau, sau đó đêm dài hơn ngày ở phần lớn Bắc bán cầu.",
        "Hàn lộ nghĩa là sương lạnh. Tên gọi mô tả những sáng thu lạnh dần, khác với lớp sương trắng đầu thu của Bạch lộ.",
        "Sương giáng gợi lúc sương giá xuất hiện ở vùng lạnh. Đây là tiết cuối mùa thu, không phải dự báo có sương giá ở mọi nơi.",
        "Bắt đầu mùa đông theo lịch cổ. Tên tiết gắn với việc thu cất nông sản và chuẩn bị cho thời gian ít nắng.",
        "Tiểu tuyết nói đến những đợt tuyết nhẹ ở xứ lạnh. Tại Việt Nam đây là mốc lịch, không hàm ý nơi ở sẽ có tuyết.",
        "Đại tuyết gợi thời kỳ tuyết dày hơn ở vùng ôn đới. Ở Bắc bán cầu, ban ngày tiếp tục ngắn lại trước Đông chí.",
        "Mặt Trời ở xa nhất về phía nam trên thiên cầu. Bắc bán cầu có đêm dài nhất. Tháng âm chứa Đông chí được dùng làm mốc tháng mười một.",
        "Tiểu hàn là đợt rét đầu trong cặp tiết hàn. Ngày đã dài dần sau Đông chí nhưng mặt đất có thể vẫn tiếp tục mất nhiệt.",
        "Đại hàn nghĩa là rét lớn, khép lại mùa đông trong lịch tiết khí. Sau mốc này là Lập xuân, không nhất thiết trùng Tết âm lịch.",
        "Mốc đầu mùa xuân theo lịch tiết khí. Lập xuân do vị trí Mặt Trời quyết định, còn mùng một Tết theo chu kỳ Mặt Trăng.",
        "Vũ thủy nghĩa là nước mưa. Tên gọi gợi lúc mưa xuân làm ẩm đất, cây cối đâm chồi sau mùa lạnh.",
        "Kinh trập gợi tiếng sấm xuân đánh thức côn trùng ngủ đông. Đây là hình ảnh dân gian về sự sống trở lại khi trời ấm."
    ]
    var body:some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    card.id("card")
                    HStack {
                        Button { shift -= 1; chosen = nil } label: { Label("Năm trước",systemImage:"chevron.left") }.buttonStyle(RoundAction()).disabled(year<=1900)
                        Spacer()
                        Text("24 tiết khí · "+String(year)).font(titleFace(21))
                        Spacer()
                        Button { shift += 1; chosen = nil } label: { Label("Năm sau",systemImage:"chevron.right") }.buttonStyle(RoundAction()).disabled(year>=2100)
                    }.padding(.horizontal,4)
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:11),count:2),spacing:12) {
                        ForEach(yearTerms) { d in
                            let on=d == focus.termStart
                            Button {
                                chosen = d
                                withAnimation { proxy.scrollTo("card",anchor:.top) }
                            } label: {
                                VStack(alignment:.leading,spacing:3) {
                                    Text(d.term).font(.headline)
                                    Text("\(d.d)/\(d.m) · "+d.crossing).font(.subheadline).monospacedDigit().foregroundStyle(on ? Color.white.opacity(0.88):Porcelain.quiet)
                                }.foregroundStyle(on ? Color.white:Color.primary).lineLimit(1).minimumScaleFactor(0.8)
                                    .padding(.horizontal,14).padding(.vertical,11).frame(maxWidth:.infinity,alignment:.leading).keyFace(on,radius:17).contentShape(Rectangle())
                            }.buttonStyle(PressDepth()).accessibilityAddTraits(on ? .isSelected:[])
                        }
                    }
                    VStack(alignment:.leading,spacing:8) {
                        Text("Giờ Việt Nam, tính gần đúng. Đặc điểm mùa theo Bắc bán cầu, không phải dự báo cho nơi bạn ở.")
                        Link("Tham khảo · Đài thiên văn Hồng Kông",destination:URL(string:"https://www.hko.gov.hk/en/gts/time/24solarterms.htm")!)
                    }.font(.footnote).foregroundStyle(Porcelain.quiet).padding(.horizontal,6)
                }.padding(.horizontal,17).padding(.top,8).padding(.bottom,28)
            }
        }.paper().pageTitle("Tiết khí").navigationBarTitleDisplayMode(.inline)
        .toolbar { if shift != 0 || chosen != nil { Button("Về ngày đã chọn",systemImage:"calendar") { shift = 0; chosen = nil } } }
    }
    private var card:some View {
        let d = focus
        let a = d.termStart
        let b = d.followingTerm
        let rows:[(String,String)] = [("Bắt đầu","\(a.label), \(a.crossing)"),("Âm lịch","\(a.lunar) năm \(a.yearName)"),("Kinh độ Mặt Trời","\(d.termID*15)°"),("Tiếp theo","\(b.term), \(b.label)")]
        return VStack(alignment:.leading,spacing:12) {
            HStack {
                VStack(alignment:.leading,spacing:5) {
                    Text("MÙA "+d.seasonName.uppercased()+" · "+(d.termID%2 == 0 ? "TRUNG KHÍ" : "TIẾT")).font(.caption.bold()).foregroundStyle(wheat)
                    Text(d.term).font(titleFace(30))
                }
                Spacer()
                PrintMark(["Swallow","SolarDay","FullMoon","Tea"][((d.termID+3)%24)/6],86)
            }
            Text(notes[d.termID]).lineSpacing(4)
            Divider().overlay(wheat.opacity(0.7))
            ForEach(rows,id:\.0){row in
                HStack(alignment:.firstTextBaseline) {
                    Text(row.0).foregroundStyle(wheat)
                    Spacer(minLength:12)
                    Text(row.1).fontWeight(.semibold).multilineTextAlignment(.trailing)
                }.accessibilityElement(children:.combine)
            }
        }.font(.subheadline).padding(20).foregroundStyle(.white).jadeCard(24)
    }
}