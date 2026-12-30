import SwiftUI

struct UpdatesView: View {
    let open: (String) -> Void
    @Environment(Winkel.self) private var winkel

    var body: some View {
        NavigationStack {
            List(winkel.updates) { update in
                Section(Tijd.leesbaar(update.tijd)) {
                    Text(update.samenvatting)
                    ForEach(update.nieuw, id: \.self) { id in
                        if let adres = winkel.adres(id) {
                            Button("Nieuw: \(adres)") { open(id) }
                        }
                    }
                    if !update.weg.isEmpty {
                        DisclosureGroup("\(update.weg.count) afgevallen") {
                            ForEach(update.weg, id: \.self) { Text(winkel.adres($0) ?? $0) }
                        }
                    }
                }
                .headerProminence(.increased)
            }
            .refreshable { await winkel.ververs() }
            .navigationTitle("Updates")
        }
    }
}
