import SwiftUI

struct HoofdView: View {
    enum Tab: Hashable { case huren, kopen, gereageerd, updates, instellingen }

    @Environment(Winkel.self) private var winkel
    @Environment(Meldingen.self) private var meldingen
    @State private var tab: Tab = Self.start
    @State private var doel: String?

    /// Voor schermafbeeldingen in de simulator: start met `-tab kopen`.
    private static var start: Tab {
        switch UserDefaults.standard.string(forKey: "tab") {
        case "kopen": .kopen
        case "gereageerd": .gereageerd
        case "updates": .updates
        case "instellingen": .instellingen
        default: .huren
        }
    }

    var body: some View {
        TabView(selection: $tab) {
            WoningLijst(titel: "Huren", woningen: winkel.openHuur, leeg: "Er staan nu geen nieuwe passende huurwoningen open.", doel: $doel) {
                HuurKaart(woning: $0)
            }
            .tabItem { Label("Huren", systemImage: "key") }
            .tag(Tab.huren)

            WoningLijst(titel: "Kopen", woningen: winkel.openKoop, leeg: "Er staan nu geen nieuwe passende koopwoningen open.", doel: $doel) {
                KoopKaart(woning: $0)
            }
            .tabItem { Label("Kopen", systemImage: "house") }
            .tag(Tab.kopen)

            GereageerdView(doel: $doel)
                .tabItem { Label("Gereageerd", systemImage: "checkmark.square") }
                .tag(Tab.gereageerd)

            UpdatesView(open: ga)
                .tabItem { Label("Updates", systemImage: "clock") }
                .tag(Tab.updates)

            InstellingenView()
                .tabItem { Label("Instellingen", systemImage: "gearshape") }
                .tag(Tab.instellingen)
        }
        .onChange(of: meldingen.geopend, initial: true) { _, id in
            guard let id else { return }
            meldingen.geopend = nil
            Task {
                await winkel.ververs()
                ga(id)
            }
        }
    }

    private func ga(_ id: String) {
        tab = winkel.gereageerd.contains(id) ? .gereageerd : winkel.isKoop(id) ? .kopen : .huren
        doel = id
    }
}

struct WoningLijst<W: Woning, Kaart: View>: View {
    let titel: String
    let woningen: [W]
    let leeg: String
    @Binding var doel: String?
    @ViewBuilder let kaart: (W) -> Kaart

    @Environment(Winkel.self) private var winkel

    var body: some View {
        NavigationStack {
            ScrollViewReader { lezer in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 32) {
                        if let fout = winkel.fout {
                            Text(fout).foregroundStyle(.red)
                        }
                        if let laatste = winkel.updates.first {
                            Text("Bijgewerkt op \(Tijd.leesbaar(laatste.tijd))").foregroundStyle(.secondary)
                        }
                        if woningen.isEmpty, winkel.isGeladen {
                            Text(leeg)
                        }
                        ForEach(woningen) { kaart($0).id($0.id) }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 32)
                }
                .refreshable { await winkel.ververs() }
                .overlay { if !winkel.isGeladen, winkel.fout == nil { ProgressView() } }
                .onChange(of: doel, initial: true) { _, id in
                    guard let id, woningen.contains(where: { $0.id == id }) else { return }
                    doel = nil
                    withAnimation { lezer.scrollTo(id, anchor: .top) }
                }
            }
            .background(Color.vlak)
            .navigationTitle(titel)
        }
    }
}

/// Alle woningen waarop je hebt gereageerd, met bovenaan wat nog open staat.
struct GereageerdView: View {
    @Binding var doel: String?
    @Environment(Winkel.self) private var winkel

    var body: some View {
        let huur = winkel.gereageerdHuur
        let koop = winkel.gereageerdKoop
        NavigationStack {
            ScrollViewReader { lezer in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 32) {
                        if huur.isEmpty, koop.isEmpty {
                            Text("Vink \u{201C}Gereageerd\u{201D} aan bij een woning. Hij verhuist dan naar dit tabblad.")
                        }
                        ForEach(huur) { HuurKaart(woning: $0).id($0.id) }
                        ForEach(koop) { KoopKaart(woning: $0).id($0.id) }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 32)
                }
                .refreshable { await winkel.ververs() }
                .onChange(of: doel, initial: true) { _, id in
                    guard let id, winkel.gereageerd.contains(id) else { return }
                    doel = nil
                    withAnimation { lezer.scrollTo(id, anchor: .top) }
                }
            }
            .background(Color.vlak)
            .navigationTitle("Gereageerd")
        }
    }
}
