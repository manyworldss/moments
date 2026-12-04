import AppKit
// Draws the app icon (light, dark, tinted) as 1024 PNGs into the current folder:
//   swift ios/scripts/draw-icon.swift, then copy icon-*.png into AppIcon.appiconset.

/// The Take a Trip mark: a perforated stamp with a doorway, the door
/// opening out through the bottom edge.
func hex(_ h: UInt32) -> CGColor {
    CGColor(srgbRed: CGFloat((h >> 16) & 0xFF) / 255, green: CGFloat((h >> 8) & 0xFF) / 255, blue: CGFloat(h & 0xFF) / 255, alpha: 1)
}

func render(_ name: String, bg: UInt32, stamp: UInt32, size n: Int = 1024) {
    let ctx = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    let k = CGFloat(n) / 1024
    ctx.scaleBy(x: k, y: k)
    ctx.translateBy(x: 0, y: 1024); ctx.scaleBy(x: 1, y: -1)   // y down

    ctx.setFillColor(hex(bg)); ctx.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024))

    let S: CGFloat = 600                 // stamp size, ~59% of the icon
    let o = CGPoint(x: (1024 - S) / 2, y: (1024 - S) / 2)
    let r: CGFloat = 31                  // perforation radius
    let B: CGFloat = 66                  // the stamp's border band
    let n5: [CGFloat] = (1...5).map { S * CGFloat($0) / 6 }
    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect { CGRect(x: o.x + x, y: o.y + y, width: w, height: h) }

    // The stamp with its perforations punched out, then the inside cleared.
    ctx.setFillColor(hex(stamp)); ctx.fill(rect(0, 0, S, S))
    ctx.setFillColor(hex(bg))
    func hole(_ x: CGFloat, _ y: CGFloat) { ctx.fillEllipse(in: rect(x - r, y - r, 2 * r, 2 * r)) }
    for t in n5 {
        hole(t, 0); hole(0, t); hole(S, t)
        if abs(t - S / 2) > 1 { hole(t, S) }    // the door takes the middle hole at the bottom
    }
    ctx.fill(rect(B, B, S - 2 * B, S - 2 * B))

    // The doorway (three sides, open at the bottom) and the door, which
    // stands on the stamp's bottom edge.
    ctx.setFillColor(hex(stamp))
    let inset: CGFloat = 122, w: CGFloat = 40, legEnd: CGFloat = S - 122
    ctx.fill(rect(inset, inset, S - 2 * inset, w))
    ctx.fill(rect(inset, inset, w, legEnd - inset))
    ctx.fill(rect(S - inset - w, inset, w, legEnd - inset))
    let dw: CGFloat = 124
    ctx.fill(rect((S - dw) / 2, 300, dw, S - B - 300 + 1))

    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: name))
}

render("icon-light.png", bg: 0xD9552F, stamp: 0xF4EBDC)
render("icon-dark.png", bg: 0x0A0907, stamp: 0xD9552F)
render("icon-tinted.png", bg: 0x000000, stamp: 0xFFFFFF)
