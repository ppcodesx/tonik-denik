import SwiftUI

/// Rozvrh hodin. Mřížka a editor přibudou v Milníku 2.
struct RozvrhView: View {
    var body: some View {
        ContentUnavailableView(
            "Rozvrh zatím není",
            systemImage: "calendar",
            description: Text("Rozvrh půjde zadat a importovat v další verzi aplikace.")
        )
        .background(Styl.pozadi)
        .navigationTitle("Rozvrh")
        .navigationBarTitleDisplayMode(.inline)
    }
}
