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
    func contentMarginsCompat(_ edges: Edge = .all, _ length: CGFloat?, for placement: ContentMarginPlacement = .automatic) -> some View {
        if #available(iOS 17.0, *) {
            contentMargins(edges, length, for: placement)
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
