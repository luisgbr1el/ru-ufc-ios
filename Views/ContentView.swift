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
    @State private var showingCredentialsSheet = false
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

                if !hasSavedCredentials {
                    credentialsSection
                }
            }
            .navigationTitle("RU UFC")
            .refreshable {
                guard hasSavedCredentials else { return }
                await viewModel.consultar(cartao: savedCartao, matricula: savedMatricula)
            }
            .toolbar {
                if hasSavedCredentials {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            cartaoInput = savedCartao
                            matriculaInput = savedMatricula
                            showingCredentialsSheet = true
                        } label: {
                            Image(systemName: "gearshape")
                        }
                        .accessibilityLabel("Credenciais do cartão")
                    }
                }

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
            .sheet(isPresented: $showingCredentialsSheet) {
                credentialsSheet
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
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(data.creditos)")
                            .font(.system(size: 48, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(data.creditos > 0 ? Color.green : Color.red)

                        Text(data.creditos == 1 ? "crédito disponível" : "créditos disponíveis")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 4) {
                        Text(data.nome.localizedCapitalized)
                            .font(.headline)

                        HStack(spacing: 12) {
                            Text("Cartão \(savedCartao)")
                            Text("Matrícula \(savedMatricula)")
                        }
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                    }
                }
                .padding(.vertical, 6)

                LabeledContent("Última atualização") {
                    Text(formatLastUpdated(data.atualizadoEm))
                        .monospacedDigit()
                }
            }
        } else if !hasSavedCredentials {
            Section("Saldo atual") {
                emptyStateView(
                    title: "Nenhuma credencial salva",
                    systemImage: "creditcard",
                    description: "Preencha o número do cartão e a matrícula abaixo para consultar seu saldo."
                )
            }
        } else if viewModel.isLoading {
            Section("Saldo atual") {
                Text("Consultando saldo no portal da UFC...")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 8)
            }
        } else if viewModel.errorMessage == nil {
            Section("Saldo atual") {
                emptyStateView(
                    title: "Aguardando consulta",
                    systemImage: "arrow.clockwise",
                    description: "Toque no botão de atualização acima ou arraste para baixo para consultar."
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
        Section("Histórico recente") {
            ForEach(operations) { operation in
                let display = OperationDisplay(operation: operation)

                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(display.color.opacity(0.15))
                            .frame(width: 36, height: 36)
                        Image(systemName: display.icon)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(display.color)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(display.title)
                                .font(.body.weight(.medium))

                            Spacer()

                            if let badge = display.creditDeltaText {
                                Text(badge)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.green)
                                    .monospacedDigit()
                            }
                        }

                        HStack(spacing: 6) {
                            Text(display.formattedDate)
                                .monospacedDigit()

                            if let balanceInfo = display.secondaryInfo {
                                Text("·")
                                Text(balanceInfo)
                                    .lineLimit(1)
                            }
                        }
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 3)
            }
        }
    }

    private var credentialsSection: some View {
        Section("Credenciais do cartão") {
            LabeledContent {
                TextField("Ex: 0000000000", text: $cartaoInput)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .focused($focusedField, equals: .cartao)
            } label: {
                Text("Número do cartão")
                    .frame(minWidth: 120, alignment: .leading)
            }

            LabeledContent {
                TextField("Ex: 000000", text: $matriculaInput)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .focused($focusedField, equals: .matricula)
            } label: {
                Text("Matrícula")
                    .frame(minWidth: 120, alignment: .leading)
            }

            Button {
                salvarEConsultar()
            } label: {
                Text("Salvar e consultar")
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
            .disabled(!canSubmitCredentials)
        }
    }

    private var credentialsSheet: some View {
        NavigationStack {
            Form {
                credentialsSection
            }
            .navigationTitle("Credenciais")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") {
                        showingCredentialsSheet = false
                    }
                }
            }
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
        showingCredentialsSheet = false

        Task {
            await viewModel.consultar(cartao: cartaoLimpo, matricula: matriculaLimpa)
        }
    }

    private func formatLastUpdated(_ date: Date) -> String {
        let timeFormatter = DateFormatter()
        timeFormatter.locale = Locale(identifier: "pt_BR")
        timeFormatter.dateFormat = "HH:mm"
        let timeString = timeFormatter.string(from: date)

        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return "Hoje às \(timeString)"
        } else if calendar.isDateInYesterday(date) {
            return "Ontem às \(timeString)"
        } else {
            let dayFormatter = DateFormatter()
            dayFormatter.locale = Locale(identifier: "pt_BR")
            dayFormatter.dateFormat = "dd/MM"
            return "\(dayFormatter.string(from: date)) às \(timeString)"
        }
    }
}

