import AppKit
import SwiftUI

@MainActor final class AppDelegate:NSObject,NSApplicationDelegate,NSMenuItemValidation {
    let model=Model()
    var window:NSWindow!
    func applicationDidFinishLaunching(_ notification: Notification){
        let main=NSMenu()
        func group(_ name:String)->NSMenu {
            let node=NSMenuItem(title:name,action:nil,keyEquivalent:"")
            main.addItem(node)
            let menu=NSMenu(title:name)
            node.submenu=menu
            return menu
        }
        let app=group("空间透镜")
        app.addItem(withTitle:"关于空间透镜",action:#selector(NSApplication.orderFrontStandardAboutPanel(_:)),keyEquivalent:"")
        app.addItem(.separator())
        app.addItem(withTitle:"隐藏空间透镜",action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        app.addItem(withTitle:"退出空间透镜",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let file=group("扫描")
        for (name,selector,key) in [("扫描当前范围",#selector(rescan),"r"),("选择文件夹…",#selector(choose),"o"),("扫描常用位置",#selector(standard),"1"),("停止扫描",#selector(stop),".")] {
            file.addItem(withTitle:name,action:selector,keyEquivalent:key).target=self
        }
        file.addItem(.separator())
        file.addItem(withTitle:"关闭窗口",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        let edit=group("编辑")
        for (name,selector,key) in [("撤销",Selector(("undo:")),"z"),("剪切",#selector(NSText.cut(_:)),"x"),("复制",#selector(NSText.copy(_:)),"c"),("粘贴",#selector(NSText.paste(_:)),"v"),("全选",#selector(NSText.selectAll(_:)),"a")] {
            edit.addItem(withTitle:name,action:selector,keyEquivalent:key)
        }
        let navigation=group("显示")
        for (n,page) in Page.allCases.enumerated(){
            let item=navigation.addItem(withTitle:page.rawValue,action:#selector(goToPage(_:)),keyEquivalent:String(n+1))
            item.keyEquivalentModifierMask=[.command,.option]
            item.tag=n
            item.target=self
        }
        let help=group("帮助")
        help.addItem(withTitle:"范围与权限说明",action:#selector(info),keyEquivalent:"?").target=self
        NSApp.mainMenu=main
        let rect=NSScreen.main?.visibleFrame ?? NSRect(x:0,y:0,width:1280,height:820)
        window=NSWindow(contentRect:NSRect(x:0,y:0,width:min(1000,rect.width-44),height:min(710,rect.height-62)),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
        window.title="空间透镜"
        window.isReleasedWhenClosed=false
        window.titlebarAppearsTransparent=true
        window.titleVisibility = .hidden
        window.styleMask.insert(.fullSizeContentView)
        window.backgroundColor=NSColor(Color.sheetBG)
        let view=NSHostingView(rootView:Dashboard(m:model))
        view.sizingOptions=[]
        window.contentView=view
        window.contentMinSize=NSSize(width:870,height:612)
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
    }
    func applicationDidBecomeActive(_ notification:Notification){model.refreshDisk();model.refreshApps()}
    func applicationShouldTerminate(_ sender:NSApplication)->NSApplication.TerminateReply {model.cleaningSheet && model.step.busy ? .terminateCancel:.terminateNow}
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool {true}
    func applicationWillTerminate(_ notification:Notification){model.stop()}
    var available:Bool {!model.protectedUI}
    @objc func goToPage(_ sender:NSMenuItem) {
        guard Page.allCases.indices.contains(sender.tag) else{return}
        model.navigate(Page.allCases[sender.tag])
    }
    func validateMenuItem(_ item:NSMenuItem)->Bool {
        if item.action == #selector(goToPage(_:)){
            item.state=model.hasResults && Page.allCases.firstIndex(of:model.page)==item.tag ? .on:.off
            return model.hasResults && available
        }
        if item.action == #selector(stop){return model.scanning && !model.stopping}
        return available
    }
    @objc func rescan(){if available{model.start(model.scope)}}
    @objc func choose(){if available{model.choose()}}
    @objc func standard(){if available{model.start(nil)}}
    @objc func stop(){if model.scanning{model.stop()}}
    @objc func info(){if available{model.info=true}}
}
@main struct LensApp {
    @MainActor static func main() {
        let app=NSApplication.shared
        let delegate=AppDelegate()
        app.setActivationPolicy(.regular)
        app.delegate=delegate
        withExtendedLifetime(delegate){app.run()}
    }
}
