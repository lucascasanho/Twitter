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
                Text("Os avisos podem incluir nome, @ e conta quando o site mostrar uma interação identificável. Configure as prévias da tela bloqueada nos Ajustes do iPhone.")
            }

            if service.preferences.enabled {
                if let settings = service.settings {
                    Section {
                        status("Tela Bloqueada", settings.lockScreenSetting)
                        status("Central de Notificações", settings.notificationCenterSetting)
                        status("Banners", settings.alertSetting)
                        status("Número no ícone", settings.badgeSetting)
                        status("Som", settings.soundSetting)
                        if settings.scheduledDeliverySetting == .enabled {
                            Text("O Resumo Agendado pode adiar a entrega. Selecione entrega imediata nos Ajustes.")
                        }
                    } header: {
                        Text("Permissões do iPhone")
                    } footer: {
                        Text("Se o teste não aparecer, ative as três opções de alertas nos Ajustes e confira se algum modo Foco está silenciando o Twitter.")
                    }
                }
                Section("Incluir nos avisos e no ícone") {
                    Toggle("Atividade", isOn: $service.preferences.activity)
                    Toggle("Mensagens", isOn: $service.preferences.messages)
                }

                Section("Interações identificadas") {
                    ForEach(Interaction.Kind.allCases, id: \.rawValue) { kind in
                        Toggle(kind.label, isOn: Binding(
                            get: { !service.preferences.details.muted.contains(kind) },
                            set: { enabled in
                                if enabled { service.preferences.details.muted.remove(kind) }
                                else { service.preferences.details.muted.insert(kind) }
                            }
                        )).disabled(!service.preferences.includes(kind.inbox))
                    }
                }
                Section("Privacidade e agrupamento") {
                    Toggle("Prévia de tweets", isOn: $service.preferences.details.preview)
                    Toggle("Prévia de mensagens privadas", isOn: $service.preferences.details.privatePreview)
                    Toggle("Agrupar por conteúdo", isOn: $service.preferences.details.grouped)
                    Toggle("Avisar também ao receber só contagens", isOn: $service.preferences.details.fallback)
                }
                Section {
                    Toggle("Número no ícone", isOn: $service.preferences.badge)
                    Toggle("Alertas do iPhone", isOn: $service.preferences.alerts)
                    if service.preferences.alerts {
                        Toggle("Som", isOn: $service.preferences.sound)
                        Button("Enviar alerta de teste") { Task { await service.testAlert() } }
                    }
                    if let status = service.testStatus {
                        Text(status).font(.footnote).accessibilityAddTraits(.updatesFrequently)
                    }
                } footer: {
                    Text("A primeira leitura é silenciosa. Quando o site fornece apenas contagens, o app atualiza o ícone.")
                }

                Section {
                    Toggle("Verificar em segundo plano", isOn: $service.preferences.background)
                    if service.preferences.background && !service.backgroundAllowed {
                        Text("A atualização em segundo plano está indisponível. Confira os Ajustes e o Modo Pouca Energia.")
                    }
                } footer: {
                    Text("Quando o iOS permitir, o app abrirá a página inicial em segundo plano para verificar os contadores. Isso consome dados e não garante alertas em tempo real. Se você encerrar o app à força, abra-o novamente.")
                }
                Section("Última leitura do site") {
                    if let date = service.lastRead {
                        LabeledContent("Sincronizado", value: date.formatted(date: .omitted, time: .standard))
                    } else {
                        Text("Aguardando os indicadores do site. Confira se você entrou na sua conta e abra a página inicial.")
                    }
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

    private func status(_ name: String, _ setting: UNNotificationSetting) -> some View {
        LabeledContent(name) {
            Label(setting == .enabled ? "Ativado" : "Desativado",
                  systemImage: setting == .enabled ? "checkmark.circle.fill" : "exclamationmark.circle")
                .foregroundStyle(setting == .enabled ? Color.green : Color.orange)
        }
    }

    private func count(_ inbox: Inbox) -> String {
        guard let value = service.state.counts[inbox] else { return "Aguardando" }
        return String(value)
    }
}
