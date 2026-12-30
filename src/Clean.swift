import AppKit
import Foundation
import Darwin

// Only these specific user cache locations are ever eligible for a trash operation.
// Suggestions, the current selection, and folder names alone cannot grant eligibility.
struct CacheRule {
    enum Layout { case html, script, dart, spring }
    let name:String
    let bundleIDs:Set<String>
    let layout:Layout
    var label:String {
        switch layout {case .html:return "网页缓存";case .script:return "脚本缓存";case .dart,.spring:return "代码索引"}
    }
    static let rules:[String:CacheRule] = {
        var list=[String:CacheRule]()
        func browser(_ name:String,_ identifiers:[String],_ paths:[String]) {
            for p in paths {
                for (suffix,kind) in [("/Cache/Cache_Data",Layout.html),("/Code Cache",Layout.script)] {
                    list["/Library/"+p+suffix]=CacheRule(name:name,bundleIDs:Set(identifiers),layout:kind)
                }
            }
        }
        for (title,id,folder) in [("Microsoft Edge","com.microsoft.edgemac","Microsoft Edge"),("Chrome","com.google.Chrome","Google/Chrome")] {
            let profiles=["Default"]+(1...15).map{"Profile "+String($0)}
            browser(title,[id],profiles.map{"Caches/"+folder+"/"+$0})
        }
        browser("Codex",["com.openai.codex","com.openai.chat"],["Caches/Codex/Default","Caches/Codex/Default/Partitions/codex-browser-app","Caches/Codex/codex-browser-app","Application Support/Codex/Partitions/codex-browser-app"])
        browser("ego lite",["com.citrolabs.ego.lite"],["Caches/Citro Labs/ego lite/Default"])
        browser("Qoder",["com.qoder.ide","com.qoder.app"],["Application Support/Qoder/Partitions/native-browser"])
        browser("DeepSeek",["com.deepseek.dsh"],["Application Support/@deepseek-ai/dsh-desktop"])
        browser("喜马拉雅",["com.gemd.iting"],["Application Support/喜马拉雅"])
        browser("微信开发者工具",["com.github.Electron","com.tencent.wechatdevtools"],["appservice_0","skyline_appservice_0","simulator_0","project_host_s0"].map{"Application Support/微信开发者工具/Partitions/"+$0})
        let editors:Set<String>=["com.microsoft.VSCode","com.qoder.ide","com.google.android.studio","com.jetbrains.intellij","com.todesktop.230313mzl4w4u92"]
        list["/.dartServer/.analysis-driver"]=CacheRule(name:"Dart",bundleIDs:editors,layout:.dart)
        list["/.sts4/.symbolCache"]=CacheRule(name:"Spring Tools",bundleIDs:editors,layout:.spring)
        return list
    }()
    static func match(_ item:Entry,base:String=home)->CacheRule?{
        guard !item.file,item.issue==nil,item.tip?.level == .cache,item.bytes>0,item.inode>0,
              item.path.hasPrefix(base+"/"),base != "/" else{return nil}
        return rules[String(item.path.dropFirst(base.count))]
    }
    static let webFile = try! NSRegularExpression(pattern:"^[a-f0-9]{16}_[01s]$")
    static let springFile = try! NSRegularExpression(pattern:"^.+-[0-9a-fA-F]{32}[.]json$")
    func allows(_ name:String,dir:Bool)->Bool {
        if name.isEmpty {return dir}
        var tail=name
        switch layout {
        case .spring:
            return !dir && !name.contains("/") && Self.springFile.firstMatch(in:name,range:NSRange(name.startIndex...,in:name)) != nil
        case .dart:
            let a=name.split(separator:"/")
            guard let first=a.first,first.count==2,first.allSatisfy(\.isHexDigit) else{return false}
            if dir{return a.count==1}
            return a.count==2 && ["digest","unlinked2","linked","resolved","resolved2"].contains((name as NSString).pathExtension)
        case .script:
            let dirs=["js","wasm","electron-preload"]
            if dirs.contains(name){return dir}
            guard let prefix=dirs.first(where:{name.hasPrefix($0+"/")}) else{return false}
            tail=String(name.dropFirst(prefix.count+1))
        case .html:break
        }
        if dir { return tail=="index-dir" }
        if ["index","index-dir/the-real-index","index-dir/temp-index"].contains(tail){return true}
        return tail.utf8.count==18 && Self.webFile.firstMatch(in:tail,range:NSRange(tail.startIndex...,in:tail)) != nil
    }
}
struct CacheMark:Equatable {
    let inode:UInt64, length:Int64, changed:Int64, nanos:Int64, blocks:Int64
}
struct VerifiedCache:Identifiable {
    let item:Entry
    let rule:CacheRule
    let marks:[String:CacheMark]
    let files:Int
    var id:String {item.path}
}
struct CleanLine:Identifiable {
    let item:Entry
    let error:String?
    var id:String {item.path}
}
struct CleanReview {
    var ready:[VerifiedCache]=[]
    var excluded:[CleanLine]=[]
    var bytes:Int64 {ready.reduce(0){$0+$1.item.bytes}}
}
struct CleanResult {
    let lines:[CleanLine]
    var moved:[CleanLine] {lines.filter{$0.error==nil}}
    var bytes:Int64 {moved.reduce(0){$0+$1.item.bytes}}
}
struct Refusal:LocalizedError {
    let reason:String
    init(_ why:String){reason=why}
    var errorDescription:String?{reason}
}
enum Cleaner {
    static func running()->Set<String>{
        Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
    }
    static func onMainRunning()->Set<String> {
        if Thread.isMainThread{return running()}
        return DispatchQueue.main.sync{ running() }
    }
    static func verify(_ entry:Entry,base:String=home,running:Set<String>)throws->VerifiedCache {
        guard let rule=CacheRule.match(entry,base:base) else{throw Refusal("此路径不支持清理")}
        guard running.isDisjoint(with:rule.bundleIDs) else {throw Refusal("相关应用正在运行，请先退出")}
        let path=entry.path
        func stillSame()->Bool {
            var s=stat()
            return lstat(path,&s)==0 && (s.st_mode & S_IFMT)==S_IFDIR &&
                s.st_uid==getuid() && s.st_dev==entry.device && s.st_ino==entry.inode &&
                s.st_mtimespec.tv_sec==entry.timestamp
        }
        guard stillSame() else{throw Refusal("目录已变动，请重新扫描")}
        var marks=[String:CacheMark]()
        var bytes:Int64=0,files=0
        let length=path.utf8.count
        let ok=lensInventory(path){ p,inode,size,seconds,nanos,folder,space in
            guard let p=p,marks.count<250000,let relative=String(validatingUTF8:p.advanced(by:length)) else{return 0}
            let key=relative.isEmpty ? "":String(relative.dropFirst())
            guard rule.allows(key,dir:folder==1),marks[key]==nil else{return 0}
            marks[key]=CacheMark(inode:inode,length:size,changed:seconds,nanos:nanos,blocks:space)
            bytes+=space
            if folder==0 {files+=1}
            return 1
        }
        guard ok==1 else{throw Refusal("路径、文件类型或权限异常，已保护此目录")}
        guard marks[""]?.inode==entry.inode,bytes==entry.bytes,files>0,stillSame() else{throw Refusal("缓存内容有变化，请重新扫描")}
        return VerifiedCache(item:entry,rule:rule,marks:marks,files:files)
    }
    static func review(_ entries:[Entry],base:String=home,running:Set<String>)->CleanReview {
        var review=CleanReview()
        var seen=Set<String>()
        for entry in entries where seen.insert(entry.path).inserted {
            do { review.ready.append(try verify(entry,base:base,running:running)) }
            catch {review.excluded.append(CleanLine(item:entry,error:error.localizedDescription))}
        }
        return review
    }
    // The production caller only exposes the system Trash API. Test fixtures supply a local stand-in.
    static func apply(_ review:CleanReview,base:String=home,active:()->Set<String>,trash:(URL)throws->Void)->CleanResult {
        var lines=review.excluded
        for candidate in review.ready {
            let item=candidate.item
            do{
                let current=try verify(item,base:base,running:active())
                guard current.marks==candidate.marks else{throw Refusal("确认后内容已变化，已跳过")}
                guard active().isDisjoint(with:current.rule.bundleIDs) else{throw Refusal("应用已打开，已跳过")}
                var s=stat()
                guard let root=current.marks[""],URL(fileURLWithPath:item.path).resolvingSymlinksInPath().path==item.path,lstat(item.path,&s)==0,s.st_ino==item.inode,s.st_dev==item.device,
                      Int64(s.st_ctimespec.tv_sec)==root.changed,
                      Int64(s.st_ctimespec.tv_nsec)==root.nanos else { throw Refusal("目录已变动，已跳过") }
                try trash(URL(fileURLWithPath:item.path,isDirectory:true))
                lines.append(CleanLine(item:item,error:nil))
            }catch{lines.append(CleanLine(item:item,error:error.localizedDescription))}
        }
        return CleanResult(lines:lines)
    }
    static func sendToTrash(_ review:CleanReview)->CleanResult {
        apply(review,active:onMainRunning,trash:{url in
            try FileManager.default.trashItem(at:url,resultingItemURL:nil)
        })
    }
}

enum CleanStage {
    case verifying, review, moving, finished
    var busy:Bool {self == .verifying || self == .moving}
}
