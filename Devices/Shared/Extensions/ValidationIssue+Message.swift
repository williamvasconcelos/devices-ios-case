/// Field error texts (pt-BR) shown under each input.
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
