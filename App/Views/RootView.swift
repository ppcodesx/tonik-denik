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

/// Co je otevřené v pravém sloupci na iPadu.
enum Detail: Hashable {
    case nic
    case novy
    case uprava(UUID)
    case rozvrh
    case nastaveni
}

/// Úvodní obrazovka: seznam úkolů. Na iPhonu jedna obrazovka po druhé,
/// na iPadu (široké okno) seznam vlevo a úkol, rozvrh nebo nastavení vpravo.
struct RootView: View {
    @Environment(Denik.self) private var denik
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.horizontalSizeClass) private var sirka
    @State private var editor: EditorCil?
    @State private var cesta: [Cil] = []
    @State private var detail: Detail = .nic
    @State private var sloupce: NavigationSplitViewVisibility = .all
    @AppStorage("uvod.zobrazen") private var uvodZobrazen = false
    @State private var uvod = false

    private var siroke: Bool { sirka == .regular }

    var body: some View {
        Group {
            if siroke {
                NavigationSplitView(columnVisibility: $sloupce) {
                    seznamSPanelem
                        .navigationSplitViewColumnWidth(min: 320, ideal: 380, max: 460)
                } detail: {
                    pravySloupec
                }
                .navigationSplitViewStyle(.balanced)
            } else {
                NavigationStack(path: $cesta) {
                    seznamSPanelem
                        .navigationDestination(for: Cil.self) { cil in
                            switch cil {
                            case .rozvrh: RozvrhView()
                            case .nastaveni: NastaveniView()
                            }
                        }
                }
            }
        }
        .tint(.primary)
        .onChange(of: scenePhase) { _, faze in
            if faze == .active { denik.obnov() }
        }
        .onChange(of: siroke) { _, _ in
            // Při změně šířky okna (Split View na iPadu) zavřít rozpracovanou navigaci.
            cesta = []
            detail = .nic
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

    // MARK: - Navigace

    private func otevri(_ cil: Cil) {
        if siroke {
            detail = cil == .rozvrh ? .rozvrh : .nastaveni
        } else {
            cesta = [cil]
        }
    }

    private func otevriNovy() {
        if siroke { detail = .novy } else { editor = .novy }
    }

    private func otevri(_ ukol: Ukol) {
        if siroke { detail = .uprava(ukol.id) } else { editor = .uprava(ukol) }
    }

    private var seznamSPanelem: some View {
        obsah
            .background(Styl.pozadi)
            .navigationTitle("Úkolníček")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        otevri(.rozvrh)
                    } label: {
                        Image(systemName: "calendar")
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .accessibilityLabel("Rozvrh")
                    .accessibilityIdentifier("denik.rozvrh")

                    Button {
                        otevri(.nastaveni)
                    } label: {
                        Image(systemName: "gearshape")
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .accessibilityLabel("Nastavení")
                    .accessibilityIdentifier("denik.nastaveni")
                }
            }
            .safeAreaInset(edge: .bottom) {
                HStack {
                    Spacer()
                    novyUkolTlacitko()
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
    }

    @ViewBuilder
    private var pravySloupec: some View {
        switch detail {
        case .nic:
            prazdnyDetail
        case .novy:
            UkolEditorView(ukol: nil, naZavreni: { detail = .nic })
                .id("novy")
        case .uprava(let id):
            if let ukol = denik.ukoly.first(where: { $0.id == id && $0.smazano == nil }) {
                UkolEditorView(ukol: ukol, naZavreni: { detail = .nic })
                    .id(id)
            } else {
                prazdnyDetail
            }
        case .rozvrh:
            NavigationStack { RozvrhView() }
        case .nastaveni:
            NavigationStack { NastaveniView() }
        }
    }

    private var prazdnyDetail: some View {
        VStack(spacing: 12) {
            Image(systemName: "square.and.pencil")
                .font(.system(size: 44, weight: .thin))
                .accessibilityHidden(true)
            Text("Vyberte úkol vlevo, nebo napište nový.")
                .font(.headline)
                .multilineTextAlignment(.center)
            novyUkolTlacitko(id: "detail.novy")
                .padding(.top, 8)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Styl.pozadi)
    }

    @ViewBuilder
    private var obsah: some View {
        VStack(spacing: 0) {
            if let problem = denik.chybaSlozky {
                Button {
                    otevri(.nastaveni)
                } label: {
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
                            otevri: { otevri(ukol) },
                            vybrany: siroke && detail == .uprava(ukol.id)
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

    private func novyUkolTlacitko(id: String = "denik.novy") -> some View {
        Button {
            otevriNovy()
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
        .accessibilityIdentifier(id)
    }
}

#Preview {
    RootView()
        .environment(Denik.podleProstredi())
}
