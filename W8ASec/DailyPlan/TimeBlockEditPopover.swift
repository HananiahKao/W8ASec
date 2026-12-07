import SwiftUI

/// Live-editing popover shown when a block in `TimeGridView` is tapped, or right after the `+`
/// button creates a new one. Every field is bound directly to a *local* copy of the block that
/// `TimeGridView` owns for the duration of the popover session — see the comment on
/// `TimeGridView.closeEditSession()` for why edits aren't written to the draft (and thus to
/// undo) keystroke by keystroke. Per Apple HIG there's no Save/Discard split and no confirmation
/// on Delete: edits apply live, and Delete is a plain, visually separated destructive action.
/// "Done" exists only because clicking away to dismiss didn't feel like confident confirmation in
/// practice — it closes the popover and nothing else; clicking away still does exactly the same
/// thing.
struct TimeBlockEditPopover: View {
    @Binding var block: TimeBlock
    let onDelete: () -> Void
    let onDone: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Title", text: $block.title)
            DatePicker("Start", selection: $block.startTime, displayedComponents: [.hourAndMinute])
            DatePicker("End", selection: $block.endTime, displayedComponents: [.hourAndMinute])
            Picker("Mode", selection: $block.mode) {
                Text("Blocking").tag(TimeBlock.Mode.blocking)
                Text("Allowed").tag(TimeBlock.Mode.allowed)
            }
            .pickerStyle(.segmented)
            Divider()
            HStack {
                Button("Delete", role: .destructive, action: onDelete)
                Spacer()
                Button("Done", action: onDone)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(minWidth: 280)
    }
}
