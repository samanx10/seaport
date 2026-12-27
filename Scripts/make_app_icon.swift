#!/usr/bin/env swift
//
// Renders the SeaPort app icon (1024x1024) and writes every size the
// AppIcon asset catalog needs. Teal harbor waves on deep navy, matching the
// menu bar symbol and the in-app HarborMark.
//
// Usage: swift Scripts/make_app_icon.swift [output-dir]
//   default output-dir: SeaPort/Resources/Assets.xcassets/AppIcon.appiconset

import AppKit

let outputDirectory = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "SeaPort/Resources/Assets.xcassets/AppIcon.appiconset"

func color(_ hex: UInt32, alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

func renderMaster() -> CGImage {
    let size = 1024
    let canvas = CGFloat(size)
    guard let context = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { fatalError("no context") }

    // macOS icon grid: 824pt body centered on a 1024 canvas.
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let shape = CGPath(roundedRect: body, cornerWidth: 185, cornerHeight: 185, transform: nil)

    // Soft drop shadow under the body.
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: color(0x000000, alpha: 0.35))
    context.addPath(shape)
    context.setFillColor(color(0x0E1A26))
    context.fillPath()
    context.restoreGState()

    // Body gradient.
    context.saveGState()
    context.addPath(shape)
    context.clip()
    let background = CGGradient(
        colorsSpace: nil,
        colors: [color(0x17324A), color(0x0B1520)] as CFArray,
        locations: [0, 1]
    )!
    context.drawLinearGradient(background, start: CGPoint(x: 0, y: canvas - 100), end: CGPoint(x: canvas, y: 100), options: [])

    // Faint glow behind the waves.
    let glow = CGGradient(
        colorsSpace: nil,
        colors: [color(0x2BB3C8, alpha: 0.28), color(0x2BB3C8, alpha: 0)] as CFArray,
        locations: [0, 1]
    )!
    context.drawRadialGradient(glow, startCenter: CGPoint(x: 512, y: 470), startRadius: 0,
                               endCenter: CGPoint(x: 512, y: 470), endRadius: 420, options: [])

    // Top sheen.
    let sheen = CGGradient(
        colorsSpace: nil,
        colors: [color(0xFFFFFF, alpha: 0.10), color(0xFFFFFF, alpha: 0)] as CFArray,
        locations: [0, 1]
    )!
    context.drawLinearGradient(sheen, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 620), options: [])
    context.restoreGState()

    // Waves: three smooth strokes filled with a cyan to teal gradient.
    let waves = CGMutablePath()
    let left: CGFloat = 248, right: CGFloat = 776
    let halfWaves = 4
    let halfWidth = (right - left) / CGFloat(halfWaves)
    let amplitude: CGFloat = 30
    for baseline in [604, 490, 376] {
        let y = CGFloat(baseline)
        waves.move(to: CGPoint(x: left, y: y))
        for step in 0..<halfWaves {
            let startX = left + CGFloat(step) * halfWidth
            let crest = y + (step.isMultiple(of: 2) ? amplitude : -amplitude)
            waves.addCurve(
                to: CGPoint(x: startX + halfWidth, y: y),
                control1: CGPoint(x: startX + halfWidth * 0.36, y: crest),
                control2: CGPoint(x: startX + halfWidth * 0.64, y: crest)
            )
        }
    }
    let stroked = waves.copy(strokingWithWidth: 50, lineCap: .round, lineJoin: .round, miterLimit: 10)

    context.saveGState()
    context.setShadow(offset: .zero, blur: 30, color: color(0x5FD4E8, alpha: 0.45))
    context.addPath(stroked)
    context.setFillColor(color(0x5FD4E8))
    context.fillPath()
    context.restoreGState()

    context.saveGState()
    context.addPath(stroked)
    context.clip()
    let waveGradient = CGGradient(
        colorsSpace: nil,
        colors: [color(0xA6E6F5), color(0x4CC3DA), color(0x22A39A)] as CFArray,
        locations: [0, 0.5, 1]
    )!
    context.drawLinearGradient(waveGradient, start: CGPoint(x: 512, y: 680), end: CGPoint(x: 512, y: 300), options: [])
    context.restoreGState()

    // Harbor beacon.
    let beacon = CGPoint(x: 742, y: 760)
    let halo = CGGradient(
        colorsSpace: nil,
        colors: [color(0x9BF0E0, alpha: 0.55), color(0x9BF0E0, alpha: 0)] as CFArray,
        locations: [0, 1]
    )!
    context.drawRadialGradient(halo, startCenter: beacon, startRadius: 0, endCenter: beacon, endRadius: 70, options: [])
    context.setFillColor(color(0xC8FFF4))
    context.fillEllipse(in: CGRect(x: beacon.x - 20, y: beacon.y - 20, width: 40, height: 40))

    // Hairline edge.
    context.addPath(shape)
    context.setStrokeColor(color(0xFFFFFF, alpha: 0.08))
    context.setLineWidth(3)
    context.strokePath()

    return context.makeImage()!
}

func write(_ image: CGImage, pixels: Int, to path: String) {
    guard let context = CGContext(
        data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { fatalError("no context") }
    context.interpolationQuality = .high
    context.draw(image, in: CGRect(x: 0, y: 0, width: pixels, height: pixels))
    let rep = NSBitmapImageRep(cgImage: context.makeImage()!)
    guard let data = rep.representation(using: .png, properties: [:]) else { fatalError("encode") }
    try! data.write(to: URL(fileURLWithPath: path))
}

let master = renderMaster()
let sizes: [(name: String, pixels: Int)] = [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024),
]
for (name, pixels) in sizes {
    write(master, pixels: pixels, to: "\(outputDirectory)/\(name)")
}
print("Wrote \(sizes.count) icons to \(outputDirectory)")
