import SwiftUI
import LPToolsKit

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var vm = SettingsViewModel()
    @State private var showToken = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("http://192.168.0.11:8787", text: $vm.address)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    HStack {
                        Group {
                            if showToken { TextField("Token", text: $vm.token) } else { SecureField("Token", text: $vm.token) }
                        }
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.body.monospaced())
                        Button { showToken.toggle() } label: { Image(systemName: showToken ? "eye.slash" : "eye") }
                            .buttonStyle(.borderless)
                    }
                    Button("Save") {
                        vm.save()
                        Task { await model.reload() }
                    }
                    .disabled(!vm.hasChanges || !vm.addressValid)
                } header: {
                    Text("LP Tools on your computer")
                } footer: {
                    Text("On your computer: right-click the LP Tools tray icon → Phone & widget access. Copy an address (192.168… on home Wi-Fi, 100.… with Tailscale) and the token. The token is kept in this iPhone's Keychain.")
                }

                Section {
                    Button {
                        Task { await vm.runTest() }
                    } label: {
                        HStack {
                            Text("Test connection")
                            Spacer()
                            if vm.test == .testing { ProgressView() }
                        }
                    }
                    .disabled(!vm.addressValid || vm.test == .testing)
                    switch vm.test {
                    case .ok(let m): Label(m, systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    case .failed(let m): Label(m, systemImage: "xmark.octagon.fill").foregroundStyle(.red)
                    default: EmptyView()
                    }
                }

                Section {
                    Toggle("Demo data", isOn: $vm.demoMode)
                        .onChange(of: vm.demoMode) {
                            vm.applyDemoMode()
                            Task { await model.reload() }
                        }
                } footer: {
                    Text("Shows made-up positions instead of yours, to try the app without LP Tools running.")
                }

                Section("About") {
                    LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—")
                    LabeledContent("Data", value: "Your computer's LP Tools, refreshed every 5 minutes while it runs")
                }
            }
            .navigationTitle("Settings")
        }
    }
}

#Preview {
    SettingsView()
        .environment(AppModel(preview: MockData.summary()))
}
