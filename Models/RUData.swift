import Foundation

struct RUOperation: Identifiable, Equatable {
    let id = UUID()
    let data: String
    let tipo: String
    let detalhes: String

    static func == (lhs: RUOperation, rhs: RUOperation) -> Bool {
        lhs.data == rhs.data && lhs.tipo == rhs.tipo && lhs.detalhes == rhs.detalhes
    }
}

struct RUData: Equatable {
    let nome: String
    let creditos: Int
    let ultimaOperacao: RUOperation?
    let historico: [RUOperation]
    let atualizadoEm: Date
}

enum RUServiceError: LocalizedError {
    case credenciaisVazias
    case urlInvalida
    case respostaInvalida
    case credenciaisInvalidas
    case servidorIndisponivel(statusCode: Int)
    case erroRede(String)

    var errorDescription: String? {
        switch self {
        case .credenciaisVazias:
            return "Informe o número do cartão e a matrícula para consultar."
        case .urlInvalida:
            return "Não foi possível montar a URL de consulta."
        case .respostaInvalida:
            return "Não foi possível interpretar a resposta do portal da UFC."
        case .credenciaisInvalidas:
            return "Não foi possível encontrar nenhum usuário associado a essas credenciais."
        case .servidorIndisponivel(let statusCode):
            return "O portal da UFC retornou erro HTTP \(statusCode). Tente novamente mais tarde."
        case .erroRede(let message):
            return "Falha de conexão com o portal da UFC: \(message)"
        }
    }
}