private struct OperationDisplay {
    let title: String
    let icon: String
    let color: Color
    let creditDeltaText: String?
    let formattedDate: String
    let secondaryInfo: String?

    init(operation: RUOperation) {
        let normalizedType = operation.tipo.folding(
            options: [.diacriticInsensitive, .caseInsensitive],
            locale: Locale(identifier: "pt_BR")
        )
        let normalizedDetails = operation.detalhes.folding(
            options: [.diacriticInsensitive, .caseInsensitive],
            locale: Locale(identifier: "pt_BR")
        )

        if normalizedType.contains("compra") || normalizedDetails.contains("qtd. creditos") {
            self.title = "Compra de créditos"
            self.icon = "plus.circle.fill"
            self.color = .green
            self.creditDeltaText = Self.extractCreditDelta(from: operation.detalhes)
        } else if normalizedDetails.contains("almoco") || normalizedType.contains("almoco") {
            self.title = "Almoço"
            self.icon = "fork.knife"
            self.color = .orange
            self.creditDeltaText = nil
        } else if normalizedDetails.contains("jantar") || normalizedType.contains("jantar") {
            self.title = "Jantar"
            self.icon = "moon.stars.fill"
            self.color = .indigo
            self.creditDeltaText = nil
        } else {
            self.title = operation.tipo.isEmpty ? "Operação" : operation.tipo
            self.icon = "creditcard.fill"
            self.color = .blue
            self.creditDeltaText = nil
        }

        self.formattedDate = Self.formatOperationDate(operation.data)
        self.secondaryInfo = Self.extractBalanceInfo(from: operation.detalhes)
    }

    private static func extractCreditDelta(from details: String) -> String? {
        guard let regex = try? NSRegularExpression(
            pattern: "(?i)cr[eé]ditos?:\\s*(\\d+)",
            options: []
        ) else {
            return nil
        }
        let range = NSRange(details.startIndex..<details.endIndex, in: details)
        guard let match = regex.firstMatch(in: details, options: [], range: range),
              match.numberOfRanges > 1,
              let valueRange = Range(match.range(at: 1), in: details),
              let quantity = Int(details[valueRange]) else {
            return nil
        }
        let suffix = quantity == 1 ? "crédito" : "créditos"
        return "+\(quantity) \(suffix)"
    }

    private static func extractBalanceInfo(from details: String) -> String? {
        let lines = details
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        if let qtdLine = lines.first(where: { $0.localizedCaseInsensitiveContains("Qtd. Antes") }) {
            return qtdLine
        }
        return nil
    }

    private static func formatOperationDate(_ raw: String) -> String {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let inputFormats = ["dd/MM/yyyy HH:mm:ss", "dd/MM/yyyy HH:mm"]

        let parser = DateFormatter()
        parser.locale = Locale(identifier: "pt_BR")

        for format in inputFormats {
            parser.dateFormat = format
            if let date = parser.date(from: cleaned) {
                let output = DateFormatter()
                output.locale = Locale(identifier: "pt_BR")
                output.dateFormat = "dd/MM 'às' HH:mm"
                return output.string(from: date)
            }
        }

        return cleaned
    }
}
