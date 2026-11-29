/// The colour an app is known by, read from its icon, for the light wash of its window picture.
public enum IconTint {
    public struct Colour: Equatable, Sendable {
        public let red: UInt8
        public let green: UInt8
        public let blue: UInt8

        public init(red: UInt8, green: UInt8, blue: UInt8) {
            self.red = red
            self.green = green
            self.blue = blue
        }
    }

    private struct Share {
        var weight = 0.0
        var red = 0.0
        var green = 0.0
        var blue = 0.0
    }

    /// The most present strong hue among four byte pixels, nil for an icon that is mostly grey, black or white.
    public static func dominant(rgba: [UInt8]) -> Colour? {
        var hues = [Share](repeating: Share(), count: 12)
        var solid = 0
        for start in stride(from: 0, to: rgba.count - rgba.count % 4, by: 4) where rgba[start + 3] > 200 {
            solid += 1
            let (red, green, blue) = (Double(rgba[start]), Double(rgba[start + 1]), Double(rgba[start + 2]))
            let top = max(red, green, blue)
            let spread = top - min(red, green, blue)
            guard top > 50, spread / top > 0.35 else { continue }
            var sixth: Double
            if top == red {
                sixth = (green - blue) / spread
            } else if top == green {
                sixth = (blue - red) / spread + 2
            } else {
                sixth = (red - green) / spread + 4
            }
            if sixth < 0 { sixth += 6 }
            let index = min(Int(sixth * 2), 11)
            let weight = spread / 255
            hues[index].weight += weight
            hues[index].red += red * weight
            hues[index].green += green * weight
            hues[index].blue += blue * weight
        }
        // A speck of colour on a grey icon says nothing about the app.
        guard let best = hues.max(by: { $0.weight < $1.weight }), best.weight > Double(solid) * 0.03 else {
            return nil
        }
        return Colour(
            red: UInt8((best.red / best.weight).rounded()), green: UInt8((best.green / best.weight).rounded()),
            blue: UInt8((best.blue / best.weight).rounded()))
    }
}
