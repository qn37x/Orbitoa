import SwiftUI

/// Automatically fades out a transient banner or toast card after a configurable delay.
public struct OrbitoaAutoDismissModifier<ID: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let id: ID
    private let duration: Duration
    private let onDismiss: () -> Void

    public init(
        id: ID,
        duration: Duration = .seconds(3.5),
        onDismiss: @escaping () -> Void
    ) {
        self.id = id
        self.duration = duration
        self.onDismiss = onDismiss
    }

    public func body(content: Content) -> some View {
        content
            .transition(.opacity)
            .task(id: id) {
                try? await Task.sleep(for: duration)
                guard !Task.isCancelled else { return }
                if reduceMotion {
                    onDismiss()
                } else {
                    withAnimation(.easeOut(duration: 0.35)) {
                        onDismiss()
                    }
                }
            }
    }
}

public extension View {
    /// Fades out and dismisses a notification or status card after `duration` seconds.
    func orbitoaAutoDismiss<ID: Equatable>(
        id: ID,
        after duration: Duration = .seconds(3.5),
        onDismiss: @escaping () -> Void
    ) -> some View {
        modifier(OrbitoaAutoDismissModifier(id: id, duration: duration, onDismiss: onDismiss))
    }
}
