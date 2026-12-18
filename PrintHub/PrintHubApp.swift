import SwiftUI

@main
struct PrintHubApp: App {
    @StateObject private var model = PrintHubModel()
    @StateObject private var timer = PrintTimerModel()

    var body: some Scene {
        WindowGroup(id: "main") {
            ContentView(model: model)
                .frame(minWidth: 1050, minHeight: 660)
                .task {
                    model.start()
                }
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 1280, height: 820)

        .commands {
            CommandGroup(after: .appInfo) {
                Button("Reconnect Printer") {
                    model.selectedSession?.reconnect()
                }
                .keyboardShortcut("r", modifiers: [.command])
            }

            CommandMenu("Printer") {
                Button("Pause / Resume") { model.selectedSession?.togglePause() }
                Button("Stop Print") { model.selectedSession?.stopPrint() }
                Divider()
                Button("Home X") { model.selectedSession?.home(axis: .x) }
                Button("Home Y") { model.selectedSession?.home(axis: .y) }
                Button("Home Z") { model.selectedSession?.home(axis: .z) }
                Button("Home All") { model.selectedSession?.homeAll() }
                Divider()
                Button("Toggle Light") { model.selectedSession?.toggleLight() }
            }
        }

        Window("Print Timer", id: "print-timer") {
            PrintTimerView(model: timer, hub: model)
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 470, height: 670)

        MenuBarExtra {
            MenuBarView(model: model, timer: timer)
        } label: {
            Image("MenuBarIcon")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 22, height: 22)
                .accessibilityLabel("PrintHub")
                .help("PrintHub status menu: printer state, temperatures, and quick actions")
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(model: model, timer: timer)
        }
    }
}
