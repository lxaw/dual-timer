import AppKit

let destination = CommandLine.arguments[1]
let sizes = [(16,"16x16"), (32,"16x16@2x"), (32,"32x32"), (64,"32x32@2x"), (128,"128x128"), (256,"128x128@2x"), (256,"256x256"), (512,"256x256@2x"), (512,"512x512"), (1024,"512x512@2x")]
for (size, name) in sizes {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let c = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.scaleBy(x: CGFloat(size)/64, y: CGFloat(size)/64)
    c.translateBy(x: 0, y: 64)
    c.scaleBy(x: 1, y: -1)
    func color(_ hex: Int) {
        c.setFillColor(CGColor(srgbRed: CGFloat(hex >> 16) / 255,
            green: CGFloat((hex >> 8) & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1))
    }
    func rect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ hex: Int) {
        color(hex)
        c.fill(CGRect(x: x, y: y, width: w, height: h))
    }
    let black = 0x050607, green = 0x76B900, lime = 0xA7F22B, silver = 0xDFE4E7
    let zero = [7, 5, 5, 5, 7], two = [7, 1, 7, 4, 7], five = [7, 4, 7, 1, 7]
    func digit(_ rows: [Int], x: Int, y: Int, pixel: Int, ink: Int) {
        for (row, bits) in rows.enumerated() {
            for col in 0..<3 where bits & (4 >> col) != 0 {
                rect(x + col * pixel, y + row * pixel, pixel, pixel, ink)
            }
        }
    }

    // Smooth tile edges frame a chess clock drawn on an integer pixel grid.
    for (inset, shade) in [(3, 0x44484B), (4, 0x16181B)] {
        let tile = CGRect(x: inset, y: inset, width: 64 - 2 * inset, height: 64 - 2 * inset)
        c.addPath(CGPath(roundedRect: tile, cornerWidth: 16 - CGFloat(inset),
                         cornerHeight: 16 - CGFloat(inset), transform: nil))
        color(shade)
        c.fillPath()
    }
    c.setShouldAntialias(false)
    if size == 16 {
        // A single digit per side keeps the two faces distinct at Finder list size.
        rect(12, 16, 16, 4, green)
        rect(36, 12, 16, 8, 0x92979B)
        rect(4, 20, 56, 32, 0x555A60)
        rect(8, 24, 48, 24, black)
        rect(28, 24, 4, 24, 0x555A60)
        digit(two, x: 12, y: 24, pixel: 4, ink: lime)
        digit(five, x: 40, y: 24, pixel: 4, ink: silver)
    } else {
        // The active paddle sits lower than the resting one.
        rect(12, 14, 16, 6, black)
        rect(12, 14, 16, 4, green)
        rect(12, 14, 16, 2, lime)
        rect(38, 16, 12, 4, black)
        rect(36, 10, 16, 6, 0x70757A)
        rect(36, 10, 16, 2, silver)
        rect(12, 48, 10, 4, black)
        rect(42, 48, 10, 4, black)
        rect(8, 20, 48, 30, black)
        rect(6, 22, 52, 26, 0x44484C)
        rect(8, 20, 48, 2, 0x898E92)
        rect(8, 42, 48, 6, 0x2E3135)
        for x in [10, 34] {
            rect(x, 24, 20, 18, 0x65696E)
            rect(x, 24, 20, 16, black)
        }
        digit(two, x: 13, y: 27, pixel: 2, ink: lime)
        digit(five, x: 21, y: 27, pixel: 2, ink: lime)
        digit(zero, x: 37, y: 27, pixel: 2, ink: silver)
        digit(five, x: 45, y: 27, pixel: 2, ink: silver)
        rect(26, 44, 12, 2, green)
        rect(20, 44, 4, 2, 0x979B9E)
        rect(40, 44, 4, 2, 0x979B9E)
    }
    let image = c.makeImage()!
    let rep = NSBitmapImageRep(cgImage: image)
    try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath:destination).appendingPathComponent("icon_\(name).png"))
}
