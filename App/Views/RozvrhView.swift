import SwiftUI

/// Rozvrh hodin: mřížka Po až Pá × hodiny, pod ní věta o nejbližší hodině.
struct RozvrhView: View {
    @Environment(Denik.self) private var denik

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { kontext in
            let ted = kontext.date.addingTimeInterval(Cas.posun)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    mrizka(ted: ted)
                    Text(denik.logika.vetaONejblizsiHodine(ted: ted))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("rozvrh.veta")
                }
                .padding(16)
            }
        }
        .background(Styl.pozadi)
        .navigationTitle("Rozvrh")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink("Upravit") {
                    RozvrhEditorView()
                }
                .accessibilityIdentifier("rozvrh.upravit")
            }
        }
    }

    private func mrizka(ted: Date) -> some View {
        let rozvrh = denik.rozvrh
        let aktualni = denik.logika.probihajici(ted: ted)
        return Grid(horizontalSpacing: 6, verticalSpacing: 6) {
            GridRow {
                Color.clear
                    .frame(width: 1, height: 1)
                    .accessibilityHidden(true)
                ForEach(Den.allCases) { den in
                    Text(den.zkratka)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                }
            }
            ForEach(rozvrh.hodiny) { hodina in
                GridRow {
                    VStack(spacing: 2) {
                        Text("\(hodina.cislo)")
                            .font(.subheadline.weight(.semibold))
                        Text(hodina.zacatekText)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .frame(minWidth: 40)
                    .accessibilityHidden(true)
                    ForEach(Den.allCases) { den in
                        bunka(
                            predmet: rozvrh.predmet(rozvrh.predmetId(den: den, hodina: hodina.cislo)),
                            den: den,
                            lekce: rozvrh.lekce(den: den, hodina: hodina.cislo),
                            probiha: aktualni?.den == den && aktualni?.hodina == hodina.cislo
                        )
                    }
                }
            }
        }
    }

    private func bunka(predmet: Predmet?, den: Den, lekce: Lekce?, probiha: Bool) -> some View {
        let cislo = lekce?.cislo ?? 0
        let cas = lekce?.rozsahText ?? ""
        return VStack(spacing: 1) {
            Text(predmet?.zkratka ?? "")
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if lekce?.vlastniCas == true, let lekce {
                Text(CasText.zobraz(lekce.zacatek))
                    .font(.caption2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        }
        .padding(.horizontal, 2)
        .frame(maxWidth: .infinity, minHeight: 44)
        .foregroundStyle(probiha ? Styl.pozadi : Color.primary)
        .background(RoundedRectangle(cornerRadius: 8).fill(probiha ? Color.primary : Color.clear))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(predmet == nil ? Styl.linka : Color.primary, lineWidth: 1)
        )
        .accessibilityElement()
        .accessibilityLabel("\(den.nazev), \(cislo). hodina, \(cas), \(predmet?.nazev ?? "volno")")
        .accessibilityAddTraits(probiha ? .isSelected : [])
    }
}
