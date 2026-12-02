import AppKit
import SwiftUI

class BrandAssets {
    static let shared = BrandAssets()
    
    let claudeRaw: NSImage?
    let codexRaw: NSImage?
    let antigravityRaw: NSImage?
    
    let claudeIcon14: NSImage?
    let codexIcon14: NSImage?
    let antigravityIcon14: NSImage?
    
    private init() {
        let claude = Self.loadRawImage(named: "claude_logo") ?? Self.loadRawImage(named: "claude")
        let codex = Self.loadRawImage(named: "codex_logo")
        let antigravity = Self.loadRawImage(named: "antigravity_logo")
            ?? Self.installedApplicationIcon(paths: ["/Applications/Antigravity.app", "/Applications/Antigravity IDE.app"])
        
        self.claudeRaw = claude
        self.codexRaw = codex
        self.antigravityRaw = antigravity
        
        self.claudeIcon14 = claude != nil ? Self.resizeImage(claude!, targetSize: NSSize(width: 14, height: 14)) : nil
        self.codexIcon14 = codex != nil ? Self.resizeImage(codex!, targetSize: NSSize(width: 14, height: 14)) : nil
        self.antigravityIcon14 = antigravity != nil ? Self.resizeImage(antigravity!, targetSize: NSSize(width: 14, height: 14)) : nil
    }
    
    private static func loadRawImage(named name: String) -> NSImage? {
        // 1. Try Bundle.main resource
        if let path = Bundle.main.path(forResource: name, ofType: "png"),
           let img = NSImage(contentsOfFile: path) {
            return img
        }
        
        // 2. Try current directory assets/
        let currentDirPath = FileManager.default.currentDirectoryPath + "/assets/\(name).png"
        if FileManager.default.fileExists(atPath: currentDirPath),
           let img = NSImage(contentsOfFile: currentDirPath) {
            return img
        }
        
        // 3. Try home developer path fallback
        let homeDevPath = NSString(string: "~/Developer/mac/ai_usage_widget/assets/\(name).png").expandingTildeInPath
        if FileManager.default.fileExists(atPath: homeDevPath),
           let img = NSImage(contentsOfFile: homeDevPath) {
            return img
        }
        
        return nil
    }

    private static func installedApplicationIcon(paths: [String]) -> NSImage? {
        guard let path = paths.first(where: { FileManager.default.fileExists(atPath: $0) }) else { return nil }
        return NSWorkspace.shared.icon(forFile: path)
    }
    
    static func resizeImage(_ image: NSImage, targetSize: NSSize) -> NSImage {
        guard targetSize.width > 0 && targetSize.height > 0 && image.size.width > 0 && image.size.height > 0 else {
            return image
        }
        let newImage = NSImage(size: targetSize)
        newImage.lockFocus()
        NSGraphicsContext.current?.imageInterpolation = .high
        image.draw(
            in: NSRect(origin: .zero, size: targetSize),
            from: NSRect(origin: .zero, size: image.size),
            operation: .copy,
            fraction: 1.0
        )
        newImage.unlockFocus()
        return newImage
    }
    
    func createMenuBarImage(
        claudeText: String?,
        codexText: String?,
        antigravityText: String?,
        showQuota: Bool
    ) -> NSImage {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)
        let iconSize: CGFloat = 13.0
        let padding: CGFloat = 3.5
        let itemSpacing: CGFloat = 8.0
        
        let config = NSImage.SymbolConfiguration(pointSize: 11, weight: .bold)
        var elements: [(image: NSImage?, text: String)] = []
        // SF Symbols draw black by default; tint them white like the text.
        var symbolImages: [NSImage?] = []
        
        if showQuota, let cText = claudeText {
            elements.append((claudeRaw, cText))
        }
        
