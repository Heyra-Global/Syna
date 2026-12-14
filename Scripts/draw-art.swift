// Draws Sýna's app icon as flat line art in the Heyra palette.
// Usage: swift Scripts/draw-art.swift <output folder>
// Writes AppIcon.iconset/.
import AppKit

let ink=NSColor(srgbRed:0x1A/255.0,green:0x1A/255.0,blue:0x18/255.0,alpha:1)
let cream=NSColor(srgbRed:0xF6/255.0,green:0xF4/255.0,blue:0xF0/255.0,alpha:1)
let sand=NSColor(srgbRed:0xE4/255.0,green:0xDF/255.0,blue:0xD8/255.0,alpha:1)
let yellow=NSColor(srgbRed:1,green:0xBC/255.0,blue:0,alpha:1)

func png(_ size:Int,_ draw:(CGFloat)->Void)->Data {
    let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:size,pixelsHigh:size,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.calibratedRGB,bytesPerRow:0,bitsPerPixel:0)!
    NSGraphicsContext.saveGraphicsState()
    let context=NSGraphicsContext(bitmapImageRep:rep)!;NSGraphicsContext.current=context
    context.imageInterpolation = .high;context.shouldAntialias=true
    draw(CGFloat(size))
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using:.png,properties:[:])!
}
func write(_ data:Data,_ path:String){try! data.write(to:URL(fileURLWithPath:path))}

let out=CommandLine.arguments.count>1 ? CommandLine.arguments[1]:"."
let fm=FileManager.default

// The app icon: a cream tile, the case in ink outline, one yellow dot.
func drawIcon(_ s:CGFloat) {
    let tile=NSRect(x:s*0.0977,y:s*0.0977,width:s*0.8047,height:s*0.8047)
    let shape=NSBezierPath(roundedRect:tile,xRadius:s*0.18,yRadius:s*0.18)
    cream.setFill();shape.fill();shape.lineWidth=max(1,s*0.006);sand.setStroke();shape.stroke()
    let w=tile.width*0.6,h=w/1.36,body=NSRect(x:tile.midX-w/2,y:tile.midY-h/2-tile.height*0.04,width:w,height:h)
    let stroke=max(1.2,s*0.026)
    let outline=NSBezierPath(roundedRect:body,xRadius:h*0.27,yRadius:h*0.27);outline.lineWidth=stroke;ink.setStroke();outline.stroke()
    let seamY=body.maxY-h*0.36,line=NSBezierPath()
    line.move(to:NSPoint(x:body.minX+stroke/2,y:seamY));line.line(to:NSPoint(x:body.maxX-stroke/2,y:seamY));line.lineWidth=stroke*0.62;line.stroke()
    let led=max(1.5,h*0.07);ink.setFill()
    NSBezierPath(ovalIn:NSRect(x:body.midX-led/2,y:body.minY+(seamY-body.minY)*0.55-led/2,width:led,height:led)).fill()
    let dot=tile.width*0.13;yellow.setFill()
    NSBezierPath(ovalIn:NSRect(x:body.maxX-dot*0.55,y:body.maxY+dot*0.05,width:dot,height:dot)).fill()
}
let iconset=out+"/AppIcon.iconset"
try! fm.createDirectory(atPath:iconset,withIntermediateDirectories:true)
for base in [16,32,128,256,512] {
    write(png(base){drawIcon($0)},"\(iconset)/icon_\(base)x\(base).png")
    write(png(base*2){drawIcon($0)},"\(iconset)/icon_\(base)x\(base)@2x.png")
}
