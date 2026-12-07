import SwiftUI

/// The made up apps of the introduction. Each is drawn at its natural size and cut off by its window, so a window
/// that grows shows more of it, as a real one does.
enum MockApp: Int, CaseIterable, Identifiable {
    case editor, browser, chat, notes, calendar, music

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .editor: "Code"
        case .browser: "Safari"
        case .chat: "Messages"
        case .notes: "Notes"
        case .calendar: "Calendar"
        case .music: "Music"
        }
    }

    fileprivate var isDark: Bool { self == .editor || self == .chat || self == .music }

    fileprivate var paper: Color {
        switch self {
        case .editor: Color(hex: 0x1D1E25)
        case .browser, .calendar: Color(hex: 0xFBFBFD)
        case .chat: Color(hex: 0x1F2128)
        case .notes: Color(hex: 0xFCF5DF)
        case .music: Color(hex: 0x251C27)
        }
    }
}

extension Color {
    fileprivate init(hex: UInt32, _ opacity: Double = 1) {
        self.init(
            .sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
}

/// One window of a made up app: its bar with the three buttons, and what it holds.
struct MockWindow: View {
    let app: MockApp

    private var ink: Color { app.isDark ? .white : Color(hex: 0x17171C) }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 11, style: .continuous)
        VStack(spacing: 0) {
            bar
            Color.clear
                .overlay(alignment: .topLeading) { held }
                .clipped()
        }
        .background(app.paper)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Color.white.opacity(app.isDark ? 0.14 : 0.5), lineWidth: 0.8))
        .shadow(color: .black.opacity(0.38), radius: 16, y: 9)
    }

    private var bar: some View {
        HStack(spacing: 6) {
            ForEach([0xFF5F57, 0xFEBC2E, 0x28C840] as [UInt32], id: \.self) { tone in
                Circle().fill(Color(hex: tone)).frame(width: 9, height: 9)
            }
            Text(app.title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(ink.opacity(0.62))
                .lineLimit(1)
                .padding(.leading, 5)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .frame(height: 28)
        .background(ink.opacity(app.isDark ? 0.05 : 0.035))
    }

    @ViewBuilder
    private var held: some View {
        switch app {
        case .editor: editor
        case .browser: browser
        case .chat: chat
        case .notes: notes
        case .calendar: calendar
        case .music: music
        }
    }

    private func line(_ width: CGFloat, _ tone: Color, height: CGFloat = 6) -> some View {
        Capsule().fill(tone).frame(width: width, height: height)
    }

    // MARK: Code

    private var editor: some View {
        let blue = Color(hex: 0x7AA2F7)
        let green = Color(hex: 0x9ECE6A)
        let amber = Color(hex: 0xE0AF68)
        let violet = Color(hex: 0xBB9AF7)
        let dim = Color.white.opacity(0.2)
        let rows: [(CGFloat, [(CGFloat, Color)])] = [
            (0, [(38, violet), (74, blue)]), (0, [(52, violet), (36, amber), (60, dim)]),
            (16, [(30, violet), (88, blue), (24, dim)]), (32, [(66, dim), (92, green)]),
            (32, [(44, amber), (52, dim)]), (16, [(10, dim)]), (0, [(10, dim)]), (0, []),
            (0, [(30, violet), (62, blue), (70, dim)]), (16, [(120, dim)]), (16, [(48, violet), (80, green)]),
            (32, [(58, blue), (34, amber), (46, dim)]), (32, [(96, dim)]), (16, [(10, dim)]), (0, [(10, dim)]),
            (0, []), (0, [(52, violet), (90, blue)]), (16, [(76, dim), (44, amber)]), (16, [(110, green)]),
            (0, [(10, dim)]),
        ]
        return HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 11) {
                ForEach(0..<14, id: \.self) { index in
                    line([52, 40, 62, 34, 48][index % 5], .white.opacity(index == 3 ? 0.55 : 0.16))
                        .padding(.leading, index % 4 == 0 ? 0 : 9)
                }
            }
            .padding(12)
            .frame(width: 96, alignment: .leading)
            .frame(maxHeight: .infinity, alignment: .top)
            .background(Color.black.opacity(0.22))
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(rows.enumerated()), id: \.offset) { number, row in
                    HStack(spacing: 6) {
                        Text("\(number + 1)")
                            .font(.system(size: 8, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.22))
                            .frame(width: 16, alignment: .trailing)
                        Color.clear.frame(width: row.0, height: 1)
                        ForEach(Array(row.1.enumerated()), id: \.offset) { _, token in
                            line(token.0, token.1.opacity(0.9))
                        }
                    }
                    .frame(height: 8)
                }
            }
            .padding(12)
            .fixedSize()
        }
        .frame(height: 520, alignment: .top)
        .fixedSize(horizontal: true, vertical: false)
    }

    // MARK: Safari

    private var browser: some View {
        VStack(alignment: .leading, spacing: 14) {
            Capsule().fill(Color(hex: 0xECEDF1)).frame(height: 22)
                .overlay {
                    Text(Branding.site).font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(Color(hex: 0x17171C, 0.55))
                }
            ZStack(alignment: .bottomLeading) {
                LinearGradient(
                    colors: [Color(hex: 0xF4B266), Color(hex: 0xC4607A), Color(hex: 0x3F3D72)],
                    startPoint: .topTrailing, endPoint: .bottomLeading)
                Circle().fill(Color(hex: 0xFFE2AE)).frame(width: 46, height: 46).offset(x: 280, y: -66)
                Ellipse().fill(Color(hex: 0x2B2A55)).frame(width: 420, height: 120).offset(x: -70, y: 72)
                Ellipse().fill(Color(hex: 0x1F1D40)).frame(width: 460, height: 120).offset(x: 190, y: 82)
            }
            .frame(height: 132)
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            Text("A week in the hills").font(.system(size: 17, weight: .bold)).foregroundStyle(Color(hex: 0x17171C))
            VStack(alignment: .leading, spacing: 7) {
                line(420, Color(hex: 0x17171C, 0.17))
                line(386, Color(hex: 0x17171C, 0.17))
                line(240, Color(hex: 0x17171C, 0.17))
            }
            HStack(spacing: 10) {
                ForEach([0x8FB8A8, 0xE3A27F, 0x93A4CF] as [UInt32], id: \.self) { tone in
                    RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color(hex: tone))
                        .frame(width: 132, height: 78)
                }
            }
        }
        .padding(12)
        .frame(width: 452, alignment: .leading)
    }

    // MARK: Messages

    private var chat: some View {
        let mine = Color(hex: 0x3478F6)
        let theirs = Color.white.opacity(0.12)
        let bubbles: [(Bool, String)] = [
            (false, "Are we still on for 4?"), (true, "Yes, sending the deck now"), (false, "Perfect"),
            (false, "Can you add the numbers?"), (true, "Already in, slide 6"), (false, "You are the best"),
            (true, "See you soon"),
        ]
        return VStack(spacing: 9) {
            ForEach(Array(bubbles.enumerated()), id: \.offset) { _, bubble in
                HStack(alignment: .bottom, spacing: 6) {
                    if bubble.0 {
                        Spacer(minLength: 0)
                    } else {
                        Circle().fill(Color(hex: 0xC98B5F)).frame(width: 18, height: 18)
                    }
                    Text(bubble.1)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 12).fill(bubble.0 ? mine : theirs))
                    if !bubble.0 { Spacer(minLength: 0) }
                }
            }
        }
        .padding(12)
    }

    // MARK: Notes

    private var notes: some View {
        let ink = Color(hex: 0x3B3524)
        let items: [(Bool, String)] = [
            (true, "Book the train"), (true, "Send the invoice"), (false, "Draft the talk"),
            (false, "Water the plants"), (false, "Call the bank"),
        ]
        return VStack(alignment: .leading, spacing: 12) {
            Text("This week").font(.system(size: 18, weight: .bold)).foregroundStyle(ink)
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(spacing: 8) {
                    Image(systemName: item.0 ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 12))
                        .foregroundStyle(item.0 ? Color(hex: 0xE0A100) : ink.opacity(0.35))
                    Text(item.1)
                        .font(.system(size: 11.5))
                        .foregroundStyle(ink.opacity(item.0 ? 0.4 : 0.9))
                        .strikethrough(item.0, color: ink.opacity(0.4))
                        .lineLimit(1)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                line(230, ink.opacity(0.14))
                line(196, ink.opacity(0.14))
                line(214, ink.opacity(0.14))
                line(120, ink.opacity(0.14))
            }
            .padding(.top, 6)
        }
        .padding(14)
        .fixedSize()
    }

    // MARK: Calendar

    private var calendar: some View {
        let ink = Color(hex: 0x17171C)
        let events: [Int: UInt32] = [
            2: 0x5B8DEF, 4: 0xF0A33C, 9: 0x57B894, 11: 0xE0607E, 15: 0x5B8DEF, 17: 0x9B7BE0, 18: 0xF0A33C,
            23: 0x57B894, 25: 0xE0607E, 30: 0x5B8DEF,
        ]
        return VStack(alignment: .leading, spacing: 8) {
            Text("December").font(.system(size: 15, weight: .bold)).foregroundStyle(Color(hex: 0xE0443E))
            ForEach(0..<5, id: \.self) { week in
                HStack(spacing: 4) {
                    ForEach(0..<7, id: \.self) { day in
                        let number = week * 7 + day + 1
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(number > 31 ? number - 31 : number)")
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(ink.opacity(number > 31 ? 0.25 : 0.7))
                            if let tone = events[number] {
                                RoundedRectangle(cornerRadius: 3).fill(Color(hex: tone)).frame(height: 9)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(3)
                        .frame(width: 34, height: 40, alignment: .topLeading)
                        .background(RoundedRectangle(cornerRadius: 5).fill(ink.opacity(0.035)))
                    }
                }
            }
        }
        .padding(12)
        .fixedSize()
    }

    // MARK: Music

    private var music: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 24) {
                cover
                VStack(alignment: .leading, spacing: 12) {
                    track
                    player
                }
            }
            .padding(20)
            VStack(alignment: .leading, spacing: 12) {
                cover
                track
                player
            }
            .padding(14)
            .fixedSize()
        }
    }

    private var cover: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: 0xF0795A), Color(hex: 0x8E3E78)], startPoint: .topLeading,
                endPoint: .bottomTrailing)
            Circle().strokeBorder(.white.opacity(0.5), lineWidth: 1.2).frame(width: 74, height: 74)
            Circle().strokeBorder(.white.opacity(0.3), lineWidth: 1.2).frame(width: 46, height: 46)
            Circle().fill(.white.opacity(0.85)).frame(width: 12, height: 12)
        }
        .frame(width: 120, height: 120)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var track: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Slow Evenings").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(.white)
            Text("Nour Field").font(.system(size: 10.5)).foregroundStyle(.white.opacity(0.55))
        }
    }

    private var player: some View {
        VStack(spacing: 12) {
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.16)).frame(width: 150, height: 4)
                Capsule().fill(.white.opacity(0.85)).frame(width: 62, height: 4)
            }
            HStack(spacing: 22) {
                Image(systemName: "backward.fill")
                Image(systemName: "pause.fill").font(.system(size: 18))
                Image(systemName: "forward.fill")
            }
            .font(.system(size: 12))
            .foregroundStyle(.white)
            .frame(width: 150)
        }
    }
}