        if showQuota, let xText = codexText {
            elements.append((codexRaw, xText))
        }
        if showQuota, let aText = antigravityText {
            let fallback = NSImage(systemSymbolName: "sparkles", accessibilityDescription: nil)?.withSymbolConfiguration(config)
            if let antigravityRaw {
                elements.append((antigravityRaw, aText))
            } else {
                symbolImages.append(fallback)
                elements.append((fallback, aText))
            }
        }
        
        // Everything sits in a dark capsule ("island") so the white content stays
        // readable on both light and dark menu bars.
        let islandPaddingX: CGFloat = 7.0
        let height: CGFloat = 20.0

        // Keep a clickable status item when no percentage is shown (quota display
        // turned off in Settings, or nothing loaded yet).
        if elements.isEmpty {
            let placeholder = NSImage(systemSymbolName: "chart.bar.fill", accessibilityDescription: "TokenBar")?
                .withSymbolConfiguration(config)
            symbolImages.append(placeholder)
            elements.append((placeholder, ""))
        }

        let textAttrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.white
        ]
        
        var totalWidth: CGFloat = 0
        var drawnElements: [(img: NSImage?, text: String, imgSize: NSSize, textSize: NSSize)] = []
        
        for (index, elem) in elements.enumerated() {
            if index > 0 {
                totalWidth += itemSpacing
            }
            
            var imgSize = NSSize.zero
            if let img = elem.image, img.size.width > 0 && img.size.height > 0 {
                let aspect = img.size.width / max(1.0, img.size.height)
                imgSize = NSSize(width: max(1.0, iconSize * aspect), height: iconSize)
                totalWidth += imgSize.width + (elem.text.isEmpty ? 0 : padding)
            }
            
            let textSize = elem.text.isEmpty ? .zero : (elem.text as NSString).size(withAttributes: textAttrs)
            totalWidth += textSize.width
            
            drawnElements.append((elem.image, elem.text, imgSize, textSize))
        }
        
        let finalWidth = max(height, totalWidth + islandPaddingX * 2)
        let composite = NSImage(size: NSSize(width: finalWidth, height: height))
        composite.lockFocus()
        NSGraphicsContext.current?.imageInterpolation = .high

        let bounds = NSRect(x: 0, y: 0, width: finalWidth, height: height).insetBy(dx: 0.25, dy: 0.25)
        let island = NSBezierPath(roundedRect: bounds, xRadius: bounds.height / 2, yRadius: bounds.height / 2)
        NSColor(calibratedWhite: 0.0, alpha: 0.55).setFill()
        island.fill()
        NSColor(calibratedWhite: 1.0, alpha: 0.12).setStroke()
        island.lineWidth = 0.5
        island.stroke()
        
        var currentX: CGFloat = islandPaddingX
        
        for elem in drawnElements {
            if let img = elem.img, elem.imgSize.width > 0 && elem.imgSize.height > 0 {
                let yOffset = (height - elem.imgSize.height) / 2.0
                let rect = NSRect(x: currentX, y: yOffset, width: elem.imgSize.width, height: elem.imgSize.height)
                
                if symbolImages.contains(where: { $0 === img }) {
                    let tinted = NSImage(size: elem.imgSize)
                    tinted.lockFocus()
                    NSColor.white.set()
                    let symbolRect = NSRect(origin: .zero, size: elem.imgSize)
                    img.draw(in: symbolRect, from: .zero, operation: .sourceOver, fraction: 1.0)
                    symbolRect.fill(using: .sourceIn)
                    tinted.unlockFocus()
                    tinted.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1.0)
                } else {
                    img.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1.0)
                }
                currentX += elem.imgSize.width + padding
            }
            
            let textY = (height - elem.textSize.height) / 2.0
            let textRect = NSRect(x: currentX, y: textY, width: elem.textSize.width, height: elem.textSize.height)
            (elem.text as NSString).draw(in: textRect, withAttributes: textAttrs)
            
            currentX += elem.textSize.width + itemSpacing
        }
        
        composite.unlockFocus()
        return composite
    }
}
