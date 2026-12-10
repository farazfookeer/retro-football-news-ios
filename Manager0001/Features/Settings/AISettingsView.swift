import SwiftUI

/// AI provider picker, model field, key (Keychain only, shown masked), "Test connection",
/// "Remove key", the usage counter and the daily cap.
struct AISettingsView: View {
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings
    @Environment(OverlayCenter.self) private var overlays
    @State private var provider: AIProviderKind = .anthropic
    @State private var keyDraft = ""
    @State private var modelDraft = ""
    @State private var testing = false
    @State private var keyVersion = 0

    var body: some View {
        @Bindable var settings = settings
        let mode = settings.aiMode
        VStack(spacing: 0) {
            SectionBar(title: L("AI Settings"), meta: app.availability == .available ? L("On-device AI ready") : L("Bring your own key"))
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    SettingsGroup(title: L("On-device AI")) {
                        Text(app.availability.message).font(CMFont.bodyBold).foregroundStyle(app.availability == .available ? CM.good : CM.ink)
                        SettingsNote(text: Prompts.privacyNote)
                    }
                    SettingsGroup(title: L("Which AI to use")) {
                        let modeName = mode.displayName
                        PopupMenuButton(
                            label: L("Use: \(modeName)"),
                            items: [PopupItem(id: "auto", title: L("Auto"), isSelected: mode == .auto), PopupItem(id: "onDevice", title: L("On-device only"), isSelected: mode == .onDeviceOnly)]
                                + AIProviderKind.cloud.map { PopupItem(id: $0.rawValue, title: $0.settingsName, isSelected: mode == .cloud($0)) },
                            expands: true
                        ) { settings.aiModeStorage = $0 }
                        SettingsNote(text: L("Auto uses on-device AI when it is available, otherwise your own key, otherwise the AI areas stay locked."))
                        let cloudChoiceName = (AIProviderKind(rawValue: settings.preferredCloudStorage) ?? .anthropic).settingsName
                        PopupMenuButton(
                            label: L("Auto's cloud choice: \(cloudChoiceName)"),
                            items: AIProviderKind.cloud.map { PopupItem(id: $0.rawValue, title: $0.settingsName, isSelected: settings.preferredCloudStorage == $0.rawValue) },
                            expands: true
                        ) { settings.preferredCloudStorage = $0 }
                    }
                    SettingsGroup(title: L("Your own key")) {
                        let providerName = provider.settingsName
                        let defaultModel = provider.defaultModel
                        PopupMenuButton(
                            label: L("Provider: \(providerName)"),
                            items: AIProviderKind.cloud.map { PopupItem(id: $0.rawValue, title: $0.settingsName, isSelected: provider == $0) },
                            expands: true
                        ) { id in
                            provider = AIProviderKind(rawValue: id) ?? .anthropic
                            loadDrafts()
                        }
                        label(L("Model"))
                        SunkenField(placeholder: defaultModel.isEmpty ? L("Model name") : defaultModel, text: $modelDraft)
                        SettingsNote(text: defaultModel.isEmpty ? L("Enter the model name your endpoint expects.") : L("Leave empty to use the default, \(defaultModel)."))
                        if provider == .openAICompatible {
                            label(L("Base URL"))
                            SunkenField(placeholder: "https://host/v1", text: $settings.compatibleBaseURL, keyboard: .URL)
                        }
                        label(L("API key"))
                        Text(storedKeyText)
                            .font(CMFont.meta)
                            .monospaced()
                            .foregroundStyle(CM.dim)
                            .id(keyVersion)
                        SunkenField(placeholder: L("Paste a key to replace it"), text: $keyDraft, secure: true)
                        HStack(spacing: 4) {
                            BevelButton(title: L("Save"), tint: .green) { save() }
                            BevelButton(title: testing ? L("Testing...") : L("Test connection")) { test() }
                            BevelButton(title: L("Remove key")) { remove() }
                        }
                        SettingsNote(text: L("The key is stored in the iPhone's Keychain only. It is never logged and is only ever sent to the provider you choose."))
                    }
                    SettingsGroup(title: L("Usage and daily cap")) {
                        let requests = app.engine.meter.requestsThisMonth
                        let tokens = app.engine.meter.tokensThisMonth
                        let callsToday = app.engine.meter.callsToday
                        let dailyCap = settings.dailyCap
                        Text(requests == 1
                             ? L("This month: 1 cloud request, about \(tokens) tokens.")
                             : L("This month: \(requests) cloud requests, about \(tokens) tokens."))
                            .font(CMFont.meta)
                            .foregroundStyle(CM.ink)
                            .id(keyVersion)
                        Text(L("Today: \(callsToday) of \(dailyCap) cloud calls."))
                            .font(CMFont.meta)
                            .foregroundStyle(CM.ink)
                            .id(keyVersion + 1)
                        HStack(spacing: 4) {
                            Text(L("Daily cap")).font(CMFont.meta).foregroundStyle(CM.ink)
                            Spacer(minLength: 2)
                            BevelButton(title: "-") { settings.dailyCap = max(0, settings.dailyCap - 10) }
                            Text("\(settings.dailyCap)").font(CMFont.bodyBold).monospacedDigit().foregroundStyle(CM.select).frame(minWidth: 44)
                            BevelButton(title: "+") { settings.dailyCap = min(500, settings.dailyCap + 10) }
                        }
                        SettingsNote(text: L("On-device runs are free and never count towards the cap."))
                    }
                }
            }
            .background(CM.panel)
            .bevel(raised: false, light: Color(hex: 0x6C82D8), dark: CM.deep)
        }
        .onAppear {
            if case .cloud(let kind) = settings.aiMode { provider = kind }
            loadDrafts()
        }
    }

    private func label(_ text: String) -> some View {
        Text(text).font(CMFont.metaBold).foregroundStyle(CM.ink)
    }

    private var storedKeyText: String {
        guard let key = app.engine.secrets.secret(for: provider.keychainAccount), !key.isEmpty else { return L("No key stored") }
        let masked = Keychain.masked(key)
        return L("Stored key: \(masked)")
    }

    private func loadDrafts() {
        modelDraft = settings.aiModels[provider.rawValue] ?? ""
        keyDraft = ""
    }

    private func save() {
        var models = settings.aiModels
        let model = modelDraft.trimmingCharacters(in: .whitespaces)
        models[provider.rawValue] = model.isEmpty ? nil : model
        settings.aiModels = models
        let key = keyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        if !key.isEmpty {
            app.engine.secrets.setSecret(key, for: provider.keychainAccount)
            keyDraft = ""
        }
        keyVersion += 2
    }

    private func test() {
        guard !testing else { return }
        save()
        testing = true
        Task {
            let result = await app.engine.testConnection(provider)
            testing = false
            keyVersion += 2
            switch result {
            case .success(let message): overlays.alert(title: L("Test connection"), text: message)
            case .failure(let error): overlays.alert(title: L("Test connection"), text: error.plainMessage)
            }
        }
    }

    private func remove() {
        app.engine.secrets.removeSecret(for: provider.keychainAccount)
        keyDraft = ""
        keyVersion += 2
    }
}

#Preview("AI Settings") {
    PreviewShell { AISettingsView() }
}
