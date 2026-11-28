/// The colour a window picture takes from its app's icon.
public enum IconTint {
    public struct Pixel: Equatable, Sendable {
        public let red: Double
        public let green: Double
        public let blue: Double
        public let alpha: Double

        public init(red: Double, green: Double, blue: Double, alpha: Double) {
            self.red = red
            self.green = green
            self.blue = blue
            self.alpha = alpha
        }
    }

    public struct Color: Equatable, Sendable {
        public let red: Double
        public let green: Double
        public let blue: Double

        public init(red: Double, green: Double, blue: Double) {
            self.red = red
            self.green = green
            self.blue = blue
        }
    }

    /// For icons with no colour of their own.
    public static let neutral = Color(red: 0.60, green: 0.63, blue: 0.68)

    private static let hues = 12
    /// Less than this share of coloured pixels is a detail, not the icon's colour.
    private static let enough = 0.08

    /// The average of the most present hue, where strong colours count for more.
    public static func dominant(_ pixels: [Pixel]) -> Color {
        var weights = [Double](repeating: 0, count: hues)
        var members = [[Pixel]](repeating: [], count: hues)
        var opaque = 0
        for pixel in pixels where pixel.alpha > 0.5 {
            opaque += 1
            let high = max(pixel.red, pixel.green, pixel.blue)
            let spread = high - min(pixel.red, pixel.green, pixel.blue)
            guard high > 0.25, spread / high > 0.35 else { continue }
            let sector: Double
            if high == pixel.red {
                sector = (pixel.green - pixel.blue) / spread
            } else if high == pixel.green {
                sector = (pixel.blue - pixel.red) / spread + 2
            } else {
                sector = (pixel.red - pixel.green) / spread + 4
            }
            // Shifted by half a bucket so that reds on both sides of zero fall together.
            let turn = (sector / 6 + 1 + 0.5 / Double(hues)).truncatingRemainder(dividingBy: 1)
            let bucket = min(Int(turn * Double(hues)), hues - 1)
            weights[bucket] += spread
            members[bucket].append(pixel)
        }
        let coloured = members.reduce(0) { $0 + $1.count }
        guard opaque > 0, Double(coloured) >= Double(opaque) * enough,
            let best = weights.indices.max(by: { weights[$0] < weights[$1] }), !members[best].isEmpty
        else { return neutral }
        let chosen = members[best]
        let mean = { (part: KeyPath<Pixel, Double>) in
            chosen.reduce(0) { $0 + $1[keyPath: part] } / Double(chosen.count)
        }
        return Color(red: mean(\.red), green: mean(\.green), blue: mean(\.blue))
    }
}
