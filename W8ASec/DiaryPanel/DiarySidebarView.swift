import SwiftUI

struct DiarySidebarView: View {
    @State private var pastEntries: [DiaryEntry] = []
    let navigationState: DiaryNavigationState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Today section
            VStack(alignment: .leading, spacing: 8) {
                Text("Today")
                    .font(.caption)
                    .foregroundColor(.gray)

                Button(action: { navigationState.selectToday() }) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(dateFormatted(Date()))
                                .font(.body)
                                .fontWeight(.medium)
                            Text("Current entry")
                                .font(.caption)
                                .foregroundColor(.gray)
                        }
                        Spacer()

                        if case .today = navigationState.currentMode {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.blue)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(8)
                .background(
                    isTodaySelected()
                        ? Color.blue.opacity(0.1)
                        : Color.clear
                )
                .cornerRadius(6)
            }

            Divider()

            // History section
            VStack(alignment: .leading, spacing: 8) {
                Text("History")
                    .font(.caption)
                    .foregroundColor(.gray)

                if pastEntries.isEmpty {
                    Text("No past entries")
                        .font(.caption)
                        .foregroundColor(.gray)
                        .padding(.vertical, 8)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(pastEntries, id: \.date) { entry in
                                entryButton(for: entry)
                            }
                        }
                    }
                }
            }

            Spacer()
        }
        .padding(12)
        .frame(width: 280)
        .onAppear {
            loadPastEntries()
        }
    }

    private func entryButton(for entry: DiaryEntry) -> some View {
        Button(action: { navigationState.selectPastEntry(entry) }) {
            VStack(alignment: .leading, spacing: 4) {
                Text(dateFormatted(entry.date))
                    .font(.caption)
                    .fontWeight(.medium)

                Text(entry.text.prefix(50) + (entry.text.count > 50 ? "..." : ""))
                    .font(.caption2)
                    .foregroundColor(.gray)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(8)
        .background(
            isEntrySelected(entry)
                ? Color.blue.opacity(0.1)
                : Color.clear
        )
        .cornerRadius(6)
    }

    private func isEntrySelected(_ entry: DiaryEntry) -> Bool {
        if case let .pastEntry(selectedEntry) = navigationState.currentMode {
            return Calendar.current.isDate(selectedEntry.date, inSameDayAs: entry.date)
        }
        return false
    }

    private func loadPastEntries() {
        pastEntries = DiaryStore.shared.entriesBefore(date: Date())
    }

    private func isTodaySelected() -> Bool {
        if case .today = navigationState.currentMode {
            return true
        }
        return false
    }

    private func dateFormatted(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: date)
    }
}

#Preview {
    @Previewable @State var navState = DiaryNavigationState()
    DiarySidebarView(navigationState: navState)
}
