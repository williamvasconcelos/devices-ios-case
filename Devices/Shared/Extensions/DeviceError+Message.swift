/// User-facing texts (pt-BR). Kept out of the views so they can be tested and reused.
extension DeviceError {
    var message: String {
        switch self {
        case .offline: "Sem conexão com a internet."
        case .timeout: "O servidor demorou para responder. Tente novamente."
        case .unauthorized: "Token de acesso inválido ou expirado."
        case .missingConfiguration: "Token da API não configurado. Veja o README."
        case .notFound: "Dispositivo não encontrado no servidor."
        case .conflict: "Já existe um dispositivo com esse identificador."
        case let .invalidData(messages):
            messages.first.map { "O servidor recusou os dados: \($0)" } ?? "Confira os dados e tente novamente."
        case let .server(statusCode): "Erro no servidor (\(statusCode)). Tente novamente."
        case .invalidResponse: "Resposta inesperada do servidor."
        case .storage: "Não foi possível acessar os dados salvos no aparelho."
        case .unknown: "Algo deu errado. Tente novamente."
        }
    }
}

extension ValidationIssue {
    var message: String {
        switch self {
        case .required: "Campo obrigatório"
        case .invalidMACAddress: "Use 12 caracteres hexadecimais (ex.: A0:B1:C2:D3:E4:F5)"
        case .invalidAlarmPassword: "A senha deve ter 4 ou 6 dígitos numéricos"
        case let .tooLong(max): "Máximo de \(max) caracteres"
        }
    }
}

/// Maps any error from the repository to `DeviceError`.
func deviceError(_ error: Error) -> DeviceError {
    error as? DeviceError ?? .unknown
}
