import Combine
import SwiftUI

/// Shared, gesture-driven drag state for dragging a reminder from `UnplacedReminderListView`
/// onto `TimeGridView`. Deliberately NOT SwiftUI's native `.draggable`/`.dropDestination`
/// (NSItemProvider-based system drag-and-drop): that mechanism silently stops delivering drop
/// events to any window above level 500 (`CGWindowLevelForKey(.draggingWindow)`) — confirmed
/// empirically against an isolated probe window — which includes the full-screen overlay's
/// shielding level. Lowering that level to regain native drag-and-drop would drop the overlay
/// below `.screenSaver` and other system UI, which isn't an acceptable trade-off for a
/// screen-blocking app. A plain `DragGesture` never leaves this process, so it works at any
/// window level, including the overlay's.
///
/// Both `location` and `gridFrame` are tracked in `.global` coordinate space, which updates
/// correctly as `TimeGridView`'s `ScrollView` scrolls (a view's global frame reflects where it's
/// actually drawn right now), so no custom named coordinate space is needed.
@MainActor
final class PlannerDragState: ObservableObject {
    /// Set while a reminder row is being dragged; `nil` otherwise.
    @Published var draggingItem: ScheduleItem?
    @Published var location: CGPoint = .zero
    /// `TimeGridView`'s `ScrollView` viewport — the visible area on screen — kept current via
    /// `.onGeometryChange`. `isOverGrid` is gated on THIS, not `contentFrame`: the scrollable
    /// content is taller than the window (24 hours at a fixed row height), so its frame extends
    /// above and below the visible viewport, and testing against it would treat a release over
    /// the header, the calendar-error banner, or the Commit Plan bar as "over the grid" too.
    var viewportFrame: CGRect = .zero
    /// The scrollable content's own frame — always the full day, regardless of scroll position —
    /// used only to compute which hour a point falls at once it's confirmed to be over the
    /// viewport.
    var contentFrame: CGRect = .zero

    var isOverGrid: Bool {
        viewportFrame.contains(location)
    }

    /// Where in the grid's content (0...1 top-to-bottom, the full day) `location` currently
    /// falls, or `nil` if it isn't over the viewport at all.
    var yFractionInGrid: CGFloat? {
        guard isOverGrid, contentFrame.height > 0 else { return nil }
        return (location.y - contentFrame.minY) / contentFrame.height
    }
}
