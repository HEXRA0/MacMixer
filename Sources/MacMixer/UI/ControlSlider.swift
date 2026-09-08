import SwiftUI
import AppKit

/// ViewModifier that enables two-finger trackpad swipe (left/right and up/down)
/// across any container's entire hitbox.
public struct TrackpadScrollModifier: ViewModifier {
    @Binding var value: Float
    var onValueChanged: ((Float) -> Void)?

    @State private var scrollMonitor: Any?

    public init(value: Binding<Float>, onValueChanged: ((Float) -> Void)? = nil) {
        self._value = value
        self.onValueChanged = onValueChanged
    }

    public func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .onHover { hovering in
                if hovering, scrollMonitor == nil {
                    scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
                        let scale: Float = event.hasPreciseScrollingDeltas ? 1 / 140 : 1 / 14
                        let delta: Float = abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY)
                            ? Float(event.scrollingDeltaX)
                            : Float(event.scrollingDeltaY)

                        let newValue = min(max(value + delta * scale, 0.0), 1.0)
                        value = newValue
                        onValueChanged?(newValue)
                        return nil // Consumes event to prevent outer list scroll
                    }
                } else if !hovering {
                    removeScrollMonitor()
                }
            }
            .onDisappear(perform: removeScrollMonitor)
    }

    private func removeScrollMonitor() {
        if let monitor = scrollMonitor {
            NSEvent.removeMonitor(monitor)
            scrollMonitor = nil
        }
    }
}

public extension View {
    func trackpadVolumeScroll(value: Binding<Float>, onValueChanged: ((Float) -> Void)? = nil) -> some View {
        self.modifier(TrackpadScrollModifier(value: value, onValueChanged: onValueChanged))
    }
}

/// Modern Control-Center style slider supporting mouse click and drag.
public struct ControlSlider: View {
    @Binding var value: Float
    var isMuted: Bool = false
    var onValueChanged: ((Float) -> Void)?

    @State private var isDragging: Bool = false

    private let height: CGFloat = 16

    public init(
        value: Binding<Float>,
        isMuted: Bool = false,
        onValueChanged: ((Float) -> Void)? = nil
    ) {
        self._value = value
        self.isMuted = isMuted
        self.onValueChanged = onValueChanged
    }

    public var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let thumbRadius: CGFloat = height / 2
            let usableWidth = max(width - height, 1)
            let currentOffset = CGFloat(value) * usableWidth

            ZStack(alignment: .leading) {
                // Background Track
                Capsule()
                    .fill(Color(nsColor: .quaternarySystemFill))
                    .overlay {
                        Capsule().strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.5)
                    }

                // Active Fill
                Capsule()
                    .fill(isMuted ? Color.secondary.opacity(0.4) : Color.blue)
                    .frame(width: max(height, currentOffset + height))
                    .overlay(alignment: .trailing) {
                        Circle()
                            .fill(Color.white)
                            .frame(width: height - 2, height: height - 2)
                            .padding(.trailing, 1)
                            .shadow(color: .black.opacity(0.2), radius: isDragging ? 3 : 1, y: 0.5)
                    }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        isDragging = true
                        let normalized = Float(min(max((gesture.location.x - thumbRadius) / usableWidth, 0), 1))
                        value = normalized
                        onValueChanged?(normalized)
                    }
                    .onEnded { _ in
                        isDragging = false
                    }
            )
        }
        .frame(height: height)
    }
}
