import SwiftUI

@MainActor
final class RUViewModel: ObservableObject {
    @Published private(set) var data: RUData?
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?

    private var activeTask: Task<Void, Never>?

    func consultar(cartao: String, matricula: String) async {
        if let existingTask = activeTask {
            await existingTask.value
            return
        }

        let cartaoLimpo = cartao.trimmingCharacters(in: .whitespacesAndNewlines)
        let matriculaLimpa = matricula.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !cartaoLimpo.isEmpty, !matriculaLimpa.isEmpty else {
            errorMessage = RUServiceError.credenciaisVazias.localizedDescription
            return
        }

        isLoading = true
        errorMessage = nil

        let task = Task {
            defer {
                self.isLoading = false
                self.activeTask = nil
            }

            do {
                let resultado = try await RUService.shared.consultarSaldo(
                    cartao: cartaoLimpo,
                    matricula: matriculaLimpa
                )
                self.data = resultado
                self.errorMessage = nil
            } catch {
                self.errorMessage = error.localizedDescription
            }
        }

        activeTask = task
        await task.value
    }
}

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase

    @AppStorage("ru_ufc_cartao") private var savedCartao = ""
    @AppStorage("ru_ufc_matricula") private var savedMatricula = ""

    @StateObject private var viewModel = RUViewModel()
    @State private var cartaoInput = ""
    @State private var matriculaInput = ""
    @FocusState private var focusedField: Field?

    private enum Field {
        case cartao
        case matricula
    }

    private var hasSavedCredentials: Bool {
        !savedCartao.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !savedMatricula.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var canSubmitCredentials: Bool {
        !cartaoInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !matriculaInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !viewModel.isLoading
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pt_BR")
        formatter.dateStyle = .short
        formatter.timeStyle = .medium
        return formatter
    }()

    var body: some View {
        NavigationStack {
            List {
                statusSection

                if let errorMessage = viewModel.errorMessage {
                    errorSection(message: errorMessage)
                }

                if let data = viewModel.data, !data.historico.isEmpty {
                    historySection(operations: data.historico)
                }

                credentialsSection

                if hasSavedCredentials {
                    actionsSection
                }
            }
            .navigationTitle("RU UFC")
            .refreshable {
                guard hasSavedCredentials else { return }
                await viewModel.consultar(cartao: savedCartao, matricula: savedMatricula)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task {
                            await viewModel.consultar(cartao: savedCartao, matricula: savedMatricula)
                        }
                    } label: {
                        ZStack {
                            if viewModel.isLoading {
                                ProgressView()
                            } else {
                                Image(systemName: "arrow.clockwise")
                            }
                        }
                        .frame(width: 24, height: 24)
                    }
                    .disabled(!hasSavedCredentials || viewModel.isLoading)
                    .accessibilityLabel("Atualizar saldo")
                }
            }
            .task {
                cartaoInput = savedCartao
                matriculaInput = savedMatricula

                if hasSavedCredentials {
                    await viewModel.consultar(cartao: savedCartao, matricula: savedMatricula)
                }
            }
            .onChange(of: scenePhase) { newPhase in
                guard newPhase == .active, hasSavedCredentials else { return }
                Task {
                    await viewModel.consultar(cartao: savedCartao, matricula: savedMatricula)
                }
            }
        }
    }

    @ViewBuilder
    private var statusSection: some View {
        if let data = viewModel.data {
            Section("Saldo atual") {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Creditos disponiveis")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text("\(data.creditos)")
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(data.creditos > 0 ? Color.primary : Color.red)
                }
                .padding(.vertical, 6)

                LabeledContent("Titular", value: data.nome)
                LabeledContent("Cartao") {
                    Text(savedCartao)
                        .monospacedDigit()
                }
                LabeledContent("Matricula") {
                    Text(savedMatricula)
                        .monospacedDigit()
                }
                LabeledContent("Ultima atualizacao") {
                    Text(Self.dateFormatter.string(from: data.atualizadoEm))
                        .monospacedDigit()
                }
            }
        } else if viewModel.isLoading {
            Section("Saldo atual") {
                HStack(spacing: 12) {
                    ProgressView()
                    Text("Consultando saldo no portal da UFC...")
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 8)
            }
        } else if !hasSavedCredentials {
            Section("Saldo atual") {
                emptyStateView(
                    title: "Nenhuma credencial salva",
                    systemImage: "creditcard",
                    description: "Preencha o numero do cartao e a matricula abaixo para consultar seu saldo."
                )
            }
        } else if viewModel.errorMessage == nil {
            Section("Saldo atual") {
                emptyStateView(
                    title: "Aguardando consulta",
                    systemImage: "arrow.clockwise",
                    description: "Toque em Atualizar saldo para consultar os dados do cartao."
                )
            }
        }
    }

    private func errorSection(message: String) -> some View {
        Section("Erro na consulta") {
            Label {
                Text(message)
                    .font(.subheadline)
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
            .padding(.vertical, 4)
        }
    }

    private func historySection(operations: [RUOperation]) -> some View {
        Section("Historico recente") {
            ForEach(operations) { operation in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(operation.tipo.isEmpty ? "Operacao" : operation.tipo)
                            .font(.headline)
                        Spacer()
                        Text(operation.data)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    if !operation.detalhes.isEmpty {
                        Text(operation.detalhes)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private var credentialsSection: some View {
        Section("Credenciais do cartao") {
            LabeledContent {
                TextField("Ex: 0000000000", text: $cartaoInput)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .focused($focusedField, equals: .cartao)
            } label: {
                Text("Cartao")
                    .frame(minWidth: 80, alignment: .leading)
            }

            LabeledContent {
                TextField("Ex: 000000", text: $matriculaInput)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .focused($focusedField, equals: .matricula)
            } label: {
                Text("Matricula")
                    .frame(minWidth: 80, alignment: .leading)
            }

            Button {
                salvarEConsultar()
            } label: {
                HStack {
                    Text("Salvar e consultar")
                    Spacer()
                    if viewModel.isLoading {
                        ProgressView()
                    }
                }
            }
            .disabled(!canSubmitCredentials)
        }
    }

    private var actionsSection: some View {
        Section {
            Button {
                Task {
                    await viewModel.consultar(cartao: savedCartao, matricula: savedMatricula)
                }
            } label: {
                HStack {
                    Text("Atualizar saldo")
                    Spacer()
                    if viewModel.isLoading {
                        ProgressView()
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .disabled(viewModel.isLoading)
        }
    }

    @ViewBuilder
    private func emptyStateView(title: String, systemImage: String, description: String) -> some View {
        if #available(iOS 17.0, *) {
            ContentUnavailableView(
                title,
                systemImage: systemImage,
                description: Text(description)
            )
        } else {
            VStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.title2)
                    .foregroundStyle(.secondary)
                Text(title)
                    .font(.headline)
                Text(description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
        }
    }

    private func salvarEConsultar() {
        focusedField = nil
        let cartaoLimpo = cartaoInput.filter(\.isNumber)
        let matriculaLimpa = matriculaInput.filter(\.isNumber)

        cartaoInput = cartaoLimpo
        matriculaInput = matriculaLimpa
        savedCartao = cartaoLimpo
        savedMatricula = matriculaLimpa

        Task {
            await viewModel.consultar(cartao: cartaoLimpo, matricula: matriculaLimpa)
        }
    }
}
