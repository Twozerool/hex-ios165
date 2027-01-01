import SwiftUI
import UIKit

// MARK: - iOS 16.5 backports for APIs the app uses from iOS 17

extension View {
    /// iOS 16-compatible onChange with the iOS 17 closure shape and `initial:` support.
    @ViewBuilder
    func onChangeCompat<V: Equatable>(
        of value: V,
        initial: Bool = false,
        _ action: @escaping (_ newValue: V) -> Void
    ) -> some View {
        if initial {
            onAppear { action(value) }
                .modifier(OnChangeCompatModifier(value: value, action: action))
        } else {
            modifier(OnChangeCompatModifier(value: value, action: action))
        }
    }

    /// No-op below iOS 17 (the anchor only affects initial scroll position).
    @ViewBuilder
    func defaultScrollAnchorCompat(_ anchor: UnitPoint?) -> some View {
        if #available(iOS 17.0, *) {
            defaultScrollAnchor(anchor)
        } else {
            self
        }
    }

    /// No-op below iOS 17 (content margins are a refinement, not a requirement).
    @ViewBuilder
    func contentMarginsCompat(_ edges: Edge.Set, _ length: CGFloat?) -> some View {
        if #available(iOS 17.0, *) {
            contentMargins(edges, length, for: .scrollContent)
        } else {
            self
        }
    }
}

private struct OnChangeCompatModifier<V: Equatable>: ViewModifier {
    let value: V
    let action: (V) -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: value) { newValue in
                action(newValue)
            }
    }
}

// MARK: - Haptics (replaces UIsensoryFeedback)

@MainActor
enum Haptics {
    static func light() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func medium() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    static func rigid(_ intensity: Double = 1.0) {
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: CGFloat(intensity))
    }

    static func selection() {
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }

    static func error() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }
}


// MARK: - UIKit spring animations (iOS 17 overloads back-ported)

@MainActor
enum HexAnimate {
    /// iOS 16 fallback for `UIView.animate(springDuration:bounce:)` (bounce 0 → a
    /// critically damped spring, so `usingSpringWithDamping: 1` matches it).
    static func spring(
        duration: TimeInterval,
        delay: TimeInterval = 0,
        options: UIView.AnimationOptions = [.beginFromCurrentState, .allowUserInteraction],
        animations: @escaping () -> Void,
        completion: ((Bool) -> Void)? = nil
    ) {
        if #available(iOS 17.0, *) {
            UIView.animate(springDuration: duration, bounce: 0, initialSpringVelocity: 0,
                           delay: delay, options: options, animations: animations, completion: completion)
        } else {
            UIView.animate(withDuration: duration, delay: delay,
                           usingSpringWithDamping: 1.0, initialSpringVelocity: 0,
                           options: options, animations: animations, completion: completion)
        }
    }
}

enum HexLayerMotion {
    /// iOS 16 fallback for `CASpringAnimation(perceptualDuration:bounce:)`: a critically
    /// damped mass-spring that settles in about the perceptual duration.
    static func spring(perceptualDuration: TimeInterval, bounce: Double) -> CASpringAnimation {
        if #available(iOS 17.0, *) {
            return CASpringAnimation(perceptualDuration: perceptualDuration, bounce: bounce)
        }
        let spring = CASpringAnimation()
        let settle = max(0.01, perceptualDuration)
        let omega = 2.0 / settle
        spring.stiffness = omega * omega
        spring.damping = 2.0 * omega
        spring.mass = 1.0
        spring.duration = settle
        return spring
    }
}


// MARK: - Spring math (backport of SwiftUI's iOS 17 `Spring`)

/// A stand-in for SwiftUI's `Spring(duration:bounce:)` with just what the keyboard needs:
/// displacement, velocity and settling time of the spring. `bounce` is always 0 here, so
/// this is the critically damped solution: u(t) = e^-ωt (d0 + (v0 + ω d0) t).
struct HexSpring {
    var duration: TimeInterval
    var bounce: Double

