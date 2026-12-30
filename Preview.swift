import SwiftUI
import AppKit
@main struct Preview {
    @MainActor static func main() throws{
        let app=NSApplication.shared
        app.setActivationPolicy(.accessory)
        let model=Model()
        let window=NSWindow(contentRect:NSRect(x:0,y:0,width:1000,height:690),styleMask:[.titled,.resizable],backing:.buffered,defer:false)
        let badge=NSImage(contentsOfFile:"Badge.png")!;badge.setName("Badge")
        let view=NSHostingView(rootView:Dashboard(m:model))
        view.sizingOptions=[]
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent=true
        window.styleMask.insert(.fullSizeContentView)
        window.contentView=view
        window.setFrameOrigin(NSPoint(x:-8000,y:-8000))
        window.orderFront(nil)
        model.disk=Volume(total:512*GB,free:164600*MB)
        func draw(_ name:String,_ delay:Double=0.52){
            RunLoop.current.run(until:Date().addingTimeInterval(delay))
            view.layoutSubtreeIfNeeded()
            window.display()
            let bitmap=view.bitmapImageRepForCachingDisplay(in:view.bounds)!
            view.cacheDisplay(in:view.bounds,to:bitmap)
            try! bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/"+name+".png"))
            print(name,bitmap.pixelsWide,bitmap.pixelsHigh);fflush(stdout)
        }
        window.appearance=NSAppearance(named:.aqua)
        model.navigate(.large)
        precondition(model.page == .home && !model.hasResults)
        draw("welcome",1.28)
        model.scanning=true
        model.pulse=Pulse(files:103493,bytes:12382*MB,path:"文稿",phase:1,phases:5)
        draw("working")
        model.report=sampleReport()
        model.navigate(.folders)
        precondition(!model.hasResults && model.page == .home)
        model.scanning=false
        draw("overview",1.4)
        model.navigate(.folders)
        precondition(model.page == .folders && model.rawRows.count==2)
        model.jump(model.rawRows[0])
        precondition(model.trail.count==1)
        draw("folders")
        model.navigate(.large)
        model.query="素材"
        precondition(model.rows.count==1)
        model.navigate(.clean)
        precondition(model.query.isEmpty && model.selectedRows.isEmpty)
        draw("clean")
        model.navigate(.skips)
        model.info=true
        model.navigate(.folders)
        precondition(model.page == .skips)
        model.info=false
        window.setContentSize(NSSize(width:870,height:612))
        model.needsScan=true
        model.showLabels=true
        model.navigate(.recommend)
        model.filter = .cache
        draw("suggest")
        window.appearance=NSAppearance(named:.darkAqua)
        model.needsScan=false
        model.navigate(.large)
        draw("large")
        model.navigate(.clean)
        draw("darkclean")
        model.showLabels=false
        model.navigate(.home)
        model.change="比上次扫描减少 686 MB"
        draw("compact",1.15)
        model.motionEnabled=false
        model.navigate(.skips)
        precondition(model.page == .skips && model.rows.count==1)
        draw("skip")
        window.setContentSize(NSSize(width:1000,height:690))
        model.navigate(.home)
        model.change=""
        draw("dark")
        model.report=nil
        draw("night")
        model.report=Report()
        model.navigate(.folders)
        precondition(model.rows.isEmpty)
        draw("empty")
        print("Navigation, selected tab, sheets, filtering, overview, scan protection, small layout and disabled motion passed")
    }
}
