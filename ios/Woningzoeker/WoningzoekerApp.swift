import SwiftUI

@main
struct WoningzoekerApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @Environment(\.scenePhase) private var fase
    @State private var winkel = Winkel()

    var body: some Scene {
        WindowGroup {
            HoofdView()
                .environment(winkel)
                .environment(delegate.meldingen)
                .onChange(of: winkel.gereageerd) {
                    Task { await delegate.meldingen.planHerinneringen(winkel.nieuweVondsten + winkel.openHuur) }
                }
        }
        .onChange(of: fase, initial: true) { _, nieuw in
            guard nieuw == .active else { return }
            Task {
                await winkel.ververs()
                await delegate.meldingen.werkBij()
                await delegate.meldingen.planHerinneringen(winkel.nieuweVondsten + winkel.openHuur)
            }
        }
    }
}
