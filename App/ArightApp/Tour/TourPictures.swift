import SwiftUI

/// The small pictures on tour cards. They move on their own, a step every moment, and stand still where motion is
/// reduced and in pictures of the app.
struct TourPictureView: View {
    let picture: TourPicture

    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var phase = 0

    private var still: Bool { reduced || Graphite.offscreen }
    /// What a still picture shows: the moment that says the most.
    private var shown: Int { still ? 2 : phase }

    private static let sets: [[CGRect]] = [
        [
            CGRect(x: 0, y: 0, width: 0.56, height: 1), CGRect(x: 0.56, y: 0, width: 0.44, height: 0.5),
            CGRect(x: 0.56, y: 0.5, width: 0.44, height: 0.5),
        ],
        [
            CGRect(x: 0, y: 0, width: 0.5, height: 1), CGRect(x: 0.5, y: 0, width: 0.5, height: 0.5),
            CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5),
        ],
        [
            CGRect(x: 0, y: 0, width: 1, height: 0.55), CGRect(x: 0, y: 0.55, width: 0.5, height: 0.45),
            CGRect(x: 0.5, y: 0.55, width: 0.5, height: 0.45),
        ],
    ]

    var body: some View {
        let frame = RoundedRectangle(cornerRadius: 14, style: .continuous)
        Group {
            switch picture {
            case .desk: PretendDesk(keys: []).frame(width: 196, height: 98)
            case .shapes: boxes(Self.sets[shown % Self.sets.count]).frame(width: 196, height: 98)
            case .layouts: layouts
            case .automations: automations
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 124)
        .background(frame.fill(Graphite.hover))
        .overlay(frame.strokeBorder(Graphite.line))
        .accessibilityHidden(true)
        .animation(Motion.glide(reduced), value: shown)
        .task(id: still) {
            guard !still else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1.7))
                phase += 1
            }
        }
    }

    private func boxes(_ frames: [CGRect]) -> some View {
        GeometryReader { proxy in
            ForEach(Array(frames.enumerated()), id: \.offset) { index, box in
                let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
                shape.fill(index == 0 ? Graphite.markWash : Graphite.chosen)
                    .overlay(shape.strokeBorder(index == 0 ? Graphite.markLine : Graphite.rim))
                    .padding(2)
                    .frame(width: box.width * proxy.size.width, height: box.height * proxy.size.height)
                    .offset(x: box.minX * proxy.size.width, y: box.minY * proxy.size.height)
            }
        }
    }

    private var layouts: some View {
        let names = ["Work", "Study", "Call"]
        let on = shown % names.count
        return VStack(spacing: 10) {
            HStack(spacing: 6) {
                ForEach(Array(names.enumerated()), id: \.offset) { index, name in
                    Text(name)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(index == on ? Graphite.ink : Graphite.text)
                        .padding(.horizontal, 11)
                        .frame(height: 24)
                        .background(Capsule().fill(index == on ? Graphite.mark : Graphite.chosen))
                }
            }
            boxes(Self.sets[on]).frame(width: 150, height: 62)
        }
    }

    private var automations: some View {
        let step = shown % 3
        return HStack(spacing: 10) {
            pill("Display connects", on: step == 0)
            Image(systemName: "arrow.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(Graphite.soft)
            VStack(alignment: .leading, spacing: 6) {
                pill("Open Work", on: step == 1).opacity(step >= 1 || still ? 1 : 0.25)
                pill("Hide Messages", on: step == 2).opacity(step >= 2 || still ? 1 : 0.25)
            }
        }
    }

    private func pill(_ text: String, on: Bool) -> some View {
        Text(text)
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(on ? Graphite.ink : Graphite.text)
            .padding(.horizontal, 11)
            .frame(height: 26)
            .fixedSize()
            .background(Capsule().fill(on ? Graphite.mark : Graphite.chosen))
    }
}
