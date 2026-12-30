import Foundation
import Darwin
// No system Trash calls. All test paths live below one newly allocated fixture.
@main struct Checks {
    static func main() throws {
        let fm=FileManager.default
        let root=URL(fileURLWithPath:fm.currentDirectoryPath).appendingPathComponent("build").resolvingSymlinksInPath().appendingPathComponent("DiskLensTests-"+UUID().uuidString)
        let dummy=root.appendingPathComponent("MockTrash")
        try fm.createDirectory(at:dummy,withIntermediateDirectories:true)
        let base=root.path
        func make(_ suffix:String,_ name:String="abcdef1234567890_0") throws -> Entry {
            let path=base+suffix
            try fm.createDirectory(atPath:path,withIntermediateDirectories:true)
            let f=URL(fileURLWithPath:path).appendingPathComponent(name)
            try Data(repeating:0x53,count:7000).write(to:f)
            var s=stat(),t=stat()
            precondition(lstat(path,&s)==0 && lstat(f.path,&t)==0)
            return Entry(path:path,bytes:t.st_blocks*512,timestamp:Int64(s.st_mtimespec.tv_sec),tip:Advice(level:.cache,name:"测试",message:""),inode:s.st_ino,device:s.st_dev)
        }
        let edge="/Library/Caches/Microsoft Edge/"
        let end="/Cache/Cache_Data"
        let current=try make(edge+"Default"+end)
        let homepage=try make(edge+"Profile 1"+end)
        let source=try make("/Documents/project/node_modules")
        let linked=try make(edge+"Profile 2"+end)
        let unsafe=try make(edge+"Profile 3"+end,"draft.txt")
        let hard=try make(edge+"Profile 5"+end)
        let redirected=try make(edge+"Profile 6"+end)
        try fm.createSymbolicLink(atPath:linked.path+"/link",withDestinationPath:source.path)
        try fm.linkItem(atPath:hard.path+"/abcdef1234567890_0",toPath:root.path+"/linked-test")
        try fm.moveItem(atPath:base+edge+"Profile 6",toPath:base+"/renamed")
        try fm.createSymbolicLink(atPath:base+edge+"Profile 6",withDestinationPath:base+"/renamed")
        var wrong=homepage; wrong.inode+=1
        let excluded=Cleaner.review([wrong,source,linked,hard,unsafe,redirected],base:base,running:[])
        precondition(excluded.excluded.count==6 && excluded.ready.isEmpty)
        let busy:Set<String>=["com.microsoft.edgemac"]
        precondition(Cleaner.review([current],base:base,running:busy).ready.isEmpty)
        let ready=Cleaner.review([current,current,homepage],base:base,running:[])
        print("rejected",ready.excluded.map{$0.error ?? ""});fflush(stdout)
        precondition(ready.ready.count==2 && ready.excluded.isEmpty)
        let skip=Cleaner.apply(ready,base:base,active:{busy},trash:{_ in fatalError()})
        precondition(skip.moved.isEmpty)
        let denied=Cleaner.apply(ready,base:base,active:{[]},trash:{_ in throw Refusal("模拟无权限")})
        precondition(denied.moved.isEmpty)
        let handle=try FileHandle(forWritingTo:URL(fileURLWithPath:current.path+"/abcdef1234567890_0"))
        try handle.write(contentsOf:Data([1,2,3]));try handle.close()
        let result=Cleaner.apply(ready,base:base,active:{[]},trash:{url in
            precondition(url.path==homepage.path)
            try fm.moveItem(at:url,to:dummy.appendingPathComponent("Moved"))
        })
        precondition(result.moved.count==1 && result.lines.count==2)
        precondition(fm.fileExists(atPath:current.path) && fm.fileExists(atPath:source.path) && fm.fileExists(atPath:dummy.path+"/Moved"))
        print("Passed: exact paths, inode, file schema, app launch, symlinks, ancestor redirects, hard links, deduplication, access failure, post-review changes and mixed results.")
    }
}
