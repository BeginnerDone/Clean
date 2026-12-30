import SwiftUI
import MetalKit

// Each instance is a closed ribbon. Both sides of the strip share an analytic
// position and the fragment shader fades the two edges in physical pixel units.
private let metalSource = """
#include <metal_stdlib>
using namespace metal;
struct Vertex {
    float4 pos [[position]];
    float4 rgba;
    float edge;
    float halfWidth;
};
constant float3 colors[] = {
    float3(.337,.396,.988), float3(.608,.380,.988), float3(.341,.482,.969),
    float3(.02,.718,.925), float3(.043,.827,.733), float3(.059,.675,.835),
    float3(.255,.518,.992), float3(.337,.396,.988)
};
float3 tint(float a,float p,bool reverse){
    float h = fract((a-(reverse?1.2-p*.21:p*.34+.4))/(2*M_PI_F))*7;
    h=reverse ? 7-h:h;
    int i=clamp(int(h),0,6);
    return mix(colors[i],colors[i+1],h-float(i));
}
vertex Vertex waveVert(uint k [[vertex_id]],uint id [[instance_id]],constant float4& params [[buffer(0)]]){
    float p=params.x, radius=params.y;
    bool dark=params.z>.5;
    float a=float(k/2)*(2*M_PI_F/256);
    float side=k%2==0 ? -1.0:1.0;
    float t=float(id)/33.-1;
    float base=.80+.009*sin(p*1.4);
    float mainRadius=base+.047*sin(3*a+p)+.015*cos(5*a-p*.45);
    float twist=.065+.095*cos(2*a-p*.8)+.024*sin(5*a+p*.55);
    float bend=.036*sin(3*a-p*.5);
    float delta=mainRadius+twist*t+bend*(1-t*t)+.053*sin(3*a+p*.74+t*2.4);
    float width=max(.75*params.w,radius*.0059)*.5;
    float dist=(width+.68)*side;
    float r=.95*(clamp(delta,.585,1.044)+dist/radius);
    float3 c=tint(a,p,id%9==0);
    if (dark && id%8==0) c=mix(c,float3(.78,1,1),.48);
    float alpha=(dark ? .96:.84)*(.99-.32*abs(t));
    return {float4(cos(a)*r,-sin(a)*r,0,1),float4(c,alpha),dist,width};
}
fragment float4 waveFrag(Vertex v [[stage_in]]){
    float a=clamp(v.halfWidth+.5-abs(v.edge),0.,1.)*v.rgba.a;
    return float4(v.rgba.rgb*a,a);
}
"""

final class OpticRenderer {
    static let shared:OpticRenderer?=OpticRenderer()
    let device:MTLDevice
    let queue:MTLCommandQueue
    let state:MTLRenderPipelineState
    init?(){
        guard let device=MTLCreateSystemDefaultDevice(),let q=device.makeCommandQueue() else{return nil}
        do {
            let lib=try device.makeLibrary(source:metalSource,options:nil)
            let desc=MTLRenderPipelineDescriptor()
            desc.vertexFunction=lib.makeFunction(name:"waveVert")
            desc.fragmentFunction=lib.makeFunction(name:"waveFrag")
            let color=desc.colorAttachments[0]!
            color.pixelFormat = .bgra8Unorm
            color.isBlendingEnabled = true
            color.sourceRGBBlendFactor = .one
            color.sourceAlphaBlendFactor = .one
            color.destinationRGBBlendFactor = .oneMinusSourceAlpha
            color.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            state=try device.makeRenderPipelineState(descriptor:desc)
        }catch{
            NSLog("Using Canvas fallback: %@",String(describing:error))
            return nil
        }
        self.device=device;queue=q
    }
    func encode(target:MTLTexture,phase:Double,dark:Bool,scale:CGFloat)->MTLCommandBuffer? {
        let pass=MTLRenderPassDescriptor()
        let attachment=pass.colorAttachments[0]!
        attachment.texture=target
        attachment.clearColor=MTLClearColorMake(0,0,0,0)
        attachment.loadAction = .clear
        attachment.storeAction = .store
        guard let buffer=queue.makeCommandBuffer(),let encoder=buffer.makeRenderCommandEncoder(descriptor:pass) else{return nil}
        var params=SIMD4<Float>(Float(phase),Float(min(target.width,target.height))*0.475,dark ? 1:0,Float(scale))
        encoder.setRenderPipelineState(state)
        encoder.setVertexBytes(&params,length:MemoryLayout<SIMD4<Float>>.stride,index:0)
        encoder.drawPrimitives(type:.triangleStrip,vertexStart:0,vertexCount:514,instanceCount:67)
        encoder.endEncoding()
        return buffer
    }
}
final class OpticView:MTKView {
    var clock=PhaseClock()
    var dark=false
    override var isOpaque:Bool {false}
    override func hitTest(_ point:NSPoint)->NSView? {nil}
    override func draw(_ rect:NSRect) {
        guard let r=OpticRenderer.shared,bounds.width>0,bounds.height>0,let output=currentDrawable,
              let cmd=r.encode(target:output.texture,phase:clock.value(Date()),dark:dark,scale:drawableSize.width/bounds.width) else{return}
        cmd.present(output)
        cmd.commit()
    }
}
struct MetalField:NSViewRepresentable {
    let clock:PhaseClock,dark:Bool
    func makeNSView(context:Context)->OpticView{
        let view=OpticView(frame:NSRect(x:0,y:0,width:300,height:300),device:OpticRenderer.shared?.device)
        view.isPaused=true
        view.enableSetNeedsDisplay=true
        view.autoResizeDrawable=true
        view.layer?.isOpaque=false
        view.clearColor=MTLClearColorMake(0,0,0,0)
        view.colorPixelFormat = .bgra8Unorm
        return view
    }
    func updateNSView(_ view:OpticView,context:Context){
        view.clock=clock
        view.dark=dark
        // Let MetalKit advance the ribbons without re-evaluating the SwiftUI tree.
        let paused = clock.speed == 0
        let fps = clock.speed > 0.5 ? 30 : 24
        if view.preferredFramesPerSecond != fps {view.preferredFramesPerSecond=fps}
        if view.isPaused != paused {
            view.enableSetNeedsDisplay=paused
            view.isPaused=paused
        }
        if paused {view.needsDisplay=true}
    }
    static func dismantleNSView(_ nsView:OpticView,coordinator:()){
        nsView.isPaused=true
    }
}
struct OrbitDots:View {
    let phase:Double,scanning:Bool
    var body:some View{
        Canvas{ctx,size in
            let n=scanning ? 16:5
            let k=min(size.width,size.height)*0.475
            for i in 0..<n {
                let a=Double(i)/Double(n)*2*Double.pi-phase*(i%2==0 ? 0.85:0.58)
                let r=k*1.032*(0.9+0.09*cos(3*a+phase))
                let dot=k*(0.005+0.0045*(0.5+0.5*sin(phase*3+Double(i))))
                let box=CGRect(x:size.width*0.5+r*cos(a)-dot,y:size.height*0.5+r*sin(a)-dot,width:2*dot,height:2*dot)
                ctx.fill(Path(ellipseIn:box),with:.color((i%2==0 ? Color.cyan:Color.indigo).opacity(0.78)))
            }
        }.allowsHitTesting(false)
    }
}
