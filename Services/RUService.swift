import Foundation

final class RUService {
    static let shared = RUService()

    private let endpoint = "https://si3.ufc.br/public/restauranteConsultarSaldo.do"
    private let userAgent = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/47.0.2526.111 Safari/537.36"
    private let session: URLSession

    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieAcceptPolicy = .always
        configuration.httpShouldSetCookies = true
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 20
        self.session = URLSession(configuration: configuration)
    }

    func consultarSaldo(cartao: String, matricula: String) async throws -> RUData {
        let cartaoLimpo = cartao.trimmingCharacters(in: .whitespacesAndNewlines)
        let matriculaLimpa = matricula.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !cartaoLimpo.isEmpty, !matriculaLimpa.isEmpty else {
            throw RUServiceError.credenciaisVazias
        }

        var components = URLComponents(string: endpoint)
        components?.queryItems = [
            URLQueryItem(name: "codigoCartao", value: cartaoLimpo),
            URLQueryItem(name: "matriculaAtreladaCartao", value: matriculaLimpa)
        ]

        guard let url = components?.url else {
            throw RUServiceError.urlInvalida
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")

        let data: Data
        let response: URLResponse

        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw RUServiceError.erroRede(error.localizedDescription)
        }

        if let httpResponse = response as? HTTPURLResponse,
           !(200...299).contains(httpResponse.statusCode) {
            throw RUServiceError.servidorIndisponivel(statusCode: httpResponse.statusCode)
        }

        // O portal SIPAC da UFC responde com charset=ISO-8859-1.
        guard let html = String(data: data, encoding: .isoLatin1)
                ?? String(data: data, encoding: .utf8) else {
            throw RUServiceError.respostaInvalida
        }

        return try parseHTML(html)
    }

    func parseHTML(_ html: String) throws -> RUData {
        let linhaParCells = extractTableCells(inRowWithClass: "linhaPar", from: html)
        let linhaImparCells = extractTableCells(inRowWithClass: "linhaImpar", from: html)

        guard linhaParCells.count > 1,
              linhaImparCells.count > 1 else {
            throw RUServiceError.credenciaisInvalidas
        }

        let nome = linhaParCells[1]
        let creditosTexto = linhaImparCells[1]
            .components(separatedBy: CharacterSet.decimalDigits.inverted)
            .joined()

        guard !nome.isEmpty, let creditos = Int(creditosTexto) else {
            throw RUServiceError.credenciaisInvalidas
        }

        let historico = extractOperations(from: html)

        return RUData(
            nome: nome,
            creditos: creditos,
            ultimaOperacao: historico.first,
            historico: historico,
            atualizadoEm: Date()
        )
    }

    private func extractTableCells(inRowWithClass className: String, from html: String) -> [String] {
        let rowPattern = "(?is)<tr[^>]*class\\s*=\\s*[\"']?[^\"']*\\b\(className)\\b[^\"']*[\"']?[^>]*>(.*?)</tr>"
        let rows = matches(for: rowPattern, in: html, captureGroup: 1)

        var cells: [String] = []
        for row in rows {
            let tdValues = matches(for: "(?is)<td[^>]*>(.*?)</td>", in: row, captureGroup: 1)
            for value in tdValues {
                cells.append(cleanHTMLText(value))
            }
        }
        return cells
    }

    private func extractOperations(from html: String) -> [RUOperation] {
        let tablePattern = "(?is)<table[^>]*class\\s*=\\s*[\"']?[^\"']*\\blistagem\\b[^\"']*[\"']?[^>]*>(.*?)</table>"
        let tables = matches(for: tablePattern, in: html, captureGroup: 1)

        guard let lastTable = tables.last else {
            return []
        }

        let tbodies = matches(for: "(?is)<tbody[^>]*>(.*?)</tbody>", in: lastTable, captureGroup: 1)
        let targetBody = tbodies.last ?? lastTable

        let rows = matches(for: "(?is)<tr[^>]*>(.*?)</tr>", in: targetBody, captureGroup: 1)
        var operations: [RUOperation] = []

        for row in rows {
            let tdValues = matches(for: "(?is)<td[^>]*>(.*?)</td>", in: row, captureGroup: 1)
            guard tdValues.count >= 3 else { continue }

            let data = cleanHTMLText(tdValues[0]).replacingOccurrences(of: "-", with: "/")
            let tipo = cleanHTMLText(tdValues[1])
            var detalhes = cleanHTMLText(tdValues[2])

            if detalhes.contains("Qtd. Antes") {
                detalhes = detalhes.replacingOccurrences(of: "Qtd. Antes", with: "\nQtd. Antes")
            }

            if data.isEmpty && tipo.isEmpty && detalhes.isEmpty {
                continue
            }

            operations.append(RUOperation(data: data, tipo: tipo, detalhes: detalhes))
        }

        return operations
    }

    private func matches(for pattern: String, in text: String, captureGroup: Int) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else {
            return []
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, options: [], range: range).compactMap { match in
            guard match.numberOfRanges > captureGroup,
                  let swiftRange = Range(match.range(at: captureGroup), in: text) else {
                return nil
            }
            return String(text[swiftRange])
        }
    }

    private func cleanHTMLText(_ raw: String) -> String {
        let withoutTags = raw.replacingOccurrences(
            of: "<[^>]+>",
            with: " ",
            options: .regularExpression
        )
        let decoded = decodeHTMLEntities(withoutTags)
        let collapsed = decoded
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        return collapsed.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func decodeHTMLEntities(_ text: String) -> String {
        var result = text
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&apos;", with: "'")

        guard let numericRegex = try? NSRegularExpression(pattern: "&#(x?[0-9A-Fa-f]+);", options: []) else {
            return result
        }

        let matches = numericRegex.matches(
            in: result,
            options: [],
            range: NSRange(result.startIndex..<result.endIndex, in: result)
        )

        for match in matches.reversed() {
            guard let fullRange = Range(match.range(at: 0), in: result),
                  let codeRange = Range(match.range(at: 1), in: result) else {
                continue
            }
            let codeString = String(result[codeRange])
            let scalarValue: UInt32?
            if codeString.lowercased().hasPrefix("x") {
                scalarValue = UInt32(codeString.dropFirst(), radix: 16)
            } else {
                scalarValue = UInt32(codeString, radix: 10)
            }

            if let value = scalarValue, let scalar = UnicodeScalar(value) {
                result.replaceSubrange(fullRange, with: String(scalar))
            }
        }

        return result
    }
}
