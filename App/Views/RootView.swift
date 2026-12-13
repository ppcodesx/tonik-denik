import SwiftUI

enum Cil: Hashable {
    case rozvrh
    case nastaveni
}

enum EditorCil: Identifiable {
    case novy
    case uprava(Ukol)

    var id: String {
        switch self {
        case .novy: return "novy"
        case .uprava(let ukol): return ukol.id.uuidString
        }
    }
}

/// Úvodní obrazovka: seznam úkolů.
struct RootView: View {
    @Environment(Denik.self) private var denik
    @Environment(\.scenePhase) private var scenePhase
    @State private var editor: EditorCil?
    @AppStorage("uvod.zobrazen") private var uvodZobrazen = false
    @State private var uvod = false

    var body: some View {
        NavigationStack {
            obsah
                .background(Styl.pozadi)
                .navigationTitle("Úkolníček")
                .toolbar {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        NavigationLink(value: Cil.rozvrh) {
                            Image(systemName: "calendar")
                        }
                        .accessibilityLabel("Rozvrh")
                        .accessibilityIdentifier("denik.rozvrh")

                        NavigationLink(value: Cil.nastaveni) {
                            Image(systemName: "gearshape")
                        }
                        .accessibilityLabel("Nastavení")
                        .accessibilityIdentifier("denik.nastaveni")
                    }
                }
                .navigationDestination(for: Cil.self) { cil in
                    switch cil {
                    case .rozvrh: RozvrhView()
                    case .nastaveni: NastaveniView()
                    }
                }
                .safeAreaInset(edge: .bottom) {
                    HStack {
                        Spacer()
                        novyUkolTlacitko
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
                }
        }
        .tint(.primary)
        .onChange(of: scenePhase) { _, faze in
            if faze == .active { denik.obnov() }
        }
        .task {
            // Dokud je aplikace otevřená, každých 30 sekund načíst změny z jiných zařízení.
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30))
                if scenePhase == .active { denik.obnov() }
            }
        }
        .onAppear {
            let argumenty = ProcessInfo.processInfo.arguments
            let testy = argumenty.contains("-uitest")
            if (!uvodZobrazen && !testy && denik.nazevSlozky == nil) || argumenty.contains("-uitest-uvod") {
                uvod = true
            }
        }
        .sheet(isPresented: $uvod, onDismiss: { uvodZobrazen = true }) {
            UvodSlozkaView()
                .environment(denik)
        }
        .fullScreenCover(item: $editor) { cil in
            Group {
                switch cil {
                case .novy: UkolEditorView(ukol: nil)
                case .uprava(let ukol): UkolEditorView(ukol: ukol)
                }
            }
            .environment(denik)
        }
        .alert(
            "Něco se nepovedlo",
            isPresented: Binding(get: { denik.chyba != nil }, set: { if !$0 { denik.chyba = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(denik.chyba ?? "")
        }
    }

    @ViewBuilder
    private var obsah: some View {
        VStack(spacing: 0) {
            if let problem = denik.chybaSlozky {
                NavigationLink(value: Cil.nastaveni) {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "exclamationmark.triangle")
                            .accessibilityHidden(true)
                        Text(problem + " Úkoly se zatím ukládají jen do tohoto zařízení.")
                            .font(.footnote)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .padding(12)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.primary, lineWidth: 1))
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                }
                .buttonStyle(.plain)
            }
            seznam
        }
    }

    @ViewBuilder
    private var seznam: some View {
        let ukoly = denik.viditelne
        if ukoly.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: "checklist")
                    .font(.system(size: 44, weight: .thin))
                    .accessibilityHidden(true)
                Text("Zatím tu nejsou žádné úkoly")
                    .font(.headline)
                    .accessibilityIdentifier("denik.prazdny")
                Text("Nový úkol přidáte tlačítkem dole.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            TimelineView(.periodic(from: .now, by: 60)) { kontext in
                List {
                    ForEach(ukoly) { ukol in
                        UkolKarta(
                            ukol: ukol,
                            predmet: denik.predmet(ukol.predmetId),
                            ted: kontext.date.addingTimeInterval(Cas.posun),
                            prepni: { withAnimation { denik.prepniSplneno(ukol) } },
                            otevri: { editor = .uprava(ukol) }
                        )
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                withAnimation { denik.smaz(ukol) }
                            } label: {
                                Label("Smazat", systemImage: "trash")
                            }
                            .tint(.gray)
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
    }

    private var novyUkolTlacitko: some View {
        Button {
            editor = .novy
        } label: {
            Label("Nový úkol", systemImage: "plus")
                .font(.headline)
                .padding(.horizontal, 20)
                .frame(minHeight: 50)
                .foregroundStyle(Styl.pozadi)
                .background(Capsule().fill(Color.primary))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("denik.novy")
    }
}

#Preview {
    RootView()
        .environment(Denik.podleProstredi())
}
