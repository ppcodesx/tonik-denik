import SwiftUI

/// Kostra aplikace (Milník 0): prázdný deník.
struct RootView: View {
    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Image(systemName: "book.closed")
                    .font(.system(size: 44, weight: .thin))
                    .accessibilityHidden(true)
                Text("Zatím tu nejsou žádné úkoly")
                    .font(.headline)
                    .accessibilityIdentifier("denik.prazdny")
                Text("Kostra aplikace. Úkoly přibydou v dalším milníku.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(.systemBackground))
            .navigationTitle("Deník")
        }
        .tint(.primary)
    }
}

#Preview {
    RootView()
}
