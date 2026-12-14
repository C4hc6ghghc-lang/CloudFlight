// Compare the middle of the day window, excluding the status bar, labels and controls.
import Foundation
import CoreGraphics
import ImageIO

func crop(_ file: String) -> [UInt8] {
    let src = CGImageSourceCreateWithURL(URL(fileURLWithPath:file) as CFURL, nil)!
    let image = CGImageSourceCreateImageAtIndex(src, 0, nil)!
    let w = CGFloat(image.width)
    let h = CGFloat(image.height)
    let middle = image.cropping(to: CGRect(x:w*0.36, y:h*0.41, width:w*0.28, height:h*0.18))!
    var pixels = [UInt8](repeating:0, count:200*200*4)
    pixels.withUnsafeMutableBytes { buf in
        let ctx = CGContext(data:buf.baseAddress, width:200, height:200, bitsPerComponent:8,
                            bytesPerRow:800, space:CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(middle, in:CGRect(x:0, y:0, width:200, height:200))
    }
    return pixels
}

let first = crop(CommandLine.arguments[1])
let second = crop(CommandLine.arguments[2])
var changed = 0
for i in stride(from:0, to:first.count, by:4) {
    if (0..<3).contains(where:{abs(Int(first[i+$0])-Int(second[i+$0])) > 2}) {
        changed += 1
    }
}
print("Window motion: \(changed) of 40000 center pixels changed by more than two levels")
precondition(changed > 200, "No meaningful window motion detected")
