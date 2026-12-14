import AppKit
import QuartzCore

/// Animates one window at a time by writing interpolated Accessibility
/// frames. Rectangle (MIT) uses a far more elaborate animator; Sparrow keeps
/// the same contract — end on the exact requested frame — with a short,
/// interruptible ease.
@MainActor
final class WindowAnimator {
    static let shared = WindowAnimator()

    private var task: Task<Void, Never>?
    private var generation = 0

    func move(_ window: AXUIElement, to target: CGRect, animated: Bool, completion: (() -> Void)? = nil) {
        generation += 1
        let currentGeneration = generation
        task?.cancel()

        guard let start = AXWindow.cocoaFrame(of: window) else {
            _ = AXWindow.setFrame(target, of: window)
            completion?()
            return
        }

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let moveOnly = start.size.isApproximately(target.size)
        guard animated, !reduceMotion, start != target else {
            setFinal(window, target, moveOnly: moveOnly, generation: currentGeneration)
            completion?()
            return
        }

        task = Task { @MainActor in
            guard !Task.isCancelled else { return }
            let duration: Double = 0.26
            let steps = 20
            let resizing = !moveOnly

            // Resizing a foreign window while it is moving lets the target app
            // and the window server clamp its origin at the same time, which
            // reads as the window jumping sideways/vertically mid-flight.
            // Glide at a size that fits both the source and destination, then
            // commit the target size once at the end. Component-wise min also
            // covers mixed changes (wider but shorter) without overflowing.
            let glideSize = CGSize(
                width: min(start.width, target.width),
                height: min(start.height, target.height)
            )
            // The Accessibility origin is top-left, but the Cocoa frames used
            // here have their origin at the bottom-left. Interpolating Cocoa
            // minY while the height changes animates the *bottom* edge, so a
            // window that is about to grow travels to the destination's
            // bottom edge and then jumps to its top edge. Anchor the top edge
            // for the glide; growing then extends downward and shrinking pulls
            // the bottom up, both without a vertical correction.
            let startTop = start.maxY
            let targetTop = target.maxY
            let needsStartResize = resizing && (
                abs(glideSize.width - start.width) > 0.5
                || abs(glideSize.height - start.height) > 0.5
            )
            if needsStartResize {
                var resizedAtStart = start
                resizedAtStart.size = glideSize
                resizedAtStart.origin.y = startTop - glideSize.height
                _ = AXWindow.setFrame(resizedAtStart, of: window)
            }

            let begin = CACurrentMediaTime()
            for step in 1...steps {
                if Task.isCancelled { return }
                let scheduled = begin + duration * Double(step) / Double(steps)
                let progress = Self.easeInOut(Double(step) / Double(steps))
                let top = startTop + (targetTop - startTop) * progress
                let frame = CGRect(
                    x: start.minX + (target.minX - start.minX) * progress,
                    y: top - glideSize.height,
                    width: glideSize.width,
                    height: glideSize.height
                )
                if !AXWindow.setFrame(frame, of: window, moveOnly: true) {
                    break
                }
                // Absolute schedule: AX calls can take longer than one frame.
                // Sleeping the remainder keeps the gesture from drifting into
                // a slower, uneven animation.
                let remaining = scheduled - CACurrentMediaTime()
                if remaining > 0 {
                    try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000))
                }
            }
            if Task.isCancelled { return }

            // Shrink has already committed the target size at the source;
            // grow commits it once at the destination. Never write the same
            // size a second time at landing, which is an extra content reflow
            // that can read as a flash.
            let current = AXWindow.cocoaFrame(of: window)
            let sizeIsFinal = current?.size.isApproximately(target.size) ?? false
            setFinal(
                window,
                target,
                moveOnly: moveOnly || sizeIsFinal,
                generation: currentGeneration
            )
            completion?()
        }
    }

    /// Apps sometimes constrain the first write; a second, later write after
    /// layout settles catches those without fighting a newer animation.
    private func setFinal(
        _ window: AXUIElement,
        _ target: CGRect,
        moveOnly: Bool,
        generation expected: Int
    ) {
        _ = AXWindow.setFrame(target, of: window, moveOnly: moveOnly)
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 70_000_000)
            guard let self, self.generation == expected else { return }
            if let current = AXWindow.cocoaFrame(of: window), !current.isApproximately(target) {
                let sizeMismatch = !current.size.isApproximately(target.size)
                _ = AXWindow.setFrame(target, of: window, moveOnly: moveOnly && !sizeMismatch)
            }
        }
    }

    /// Smooth acceleration and deceleration. The old ease-out curve jumped
    /// ~31% of the distance in the very first frame, which read as a jerk
    /// rather than a glide.
    private static func easeInOut(_ t: Double) -> Double {
        let x = min(max(t, 0), 1)
        return x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
    }
}

private extension CGRect {
    func interpolated(to target: CGRect, progress: CGFloat) -> CGRect {
        CGRect(
            x: minX + (target.minX - minX) * progress,
            y: minY + (target.minY - minY) * progress,
            width: width + (target.width - width) * progress,
            height: height + (target.height - height) * progress
        )
    }

    func isApproximately(_ other: CGRect, tolerance: CGFloat = 1.5) -> Bool {
        abs(minX - other.minX) <= tolerance
            && abs(minY - other.minY) <= tolerance
            && abs(width - other.width) <= tolerance
            && abs(height - other.height) <= tolerance
    }
}

private extension CGSize {
    func isApproximately(_ other: CGSize, tolerance: CGFloat = 1.5) -> Bool {
        abs(width - other.width) <= tolerance && abs(height - other.height) <= tolerance
    }
}
