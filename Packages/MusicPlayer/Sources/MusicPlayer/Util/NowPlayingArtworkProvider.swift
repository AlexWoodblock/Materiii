import Core
import CoreGraphics
import CoreText
import Foundation
import ImageIO

actor NowPlayingArtworkProvider {
    static let shared = NowPlayingArtworkProvider()

    private struct ColorComponents: Sendable {
        let red: CGFloat
        let green: CGFloat
        let blue: CGFloat
    }

    private static let canvasWidth = 1024
    private static let canvasHeight = 1024
    private static let bitsPerComponent = 8
    private static let cacheRootDirectoryName = "NowPlayingArtwork"
    private static let cacheFileExtension = "png"
    // Bump this whenever the artwork rendering algorithm or output changes.
    private static let algorithmVersion = 6
    private static let pngTypeIdentifier = "public.png"
    private static let fontName = "Menlo-Bold"
    private static let maximumTextWidthRatio: CGFloat = 0.8
    private static let maximumFontSize: CGFloat = 180
    private static let minimumFontSize: CGFloat = 48
    private static let fontStep: CGFloat = 4
    private static let gradientHighlightMix: CGFloat = 0.3
    private static let gradientShadowMix: CGFloat = 0.3
    private static let colorComponentScale: Double = 255
    private static let gradientLocations: [CGFloat] = [0, 0.5, 1]
    private static let textColor = ColorComponents(
        red: 1,
        green: 1,
        blue: 1
    )
    private static let shadowColor = ColorComponents(
        red: 0,
        green: 0,
        blue: 0
    )

    private let cacheRootDirectory: URL?
    private let cacheDirectory: URL?
    private var inMemoryCache: [String: Data] = [:]
    private var didRemoveStaleVersions = false

    init() {
        let cacheRootDirectory = FileManager.default
            .urls(for: .cachesDirectory, in: .userDomainMask)
            .first?
            .appendingPathComponent(Self.cacheRootDirectoryName, isDirectory: true)
        self.cacheRootDirectory = cacheRootDirectory
        cacheDirectory = cacheRootDirectory?.appendingPathComponent(
            Self.versionDirectoryName(for: Self.algorithmVersion),
            isDirectory: true
        )
    }

    func artworkData(system: String?, forExtension fileExtension: String) -> Data? {
        let normalizedExtension = fileExtension.lowercased()
        guard !normalizedExtension.isEmpty else {
            return nil
        }
        let accent = SystemAccentPalette.color(
            forSystem: system,
            fileExtension: normalizedExtension
        )
        let cacheKey = Self.cacheKey(forExtension: normalizedExtension, accent: accent)
        removeStaleCacheVersionsIfNeeded()
        if let cachedData = inMemoryCache[cacheKey] {
            return cachedData
        }

        if let cacheDirectory {
            let fileURL = cacheDirectory.appendingPathComponent(
                "\(cacheKey).\(Self.cacheFileExtension)"
            )
            if let diskData = try? Data(contentsOf: fileURL) {
                inMemoryCache[cacheKey] = diskData
                return diskData
            }

            guard let generatedData = Self.renderPNGData(
                forExtension: normalizedExtension,
                accent: accent
            ) else {
                return nil
            }
            try? FileManager.default.createDirectory(
                at: cacheDirectory,
                withIntermediateDirectories: true
            )
            try? generatedData.write(to: fileURL, options: .atomic)
            inMemoryCache[cacheKey] = generatedData
            return generatedData
        }

        guard let generatedData = Self.renderPNGData(
            forExtension: normalizedExtension,
            accent: accent
        ) else {
            return nil
        }
        inMemoryCache[cacheKey] = generatedData
        return generatedData
    }

    private static func cacheKey(forExtension fileExtension: String, accent: SystemAccentColor) -> String {
        let red = Int((accent.red * colorComponentScale).rounded())
        let green = Int((accent.green * colorComponentScale).rounded())
        let blue = Int((accent.blue * colorComponentScale).rounded())
        return String(format: "%@-%02X%02X%02X", fileExtension, red, green, blue)
    }

    private static func versionDirectoryName(for version: Int) -> String {
        "v\(version)"
    }

    private func removeStaleCacheVersionsIfNeeded() {
        guard !didRemoveStaleVersions else {
            return
        }
        didRemoveStaleVersions = true
        guard let cacheRootDirectory,
              let contents = try? FileManager.default.contentsOfDirectory(
                  at: cacheRootDirectory,
                  includingPropertiesForKeys: nil
              )
        else {
            return
        }
        let currentDirectoryName = Self.versionDirectoryName(for: Self.algorithmVersion)
        for url in contents where url.lastPathComponent != currentDirectoryName {
            try? FileManager.default.removeItem(at: url)
        }
    }

    private static func renderPNGData(
        forExtension fileExtension: String,
        accent: SystemAccentColor
    ) -> Data? {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: nil,
            width: canvasWidth,
            height: canvasHeight,
            bitsPerComponent: bitsPerComponent,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        let tintColor = ColorComponents(
            red: CGFloat(accent.red),
            green: CGFloat(accent.green),
            blue: CGFloat(accent.blue)
        )
        let gradientStartColor = blend(tintColor, with: textColor, amount: gradientHighlightMix)
        let gradientEndColor = blend(tintColor, with: shadowColor, amount: gradientShadowMix)
        let gradientColors = [
            makeCGColor(from: gradientStartColor),
            makeCGColor(from: tintColor),
            makeCGColor(from: gradientEndColor),
        ] as CFArray
        guard let gradient = CGGradient(
            colorsSpace: colorSpace,
            colors: gradientColors,
            locations: gradientLocations
        ) else {
            return nil
        }

        let width = CGFloat(canvasWidth)
        let height = CGFloat(canvasHeight)
        context.drawLinearGradient(
            gradient,
            start: CGPoint(x: 0, y: 0),
            end: CGPoint(x: width, y: height),
            options: []
        )

        let text = ".\(fileExtension)"
        let line = makeLine(for: text)
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        var leading: CGFloat = 0
        let textWidth = CGFloat(
            CTLineGetTypographicBounds(line, &ascent, &descent, &leading)
        )
        let textHeight = ascent + descent
        context.textPosition = CGPoint(
            x: (width - textWidth) / 2,
            y: (height - textHeight) / 2 + descent
        )
        CTLineDraw(line, context)

        guard let cgImage = context.makeImage() else {
            return nil
        }
        return encodePNG(from: cgImage)
    }

    private static func blend(
        _ color: ColorComponents,
        with other: ColorComponents,
        amount: CGFloat
    ) -> ColorComponents {
        ColorComponents(
            red: color.red + (other.red - color.red) * amount,
            green: color.green + (other.green - color.green) * amount,
            blue: color.blue + (other.blue - color.blue) * amount
        )
    }

    private static func makeCGColor(from components: ColorComponents) -> CGColor {
        CGColor(
            red: components.red,
            green: components.green,
            blue: components.blue,
            alpha: 1
        )
    }

    private static func makeLine(for text: String) -> CTLine {
        let font = CTFontCreateWithName(
            fontName as CFString,
            fontSize(fitting: text),
            nil
        )
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): makeCGColor(from: textColor),
        ]
        let attributedText = NSAttributedString(string: text, attributes: attributes)
        return CTLineCreateWithAttributedString(attributedText)
    }

    private static func fontSize(fitting text: String) -> CGFloat {
        let maximumWidth = CGFloat(canvasWidth) * maximumTextWidthRatio
        var fontSize = maximumFontSize
        while fontSize > minimumFontSize {
            let font = CTFontCreateWithName(fontName as CFString, fontSize, nil)
            let attributedText = NSAttributedString(
                string: text,
                attributes: [
                    NSAttributedString.Key(kCTFontAttributeName as String): font,
                ]
            )
            let line = CTLineCreateWithAttributedString(attributedText)
            let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
            if width <= maximumWidth {
                break
            }
            fontSize -= fontStep
        }
        return fontSize
    }

    private static func encodePNG(from image: CGImage) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            data,
            pngTypeIdentifier as CFString,
            1,
            nil
        ) else {
            return nil
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else {
            return nil
        }
        return data as Data
    }
}
