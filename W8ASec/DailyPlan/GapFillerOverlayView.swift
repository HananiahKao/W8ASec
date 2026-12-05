import SwiftUI

/// Shown while the scheduler reports `.gap` (no block covers the current time, but the day is
/// committed). Offers two quick ways out: mark the gap as free time, or add a real block.
struct GapFillerOverlayView: View {
    let onMarkFreeTime: () -> Void
    let onAddBlock: (TimeBlock) -> Void

    @State private var showingAddSheet = false

    var body: some View {
        VStack(spacing: 28) {
            Text("Nothing planned right now")
                .font(.system(size: 32, weight: .semibold))
                .foregroundStyle(.white)

            HStack(spacing: 16) {
                Button("Mark as Free Time", action: onMarkFreeTime)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)

                Button("Add a block") {
                    showingAddSheet = true
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
        .sheet(isPresented: $showingAddSheet) {
            GapFillerAddBlockSheet(
                onSave: { block in
                    onAddBlock(block)
                    showingAddSheet = false
                },
                onCancel: {
                    showingAddSheet = false
                }
            )
        }
    }
}

/// Small sheet for entering a title/start/end/mode and creating a `TimeBlock` from scratch.
private struct GapFillerAddBlockSheet: View {
    let onSave: (TimeBlock) -> Void
    let onCancel: () -> Void

    @State private var title: String = ""
    @State private var startTime: Date = Date()
    @State private var endTime: Date = Date().addingTimeInterval(3600)
    @State private var mode: TimeBlock.Mode = .blocking

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Add a block")
                .font(.headline)

            Form {
                TextField("Title", text: $title)
                DatePicker("Start", selection: $startTime)
                DatePicker("End", selection: $endTime)
                Picker("Mode", selection: $mode) {
                    Text("Blocking").tag(TimeBlock.Mode.blocking)
                    Text("Allowed").tag(TimeBlock.Mode.allowed)
                    Text("Free Time").tag(TimeBlock.Mode.freeTime)
                }
            }

            HStack {
                Spacer()
                Button("Cancel", action: onCancel)
                Button("Save") {
                    onSave(
                        TimeBlock(
                            id: UUID(),
                            title: title.isEmpty ? "Untitled" : title,
                            startTime: startTime,
                            endTime: endTime,
                            mode: mode,
                            sourceItemIdentifier: nil,
                            sourceKind: .none,
                            sourceCalendarIdentifier: nil
                        )
                    )
                }
                .keyboardShortcut(.defaultAction)
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || endTime <= startTime)
            }
        }
        .padding(20)
        .frame(width: 360)
    }
}
