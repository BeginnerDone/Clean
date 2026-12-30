import AppKit
for size in [16,32,128,256,512] {
 for scale in [1,2] {
    let n=size*scale
    let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    let context=NSGraphicsContext(bitmapImageRep:bitmap)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current=context
    context.cgContext.scaleBy(x:CGFloat(n)/1024,y:CGFloat(n)/1024)
    let plate=NSBezierPath(roundedRect:NSRect(x:91,y:91,width:842,height:842),xRadius:192,yRadius:192)
    context.cgContext.setShadow(offset:CGSize(width:0,height:CGFloat(-n)/76),blur:CGFloat(n)/47,color:NSColor.black.withAlphaComponent(0.24).cgColor)
    NSColor.black.setFill();plate.fill()
    context.cgContext.setShadow(offset:.zero,blur:0,color:nil)
    func ink(_ r:Double,_ g:Double,_ b:Double,_ a:Double=1)->NSColor{NSColor(srgbRed:r,green:g,blue:b,alpha:a)}
    NSGradient(colors:[ink(0.10,0.35,0.49),ink(0.055,0.095,0.21),ink(0.19,0.14,0.39)])!.draw(in:plate,angle:-65)
    NSColor.white.withAlphaComponent(0.20).setStroke();plate.lineWidth=6;plate.stroke()
    let layers=n<64 ? 16:48
    for i in 0...layers {
        let t=Double(i)/Double(layers)*2-1
        let path=NSBezierPath()
        for j in 0..<160 {
            let a=Double(j)*Double.pi/80
            let r=254.0+20.0*sin(3*a+0.5)+t*(53+31*cos(2*a))+31*sin(3*a+2*t)
            let point=NSPoint(x:512+r*cos(a),y:512+r*sin(a))
            if j==0 {path.move(to:point)}else{path.line(to:point)}
        }
        path.close()
        NSColor(srgbRed:0.50-0.30*cos(2.1*t+0.2),green:0.65+0.29*t,blue:0.95-0.05*t,alpha:0.82).setStroke()
        path.lineWidth=n<64 ? 18:5.0
        path.stroke()
    }
    NSColor.white.setFill()
    NSBezierPath(ovalIn:NSRect(x:458,y:458,width:108,height:108)).fill()
    NSGraphicsContext.restoreGraphicsState()
    let name="build/Lens.iconset/icon_\(size)x\(size)"+(scale==1 ? "":"@2x")+".png"
    try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:name))
 }
}
