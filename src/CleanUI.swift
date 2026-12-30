import Combine
import SwiftUI
import AppKit

struct CleanList:View {
    @ObservedObject var m:Model
    private let timer=Timer.publish(every:3,on:.main,in:.common).autoconnect()
    var body:some View{
        let candidates=m.eligible.sorted{a,b in m.blocked(a) != m.blocked(b) ? !m.blocked(a):a.bytes>b.bytes}
        let locked=candidates.filter(m.blocked).count
        VStack(alignment:.leading,spacing:12){
            HStack(alignment:.center,spacing:12){
                Image(systemName:"sparkles").foregroundStyle(Color.tintBlue).font(.system(size:22,weight:.medium))
                VStack(alignment:.leading,spacing:5){
                    Text("选择要清理的缓存").font(.system(size:15,weight:.semibold))
                    Text("只列出已识别的缓存目录。退出对应应用后可勾选，确认前不会移动文件。")
                        .foregroundStyle(Color.soft).font(.system(size:12)).lineSpacing(3).fixedSize(horizontal:false,vertical:true)
                }
                Spacer()
            }.padding(16).background(Color.wash.opacity(0.62),in:RoundedRectangle(cornerRadius:13))
            HStack{
                Text("\(candidates.count) 项 · "+sizeText(candidates.reduce(0){$0+$1.bytes}))
                if locked>0 {Text("其中 \(locked) 项关联应用正在运行")}
                Spacer()
                Button("清除选择"){m.selected=[]}.buttonStyle(.plain).foregroundStyle(Color.tintBlue).disabled(m.selected.isEmpty)
            }.font(.callout).foregroundStyle(Color.soft)
            Divider()
            ScrollView{
                LazyVStack(spacing:0){
                    if candidates.isEmpty {
                        Empty(title:"此范围没有匹配的缓存",message:"只有已识别且占用至少 1 MB 的缓存目录才会列在这里。")
                    }
                    ForEach(candidates){item in
                        if let rule=CacheRule.match(item) {
                            CleanRow(m:m,item:item,rule:rule)
                            Divider().padding(.leading,36)
                        }
                    }
                }
            }
            Divider()
            HStack{
                VStack(alignment:.leading,spacing:4){
                    Text("已选择 \(m.selectedRows.count) 项 · "+sizeText(m.selectedSize)).rolling(m.selectedSize).font(.system(size:14,weight:.semibold)).monospacedDigit()
                    Text("移至废纸篓后仍会占用磁盘空间。").font(.system(size:12)).foregroundStyle(Color.soft)
                }
                Spacer()
                if m.needsScan {
                    Button("重新扫描"){m.start(m.scope)}.buttonStyle(.borderedProminent).tint(actionBlue).controlSize(.large)
                }else{
                    Button{m.checkSelection()}label:{Label("检查所选项目…",systemImage:"checklist")}
                        .buttonStyle(ActionStyle(primary:true)).disabled(m.selectedRows.isEmpty).opacity(m.selectedRows.isEmpty ? 0.45:1)
                }
            }.padding(.bottom,19)
        }.padding(.horizontal,29).padding(.top,4)
        .onAppear{m.refreshApps()}.onReceive(timer){_ in if !m.cleaningSheet {m.refreshApps()}}
    }
}
struct CleanRow:View {
    @Environment(\.lensMotion) private var motion
    @ObservedObject var m:Model
    let item:Entry,rule:CacheRule
    var body:some View{
        let locked=m.blocked(item)
        let picked=m.selected.contains(item.path)
        HStack(spacing:12) {
            Toggle(isOn:Binding(get:{picked},set:{m.toggle(item,$0)})){
                Text(rule.name+" "+rule.label)
            }.labelsHidden().toggleStyle(.checkbox).disabled(locked || m.needsScan)
            Button{m.inspect=item}label:{
                VStack(alignment:.leading,spacing:6){
                    HStack(spacing:6){
                        Text(rule.name).fontWeight(.medium).lineLimit(1)
                        Text(rule.label).foregroundStyle(Color.soft).font(.callout)
                    }
                    Text(compact(item.path)).font(.system(size:11)).foregroundStyle(Color.soft).lineLimit(1).truncationMode(.middle)
                }.frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
            }.help(item.path).buttonStyle(.plain)
            if locked {
                Label("使用中",systemImage:"lock.fill").font(.caption).foregroundStyle(Color.soft)
                    .help("请先退出对应应用或关联编辑器，列表每三秒更新一次")
            }
            Text(sizeText(item.bytes)).monospacedDigit().frame(width:81,alignment:.trailing)
            RowButtons(m:m,item:item)
        }.frame(height:60).padding(.horizontal,9)
        .background(picked ? Color.wash.opacity(0.55):.clear,in:RoundedRectangle(cornerRadius:8))
        .scaleEffect(picked && motion ? 0.989:1)
        .animation(motion ? .spring(response:0.31,dampingFraction:0.7):nil,value:picked)
        .contextMenu{QuickMenu(m:m,item:item)}
    }
}
struct ReviewLine:View {
    let item:Entry
    let note:String
    var error=false
    var body:some View {
        VStack(alignment:.leading,spacing:5){
            HStack{
                Text(item.tip?.name ?? item.name).fontWeight(.medium)
                Spacer()
                Text(sizeText(item.bytes)).monospacedDigit()
            }
            Text(item.path).textSelection(.enabled).font(.system(size:11,design:.monospaced)).foregroundStyle(Color.soft).fixedSize(horizontal:false,vertical:true)
            Text(note).foregroundStyle(error ? Color.amber:Color.sea).font(.callout).fixedSize(horizontal:false,vertical:true)
        }.padding(.vertical,9)
        Divider()
    }
}
struct ReviewSheet:View {
    @ObservedObject var m:Model
    var body:some View{
        VStack(alignment:.leading,spacing:15) {
            if m.step.busy {
                HStack(spacing:16){
                    ProgressView().controlSize(.regular)
                    VStack(alignment:.leading,spacing:6){
                        Text(m.step == .moving ? "正在移至废纸篓":"正在核对缓存目录").font(.headline)
                        Text(m.step == .moving ? "变动或占用中的项目会被跳过。":"检查文件类型、大小、权限和链接。尚未移动文件。").foregroundStyle(.secondary)
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,12)
            }else if m.step == .review {
                let n=m.review.ready.count
                Label(n == 0 ? "没有通过检查的项目":"将 \(n) 个目录移到废纸篓？",systemImage:n == 0 ? "info.circle":"trash")
                    .font(.system(size:19,weight:.semibold))
                if n>0 {
                    Text("共 "+sizeText(m.review.bytes)+"。请核对下方路径。下次启动应用可能需重新加载资源或重建索引。")
                    Text("不会清空废纸篓。清空前可在访达的废纸篓中尝试「放回」。").font(.callout).foregroundStyle(Color.soft)
                }
                ScrollView {
                    VStack(alignment:.leading,spacing:4) {
                        ForEach(m.review.ready){record in ReviewLine(item:record.item,note:"将移至废纸篓 · \(record.files.formatted()) 个缓存文件")}
                        ForEach(m.review.excluded){line in ReviewLine(item:line.item,note:"已跳过 · "+(line.error ?? "无法验证"),error:true)}
                    }.padding(.trailing,8)
                }.frame(height:min(280,CGFloat(n+m.review.excluded.count)*127+10))
                HStack {
                    Spacer()
                    Button(n>0 ? "取消":"返回"){m.endReview()}.keyboardShortcut(.cancelAction)
                    if n>0 {
                        Button("移至废纸篓",role:.destructive){m.confirmMove()}.buttonStyle(.borderedProminent).tint(.red)
                    }
                }.controlSize(.large)
            }else{
                let result=m.outcome
                Label("已移动 \(result.moved.count) 项，跳过 \(result.lines.count-result.moved.count) 项",systemImage:"checkmark.circle").font(.title2.bold())
                Text("移至废纸篓的缓存共 "+sizeText(result.bytes)+"，仍占用磁盘空间。若需恢复，请在访达的废纸篓中查看。")
                ScrollView{
                    VStack(alignment:.leading){
                        ForEach(result.lines){line in
                            ReviewLine(item:line.item,note:line.error.map{"已跳过 · "+$0} ?? "已移至废纸篓",error:line.error != nil)
                        }
                    }
                }.frame(height:min(270,CGFloat(result.lines.count)*126+12))
                HStack{
                    Spacer()
                    Button("完成"){m.endReview()}.keyboardShortcut(.cancelAction)
                    Button("重新扫描"){m.endReview(true)}.buttonStyle(.borderedProminent).tint(actionBlue)
                }.controlSize(.large)
            }
        }.lineSpacing(3).padding(24).frame(width:540).interactiveDismissDisabled(m.step.busy)
    }
}
