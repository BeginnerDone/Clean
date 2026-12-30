import Foundation
func sampleReport() -> Report {
    var r=Report()
    let rows:[(String,Int64)]=[
        (home+"/Documents",28200),(home+"/Library",22800),("/Applications",15200),
        (home+"/Downloads",9800),(home+"/Movies",6800),(home+"/Pictures",4700),(home+"/Desktop",3600)
    ]
    let all=rows.map{Entry(path:$0.0,bytes:$0.1*MB)}
    r.total=all.reduce(0){$0+$1.bytes}
    let user=Entry(path:home,bytes:r.total-all[2].bytes)
    r.roots=[user,all[2]]
    r.folders[home]=all.filter{$0.path != "/Applications"}
    for row in all {r.folders[row.path]=[Entry(path:row.path+"/封存项目",bytes:row.bytes/2)]}
    let profiles=[("/Library/Caches/Google/Chrome/Default/Cache/Cache_Data",2210),("/Library/Caches/Microsoft Edge/Default/Code Cache",680),("/.dartServer/.analysis-driver",510),("/.sts4/.symbolCache",208)]
    r.tips=profiles.map{Entry(path:home+$0.0,bytes:Int64($0.1)*MB,tip:advice(home+$0.0),inode:789)}
    r.files=["风景素材.mov","旧项目备份.zip","设计稿.fig","设计交流会.mp4","样片剪辑.mov","课件.key","云端协作与产品交互设计第一期项目中期评审归档文件最终修订版本.zip"].enumerated().map{i,x in Entry(path:home+"/Documents/"+x,bytes:Int64(4900-i*760)*MB,timestamp:1764529200,file:true)}
    r.skippedCount=12
    r.skipped=[Entry(path:home+"/Library/Mail",bytes:0,issue:"隐私目录")]
    r.fileCount=768121
    return r
}
