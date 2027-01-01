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
