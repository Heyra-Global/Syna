import AppKit
import QuartzCore

// A yellow laser dot drawn over everything on one display, slideshows included, that the case aims while the real cursor
// stays still. The window ignores the mouse, so clicks and keys still reach the slideshow under it.
final class LaserDot {
    static let shared=LaserDot()
    static let size:CGFloat=22
    private var window:NSWindow?
    private let dot=CALayer()
    private(set) var visible=false

    private init() {
        dot.bounds=CGRect(x:0,y:0,width:Self.size,height:Self.size)
        dot.cornerRadius=Self.size/2
        // Yellow alone fades on a light slide, so an ink ring and a soft halo keep it visible on any background.
        dot.backgroundColor=NSColor(srgbRed:1,green:0xBC/255.0,blue:0,alpha:1).cgColor
        dot.borderColor=NSColor(srgbRed:0x1A/255.0,green:0x1A/255.0,blue:0x18/255.0,alpha:0.9).cgColor;dot.borderWidth=2
        dot.shadowColor=NSColor(srgbRed:1,green:0xBC/255.0,blue:0,alpha:1).cgColor;dot.shadowOpacity=0.8;dot.shadowRadius=12;dot.shadowOffset = .zero
    }
    // Shows the dot at a point in global display coordinates (top-left origin), on the display with these bounds.
    func show(at point:CGPoint,displayBounds:CGRect) {
        let window=windowFor(displayBounds)
        CATransaction.begin();CATransaction.setDisableActions(true)
        dot.position=CGPoint(x:point.x-displayBounds.minX,y:displayBounds.height-(point.y-displayBounds.minY))
        CATransaction.commit()
        if !visible{window.orderFrontRegardless();visible=true}
    }
    func hide(){window?.orderOut(nil);visible=false}
    private func windowFor(_ bounds:CGRect)->NSWindow {
        // CGDisplayBounds has its origin at the top left of the main display; AppKit counts up from the bottom.
        let mainHeight=NSScreen.screens.first?.frame.height ?? bounds.height
        let frame=NSRect(x:bounds.minX,y:mainHeight-bounds.maxY,width:bounds.width,height:bounds.height)
        if let window{if window.frame != frame{window.setFrame(frame,display:false)};return window}
        let made=NSWindow(contentRect:frame,styleMask:.borderless,backing:.buffered,defer:false)
        made.isOpaque=false;made.backgroundColor = .clear;made.hasShadow=false;made.ignoresMouseEvents=true
        made.level = .screenSaver;made.isReleasedWhenClosed=false
        made.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.stationary,.ignoresCycle]
        let view=NSView(frame:NSRect(origin:.zero,size:frame.size));view.wantsLayer=true;view.layer?.addSublayer(dot)
        view.autoresizingMask=[.width,.height]
        made.contentView=view;window=made
        return made
    }
}
