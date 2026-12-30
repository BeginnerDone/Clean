import SwiftUI
import AppKit

enum Page:String,CaseIterable,Identifiable {
    case home="空间总览",folders="文件夹",large="大文件",clean="缓存清理",recommend="清理建议",skips="未扫描项"
    var id:Self { self }
    var icon:String{
        switch self {
        case .home:return "chart.pie"
        case .clean:return "sparkles"
        case .folders:return "folder"
        case .large:return "doc.text"
        case .recommend:return "lightbulb"
        case .skips:return "eye.slash"
        }
    }
}
enum Order:String,CaseIterable {
    case descending="从大到小",ascending="从小到大",recent="最近修改",name="按名称"
}
final class Model:ObservableObject {
    @Published var theme = Theme.system {
        didSet{NSApp.appearance=theme.appearance}
    }
    @Published var motionEnabled=true
    @Published var showLabels=false
    var hasResults:Bool {report != nil && !scanning}
    func navigate(_ target:Page) {
        guard hasResults,!protectedUI,target != page else {return}
        show(target)
    }
    @Published var page=Page.home
    @Published var report:Report?
    @Published var disk=Volume.read(home)
    @Published var scanning=false
    @Published var stopping=false
    @Published var pulse=Pulse()
    @Published var trail:[Entry]=[]
    @Published var query=""
    @Published var order=Order.descending
    @Published var cutoff=50
    @Published var filter:Level?=nil
    @Published var inspect:Entry?
    @Published var info=false
    @Published var status=""
    @Published var limit=100
    @Published var pending:String?
    @Published var change=""
    @Published var didCopy=false
    @Published var selected=Set<String>()
    @Published var activeApps=Set<String>()
    @Published var cleaningSheet=false
    @Published var step=CleanStage.review
    @Published var review=CleanReview()
    @Published var outcome=CleanResult(lines:[])
    @Published var needsScan=false
    var eligible:[Entry] {report?.tips.filter{CacheRule.match($0) != nil} ?? []}
    var selectedRows:[Entry] {eligible.filter{selected.contains($0.path)}}
    var selectedSize:Int64 {selectedRows.reduce(0){$0+$1.bytes}}
    var protectedUI:Bool {scanning || cleaningSheet || info || inspect != nil}
    func refreshApps(){
        let current=Cleaner.running()
        if activeApps != current {activeApps=current}
        if !cleaningSheet {
            let allowed=Set(selectedRows.filter{!blocked($0)}.map(\.path))
            if allowed != selected {selected=allowed}
        }
    }
    func blocked(_ entry:Entry)->Bool {
        guard let rule=CacheRule.match(entry) else {return true}
        return !activeApps.isDisjoint(with:rule.bundleIDs)
    }
    func toggle(_ entry:Entry,_ on:Bool){
        guard !protectedUI,!needsScan,eligible.contains(where:{$0.path==entry.path}) else{return}
        if on && !blocked(entry) {selected.insert(entry.path)} else {selected.remove(entry.path)}
    }
    func checkSelection(){
        guard !protectedUI,!needsScan,page == .clean,!selectedRows.isEmpty else{return}
        let frozen=selectedRows
        let running=Cleaner.running()
        step = .verifying
        cleaningSheet=true
        DispatchQueue.global(qos:.userInitiated).async { [weak self] in
            let ready=Cleaner.review(frozen,running:running)
            DispatchQueue.main.async { [weak self] in
                self?.review=ready; self?.step = .review
            }
        }
    }
    func confirmMove(){
        guard cleaningSheet,step == .review,!review.ready.isEmpty,!needsScan else{return}
        let confirmed=review
        step = .moving
        DispatchQueue.global(qos:.userInitiated).async { [weak self] in
            let result=Cleaner.sendToTrash(confirmed)
            DispatchQueue.main.async { [weak self] in
                guard let self=self else{return}
                self.outcome=result
                self.selected=[]
                self.review=CleanReview()
                self.needsScan = !result.moved.isEmpty
                if self.needsScan {self.status="已移至废纸篓，请重新扫描以更新结果"}
                self.refreshDisk()
                self.step = .finished
            }
        }
    }
    func endReview(_ rescan:Bool=false){
        guard !step.busy else{return}
        cleaningSheet=false
        review=CleanReview()
        if rescan { start(scope) }
    }
    private var token:Ticket?
    var scope:String? { scanning ? pending : report?.scope }
    var scopeLabel:String { scope.map(compact) ?? "常用位置" }
    var cacheSize:Int64 { report?.tips.filter{$0.tip?.level == .cache}.reduce(0){$0+$1.bytes} ?? 0 }
    func show(_ p:Page) {
        guard !scanning && !cleaningSheet else{return}
        selected=[];page=p; if p == .clean {refreshApps()}; query="";order = .descending;filter=nil;trail=[];cutoff=50;limit=100
        if p == .folders, let r=report, r.scope != nil, let root=r.roots.first { trail=[root] }
    }
    func choose(){
        let chooser=NSOpenPanel()
        chooser.canChooseDirectories=true
        chooser.canChooseFiles=false
        chooser.allowsMultipleSelection=false
        chooser.canCreateDirectories=false
        chooser.title="选择要分析的文件夹"
        chooser.prompt="只读扫描"
        chooser.message="仅分析所选目录，不跟随符号链接，不改动文件。"
        if chooser.runModal() == .OK,let path=chooser.url?.standardizedFileURL.path { start(path) }
    }
    func start(_ path:String?) {
        guard !scanning && !cleaningSheet else{return}
        let t=Ticket()
        token=t;pending=path;stopping=false;status="";selected=[]
        pulse=Pulse(phases:path==nil ? 5:1)
        scanning=true
        disk=Volume.read(path ?? home)
        DispatchQueue.global(qos:.utility).async { [weak self] in
            let result=scan(path,ticket:t){ x in
                DispatchQueue.main.async{ [weak self] in if self?.token === t { self?.pulse=x } }
            }
            DispatchQueue.main.async{ [weak self] in
                guard let m=self,m.token === t else{return}
                m.scanning=false;m.stopping=false;m.token=nil
                if let result=result,!t.cancelled {
                    let destination:Page = m.report==nil || m.page == .clean ? m.page:.home
                    m.needsScan=false;m.outcome=CleanResult(lines:[])
                    m.change = Self.compare(m.report,result)
                    m.didCopy=false
                    m.report=result
                    m.show(destination)
                } else {
                    m.status=m.report == nil ? "已停止扫描" : "已停止，本页保留上一次完整结果"
                }
                m.refreshDisk()
            }
        }
    }
    func stop(){ stopping=true;token?.cancel() }
    func refreshDisk(){disk=Volume.read(scope ?? home)}
    func jump(_ row:Entry){
        guard let r=report else{return}
        if r.folders[row.path]?.isEmpty != false {inspect=row;return}
        if page != .folders {
            show(.folders)
            if r.scope==nil,let parent=r.roots.first(where:{$0.path==home && row.path.hasPrefix(home+"/")}) {trail=[parent]}
        }
        if trail.last?.path != row.path {trail.append(row)}
        query="";limit=100
    }
    func back(){if !trail.isEmpty{trail.removeLast()};query="";limit=100}
    var rawRows:[Entry] {
        guard let r=report else{return []}
        switch page {
        case .home:return r.overview
        case .clean:return eligible
        case .folders:return trail.last.map{r.folders[$0.path] ?? []} ?? r.roots
        case .large:return r.files.filter{$0.bytes>=Int64(cutoff)*MB}
        case .recommend:return r.tips.filter{filter==nil || $0.tip?.level==filter}
        case .skips:return r.skipped
        }
    }
    var rows:[Entry]{
        var items=rawRows
        if !query.isEmpty {items=items.filter{$0.path.localizedCaseInsensitiveContains(query) || $0.name.localizedCaseInsensitiveContains(query) || ($0.tip?.name.localizedCaseInsensitiveContains(query) ?? false) || ($0.issue?.contains(query) ?? false)}}
        if page != .skips {
            switch order {
            case .ascending: items.sort{$0.bytes<$1.bytes}
            case .recent:items.sort{$0.timestamp>$1.timestamp}
            case .name:items.sort{$0.name.localizedStandardCompare($1.name) == .orderedAscending}
            case .descending:break
            }
        }
        return items
    }
    static func compare(_ old:Report?,_ fresh:Report)->String {
        guard let old=old,old.scope==fresh.scope else{return ""}
        let delta=fresh.total-old.total
        var note="比上次扫描"
        note += delta == 0 ? "无变化":(delta>0 ? "增加 ":"减少 ")+sizeText(abs(delta))
        let previous=Dictionary(old.overview.map{($0.path,$0.bytes)},uniquingKeysWith:max)
        let growth=fresh.overview.compactMap{row -> (String,Int64)? in
            guard let bytes=previous[row.path],row.bytes-bytes>=MB else{return nil}
            return (row.name,row.bytes-bytes)
        }.max{$0.1<$1.1}
        if let (label,bytes)=growth {note += "    ·    \(label) 增加 \(sizeText(bytes))"}
        if old.skippedCount != fresh.skippedCount {note += "    ·    未扫描项数量有变化"}
        return note
    }
    func summary()->String {
        guard let r=report else{return ""}
        var lines=["空间透镜  ·  "+r.date.formatted(date:.numeric,time:.shortened),"范围  "+scopeLabel,
        "磁盘可用  "+sizeText(disk.free)+" / "+sizeText(disk.total),
        "已统计  \(r.fileCount) 个文件，共 "+sizeText(r.total),
        "跳过  \(r.skippedCount) 项。列表之间有重叠，请勿相加。缓存占用不等于可释放容量。"]
        if needsScan {lines.append("此报告为清理前的快照，请重新扫描。")}
        if !change.isEmpty { lines.append(change) }
        func section(_ title:String,_ items:[Entry]){
            lines += ["","【"+title+"】"]
            if items.isEmpty { lines.append("无") }
            for item in items {
                var data=[item.issue ?? sizeText(item.bytes), compact(item.path)]
                if let tip=item.tip {data.append(tip.name)}
                lines.append(data.joined(separator:"    "))
            }
        }
        section("主要目录",r.overview)
        for level in Level.allCases {section(level.rawValue,r.tips.filter{$0.tip?.level==level})}
        section("大文件 · 至少 50 MB",r.files)
        section("未扫描项 · 最多列出 1500 条",r.skipped)
        return lines.joined(separator:"\n")
    }
    func copySummary(){
        let paste=NSPasteboard.general
        paste.clearContents()
        didCopy=paste.setString(summary(),forType:.string)
        DispatchQueue.main.asyncAfter(deadline:.now()+2.5){ [weak self] in self?.didCopy=false }
    }
    func reveal(_ entry:Entry){
        let fm=FileManager.default
        var p=entry.path
        while p != "/" && !p.isEmpty && !fm.fileExists(atPath:p) {p=up(p)}
        if p.isEmpty {return}
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath:p)])
    }
    func copy(_ entry:Entry){
        let b=NSPasteboard.general
        b.clearContents()
        b.setString(entry.path,forType:.string)
    }
}
