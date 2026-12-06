import SwiftUI

/// Shared so a dragged reminder's preview can match the color it'll render in on the grid.
extension TimeBlock.Mode {
    var color: Color {
        switch self {
        case .blocking: return .red
        case .allowed: return .green
        }
    }
}
