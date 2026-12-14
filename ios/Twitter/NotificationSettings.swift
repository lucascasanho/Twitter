import SwiftUI
import UserNotifications

struct NotificationSettings: View {
    @ObservedObject var service: NotificationService
    @Environment(\.openURL) private var openURL

    var body: some View {
        Form {
            Section {
                if service.settings?.authorizationStatus == .denied {
                    Label("O iPhone bloqueou as notificações.", systemImage: "bell.slash")
                } else {
                    Toggle("Permitir notificações", isOn: Binding(
                        get: { service.preferences.enabled },
                        set: { enabled in
                            if enabled { Task { await service.enable() } }
                            else { service.preferences.enabled = false }
                        }
                    ))
                    .disabled(service.requesting || service.settings == nil)
                }
                if let settings = service.settings, settings.authorizationStatus != .notDetermined {
                    Button("Abrir Ajustes do iPhone") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    }
                }
            } footer: {
                Text("O Twitter usa os contadores do site. Os avisos mostram apenas quantidades, sem nomes nem conteúdo de mensagens.")
            }

            if service.preferences.enabled {
                Section("Incluir nos avisos e no ícone") {
                    Toggle("Atividade", isOn: $service.preferences.activity)
                    Toggle("Mensagens", isOn: $service.preferences.messages)
                }

                Section {
                    Toggle("Número no ícone", isOn: $service.preferences.badge)
                    Toggle("Alertas do iPhone", isOn: $service.preferences.alerts)
                    if service.preferences.alerts {
                        Toggle("Som", isOn: $service.preferences.sound)
                        Button("Enviar alerta de teste") { Task { await service.testAlert() } }
                    }
                    if let settings = service.settings {
                        if service.preferences.badge && settings.badgeSetting == .disabled {
                            Text("Ative os avisos no ícone nos Ajustes do iPhone.")
                        }
                        if service.preferences.alerts && settings.notificationCenterSetting == .disabled {
                            Text("A Central de Notificações está desativada nos Ajustes do iPhone.")
                        }
                        if service.preferences.alerts && settings.alertSetting == .disabled {
                            Text("Os alertas estão desativados nos Ajustes do iPhone.")
                        }
                        if service.preferences.alerts && service.preferences.sound && settings.soundSetting == .disabled {
                            Text("O som está desativado nos Ajustes do iPhone.")
                        }
                    }
                } footer: {
                    Text("O primeiro acesso sincroniza o número. Você recebe alertas quando a contagem aumenta.")
                }

                Section {
                    Toggle("Verificar em segundo plano", isOn: $service.preferences.background)
                } footer: {
                    Text("Quando o iOS permitir, o app abrirá a página inicial em segundo plano para verificar os contadores. Isso consome dados e não garante alertas em tempo real. Se você encerrar o app à força, abra-o novamente.")
                }
                Section("Última leitura do site") {
                    LabeledContent("Atividade", value: count(.activity))
                    LabeledContent("Mensagens", value: count(.messages))
                }
            }
            if let feedback = service.feedback {
                Section { Text(feedback).font(.footnote) }
            }
        }
        .navigationTitle("Notificações")
        .navigationBarTitleDisplayMode(.inline)
        .task { await service.updatePermission() }
    }

    private func count(_ inbox: Inbox) -> String {
        guard let value = service.state.counts[inbox] else { return "Aguardando" }
        return String(value)
    }
}
