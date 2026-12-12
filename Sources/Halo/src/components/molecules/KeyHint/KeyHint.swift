import SwiftUI

/// A key cap followed by what the key does, for footer hint rows.
struct KeyHint: View {
    let key: String
    let action: String
    var body: some View {
        HStack(spacing: 4) {
            KeyCap(key: key)
            Text(action).font(.system(size: 10)).foregroundStyle(.secondary)
        }
    }
}
