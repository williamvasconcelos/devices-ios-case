# Dispositivos — case técnico iOS

App nativo iOS (Swift + SwiftUI) para listar, consultar, adicionar, editar e remover dispositivos de vídeo e alarme, com favoritos locais e banco local como fonte única de verdade.

> 🚧 Em desenvolvimento. Este README é atualizado a cada fase; as seções marcadas com _(em breve)_ serão preenchidas.

## Requisitos

- Xcode 16 ou superior (desenvolvido com Xcode 26.3, Swift 6)
- iOS 16.0+ (deployment target exigido pelo case)
- [Homebrew](https://brew.sh) para as ferramentas: `brew install xcodegen swiftlint swiftformat`

## Como rodar

```bash
git clone <url-do-repositório> && cd devices-ios-case
cp Config/Secrets.example.xcconfig Config/Secrets.xcconfig   # depois cole o token (veja abaixo)
xcodegen generate
open Devices.xcodeproj
```

Rode o esquema **Devices** em um simulador de iPhone.

### Configuração do token

O token da API **não é versionado**. Ele fica em `Config/Secrets.xcconfig`, que está no `.gitignore`:

```
API_TOKEN = seu-token-aqui
```

Fluxo: `Secrets.xcconfig` → incluído por `Config/Base.xcconfig` → expandido no `Info.plist` (`APIToken`) no build → lido por `APIConfiguration`. Sem o arquivo, o projeto ainda compila (o CI depende disso) e o app mostra o estado "token não configurado".

> Trade-off: o token acaba dentro do bundle do app compilado. Para um case com token estático isso é aceitável; em produção o token viria de um fluxo de login e ficaria no Keychain.

### Testes

```bash
# Regras de negócio (Domain + Data) no macOS, sem simulador — rápido
cd Packages/DevicesKit && swift test

# Tudo, no simulador
xcodebuild test -project Devices.xcodeproj -scheme Devices \
  -destination 'platform=iOS Simulator,name=iPhone 16'
```

### Qualidade de código

```bash
swiftlint lint --strict
swiftformat --lint .     # ou `swiftformat .` para corrigir
```

O SwiftLint também roda como build phase no Xcode. O CI (GitHub Actions) roda lint, os testes do pacote e build + testes no simulador.

## Arquitetura

MVVM com camadas separadas em módulos Swift Package locais:

```
App (SwiftUI: Views + ViewModels, composição/DI)
 ├── DesignSystem   cores, tipografia e componentes do style guide
 ├── Data           APIClient, Core Data, Repository, sincronização
 │    └── Domain
 └── Domain         entidades, regras e contratos (protocolos)
```

- **Domain** não conhece rede nem banco: as regras de negócio podem ser testadas isoladamente.
- **Data** implementa os contratos do Domain.
- O **App** só depende de abstrações e monta as dependências num container próprio (composition root).

Detalhes de fluxo de dados, sincronização e favoritos: _(em breve)_.

## Decisões técnicas e trade-offs

| Decisão | Motivo | Trade-off |
|---|---|---|
| iOS + SwiftUI, alvo iOS 16 | Exigido pelo case | Sem SwiftData e `@Observable` (iOS 17) → `ObservableObject` + Core Data |
| XcodeGen | O `.xcodeproj` não vai para o Git: sem conflitos de merge, projeto descrito em YAML legível | Um passo a mais para rodar (`xcodegen generate`) |
| Pacote local modular | Fronteiras de camada garantidas pelo compilador; testes de Domain/Data rodam com `swift test` no macOS | Um pouco mais de cerimônia (`public`) |
| Swift 6 + concorrência estrita | Erros de concorrência viram erros de compilação | Exige cuidado com Core Data (objetos não-`Sendable`) |
| Exceção de ATS só para o host da API | A API do case é HTTP puro | Tráfego sem TLS; em produção seria HTTPS |
| SF Pro e SF Symbols no lugar de Open Sans e dos ícones do guia | Dynamic Type, acessibilidade e aparência nativa | Diferença visual pequena em relação ao protótipo |

Notas da análise da API e do protótipo: [docs/discovery.md](docs/discovery.md).

## Pendências e melhorias

_(em breve)_
