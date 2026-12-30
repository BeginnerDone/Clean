import Foundation
import Darwin

let home = FileManager.default.homeDirectoryForCurrentUser.path
let MB: Int64 = 1_000_000
let GB: Int64 = 1_000_000_000
func compact(_ path: String) -> String {
    if path == home { return "~" }
    return path.hasPrefix(home + "/") ? "~" + String(path.dropFirst(home.count)) : path
}
func sizeText(_ bytes: Int64) -> String {
    if bytes >= GB { return String(format: bytes >= 10*GB ? "%.1f GB" : "%.2f GB",Double(bytes)/1e9) }
    if bytes >= MB { return String(format: bytes >= 100*MB ? "%.0f MB" : "%.1f MB",Double(bytes)/1e6) }
    if bytes >= 1000 { return String(format:"%.0f KB",Double(bytes)/1e3) }
    return "\(bytes) B"
}
func up(_ path: String) -> String { (path as NSString).deletingLastPathComponent }
func leaf(_ path: String) -> String { path == "/" ? "/" : (path as NSString).lastPathComponent }
func pretty(_ path: String) -> String {
    let labels = [home:"个人主目录","/Applications":"应用程序","/Users/Shared":"共享文件","/Library":"系统资源库","/opt/homebrew":"Homebrew",home+"/Library":"用户资源库",home+"/Desktop":"桌面",home+"/Documents":"文稿",home+"/Downloads":"下载",home+"/Pictures":"图片",home+"/Movies":"影片",home+"/Music":"音乐",home+"/Library/Application Support":"应用支持",home+"/Library/Caches":"应用缓存"]
    return labels[path] ?? leaf(path)
}
struct Volume {
    var total: Int64 = 0, free: Int64 = 0
    var used: Int64 { max(0,total-free) }
    var ratio: Double { Double(used)/Double(max(1,total)) }
    static func read(_ path:String) -> Volume {
        var s=statfs()
        guard statfs(path,&s) == 0 else { return Volume() }
        return Volume(total:Int64(s.f_blocks)*Int64(s.f_bsize),free:Int64(s.f_bavail)*Int64(s.f_bsize))
    }
}
enum Level: String, CaseIterable {
    case cache="可再生缓存", review="需先确认", keep="建议保留"
}
struct Advice {
    let level: Level
    let name: String
    let message: String
}
func advice(_ path: String) -> Advice? {
    let part=leaf(path)
    let p=compact(path)
    let browser = p.hasPrefix("~/Library/Caches/") || p.hasPrefix("~/Library/Application Support/")
    let webPaths = ["Microsoft Edge/","Google/Chrome/","Codex/","Qoder/","Citro Labs/ego lite/","@deepseek-ai/dsh-desktop/","微信开发者工具/Partitions/","喜马拉雅/"]
    if browser && (p.hasSuffix("/Cache/Cache_Data") || p.hasSuffix("/Code Cache")) &&
        webPaths.contains(where:{p.hasPrefix("~/Library/Caches/"+$0) || p.hasPrefix("~/Library/Application Support/"+$0)}) &&
        !p.contains("/Service Worker/") && !p.contains("/IndexedDB/") && !p.contains("/File System/") {
        let title = p.components(separatedBy:"/")[3]
        let app = ["Citro Labs":"ego lite","@deepseek-ai":"DeepSeek","Google":"Chrome"][title] ?? title
        return Advice(level:.cache,name:app+(part=="Code Cache" ? " · 脚本缓存" : " · 网页缓存"),message:"优先使用应用内的缓存管理，只勾选缓存图片和文件。保留 Cookie、站点数据和历史记录。下次打开可能需要重新下载资源。")
    }
    switch p {
    case "~/.npm/_cacache","~/Library/Caches/pnpm/metadata-v1.3","~/Library/Caches/pip/http-v2","~/.nvm/.cache/bin":
        return Advice(level:.cache,name:"软件包下载缓存",message:"用对应包管理器的缓存管理功能处理。请先确认有网络并且没有正在运行的安装任务，离线安装可能需要这些文件。")
    case "~/.dartServer/.analysis-driver","~/.sts4/.symbolCache","~/Library/Caches/typescript":
        return Advice(level:.cache,name:"开发工具索引",message:"编辑器或语言服务通常能重建这些数据。先退出相关工具，保留项目配置和源码。重建可能需要时间或网络。")
    case "~/.codex/sessions","~/.codex/archived_sessions":
        return Advice(level:.keep,name:"Codex 会话记录",message:"可能包含对话和历史任务。请先确认会话是否还要使用，不能当成网页缓存。")
    case "~/.cache/codex-runtimes","~/Library/Caches/ms-playwright","~/.gradle/wrapper","~/.nvm/versions/node","~/.local/share/fnm/node-versions":
        return Advice(level:.keep,name:"工具运行环境",message:"软件、测试或构建任务可能直接使用这些程序。只有确定不再使用对应版本时，才适合通过原工具卸载。")
    case "~/.gradle/caches","~/.m2/repository","~/.cargo/registry","~/.pub-cache","~/Library/pnpm/store","~/.npm/_npx":
        return Advice(level:.review,name:"开发依赖仓库",message:"可能包含私有依赖、正在使用的命令或本地构建版本。先确认能重新获取，使用对应工具管理。")
    case "~/Library/Application Support/Qoder/User","~/Library/Application Support/Qoder/SharedClientCache":
        return Advice(level:.keep,name:"Qoder 工作区和本地数据",message:"可能包含编辑历史、会话、索引和数据库。需要清理索引时，请优先使用应用本身的管理功能。")
    case "~/Library/Application Support/SodaMusic/LunaCacheV2":
        return Advice(level:.review,name:"音乐缓存",message:"请在音乐应用中确认哪些是在线缓存，保留下载歌曲及离线内容。")
    default: break
    }
    if p.contains("/Library/Application Support/") || p.contains("/Library/Containers/") || p.contains("/Library/Group Containers/") {
        if ["IndexedDB","WebStorage","File System","Local Storage","books"].contains(part) {
            return Advice(level:.keep,name:"应用本地数据",message:"可能有离线文件、作品、会话或站点数据库。请通过对应应用核实内容。")
        }
        return nil
    }
    if path.contains(".app/") || path.contains("/.git/") || path.contains("/.svn/") || p.contains("/Library/Caches/") || p.hasPrefix("/opt/homebrew/") || p.hasPrefix("~/.nvm/") || p.hasPrefix("~/.vscode/") || p.hasPrefix("~/.qoder/") {return nil}
    if [".git",".svn"].contains(part) { return Advice(level:.keep,name:"版本库数据",message:"包含项目版本历史或本地工作副本信息。请保留，勿单独移除内部文件。") }
    if part=="node_modules" {
        return Advice(level:.review,name:leaf(up(path))+" · 项目依赖",message:"仅按目录名识别，未验证锁文件、私有仓库或使用状态。确认项目闲置、没有手动修改并可重装后，再用包管理器处理。")
    }
    if ["target","dist","build",".next",".vite","unpackage"].contains(part) {
        return Advice(level:.review,name:leaf(up(path))+" · "+part,message:"可能是构建产物，也可能是受版本控制的代码或唯一的安装包。请核对源码、版本状态和备份。优先使用项目自己的清理命令。")
    }
    if part=="ndk" || path.hasSuffix("/sdk/emulator") || path.hasSuffix("/flutter/bin/cache") {
        return Advice(level:.keep,name:"移动开发组件",message:"Android 或 Flutter 工程可能需要此版本。请通过 SDK 管理工具核对项目版本要求。")
    }
    return nil
}
struct Entry: Identifiable {
    let path: String
    var bytes: Int64
    var timestamp: Int64=0
    var file=false
    var issue: String?=nil
    var tip: Advice?=nil
    var inode:UInt64=0
    var device:Int32=0
    var id: String { path }
    var name: String { pretty(path) }
}
struct Report {
    var roots:[Entry]=[]
    var folders:[String:[Entry]]=[:]
    var files:[Entry]=[]
    var tips:[Entry]=[]
    var skipped:[Entry]=[]
    var skippedCount=0
    var fileCount:Int64=0
    var total:Int64=0
    var date=Date()
    var elapsed:TimeInterval=0
    var scope:String?
    var overview:[Entry] {
        let key=scope ?? home
        let top = folders[key] ?? []
        return (top + roots.filter { $0.path != key }).sorted{ $0.bytes > $1.bytes }
    }
}
struct Pulse {
    var files:Int64=0, bytes:Int64=0
    var path=""
    var phase=1, phases=1
}
final class Ticket: @unchecked Sendable {
    private let lock=NSLock()
    private var stop=false
    func cancel(){ lock.lock(); stop=true; lock.unlock() }
    var cancelled:Bool { lock.lock(); defer{ lock.unlock() }; return stop }
}
private struct Link:Hashable { let ino:UInt64; let dev:Int32 }
func scan(_ chosen:String?, ticket:Ticket, progress:@escaping (Pulse)->Void) -> Report? {
    let start=Date()
    var r=Report(scope:chosen)
    var seen=Set<Link>()
    let standard=[home,"/Applications","/opt/homebrew","/Library","/Users/Shared"]
    let roots=chosen.map{[$0]} ?? standard.filter{FileManager.default.fileExists(atPath:$0)}
    let sensitive=Set(["Containers","Group Containers","Mail","Messages","Safari","Calendars","Accounts","PersonalizationPortrait","CloudStorage","Mobile Documents","Application Support/MobileSync","Application Support/CloudDocs","Application Support/AddressBook","Application Support/Google/Chrome","Application Support/Microsoft Edge","Application Support/Firefox"].map{home+"/Library/"+$0})
    var last:TimeInterval=0
    var candidates:[Entry]=[]
    for (n,root) in roots.enumerated(){
        if ticket.cancelled {return nil}
        let previous=r.fileCount, bytesBefore=r.total
        let result=walkLocal(root) { kind, raw, bytes, modified, count, ino, dev in
            guard let raw=raw else{return 0}
            if kind==0 {
                if ticket.cancelled {return -1}
                r.fileCount=previous+count
                r.total=bytesBefore+bytes
                let now=ProcessInfo.processInfo.systemUptime
                if now-last>0.16 {
                    last=now
                    progress(Pulse(files:r.fileCount,bytes:r.total,path:String(cString:raw),phase:n+1,phases:roots.count))
                }
                return 0
            }
            if kind==3 { return seen.insert(Link(ino:ino,dev:dev)).inserted ? 0:1 }
            let path=String(cString:raw)
            if kind==5 {
                if sensitive.contains(path) || path.hasSuffix(".photoslibrary") || path.hasSuffix("/.Trash") || path.hasSuffix("/.Trashes") || path.hasSuffix("/Library/CloudStorage") || path.hasSuffix("/Library/Mobile Documents") || path=="/System/Volumes" || path=="/Volumes" { return 1 }
                return 0
            }
            if kind==4 {
                r.skippedCount+=1
                if r.skipped.count<1500 {
                    let reason:String
                    switch modified {
                    case -1:reason="默认跳过的隐私或系统目录"
                    case -2:reason="云端占位项"
                    case -3:reason="其他挂载卷"
                    case -4:reason="符号链接"
                    case 1,13:reason="没有读取权限"
                    case 2:reason="扫描期间路径已变动"
                    default:reason="无法读取（\(modified)）"
                    }
                    r.skipped.append(Entry(path:path,bytes:0,issue:reason))
                }
                return 0
            }
            var item=Entry(path:path,bytes:bytes,timestamp:modified,file:kind==2,inode:ino,device:dev)
            if kind==2 { r.files.append(item);return 0 }
            if bytes>=MB, let tip=advice(path), bytes>=5*MB || tip.level == .cache {
                item.tip=tip
                candidates.append(item)
            }
            if path==root { r.roots.append(item) }
            else if bytes>=MB { r.folders[up(path),default:[]].append(item) }
            return 0
        }
        if result != 0 || ticket.cancelled {return nil}
    }
    // A directory is counted at most once in the recommendations, even for nested dependencies.
    let keys=Set(candidates.map{$0.path})
    r.tips=candidates.filter { item in
        var p=up(item.path)
        while !p.isEmpty && p != "/" {
            if keys.contains(p) {return false}
            p=up(p)
        }
        return true
    }.sorted{$0.bytes>$1.bytes}
    for key in Array(r.folders.keys) { r.folders[key]?.sort{$0.bytes>$1.bytes} }
    r.roots.sort{$0.bytes>$1.bytes}
    r.files.sort{$0.bytes>$1.bytes}
    r.date=Date()
    r.elapsed=r.date.timeIntervalSince(start)
    return ticket.cancelled ? nil:r
}
