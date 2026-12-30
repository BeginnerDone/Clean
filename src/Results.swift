import SwiftUI
import AppKit
private typealias ViewFlag = SwiftUI.State<Bool>

struct FolderRow:View {
    @ObservedObject var m:Model
    let item:Entry
    let rank:Int
    let maxSize:Int64
    var chart:Bool=false
    @ViewFlag private var hover=false
    @Environment(\.lensMotion) private var motion
    var hue:Color{Color.colors[rank%Color.colors.count]}
    var body:some View {
        HStack(spacing:12){
            Button{m.jump(item)}label:{
                HStack(spacing:12){
                    Image(systemName:item.path.hasSuffix(".app") ? "app.fill":"folder.fill").font(.system(size:18)).frame(width:23).foregroundStyle(hue)
                    if chart {
                        Text(item.name).lineLimit(1).truncationMode(.middle).frame(width:94,alignment:.leading)
                    }else{
                        VStack(alignment:.leading,spacing:5) {
                            Text(item.name).fontWeight(.medium).lineLimit(1).truncationMode(.middle)
                            Text(compact(item.path)).font(.system(size:11)).foregroundStyle(Color.soft).lineLimit(1).truncationMode(.middle)
                        }.frame(maxWidth:.infinity,alignment:.leading)
                    }
                    Bar(ratio:Double(item.bytes)/Double(max(1,maxSize)),rank:rank,hue:hue,hot:hover)
                        .frame(maxWidth:chart ? .infinity:135).frame(height:chart ? 7:6)
                    Text(sizeText(item.bytes)).monospacedDigit().fontWeight(.medium).frame(width:88,alignment:.trailing)
                    Image(systemName:m.report?.folders[item.path]?.isEmpty==false ? "chevron.right":"info.circle").font(.system(size:11,weight:.semibold)).foregroundStyle(Color.soft).frame(width:14)
                }.frame(height:chart ? 43:56).contentShape(Rectangle())
            }.buttonStyle(.plain).help(compact(item.path))
            if !chart {RowButtons(m:m,item:item)}
        }.padding(.horizontal,8).background(hover ? Color.sidebar:.clear,in:RoundedRectangle(cornerRadius:8))
            .animation(motion ? .easeOut(duration:0.16):nil,value:hover).onHover{hover=$0}.contextMenu{QuickMenu(m:m,item:item)}
    }
}
struct QuickMenu:View {
    let m:Model,item:Entry
    var body:some View {
        Button("查看详情"){m.inspect=item}
        Button("在访达中显示"){m.reveal(item)}
        Button("复制路径"){m.copy(item)}
    }
}
struct RowButtons:View {
    let m:Model,item:Entry
    var body:some View{
        Button{m.reveal(item)}label:{Image(systemName:"magnifyingglass").frame(width:24,height:26).contentShape(Rectangle())}.foregroundStyle(Color.soft).buttonStyle(.plain).help("在访达中显示").accessibilityLabel("在访达中显示")
    }
}
struct Overview:View {
    @ObservedObject var m:Model
    let r:Report
    var body:some View {
        let items=r.overview
        VStack(alignment:.leading,spacing:0) {
            HStack {
                Text("主要空间占用").font(.system(size:18,weight:.semibold))
                Spacer()
                Button("浏览文件夹 ›"){m.show(.folders)}.buttonStyle(.plain).foregroundStyle(Color.tintBlue)
            }.padding(.bottom,9)
            if !m.change.isEmpty {
                Text(m.change).font(.system(size:12,weight:.medium)).foregroundStyle(Color.tintBlue).lineLimit(2).help(m.change).padding(.bottom,8)
            }
            if items.isEmpty {
                if r.files.isEmpty {
                    Empty(title:r.skippedCount>0 ? "没有可展示的子目录":"没有大于 1 MB 的子目录",message:"扫描占用包含所选目录下直接存放的文件。")
                }else {
                    Button("查看当前目录中的大文件 ›"){m.show(.large)}.buttonStyle(.plain).foregroundStyle(Color.tintBlue).padding(.vertical,17)
                }
            }else{
                ForEach(Array(items.prefix(7).enumerated()),id:\.element.id){i,row in
                    FolderRow(m:m,item:row,rank:i,maxSize:items.first?.bytes ?? 1,chart:true)
                }
            }
            Divider().padding(.vertical,15)
            HStack{
                Text("仅统计可读取的内容").font(.system(size:12)).foregroundStyle(Color.soft).lineLimit(2)
                Spacer()
                if r.skippedCount>0 {
                    Button("查看 \(r.skippedCount) 个未扫描项 ›"){m.show(.skips)}.buttonStyle(.plain).font(.system(size:12)).foregroundStyle(Color.tintBlue)
                }
            }
        }
    }
}
struct Badge:View {
    let level:Level
    var body:some View{
        Label(level.rawValue,systemImage:level.symbol).font(.system(size:11,weight:.medium)).foregroundStyle(level.hue).padding(.vertical,5).padding(.horizontal,8).background(level.hue.opacity(0.09),in:RoundedRectangle(cornerRadius:6))
    }
}
struct ItemRow:View {
    @ObservedObject var m:Model
    let item:Entry
    @ViewFlag private var hover=false
    @Environment(\.lensMotion) private var motion
    var body:some View {
        HStack(spacing:9){
            Button{m.inspect=item} label:{
                HStack(spacing:12){
                    Image(systemName:item.file ? "doc.fill" : item.issue != nil ? "eye.slash":"folder.fill").foregroundStyle(item.tip?.level.hue ?? (item.file ? Color.tintBlue:Color.soft)).font(.system(size:17)).frame(width:23)
                    VStack(alignment:.leading,spacing:5){
                        Text(item.tip?.name ?? item.name).fontWeight(.medium).lineLimit(1).truncationMode(.middle)
                        Text(compact(item.path)).font(.system(size:11)).foregroundStyle(Color.soft).lineLimit(1).truncationMode(.middle)
                    }.frame(maxWidth:.infinity,alignment:.leading)
                    if let level=item.tip?.level {Badge(level:level)}
                    if let why=item.issue {
                        Text(why).font(.system(size:12)).foregroundStyle(Color.soft)
                    }else{
                        if item.file {Text(Date(timeIntervalSince1970:TimeInterval(item.timestamp)).formatted(.dateTime.year().month(.twoDigits).day())).font(.system(size:12)).foregroundStyle(Color.soft)}
                        Text(sizeText(item.bytes)).fontWeight(.medium).monospacedDigit().frame(width:84,alignment:.trailing)
                    }
                    Image(systemName:"info.circle").foregroundStyle(Color.soft).font(.system(size:12))
                }.frame(height:58).contentShape(Rectangle())
            }.buttonStyle(.plain).help(compact(item.path))
            RowButtons(m:m,item:item)
        }.padding(.horizontal,9).background(hover ? Color.sidebar:.clear,in:RoundedRectangle(cornerRadius:8)).animation(motion ? .easeOut(duration:0.16):nil,value:hover).onHover{hover=$0}.contextMenu{QuickMenu(m:m,item:item)}
    }
}
struct Lists:View {
    @ObservedObject var m:Model
    let r:Report
    var explanation:String{
        switch m.page {
        case .large:return "按文件实际分配空间筛选。日期为修改时间。"
        case .folders:return "点击文件夹逐层查看。仅列出至少 1 MB 的子目录，零散文件仍计入上级。"
        case .skips:return "已跳过 \(r.skippedCount) 项，最多显示前 1,500 条。可选择具体文件夹再次扫描，系统权限仍然有效。"
        default:return "按路径识别缓存（≥ 1 MB）和其他目录（≥ 5 MB）。点击项目查看建议，清理前请核对备份。"
        }
    }
    var body:some View{
        let rows=m.rows
        let biggest=rows.map{$0.bytes}.max() ?? 1
        VStack(alignment:.leading,spacing:12){
            if m.page == .folders {
                HStack(spacing:9){
                    Button{m.back()}label:{Image(systemName:"arrow.left").frame(width:21,height:18)}
                        .disabled(m.trail.count <= (r.scope == nil ? 0:1)).help("返回上一级")
                    Text(m.trail.last.map{compact($0.path)} ?? "所有扫描位置").font(.system(size:14,weight:.semibold)).lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Text(sizeText(m.trail.last?.bytes ?? r.total)).font(.system(size:14,weight:.medium)).monospacedDigit()
                }
            }
            if m.page == .recommend {
                Picker("建议分类",selection:$m.filter){
                    Text("全部").tag(Level?.none)
                    ForEach(Level.allCases,id:\.self){level in
                        Text(level.rawValue).tag(Optional(level))
                    }
                }.pickerStyle(.segmented).labelsHidden()
                if m.filter == .cache {Button("前往缓存清理 ›"){m.show(.clean)}.buttonStyle(.plain).foregroundStyle(Color.tintBlue)}

            }
            Text(explanation).font(.system(size:12)).lineSpacing(4).foregroundStyle(Color.soft).fixedSize(horizontal:false,vertical:true)
            HStack(spacing:10){
                HStack(spacing:7){
                    Image(systemName:"magnifyingglass").foregroundStyle(Color.soft)
                    TextField("筛选名称或路径",text:$m.query).textFieldStyle(.plain)
                    if !m.query.isEmpty { Button{m.query=""}label:{Image(systemName:"xmark.circle.fill").foregroundStyle(Color.soft)}.buttonStyle(.plain) }
                }.padding(.horizontal,10).frame(height:31).background(Color.sidebar,in:RoundedRectangle(cornerRadius:8))
                if m.page == .large {
                    Picker("文件大小",selection:$m.cutoff){
                        ForEach([50,100,200,500,1000],id:\.self){v in Text(v==1000 ? "≥ 1 GB":"≥ \(v) MB").tag(v)}
                    }.labelsHidden().frame(width:118)
                }
                if m.page != .skips {
                    Picker("排序方式",selection:$m.order){
                        ForEach(Order.allCases,id:\.self){v in Text(v.rawValue).tag(v)}
                    }.labelsHidden().frame(width:111)
                }
            }
            HStack{
                Text("共 \(rows.count.formatted()) 项")
                Spacer()
                if m.page != .skips {Text("列表占用  "+sizeText(rows.reduce(0){$0+$1.bytes})).monospacedDigit()}
            }.foregroundStyle(Color.soft).font(.system(size:12))
            Divider()
            ScrollView {
                LazyVStack(spacing:1) {
                    if rows.isEmpty {
                        Empty(title:"没有匹配的项目",message:m.query.isEmpty ? "可以尝试其他筛选条件或扫描范围。":"试试更短的关键词。")
                    }
                    ForEach(Array(rows.prefix(m.limit).enumerated()),id:\.element.id){i,row in
                        if m.page == .folders {
                            FolderRow(m:m,item:row,rank:i,maxSize:biggest)
                        }else{ItemRow(m:m,item:row)}
                        Divider().padding(.leading,42)
                    }
                    if rows.count>m.limit {
                        Button("再显示 \(min(100,rows.count-m.limit)) 项"){m.limit+=100}.buttonStyle(ActionStyle()).padding(14)
                    }
                }.padding(.bottom,20)
            }.mask(LinearGradient(stops:[.init(color:.black,location:0.93),.init(color:.clear,location:1)],startPoint:.top,endPoint:.bottom))
            .id("\(m.page.rawValue)-\(m.trail.last?.path ?? "")-\(m.query)-\(m.cutoff)-\(m.order.rawValue)-\(m.filter?.rawValue ?? "")")
        }.padding(.horizontal,30).padding(.top,3)
    }
}
struct Detail:View {
    @ObservedObject var m:Model
    let item:Entry
    @ViewFlag private var copied=false
    var body:some View{
        VStack(alignment:.leading,spacing:17){
            HStack{
                Image(systemName:item.file ? "doc.fill":"folder.fill").foregroundStyle(Color.tintBlue)
                Text(item.name).font(.system(size:18,weight:.bold)).lineLimit(2).truncationMode(.middle)
                Spacer()
                if item.issue==nil {Text(sizeText(item.bytes)).font(.system(size:17,weight:.semibold)).monospacedDigit()}
            }
            Text(item.path).font(.system(size:12,design:.monospaced)).textSelection(.enabled).foregroundStyle(Color.soft).lineLimit(5).truncationMode(.middle).frame(maxWidth:.infinity,alignment:.leading).padding(13).background(Color.sidebar,in:RoundedRectangle(cornerRadius:9))
            if item.timestamp>0 {Text("修改于 "+Date(timeIntervalSince1970:TimeInterval(item.timestamp)).formatted(date:.abbreviated,time:.shortened)).font(.system(size:12)).foregroundStyle(Color.soft)}
            if let tip=item.tip {
                Badge(level:tip.level)
                Text(tip.message).lineSpacing(5).fixedSize(horizontal:false,vertical:true)
            }else if let issue=item.issue {
                Text(issue+"。此项不计入扫描总量。若文件夹仍在，可以通过「选择文件夹」缩小范围后单独查看。").lineSpacing(5).fixedSize(horizontal:false,vertical:true)
            }else {
                Text(item.file ? "文件占用较大。请先核对内容和备份，特别留意数据库、项目恢复包和聊天记录。":"这里显示的是目录内已读取文件的占用。体积较大无法说明它可以安全移除。").lineSpacing(5).fixedSize(horizontal:false,vertical:true)
            }
            HStack{
                Button(copied ? "已复制":"复制路径"){m.copy(item);copied=true}.buttonStyle(ActionStyle())
                Button("在访达中显示"){m.reveal(item)}.buttonStyle(ActionStyle())
                Spacer()
                Button("完成"){m.inspect=nil}.buttonStyle(ActionStyle(primary:true)).keyboardShortcut(.defaultAction)
            }.padding(.top,5)
        }.padding(26).frame(width:510).background(Color.sheetBG).foregroundStyle(Color.ink)
    }
}
struct HelpSheet:View {
    @ObservedObject var m:Model
    var body:some View{
        VStack(alignment:.leading,spacing:15){
            HStack{Mark();Text("空间透镜 3.1").font(.system(size:18,weight:.bold))}
            Text("轻点容量环中心可切换可用与已用空间。完成扫描后，使用底部导航或 ⌥⌘1 至 ⌥⌘6 切换页面。右上角可暂停动效、复制清单，点「···」可更改外观、展开导航文字或选择文件夹。").font(.callout)
            Text("常用位置").fontWeight(.semibold)
            Text("当前用户主目录、/Applications、/Library、/opt/homebrew 和 /Users/Shared。也可自选文件夹单独扫描。默认避开常见的云盘、照片图库、应用容器及废纸篓。")
            Text("如何计算空间").fontWeight(.semibold)
            Text("容量按十进制显示。整盘数据来自系统。扫描只统计可读取的普通文件所分配的磁盘块，排除符号链接、云端占位项和其他挂载卷。同一硬链接对象只计一次。APFS 克隆可能共享数据块，目录合计与实际可释放容量会有差别。")
            Text("扫描和缓存清理").fontWeight(.semibold)
            Text("只用文件元数据，不读取文件正文，不联网，只在当前窗口保留结果。同一范围连续扫描会比较可读文件占用。复制清单包含路径，分享前请检查隐私。建议按路径生成。清理只接受已识别的缓存，退出相关应用、检查所选项目、确认后移至废纸篓。你可以在访达中查看废纸篓。清空前仍会占用磁盘。")
            HStack{Spacer();Button("知道了"){m.info=false}.buttonStyle(ActionStyle(primary:true)).keyboardShortcut(.defaultAction)}
        }.lineSpacing(5).fixedSize(horizontal:false,vertical:true).padding(28).frame(width:540).foregroundStyle(Color.ink).background(Color.sheetBG)
    }
}
struct Dashboard:View {
    @ObservedObject var m:Model
    @Environment(\.accessibilityReduceMotion) private var reduced
    private var motion:Bool { m.motionEnabled && !reduced }
    private var section:String {m.scanning || m.page == .home || m.report == nil ? "stage":m.page.rawValue}
    var body:some View {
        VStack(spacing:0){
            Header(m:m)
            ZStack {
                if section == "stage" {Stage(m:m)}
                else if m.page == .clean {CleanList(m:m)}
                else if let r=m.report {Lists(m:m,r:r).id(m.page)}
            }.id(section)
                .transition(motion ? .asymmetric(insertion:.opacity.combined(with:.offset(y:7)),removal:.opacity):.identity)
                .frame(maxWidth:.infinity,maxHeight:.infinity)
                .animation(motion ? .easeOut(duration:0.19):nil,value:section)
            if m.hasResults {
                ReportDock(m:m)
                    .padding(.top,4).padding(.bottom,21)
                    .transition(motion ? .opacity.combined(with:.offset(y:12)):.identity)
            }
        }.foregroundStyle(Color.ink).tint(Color.tintBlue)
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(Color.sheetBG.ignoresSafeArea())
            .animation(motion ? .smooth(duration:0.32):nil,value:m.hasResults)
            .sheet(isPresented:$m.cleaningSheet,onDismiss:{m.review=CleanReview()}){ReviewSheet(m:m)}
            .sheet(item:$m.inspect){item in Detail(m:m,item:item)}
            .sheet(isPresented:$m.info){HelpSheet(m:m)}
            .environment(\.locale,Locale(identifier:"zh_CN"))
            .environment(\.lensMotion,motion)
            .transaction{transaction in if !motion {transaction.disablesAnimations=true;transaction.animation=nil} }
    }
}
