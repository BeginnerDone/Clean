import SwiftUI
import AppKit

// An inactive destination always has a full-size hit target. Only selection
// changes geometry, so hovering cannot move a target out from under the cursor.
struct ReportDock:View {
    @ObservedObject var m:Model
    @Namespace private var cursor
    @Live private var hover:Page?
    @Environment(\.lensMotion) private var motion
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var solid
    private var dark:Bool{scheme == .dark}

    var body:some View {
        HStack(spacing:3) {
            ForEach(Page.allCases){p in
                destination(p)
            }
        }
        .padding(6)
        .background {
            Capsule().fill(Color.pair(0xdfe5ef,0x3b4452))
                .shadow(color:Color.black.opacity(dark ? 0.25:0.065),radius:11,y:4)
                .shadow(color:Color.black.opacity(0.035),radius:2,y:1)
            Capsule().fill(solid ? AnyShapeStyle(Color.sheetBG):AnyShapeStyle(.ultraThinMaterial))
                .overlay(Capsule().fill(Color.pair(0xffffff,0x1a2231).opacity(dark ? 0.78:0.9)))
                .padding(0.75)
        }
        .animation(motion ? .spring(response:0.35,dampingFraction:0.84):nil,value:m.page)
        .animation(motion ? .spring(response:0.34,dampingFraction:0.89):nil,value:m.showLabels)
        .accessibilityElement(children:.contain)
        .accessibilityLabel("分析导航")
    }

    private func destination(_ p:Page)->some View{
        let active = m.page == p
        let named = active || m.showLabels
        let hot = hover == p
        return Button {
            hover=nil
            m.navigate(p)
        } label:{
            HStack(spacing:0){
                Image(systemName:p.icon)
                    .symbolVariant(active ? .fill:.none)
                    .font(.system(size:16,weight:active ? .semibold:.medium))
                    .frame(width:21,height:21)
                    .offset(y:motion && hot && !active ? -2:0)
                Text(p.rawValue)
                    .font(.system(size:13,weight:active ? .semibold:.medium))
                    .fixedSize()
                    .padding(.leading,7)
                    .frame(width:named ? 60:0,alignment:.leading)
                    .clipped()
                    .opacity(named ? 1:0)
                    .accessibilityHidden(true)
            }
            .frame(width:named ? 109:49,height:40)
            .foregroundStyle(active ? Color.tintBlue:hot ? Color.ink:Color.soft)
            .background{
                if active {
                    Capsule().fill(Color.pair(0xe1efff,0x194665))
                        .matchedGeometryEffect(id:"selection",in:cursor)
                }else if hot{
                    Capsule().fill(Color.soft.opacity(0.09))
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(Tactile(scale:0.94))
        .accessibilityLabel(p.rawValue)
        .accessibilityAddTraits(active ? .isSelected:[])
        .onHover{on in
            if on {hover=p} else if hover==p {hover=nil}
        }
        .overlay(alignment:.top){
            if hot && !named {
                Text(p.rawValue)
                    .font(.system(size:12,weight:.medium))
                    .foregroundStyle(Color.sheetBG)
                    .fixedSize().padding(.horizontal,11).padding(.vertical,6)
                    .background(Color.ink,in:Capsule())
                    .offset(y:-38)
                    .transition(motion ? .opacity.combined(with:.offset(y:3)):.identity)
                    .accessibilityHidden(true).allowsHitTesting(false)
            }
        }
        .animation(motion ? .easeOut(duration:0.14):nil,value:hot)
    }
}

struct OptionsMenu:View {
    @ObservedObject var m:Model
    var body:some View {
        Menu {
            if !m.scanning {
                Button {m.refreshDisk()} label:{Label("刷新磁盘容量",systemImage:"arrow.clockwise")}
                if m.report != nil {
                    Button {m.choose()} label:{Label("选择文件夹…",systemImage:"folder.badge.plus")}
                    if m.scope != nil {
                        Button{m.start(nil)} label:{Label("扫描常用位置",systemImage:"internaldrive")}
                    }
                }
                Divider()
            }
            Picker("外观",selection:$m.theme) {
                ForEach(Theme.allCases,id:\.self){t in Label(t.rawValue,systemImage:t.symbol).tag(t)}
            }
            Toggle("始终显示导航文字",isOn:$m.showLabels)
            Divider()
            Button{m.info=true} label:{Label("使用说明",systemImage:"questionmark.circle")}
        } label:{
            Image(systemName:"ellipsis.circle")
                .font(.system(size:17,weight:.medium)).foregroundStyle(Color.soft)
                .frame(width:32,height:34)
        }
        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        .accessibilityLabel("更多选项").help("外观、导航与使用说明")
    }
}
