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
    rect(12,17,17,7,0x202b25);rect(14,19,13,3,0xc7975f)
    rect(35,14,17,8,0x202b25);rect(37,16,13,4,0xb1b89e)
    rect(9,24,46,26,0x202b25);rect(7,27,50,20,0x202b25)
    rect(11,27,42,20,0x65725d)
    rect(12,28,19,14,0x202b25);rect(33,28,19,14,0x202b25)
    rect(14,30,15,10,0xece6bf);rect(35,30,15,10,0xaeb99c)
    let patterns = ["2":["111","001","111","100","111"], "5":["111","100","111","001","111"], "0":["111","101","101","101","111"]]
    for (digit,x) in [("2",16),("5",23),("0",37),("5",44)] {
        for (y,row) in patterns[digit]!.enumerated() {
            for (column,pixel) in row.enumerated() where pixel == "1" { rect(x+column,32+y,1,1,0x202b25) }
        }
    }
    rect(24,44,16,2,0x202b25);rect(13,50,8,3,0x202b25);rect(43,50,8,3,0x202b25)
    let image = c.makeImage()!
    let rep = NSBitmapImageRep(cgImage: image)
    try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath:destination).appendingPathComponent("icon_\(name).png"))
}
