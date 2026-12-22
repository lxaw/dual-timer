import AppKit

let destination = CommandLine.arguments[1]
let sizes = [(16,"16x16"), (32,"16x16@2x"), (32,"32x32"), (64,"32x32@2x"), (128,"128x128"), (256,"128x128@2x"), (256,"256x256"), (512,"256x256@2x"), (512,"512x512"), (1024,"512x512@2x")]
for (size, name) in sizes {
    let space = CGColorSpaceCreateDeviceRGB()
    let c = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.scaleBy(x: CGFloat(size)/64, y: CGFloat(size)/64)
    c.translateBy(x: 0, y: 64)
    c.scaleBy(x: 1, y: -1)
    c.setShouldAntialias(false)
    func color(_ hex: Int) { c.setFillColor(CGColor(red: CGFloat((hex>>16)&255)/255, green: CGFloat((hex>>8)&255)/255, blue: CGFloat(hex&255)/255, alpha: 1)) }
    func rect(_ x: Int,_ y: Int,_ w: Int,_ h: Int,_ hex: Int) { color(hex); c.fill(CGRect(x:x,y:y,width:w,height:h)) }
    color(0xf4f1e8)
    c.addPath(CGPath(roundedRect: CGRect(x:3,y:3,width:58,height:58), cornerWidth: 12, cornerHeight: 12, transform: nil))
    c.fillPath()
    rect(28,8,10,4,0x344338); rect(30,12,6,5,0x344338)
    rect(47,15,5,5,0x344338)
    let points = [(24,16),(40,16),(40,18),(46,18),(46,22),(50,22),(50,28),(52,28),(52,42),(50,42),(50,48),(46,48),(46,52),(40,52),(40,54),(24,54),(24,52),(18,52),(18,48),(14,48),(14,42),(12,42),(12,28),(14,28),(14,22),(18,22),(18,18),(24,18)]
    color(0x344338);c.beginPath();c.move(to:CGPoint(x:points[0].0,y:points[0].1));for p in points.dropFirst(){c.addLine(to:CGPoint(x:p.0,y:p.1))};c.closePath();c.fillPath()
    rect(24,19,16,32,0x8b9980);rect(19,22,26,26,0x8b9980);rect(15,28,34,14,0x8b9980)
    rect(25,22,14,26,0xfaf8ed);rect(22,25,20,20,0xfaf8ed);rect(18,29,28,12,0xfaf8ed)
    rect(31,24,2,3,0x899b78);rect(31,43,2,3,0x899b78);rect(20,34,3,2,0x899b78);rect(41,34,3,2,0x899b78)
    rect(31,27,2,13,0xce704a);rect(29,33,6,5,0x344338);rect(31,35,2,1,0xfaf8ed)
    let image = c.makeImage()!
    let rep = NSBitmapImageRep(cgImage: image)
    try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath:destination).appendingPathComponent("icon_\(name).png"))
}
