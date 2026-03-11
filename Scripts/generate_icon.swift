#!/usr/bin/env swift
// Generates a minimal CmdX app icon (.icns)
// Scissors symbol on a clean rounded-rect background

import Cocoa

let sizes: [(CGFloat, String)] = [
    (16, "icon_16x16"),
    (32, "icon_16x16@2x"),
    (32, "icon_32x32"),
    (64, "icon_32x32@2x"),
    (128, "icon_128x128"),
    (256, "icon_128x128@2x"),
    (256, "icon_256x256"),
    (512, "icon_256x256@2x"),
    (512, "icon_512x512"),
    (1024, "icon_512x512@2x"),
]

func drawIcon(size: CGFloat) -> NSImage {
    let img = NSImage(size: NSSize(width: size, height: size))
    img.lockFocus()

    let rect = NSRect(x: 0, y: 0, width: size, height: size)
    let corner = size * 0.22

    // Background — dark, near-black with subtle warmth
    let bg = NSColor(calibratedRed: 0.10, green: 0.10, blue: 0.12, alpha: 1.0)
    let path = NSBezierPath(roundedRect: rect, xRadius: corner, yRadius: corner)
    bg.setFill()
    path.fill()

    // Scissors symbol — clean white, centered
    if let scissors = NSImage(
        systemSymbolName: "scissors",
        accessibilityDescription: nil
    ) {
        let symbolSize = size * 0.52
        let config = NSImage.SymbolConfiguration(
            pointSize: symbolSize,
            weight: .light
        ).applying(
            NSImage.SymbolConfiguration(paletteColors: [.white])
        )
        if let configured = scissors.withSymbolConfiguration(config) {
            let rep = configured.representations.first
            let w = rep?.size.width ?? symbolSize
            let h = rep?.size.height ?? symbolSize
            let x = (size - w) / 2
            let y = (size - h) / 2
            configured.draw(
                in: NSRect(x: x, y: y, width: w, height: h),
                from: .zero,
                operation: .sourceOver,
                fraction: 1.0
            )
        }
    }

    img.unlockFocus()
    return img
}

// Create .iconset directory
let iconsetPath = "build/CmdX.iconset"
let fm = FileManager.default
try? fm.createDirectory(atPath: iconsetPath, withIntermediateDirectories: true)

for (size, name) in sizes {
    let img = drawIcon(size: size)
    guard let tiff = img.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:])
    else { continue }
    let path = "\(iconsetPath)/\(name).png"
    try png.write(to: URL(fileURLWithPath: path))
}

// Convert to .icns
let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", iconsetPath, "-o", "build/AppIcon.icns"]
try proc.run()
proc.waitUntilExit()

if proc.terminationStatus == 0 {
    try? fm.removeItem(atPath: iconsetPath)
    print("AppIcon.icns created")
} else {
    print("iconutil failed with status \(proc.terminationStatus)")
}
