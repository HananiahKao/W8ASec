import SwiftUI

/// Pane A of the daily planner: a 24-hour grid for today. Calendar-event blocks and any
/// previously placed manual blocks render as rectangles positioned via `TimeGridMath.yFraction`
/// (they get there because `DailyPlannerView` already synced them into `draft` — this view
/// doesn't fetch events itself). Dropping a reminder from Pane B onto an hour row creates a new
/// block via `TimeBlockFactory`. Tapping any block opens an edit sheet; a `+` button adds a
/// manual Free Time block through the same sheet.
struct TimeGridView: View {
    @ObservedObject var draft: DailyPlanDraft
    let defaultModeStore: CalendarDefaultModeStore

    @Environment(\.undoManager) private var undoManager

    private static let hourHeight: CGFloat = 56
    private static let hours = Array(0..<24)

    @State private var editingBlock: TimeBlock?

    private var dayStart: Date {
        draft.plan.date
    }

    private var contentHeight: CGFloat {
        CGFloat(Self.hours.count) * Self.hourHeight
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Today")
                    .font(.headline)
                Spacer()
                Button {
                    editingBlock = TimeBlock(
                        id: UUID(),
                        title: "Free Time",
                        startTime: Date(),
                        endTime: Date().addingTimeInterval(3600),
                        mode: .allowed,
                        sourceItemIdentifier: nil,
                        sourceKind: .none,
                        sourceCalendarIdentifier: nil
                    )
                } label: {
                    Image(systemName: "plus")
                }
                .help("Add a manual Free Time block")
            }
            .padding(.horizontal)
            .padding(.top)

            ScrollView {
                ZStack(alignment: .topLeading) {
                    // The drop target lives on this background layer only, not on the ZStack
                    // that also contains the block buttons below — a dropDestination attached to
                    // a container that also holds interactive children can capture click/drag
                    // gesture recognition for everything inside it on macOS, which is why both
                    // tapping a block to edit it and dragging a reminder onto the grid stopped
                    // working. Scoping it to this background-only view fixes both.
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
                        }
                    }
                    // `maxWidth: .infinity` matters here: without it this VStack sizes to its
                    // intrinsic content (the hour-label column), so the drop target below only
                    // covered that narrow gutter on the left — dropping anywhere over the block
                    // area to the right (where blocks actually render) silently missed.
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: contentHeight)
                    .contentShape(Rectangle())
                    .dropDestination(for: ScheduleItemTransfer.self) { items, location in
                        guard let transfer = items.first, let item = transfer.scheduleItem else { return false }
                        let fraction = max(0, min(1, location.y / contentHeight))
                        let block = TimeBlockFactory.makeBlock(
                            from: item,
                            droppedAtYFraction: fraction,
                            dayStart: dayStart,
                            defaultModeStore: defaultModeStore
                        )
                        draft.addBlock(block, undoManager: undoManager)
                        return true
                    }

                    ForEach(draft.plan.blocks) { block in
                        blockRectangle(for: block)
                    }
                }
                .frame(height: contentHeight)
            }
        }
        .sheet(item: $editingBlock) { block in
            TimeBlockEditSheet(
                block: block,
                isNew: !draft.plan.blocks.contains(where: { $0.id == block.id }),
                onSave: { saved in
                    if draft.plan.blocks.contains(where: { $0.id == saved.id }) {
                        draft.updateBlock(saved, undoManager: undoManager)
                    } else {
                        draft.addBlock(saved, undoManager: undoManager)
                    }
                    editingBlock = nil
                },
                onDelete: {
                    draft.removeBlock(id: block.id, undoManager: undoManager)
                    editingBlock = nil
                }
            )
        }
    }

    private func blockRectangle(for block: TimeBlock) -> some View {
        let startFraction = max(0, min(1, TimeGridMath.yFraction(for: block.startTime, dayStart: dayStart)))
        let endFraction = max(0, min(1, TimeGridMath.yFraction(for: block.endTime, dayStart: dayStart)))
        let top = startFraction * contentHeight
        let height = max(4, (endFraction - startFraction) * contentHeight)

        return Button {
            editingBlock = block
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(block.title)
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
        .background(block.mode.color.opacity(0.3))
        .overlay(RoundedRectangle(cornerRadius: 4).stroke(block.mode.color, lineWidth: 1))
        .padding(.leading, 56)
        .padding(.trailing, 8)
        .offset(y: top)
    }

    private func hourLabel(_ hour: Int) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "ha"
        let date = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: dayStart) ?? dayStart
        return formatter.string(from: date)
    }
}

/// Edit sheet shared by tapping an existing block and by the `+` manual-block button.
private struct TimeBlockEditSheet: View {
    @State private var block: TimeBlock
    let isNew: Bool
    let onSave: (TimeBlock) -> Void
    let onDelete: () -> Void

    init(block: TimeBlock, isNew: Bool, onSave: @escaping (TimeBlock) -> Void, onDelete: @escaping () -> Void) {
        _block = State(initialValue: block)
        self.isNew = isNew
        self.onSave = onSave
        self.onDelete = onDelete
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(isNew ? "New Block" : "Edit Block")
                .font(.headline)

            TextField("Title", text: $block.title)

            DatePicker("Start", selection: $block.startTime, displayedComponents: [.hourAndMinute])
            DatePicker("End", selection: $block.endTime, displayedComponents: [.hourAndMinute])

            Picker("Mode", selection: $block.mode) {
                Text("Blocking").tag(TimeBlock.Mode.blocking)
                Text("Allowed").tag(TimeBlock.Mode.allowed)
            }
            .pickerStyle(.segmented)

            HStack {
                if !isNew {
                    Button("Delete", role: .destructive, action: onDelete)
                }
                Spacer()
                Button("Save") { onSave(block) }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(minWidth: 320)
    }
}
