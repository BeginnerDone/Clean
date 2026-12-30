import SwiftUI
import AppKit

typealias Live<Value> = SwiftUI.State<Value>
private struct MotionKey:EnvironmentKey { static let defaultValue=true }
extension EnvironmentValues {
    var lensMotion:Bool {
        get {self[MotionKey.self]}
        set {self[MotionKey.self]=newValue}
    }
}

enum Theme:String,CaseIterable {
    case system="跟随系统",day="浅色",night="深色"
    var symbol:String {switch self{case .system:return "circle.lefthalf.filled";case .day:return "sun.max";case .night:return "moon.stars"}}
    var appearance:NSAppearance? {
        switch self{case .system:return nil;case .day:return NSAppearance(named:.aqua);case .night:return NSAppearance(named:.darkAqua)}
    }
}
struct Tactile:ButtonStyle {
    var scale:CGFloat=0.965
    @Environment(\.lensMotion) private var motion
    func makeBody(configuration:Configuration)->some View {
        configuration.label
            .scaleEffect(configuration.isPressed && motion ? scale:1)
            .opacity(configuration.isPressed ? 0.74:1)
            .animation(motion ? .spring(response:0.24,dampingFraction:0.72):nil,value:configuration.isPressed)
    }
}
struct Roll:ViewModifier {
    @Environment(\.lensMotion) var motion
    let amount:Int64
    func body(content:Content)->some View{
        content.monospacedDigit().contentTransition(motion ? .numericText(value:Double(amount)):.identity)
            .animation(motion ? .easeOut(duration:0.23):nil,value:amount)
    }
}
extension View {
    func rolling(_ amount:Int64)->some View{modifier(Roll(amount:amount))}
}
struct Bar:View {
    let ratio:Double
    let rank:Int
    let hue:Color
    var hot:Bool
    @Environment(\.lensMotion) var motion
    @Live private var ready=false
    var body:some View {
        GeometryReader{g in
            ZStack(alignment:.leading){
                Capsule().fill(Color.line.opacity(0.82))
                Capsule().fill(LinearGradient(colors:[hue.opacity(0.74),hue],startPoint:.leading,endPoint:.trailing))
                    .frame(width:max(1,g.size.width*min(1,ratio)))
                    .scaleEffect(x:ready || !motion ? 1:0,anchor:.leading)
                    .shadow(color:hue.opacity(hot ? 0.30:0),radius:4,y:1)
                    .animation(motion ? .spring(response:0.65,dampingFraction:0.92).delay(Double(min(10,rank))*0.045):nil,value:ready)
                    .animation(motion ? .easeInOut(duration:0.32):nil,value:ratio)
            }.scaleEffect(x:1,y:hot && motion ? 1.27:1)
        }.onAppear{ready=true}
    }
}

