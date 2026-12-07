import SwiftUI

/// Hook that lets a holder outside the SwiftUI tree (an `NSWindowDelegate`) force any pending
/// popover edit session in `TimeGridView` to fold into `draft.plan` before it reads
/// `draft.plan`/`draft.hasChanges` itself. `TimeGridView` keeps `flush` pointed at its own
/// `closeEditSession()` for as long as it's on screen; `DailyPlannerView`'s "Commit Plan" button
/// calls it too, from inside the same SwiftUI tree, so both the button and an AppKit-side
/// window-close check go through the identical flush before they read the draft.
final class PopoverEditFlusher {
    var flush: () -> Void = {}
}

/// Pane A of the daily planner: a 24-hour grid for today. Calendar-event blocks and any
/// previously placed manual blocks render as rectangles positioned via `TimeGridMath.yFraction`
/// (they get there because `DailyPlannerView` already synced them into `draft` — this view
/// doesn't fetch events itself). Reports its own frame into `dragState` so `DailyPlannerView` can
/// tell whether a reminder being gesture-dragged from Pane B ended up over this grid, and at what
/// row — the actual block creation happens there, not here (see `PlannerDragState`'s doc comment
/// for why this isn't SwiftUI's native `.draggable`/`.dropDestination`). Tapping any block opens a
/// live-editing popover (`TimeBlockEditPopover`); a `+` button adds a manual Free Time block and
/// opens the same popover on it immediately.
struct TimeGridView: View {
    @ObservedObject var draft: DailyPlanDraft
    let editFlusher: PopoverEditFlusher
    @ObservedObject var dragState: PlannerDragState

    @Environment(\.undoManager) private var undoManager

    private static let hourHeight: CGFloat = 56
    private static let hours = Array(0..<24)

    @State private var editingBlockID: UUID?
    @State private var editedBlock: TimeBlock?

    private var dayStart: Date {
        draft.plan.date
    }

    private var contentHeight: CGFloat {
        CGFloat(Self.hours.count) * Self.hourHeight
    }

    var body: some View {
        // Reassigned on every body evaluation (cheap — just a closure store) rather than once in
        // `.onAppear`, so it always closes over this render's live `@State`/`@Environment`
        // values rather than whatever they were the first time the view appeared.
        editFlusher.flush = { closeEditSession() }
        return ScrollViewReader { scrollProxy in
            VStack(spacing: 0) {
                HStack {
                    Text("Today")
                        .font(.headline)
                    Spacer()
                    Button {
                        let newBlock = TimeBlock(
                            id: UUID(),
                            title: "Free Time",
                            startTime: Date(),
                            endTime: Date().addingTimeInterval(3600),
                            mode: .allowed,
                            sourceItemIdentifier: nil,
                            sourceKind: .none,
                            sourceCalendarIdentifier: nil
                        )
                        draft.addBlock(newBlock, undoManager: undoManager)
                        startEditing(newBlock)
                        // Without this, a block added somewhere the grid isn't currently
                        // scrolled to (its popover opens anchored to a view that's off-screen)
                        // looked like nothing had happened at all.
                        scrollToHour(of: newBlock.startTime, proxy: scrollProxy, animated: true)
                    } label: {
                        Image(systemName: "plus")
                    }
                    .help("Add a manual Free Time block")
                }
                .padding(.horizontal)
                .padding(.top)

                ScrollView {
                    ZStack(alignment: .topLeading) {
                        // This background-only layer (not the ZStack that also contains the block
                        // buttons below) is what reports `contentFrame` for drag targeting and shows
                        // the hover highlight — attaching either to a container that also holds
                        // interactive children can capture click/drag gesture recognition for
                        // everything inside it on macOS, which is why both tapping a block to edit it
                        // and dragging a reminder onto the grid once stopped working together.
                        VStack(spacing: 0) {
                            ForEach(Self.hours, id: \.self) { hour in
                                HStack {
                                    Text(hourLabel(hour))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .frame(width: 48, alignment: .trailing)
                                    Divider()
                                }
                                .frame(height: Self.hourHeight, alignment: .top)
                                .id(hour)
                            }
                        }
                        // `maxWidth: .infinity` matters here: without it this VStack sizes to its
                        // intrinsic content (the hour-label column), so the drop target below only
                        // covered that narrow gutter on the left — dropping anywhere over the block
                        // area to the right (where blocks actually render) silently missed.
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(height: contentHeight)
                        .contentShape(Rectangle())
                        // Highlights while a reminder is being gesture-dragged over this grid — the
                        // one piece of visual feedback a `DragGesture` doesn't give you for free the
                        // way the system's own drag cursor badge used to (back when native
                        // drag-and-drop still worked at this window's level).
                        .background(
                            (dragState.draggingItem != nil && dragState.isOverGrid)
                                ? Color.accentColor.opacity(0.08) : Color.clear
                        )

                        ForEach(draft.plan.blocks) { block in
                            blockRectangle(for: block)
                        }

                        // `.allowsHitTesting(false)` matters here same as it did for the drop
                        // target and highlight above: this ZStack already lost tap/drag
                        // recognition twice before to a sibling that captured hit-testing for
                        // everything underneath it.
                        currentTimeMarker
                            .allowsHitTesting(false)
                    }
                    .frame(height: contentHeight)
                    // Reports the scrollable content's own frame — always the full day, independent
                    // of scroll position — used only to compute which hour a drop point falls at.
                    .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { newFrame in
                        dragState.contentFrame = newFrame
                    }
                }
                // Reports the ScrollView's visible viewport, separately from the content above:
                // the content is 24 hours tall and extends past the viewport in both directions
                // depending on scroll position, so a reminder released over the header, the
                // calendar-error banner, or the Commit Plan bar below would otherwise also read as
                // "over the grid."
                .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { newFrame in
                    dragState.viewportFrame = newFrame
                }
            }
            // Lands on "now" instead of the top of the day every time the planner opens —
            // matches what the current-time marker shows, instead of making the user scroll to
            // find it themselves on every single open.
            .onAppear {
                scrollToHour(of: Date(), proxy: scrollProxy, animated: false)
            }
        }
    }

