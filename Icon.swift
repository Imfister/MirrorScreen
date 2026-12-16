import AppKit
let image = NSImage(size: NSSize(width:1024,height:1024))
image.lockFocus()
let tile = NSBezierPath(roundedRect:NSRect(x:100,y:100,width:824,height:824), xRadius:190,yRadius:190)
NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.28)
shadow.shadowBlurRadius = 24
shadow.shadowOffset = NSSize(width:0,height:-12)
shadow.set()
NSColor.black.setFill()
tile.fill()
NSGraphicsContext.restoreGraphicsState()
func color(_ r:CGFloat,_ g:CGFloat,_ b:CGFloat) -> NSColor {
    NSColor(srgbRed:r/255,green:g/255,blue:b/255,alpha:1)
}
NSGradient(colors:[color(65,36,185),color(46,102,246),color(48,204,251)])!.draw(in:tile,angle:65)
NSColor.white.withAlphaComponent(0.35).setStroke()
tile.lineWidth=4
tile.stroke()
for side: CGFloat in [-1,1] {
    func p(_ x:CGFloat,_ y:CGFloat)->NSPoint { NSPoint(x:512+side*x,y:y) }
    let wing=NSBezierPath()
    wing.move(to:p(70,305))
    wing.line(to:p(70,719))
    wing.curve(to:p(106,744),controlPoint1:p(70,743),controlPoint2:p(87,752))
    wing.line(to:p(278,669))
    wing.curve(to:p(300,632),controlPoint1:p(295,661),controlPoint2:p(300,653))
    wing.line(to:p(300,392))
    wing.curve(to:p(278,355),controlPoint1:p(300,371),controlPoint2:p(295,363))
    wing.line(to:p(106,280))
    wing.curve(to:p(70,305),controlPoint1:p(87,272),controlPoint2:p(70,281))
    wing.close()
    NSGradient(starting:side<0 ? color(205,235,255):color(80,198,254),ending:side<0 ? .white:color(162,252,255))!.draw(in:wing,angle:75)
    NSColor.white.withAlphaComponent(0.8).setStroke()
    wing.lineWidth=5
    wing.stroke()
}
NSColor.white.setFill()
NSBezierPath(roundedRect:NSRect(x:495,y:218,width:34,height:588),xRadius:17,yRadius:17).fill()
image.unlockFocus()
try NSBitmapImageRep(data:image.tiffRepresentation!)!.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:CommandLine.arguments[1]))
