import ApplicationServices
import ArightCore

enum Glide {
    /// The frames of a short move that eases out, the last one being the target.
    static func frames(from: CGRect, to: CGRect, steps: Int) -> [CGRect] {
        guard from != to, steps > 1 else { return [to] }
        return (1...steps).map { step in
            guard step < steps else { return to }
            let t = 1 - pow(1 - CGFloat(step) / CGFloat(steps), 3)
            let mix = { (a: CGFloat, b: CGFloat) in a + (b - a) * t }
            return CGRect(
                x: mix(from.minX, to.minX), y: mix(from.minY, to.minY), width: mix(from.width, to.width),
                height: mix(from.height, to.height))
        }
    }
}

/// Moves one app's windows. Blocking; each app runs on its own thread so they all move together.
enum Applier {
    private static let steps = 8
    private static let duration = 0.12
    /// An app slower than this per step would stutter, so it is placed at once instead.
    private static let slowStep = 0.03

    struct Job: Sendable {
        let window: WindowID
        let handle: WindowHandle
        let target: CGRect
    }

    /// Where each window ended up. A window that is gone, or whose app does not answer, is left out.
    static func run(_ jobs: [Job], animated: Bool, began: Date) -> [WindowID: CGRect] {
        let moving = jobs.filter { WindowReader.frame(of: $0.handle.element) != nil }
        if animated {
            let paths = moving.map { job in
                Glide.frames(
                    from: WindowReader.frame(of: job.handle.element) ?? job.target, to: job.target, steps: steps)
            }
            for step in 0..<(steps - 1) {
                let stepBegan = Date()
                for (job, path) in zip(moving, paths) where step < path.count - 1 {
                    setPosition(path[step].origin, job.handle.element)
                    setSize(path[step].size, job.handle.element)
                }
                if Date().timeIntervalSince(stepBegan) > slowStep { break }
                // Steps follow a clock shared by every app, so windows stay in time with each other.
                let wait = began.addingTimeInterval(duration * Double(step + 1) / Double(steps)).timeIntervalSinceNow
                if wait > 0 { Thread.sleep(forTimeInterval: wait) }
            }
        }
        var result: [WindowID: CGRect] = [:]
        for job in moving {
            // Size, position, size: some apps clamp one against the other.
            setSize(job.target.size, job.handle.element)
            setPosition(job.target.origin, job.handle.element)
            setSize(job.target.size, job.handle.element)
            result[job.window] = WindowReader.frame(of: job.handle.element)
        }
        return result
    }

    private static func setPosition(_ origin: CGPoint, _ window: AXUIElement) {
        var value = origin
        guard let boxed = AXValueCreate(.cgPoint, &value) else { return }
        AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, boxed)
    }

    private static func setSize(_ size: CGSize, _ window: AXUIElement) {
        var value = size
        guard let boxed = AXValueCreate(.cgSize, &value) else { return }
        AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, boxed)
    }
}