    private func scrollToHour(of date: Date, proxy: ScrollViewProxy, animated: Bool) {
        let hour = Calendar.current.component(.hour, from: date)
        if animated {
            withAnimation { proxy.scrollTo(hour, anchor: .center) }
        } else {
            proxy.scrollTo(hour, anchor: .center)
        }
    }

    /// What to render for a stored block: the real block, unless it's the one currently open in
    /// the edit popover, in which case the live local copy (`editedBlock`) takes over so edits
    /// are visible immediately without touching `draft` (and thus without spamming undo).
    private func displayBlock(for block: TimeBlock) -> TimeBlock {
        block.id == editingBlockID ? (editedBlock ?? block) : block
    }

    private func startEditing(_ block: TimeBlock) {
        // If another block's popover is still open (its own dismiss callback hasn't run yet —
        // ordering between a new tap and the old popover's dismiss isn't guaranteed), fold its
        // session into the draft first so its edits aren't clobbered by the state reset below.
        if editingBlockID != nil { closeEditSession() }
        editedBlock = block
        editingBlockID = block.id
    }

    /// Folds the whole editing session's net change into the draft as a single undo step, rather
    /// than one per keystroke. Builds `updated` from `draft.plan` as it stands right now, not a
    /// snapshot taken when the popover opened — otherwise any other draft mutation that happened
    /// while the popover was open (a reminder dropped onto the grid, a calendar sync) would be
    /// silently reverted here, and `setPlanUndoably`'s own `previous` capture needs to reflect
    /// that real pre-close state too so Undo restores the right thing.
    private func closeEditSession() {
        defer { editingBlockID = nil; editedBlock = nil }
        guard let finalEditedBlock = editedBlock else { return }
        var updated = draft.plan
        updated.updateBlock(finalEditedBlock)
        draft.setPlanUndoably(updated, undoManager: undoManager)
    }

    /// A thin red line at the current time, refreshed every minute. The grid always shows today
    /// (`draft.plan.date`, reset to a fresh empty plan at midnight by
    /// `DailyPlanManager.reloadIfNewDay`), so "now" is always somewhere in this view whenever the
    /// current moment falls within a 24-hour day — i.e. always, barring clock weirdness.
    private var currentTimeMarker: some View {
        TimelineView(.everyMinute) { context in
            let fraction = max(0, min(1, TimeGridMath.yFraction(for: context.date, dayStart: dayStart)))
            Rectangle()
                .fill(Color.red)
                .frame(maxWidth: .infinity)
                .frame(height: 2)
                .offset(y: fraction * contentHeight)
        }
    }

    private func blockRectangle(for block: TimeBlock) -> some View {
        let displayed = displayBlock(for: block)
        let startFraction = max(0, min(1, TimeGridMath.yFraction(for: displayed.startTime, dayStart: dayStart)))
        let endFraction = max(0, min(1, TimeGridMath.yFraction(for: displayed.endTime, dayStart: dayStart)))
        let top = startFraction * contentHeight
        let height = max(4, (endFraction - startFraction) * contentHeight)

        return Button {
            startEditing(block)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(displayed.title)
                    .font(.caption)
                    .lineLimit(1)
            }
            .padding(4)
            // `maxHeight: .infinity` + `contentShape` matter here: with `.buttonStyle(.plain)`,
            // the hit target is the label's own rendered size, not the `.frame(height:)` applied
            // below to the button as a whole — without these the colored rectangle looked
            // tappable but only the text glyphs actually responded to clicks.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(height: height)
        .background(displayed.mode.color.opacity(0.3))
        .overlay(RoundedRectangle(cornerRadius: 4).stroke(displayed.mode.color, lineWidth: 1))
        // `.popover` is attached here, before `.padding`/`.offset`: those later modifiers only
        // change where this view is drawn, not its layout frame, so a popover attached after
        // them would anchor to the undisplaced frame (effectively the top of the ZStack) instead
        // of to the block's own rectangle.
        .popover(isPresented: popoverPresented(for: block.id)) {
            if let currentEditedBlock = editedBlock, editingBlockID == block.id {
                TimeBlockEditPopover(
                    block: editedBlockBinding(fallback: currentEditedBlock),
                    onDelete: {
                        draft.removeBlock(id: block.id, undoManager: undoManager)
                        editingBlockID = nil; editedBlock = nil
                    },
                    onDone: { closeEditSession() }
                )
            }
        }
        .padding(.leading, 56)
        .padding(.trailing, 8)
        .offset(y: top)
    }

    private func popoverPresented(for blockID: UUID) -> Binding<Bool> {
        Binding(
            get: { editingBlockID == blockID },
            set: { isPresented in
                if !isPresented && editingBlockID == blockID { closeEditSession() }
            }
        )
    }

    private func editedBlockBinding(fallback: TimeBlock) -> Binding<TimeBlock> {
        Binding(
            get: { editedBlock ?? fallback },
            set: { editedBlock = $0 }
        )
    }

    private func hourLabel(_ hour: Int) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "ha"
        let date = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: dayStart) ?? dayStart
        return formatter.string(from: date)
    }
}