    private var omega: Double { 2.0 * .pi / max(0.01, duration) }

    /// Displacement toward `target` from 0 at time `time`.
    func value(target: Double, initialVelocity: Double, time: TimeInterval) -> Double {
        if #available(iOS 17.0, *) {
            return Spring(duration: duration, bounce: bounce)
                .value(target: target, initialVelocity: initialVelocity, time: time)
        }
        let w = omega
        let d0 = -target
        let t = time
        return target + exp(-w * t) * (d0 + (initialVelocity + w * d0) * t)
    }

    /// Velocity at `time`.
    func velocity(target: Double, initialVelocity: Double, time: TimeInterval) -> Double {
        if #available(iOS 17.0, *) {
            return Spring(duration: duration, bounce: bounce)
                .velocity(target: target, initialVelocity: initialVelocity, time: time)
        }
        let w = omega
        let d0 = -target
        let t = time
        return exp(-w * t) * (initialVelocity - w * (initialVelocity + w * d0) * t)
    }

    /// How long until the spring sits within `epsilon` of `target`.
    func settlingDuration(target: Double, initialVelocity: Double, epsilon: Double) -> TimeInterval {
        if #available(iOS 17.0, *) {
            return Spring(duration: duration, bounce: bounce)
                .settlingDuration(target: target, initialVelocity: initialVelocity, epsilon: epsilon)
        }
        let w = omega
        let d0 = -target
        // |u(t)| = e^-ωt |d0 + (v0 + ω d0) t| ≤ ε. Step 1/240 s; 4× duration is a cap.
        let cap = 4.0 * duration
        var t: TimeInterval = 0.0
        let step: TimeInterval = 1.0 / 240.0
        while t < cap {
            let u = exp(-w * t) * (d0 + (initialVelocity + w * d0) * t)
            if abs(u) <= epsilon, abs(velocity(target: target, initialVelocity: initialVelocity, time: t)) <= epsilon {
                return t
            }
            t += step
        }
        return cap
    }
}


// MARK: - Geometry measurement (backport of iOS 18 `onGeometryChange`)

private struct HexViewWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

private struct HexViewHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

extension View {
    /// Reports the view's width; iOS 18's `onGeometryChange` where available.
    @ViewBuilder
    func reportWidthCompat(_ action: @escaping (CGFloat) -> Void) -> some View {
        if #available(iOS 18.0, *) {
            self.onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { newWidth in
                action(newWidth)
            }
        } else {
            background(GeometryReader { geo in
                Color.clear.preference(key: HexViewWidthKey.self, value: geo.size.width)
            })
            .onPreferenceChange(HexViewWidthKey.self) { action($0) }
        }
    }

    /// Reports the view's height; iOS 18's `onGeometryChange` where available.
    @ViewBuilder
    func reportHeightCompat(_ action: @escaping (CGFloat) -> Void) -> some View {
        if #available(iOS 18.0, *) {
            self.onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { newHeight in
                action(newHeight)
            }
        } else {
            background(GeometryReader { geo in
                Color.clear.preference(key: HexViewHeightKey.self, value: geo.size.height)
            })
            .onPreferenceChange(HexViewHeightKey.self) { action($0) }
        }
    }

    /// A stand-in for iOS 18's `onScrollGeometryChange` on older systems: the closure
    /// never fires there, so scroll-driven refinements stay at their initial value.
    @ViewBuilder
    func onScrollGeometryChangeCompat<Value: Equatable>(
        for type: Value.Type,
        _ transform: @escaping (UIScrollGeometryCompat) -> Value,
        action: @escaping (Value, Value) -> Void
    ) -> some View {
        self
    }
}

/// The bits of iOS 18's `ScrollGeometry` this app reads.
struct UIScrollGeometryCompat {
    var contentOffset: CGPoint
    var contentInsets: EdgeInsets
}
