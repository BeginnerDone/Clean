import SwiftUI
import AppKit

extension Color {
    static func pair(_ light:Int,_ dark:Int) -> Color {
        Color(nsColor:NSColor(name:nil){appearance in
            let rgb=appearance.bestMatch(from:[.darkAqua,.aqua]) == .darkAqua ? dark:light
            return NSColor(srgbRed:Double((rgb>>16)&255)/255,green:Double((rgb>>8)&255)/255,blue:Double(rgb&255)/255,alpha:1)
        })
    }
    static let sheetBG=pair(0xfbfcfe,0x10141e)
    static let sidebar=pair(0xeff3f8,0x1c2331)
    static let tintBlue=pair(0x0d5cbe,0x6dd8ff)
    static let ink=pair(0x182435,0xf0f6ff)
    static let soft=pair(0x5d697d,0xb0bfd3)
    static let line=pair(0xe6ebf2,0x293142)
    static let wash=pair(0xe9f3ff,0x172e47)
    static let sea=pair(0x008572,0x76dabe)
    static let amber=pair(0x99600b,0xf8bb73)
    static let colors:[Color]=[.pair(0x14b9b0,0x38d9cf), .pair(0x3a90fe,0x7db3ff), .pair(0x786fee,0xb39bf7),.pair(0xaaa0e2,0xb9b4ee),.pair(0x4aafcd,0x7fbfd9),.pair(0xd87191,0xf197ad),.pair(0x7b9c95,0xaac6bd)]
}
extension Level {
    var hue:Color {self == .cache ? .sea : self == .review ? .amber:.soft}
    var symbol:String {self == .cache ? "arrow.triangle.2.circlepath" : self == .review ? "questionmark.circle" : "lock.fill"}
}
let actionBlue=Color(red:0.12,green:0.39,blue:0.86)
struct ActionStyle:ButtonStyle {
    @Environment(\.lensMotion) var motion
    var primary=false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.medium)).lineLimit(1).padding(.horizontal,14).frame(height:32)
            .foregroundStyle(primary ? .white:Color.ink)
            .background(primary ? actionBlue:Color.sidebar,in:Capsule())
            .scaleEffect(configuration.isPressed && motion ? 0.958:1)
            .opacity(configuration.isPressed ? 0.64:1)
            .animation(motion ? .spring(response:0.23,dampingFraction:0.7):nil,value:configuration.isPressed)
    }
}
struct Mark:View {
    var body:some View {
        Image(nsImage:NSImage(named:"Badge") ?? NSApp.applicationIconImage).resizable().aspectRatio(contentMode:.fit).frame(width:38,height:38)
    }
}
struct Empty:View {
    let title:String,message:String
    var body:some View {
        VStack(spacing:10){
            Image(systemName:"tray").font(.system(size:27)).foregroundStyle(Color.soft)
            Text(title).font(.system(size:16,weight:.semibold))
            Text(message).foregroundStyle(Color.soft).multilineTextAlignment(.center).lineSpacing(4)
        }.frame(maxWidth:.infinity).padding(.vertical,38)
    }
}
struct ToolIcon:View {
    let name:String,title:String
    let run:()->Void
    @Live private var hover=false
    var body:some View {
        Button(action:run){
            Image(systemName:name).font(.system(size:15,weight:.medium)).foregroundStyle(hover ? Color.tintBlue:Color.soft)
                .frame(width:34,height:34).background(hover ? Color.wash:Color.clear,in:Circle()).contentShape(Circle())
        }.buttonStyle(Tactile(scale:0.89)).onHover{hover=$0}.help(title).accessibilityLabel(title)
    }
}
struct Header:View {
    @ObservedObject var m:Model
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body:some View {
        HStack(spacing:5){
            if m.hasResults {
                VStack(alignment:.leading,spacing:4){
                    Text(m.page.rawValue).font(.system(size:20,weight:.semibold))
                    if m.scope != nil || !m.status.isEmpty || m.needsScan {
                        Text(m.needsScan ? "当前为清理前的数据，请重新扫描。":(m.status.isEmpty ? m.scopeLabel:m.status))
                            .font(.callout).lineLimit(1).truncationMode(.middle).foregroundStyle(m.needsScan ? Color.amber:.soft)
                    }
                }
            }
            Spacer(minLength:8)
            if m.hasResults {
                Button{m.start(m.scope)}label:{Label("重新扫描",systemImage:"arrow.clockwise")}
                    .buttonStyle(ActionStyle()).help("重新扫描  ⌘R")
                Divider().frame(height:16).padding(.horizontal,6)
                ToolIcon(name:m.didCopy ? "checkmark.circle.fill":"doc.on.doc",title:m.didCopy ? "清单已复制":"复制分析清单，含本机路径"){m.copySummary()}
            }
            ToolIcon(name:m.motionEnabled && !reduced ? "pause.circle":"play.circle",title:reduced ? "系统已启用减弱动态效果":m.motionEnabled ? "暂停动效":"开启动效"){m.motionEnabled.toggle()}.disabled(reduced)
            OptionsMenu(m:m)
        }.frame(height:m.hasResults ? 62:45).padding(.horizontal,30)
    }
}
struct StartButton:View {
    @ObservedObject var m:Model
    @Environment(\.lensMotion) private var motion
    @Environment(\.colorScheme) private var scheme
    @Live private var hover=false
    var body:some View {
        Button{m.start(nil)}label:{
            HStack(spacing:10) {
                Image(systemName:"viewfinder").font(.system(size:17,weight:.medium)).rotationEffect(.degrees(hover && motion ? 90:0))
                Text("开始扫描").font(.system(size:15,weight:.semibold))
            }.frame(width:166,height:46).foregroundStyle(.white)
             .background(LinearGradient(colors:[Color(red:0.12,green:0.58,blue:0.86),Color(red:0.21,green:0.36,blue:0.93)],startPoint:hover ? .bottomLeading:.topLeading,endPoint:.trailing),in:Capsule())
             .shadow(color:Color.blue.opacity(hover ? 0.29:0.18),radius:hover ? 15:9,y:5)
             .scaleEffect(hover && motion ? 1.035:1)
        }.buttonStyle(Tactile()).onHover{hover=$0}.help("扫描常用位置  ⌘R")
         .animation(motion ? .spring(response:0.36,dampingFraction:0.76):nil,value:hover)
    }
}
struct Stage:View {
    var slide:AnyTransition{
        guard motion else{return .identity}
        return .asymmetric(insertion:.opacity.combined(with:.offset(y:8)).animation(.easeOut(duration:0.24).delay(0.16)),
                           removal:.opacity.animation(.easeOut(duration:0.115)))
    }
    @ObservedObject var m:Model
    @Environment(\.lensMotion) private var motion
    var body:some View{
        GeometryReader{geo in
            let w=geo.size.width, h=geo.size.height
            let summary=m.report != nil && !m.scanning
            let size=summary ? min(w*0.356,h*0.59,355):min(w*0.63,h*0.665,478)
            let cx=summary ? w*0.249:w/2
            let cy=summary ? h*0.361:h*0.373
            ZStack{
                if summary, let r=m.report{
                    Overview(m:m,r:r)
                        .frame(width:w*0.47,height:h-22,alignment:.center)
                        .position(x:w*0.707,y:h*0.485)
                        .transition(slide)
                    VStack(spacing:12){
                        HStack{
                            Text("已扫描").foregroundStyle(Color.soft)
                            Spacer()
                            Text(sizeText(r.total)).fontWeight(.medium).monospacedDigit()
                        }
                        Divider()
                        Button{m.show(.clean)}label:{
                            HStack(spacing:6){
                                Text("可再生缓存")
                                Spacer()
                                Text(sizeText(m.cacheSize)).monospacedDigit()
                                Image(systemName:"chevron.right").font(.caption.bold())
                            }.foregroundStyle(Color.tintBlue).contentShape(Rectangle())
                        }.buttonStyle(Tactile())
                        Text("\(r.fileCount.formatted()) 个文件 · \(r.date.formatted(date:.omitted,time:.shortened))").font(.callout).foregroundStyle(Color.soft).padding(.top,6)
                    }.frame(width:min(w*0.323,300)).position(x:cx,y:h*0.817).transition(slide)
                }else if m.scanning{
                    Working(m:m).frame(width:min(580,w-56)).position(x:w/2,y:h*0.83).transition(slide)
                }else{
                    Welcome(m:m).frame(width:w-48).position(x:w/2,y:h*0.831).transition(slide)
                }
                Lens(m:m,diameter:size).position(x:cx,y:cy)
                    .animation(motion ? .spring(response:0.62,dampingFraction:0.93):nil,value:summary)
            }.frame(width:w,height:h)
              .animation(motion ? .easeInOut(duration:0.21):nil,value:summary)
              .animation(motion ? .easeInOut(duration:0.3):nil,value:m.scanning)
        }
    }
}
struct Welcome:View{
    @ObservedObject var m:Model
    var body:some View {
        VStack(spacing:18){
            HStack(spacing:14){
                StartButton(m:m)
                Button{m.choose()}label:{
                    Label("选择文件夹",systemImage:"folder").font(.system(size:14,weight:.medium)).frame(width:153,height:45)
                        .background(Color.pair(0xeff2f7,0x202a3b),in:Capsule())
                }.buttonStyle(Tactile()).help("选择文件夹  ⌘O")
            }
            Label(m.status.isEmpty ? "扫描仅在本机进行，清理前需手动确认":m.status,systemImage:"checkmark.shield")
                .font(.system(size:12)).foregroundStyle(Color.soft)
        }
    }
}
struct Working:View {
    @ObservedObject var m:Model
    var body:some View {
        VStack(spacing:14){
            HStack(spacing:9){
                Image(systemName:"folder").foregroundStyle(Color.tintBlue)
                Text(compact(m.pulse.path)).truncationMode(.middle).lineLimit(1).font(.system(size:12,design:.monospaced))
            }.foregroundStyle(Color.soft)
            HStack(spacing:5){
                ForEach(1...max(m.pulse.phases,1),id:\.self){i in
                    Capsule().fill(i<=m.pulse.phase ? Color.tintBlue:Color.line).frame(width:34,height:3)
                }
                Text("位置 \(m.pulse.phase) / \(m.pulse.phases)").font(.caption).monospacedDigit().foregroundStyle(Color.soft).padding(.leading,6)
            }
            Button{m.stop()}label:{Label(m.stopping ? "正在停止":"停止扫描",systemImage:"stop.circle")}.buttonStyle(ActionStyle()).disabled(m.stopping).help("停止扫描  ⌘.")
        }
    }
}