// Each frame samples the same family of closed curves. The main phase can be frozen
// without resetting the shape. The only per-frame invalidation is inside the lens.
struct RibbonField:View {
    var time:Double
    var scanning:Bool
    var dark:Bool
    var hover:Bool
    private static let nodes:[(Double,Double,Double)] = (0..<180).map { i in
        let angle=Double(i)*Double.pi/90
        return (angle,cos(angle),sin(angle))
    }
    private static let colors:[Color] = [0x5665fc,0x9b61fc,0x577bf7,0x05b7ec,0x0bd3bb,0x0facd5,0x4184fd,0x5665fc].map{c in
        Color(red:Double((c>>16)&255)/255,green:Double((c>>8)&255)/255,blue:Double(c&255)/255)
    }
    var body:some View{
        Canvas(opaque:false,colorMode:.nonLinear,rendersAsynchronously:false){ctx,size in
            let center=CGPoint(x:size.width/2,y:size.height/2)
            let k=min(size.width,size.height)*0.475
            let p=time
            let base=0.80+0.009*sin(p*1.4)
            let tint=GraphicsContext.Shading.conicGradient(Gradient(colors:Self.colors),center:center,angle:.radians(p*0.34+0.4))
            let shade=GraphicsContext.Shading.conicGradient(Gradient(colors:Array(Self.colors.reversed())),center:center,angle:.radians(1.2-p*0.21))
            // Harmonics are computed once per angle, independent of the 56 filaments.
            var samples=[(Double,Double,Double,Double,Double,Double,Double)]()
            samples.reserveCapacity(Self.nodes.count)
            for (a,x,y) in Self.nodes {
                let main=base + 0.047*sin(3*a+p) + 0.015*cos(5*a-p*0.45)
                let twist=0.065 + 0.095*cos(2*a-p*0.8) + 0.024*sin(5*a+p*0.55)
                let bend=0.036*sin(3*a-p*0.5)
                let wave=3*a+p*0.74
                samples.append((x,y,main,twist,bend,cos(wave),sin(wave)))
            }
            var points=Array(repeating:CGPoint.zero,count:samples.count)
            let bands=66
            for i in 0...bands {
                let t=Double(i)/Double(bands)*2-1
                let x1=0.053*sin(t*2.4),y1=0.053*cos(t*2.4),u=(1-t*t)
                for j in samples.indices {
                    let (x,y,m,w,b,c,s)=samples[j]
                    let delta=m+w*t+b*u+c*x1+s*y1
                    let r=k*min(1.044,max(0.585,delta))
                    points[j]=CGPoint(x:center.x+r*x,y:center.y+r*y)
                }
                var curve=Path()
                curve.addLines(points)
                curve.closeSubpath()
                ctx.opacity=(dark ? 0.96:0.84)*(0.99-0.32*abs(t))
                if dark && i%8 == 0 {ctx.blendMode = .plusLighter} else {ctx.blendMode = .normal}
                ctx.stroke(curve,with:i%9==0 ? shade:tint,lineWidth:max(0.75,k*0.0059))
            }
            let outer=k*1.032
            if scanning || hover {
                let n=scanning ? 16:5
                for i in 0..<n{
                    let h=Double(i)/Double(n)
                    let a=h*2*Double.pi-p*(i%2==0 ? 0.85:0.58)
                    let orbit=outer*(0.9+0.09*cos(3*a+p))
                    let dot=k*(0.005+0.0045*(0.5+0.5*sin(p*3+Double(i))))
                    ctx.opacity=0.75
                    ctx.fill(Path(ellipseIn:CGRect(x:center.x+orbit*cos(a)-dot,y:center.y+orbit*sin(a)-dot,width:dot*2,height:dot*2)),with:tint)
                }
            }
        }.accessibilityHidden(true).allowsHitTesting(false)
    }
}
struct PhaseClock {
    var origin = Date()
    var base=0.4
    var speed=0.0
    func value(_ date:Date)->Double{base+max(0,date.timeIntervalSince(origin))*speed}
    mutating func setSpeed(_ next:Double){
        let now=Date()
        base=value(now);origin=now;speed=next
    }
}
struct Lens:View {
    @ObservedObject var m:Model
    var diameter:CGFloat
    @Environment(\.lensMotion) private var motion
    @Environment(\.colorScheme) private var scheme
    @Live private var clock=PhaseClock()
    @Live private var hover=false
    @Live private var showUsed=false
    @Live private var visible=false
    @Live private var front=true
    @Live private var tilt=CGSize.zero
    private var dark:Bool{scheme == .dark}
    private var speed:Double{!motion || !front || m.info || m.cleaningSheet || m.inspect != nil ? 0:(m.scanning ? 1.70:(hover ? 0.76:0.38))}
    private var ratio:Double{m.disk.total==0 ? 0:max(0,min(1,showUsed ? m.disk.ratio:1-m.disk.ratio))}
    var body:some View {
        ZStack {
            Circle().fill(AngularGradient(colors:[.blue,.purple,.cyan,.mint,.blue],center:.center))
                .mask(RadialGradient(stops:[.init(color:.clear,location:0.30),.init(color:.white,location:0.66),.init(color:.clear,location:1)],center:.center,startRadius:0,endRadius:diameter*0.60))
                .frame(width:diameter*1.20,height:diameter*1.20)
                .opacity(dark ? 0.17:0.095).allowsHitTesting(false)
            ZStack {
                if OpticRenderer.shared != nil {
                    MetalField(clock:clock,dark:dark).allowsHitTesting(false).accessibilityHidden(true)
                }
                if OpticRenderer.shared == nil || m.scanning || hover {
                    TimelineView(.animation(minimumInterval:m.scanning || hover ? 1/30.0:1/24.0,paused:speed==0)){ctx in
                        let phase=clock.value(ctx.date)
                        ZStack {
                            if OpticRenderer.shared == nil {
                                RibbonField(time:phase,scanning:m.scanning,dark:dark,hover:hover)
                            }else{
                                OrbitDots(phase:phase,scanning:m.scanning)
                            }
                            if m.scanning {
                                Circle().trim(from:0,to:0.24)
                                    .stroke(AngularGradient(colors:[.clear,.cyan,.indigo],center:.center,startAngle:.degrees(0),endAngle:.degrees(90)),style:StrokeStyle(lineWidth:2.8,lineCap:.round))
                                    .rotationEffect(.radians(phase*1.9)).scaleEffect(0.51)
                            }
                        }
                    }
                }
            }.frame(width:diameter*1.095,height:diameter*1.095).scaleEffect(visible || !motion ? (hover && motion ? 1.032:1):0.78)
                .opacity(visible || !motion ? 1:0.15)
                .rotation3DEffect(.degrees(tilt.height),axis:(x:1,y:0,z:0))
                .rotation3DEffect(.degrees(tilt.width),axis:(x:0,y:1,z:0))
                .animation(motion ? .smooth(duration:0.31):nil,value:tilt)
                .animation(motion ? .spring(response:0.48,dampingFraction:0.8):nil,value:hover)
                .animation(motion ? .spring(response:0.9,dampingFraction:0.82):nil,value:visible)
            if !m.scanning {
                ZStack{
                    Circle().stroke(Color.soft.opacity(0.16),lineWidth:1.4)
                    Circle().trim(from:0,to:visible || !motion ? ratio:0)
                        .stroke(AngularGradient(colors:[.cyan,.blue,.indigo,.mint,.cyan],center:.center),style:StrokeStyle(lineWidth:2.2,lineCap:.round))
                        .rotationEffect(.degrees(-90))
                        .animation(motion ? .easeInOut(duration:1.05):nil,value:visible)
                    Circle().fill(Color.tintBlue).frame(width:6,height:6)
                        .offset(y:-diameter*0.262).rotationEffect(.degrees(visible || !motion ? ratio*360:0))
                        .animation(motion ? .easeInOut(duration:1.05):nil,value:visible)
                }.frame(width:diameter*0.524,height:diameter*0.524)
                  .animation(motion ? .spring(response:0.7,dampingFraction:0.89):nil,value:ratio)
            }
            readout
        }
        .frame(width:diameter,height:diameter)
        .contentShape(Circle())
        .onContinuousHover { at in
            switch at {
            case .active(let pt):
                hover=true
                if motion {tilt=CGSize(width:9*(pt.x/diameter-0.5),height:9*(0.5-pt.y/diameter))}
            case .ended: hover=false;tilt = .zero
            }
        }
        .onAppear{visible=true;front=NSApp.isActive;clock.setSpeed(speed)}
        .onReceive(NotificationCenter.default.publisher(for:NSApplication.didResignActiveNotification)){_ in front=false}
        .onReceive(NotificationCenter.default.publisher(for:NSApplication.didBecomeActiveNotification)){_ in front=true}
        .onChange(of:speed){_,v in clock.setSpeed(v)}
        .onChange(of:motion){_,v in if !v {tilt = .zero}}
    }
    @ViewBuilder private var readout:some View {
        let value=showUsed ? m.disk.used:m.disk.free
        let label=m.disk.total==0 ? "—":sizeText(value)
        if m.scanning {
            VStack(spacing:7){
                Text("已扫描文件").font(.system(size:12,weight:.medium)).foregroundStyle(Color.soft)
                Text(m.pulse.files.formatted()).font(.system(size:diameter*0.087,weight:.semibold,design:.rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.56)
                Text(sizeText(m.pulse.bytes)).font(.system(size:14,weight:.medium,design:.rounded)).foregroundStyle(Color.tintBlue).monospacedDigit()
            }.frame(width:diameter*0.46).transition(.opacity)
        }else{
            Button{showUsed.toggle()}label:{
                VStack(spacing:diameter*0.017){
                    Text((showUsed ? "已用 ":"可用 ")+String(Int((ratio*100).rounded()))+"%").font(.system(size:max(11,diameter*0.035),weight:.medium)).foregroundStyle(Color.soft)
                    HStack(alignment:.firstTextBaseline,spacing:4){
                        Text(String(label.split(separator:" ").first ?? "—")).font(.system(size:diameter*0.117,weight:.semibold,design:.rounded)).tracking(-1.35).rolling(value)
                        Text(String(label.split(separator:" ").dropFirst().first ?? "")).font(.system(size:diameter*0.048,weight:.medium,design:.rounded)).foregroundStyle(Color.soft)
                    }.lineLimit(1).minimumScaleFactor(0.62)
                    Text("共 "+sizeText(m.disk.total)).font(.system(size:max(11,diameter*0.034))).foregroundStyle(Color.soft)
                }.frame(width:diameter*0.445,height:diameter*0.36).contentShape(Rectangle())
            }.buttonStyle(Tactile()).help("点击切换已用和可用空间").accessibilityHint("切换容量显示")
        }
    }
}
