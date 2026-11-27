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

### Fluxo de dados (single source of truth)

```
           lê (AsyncStream)                     grava
  View ◀── ViewModel ◀── Repository ◀── Core Data ◀──┐
                            │                         │
                            └──▶ API (URLSession) ────┘  resposta de sucesso
```

1. A UI **só lê do banco local**, via `AsyncStream<[Device]>`. O stream emite o estado atual ao assinar e de novo a cada `save` do Core Data.
2. `refresh()` busca **as duas listas em paralelo** (`/video-devices` e `/alarm-centrals`) e sincroniza cada tipo separadamente: insere os novos, atualiza os existentes e apaga os que sumiram do servidor. Se só uma das requisições falhar, o outro tipo é atualizado mesmo assim e o tipo que falhou mantém os dados locais.
3. Criar, editar e remover chamam a API primeiro. Só a resposta de sucesso é gravada no banco, e o banco notifica a tela. Se a chamada falha, o banco não muda e o erro vira uma snackbar.
4. **Sem conexão**, o `refresh()` falha com `.offline`, mas a tela continua mostrando os últimos dados sincronizados, porque ela nunca dependeu da rede para ler.

Remover um dispositivo que já foi apagado no servidor (`404`) é tratado como sucesso: o app termina o trabalho apagando a cópia local.

### Favoritos e sincronização

Favoritos são **só locais** e ficam numa **entidade separada** do Core Data:

| Entidade | Conteúdo | Quem escreve |
|---|---|---|
| `DeviceRecord` | espelho do servidor (nome, serial, MAC…) | só a sincronização e as respostas da API |
| `FavoriteRecord` | apenas o `deviceID` favoritado | só o usuário (marcar/desmarcar) |

A sincronização reescreve `DeviceRecord` à vontade e **nunca toca em `FavoriteRecord`**. Na leitura, o repositório junta as duas entidades (`isFavorite = favoritos.contains(id)`). Por isso o favorito sobrevive a qualquer refresh, mesmo quando o servidor muda os dados do dispositivo. Os testes `favoritesSurviveASyncThatUpdatesTheDevice` e `refreshKeepsFavorites` cobrem esse caso.

O favorito só é apagado junto com o dispositivo: na remoção feita pelo usuário ou quando o dispositivo some do servidor. Assim, um id que volte a existir não herda um favorito antigo.

> Alternativa descartada: uma coluna `isFavorite` dentro de `DeviceRecord`. Funcionaria, mas toda escrita vinda do servidor teria que lembrar de preservar o campo. Com entidades separadas, a garantia vem da estrutura, não de cuidado em cada escrita.

### Concorrência com Core Data

Objetos do Core Data nunca saem do contexto em que foram criados. As escritas passam por um único contexto em background, e por isso ficam serializadas. As leituras usam contextos curtos, e só valores `Device` (`Sendable`) atravessam threads. O modelo do Core Data é criado em código, não com `.xcdatamodeld`, para que `swift test` funcione na linha de comando e o esquema apareça no diff.

## Decisões técnicas e trade-offs

| Decisão | Motivo | Trade-off |
|---|---|---|
| iOS + SwiftUI, alvo iOS 16 | Exigido pelo case | Sem SwiftData e `@Observable` (iOS 17) → `ObservableObject` + Core Data |
| XcodeGen | O `.xcodeproj` não vai para o Git: sem conflitos de merge, projeto descrito em YAML legível | Um passo a mais para rodar (`xcodegen generate`) |
| Pacote local modular | Fronteiras de camada garantidas pelo compilador; testes de Domain/Data rodam com `swift test` no macOS | Um pouco mais de cerimônia (`public`) |
| Swift 6 + concorrência estrita | Erros de concorrência viram erros de compilação | Exige cuidado com Core Data (objetos não-`Sendable`) |
| Exceção de ATS só para o host da API | A API do case é HTTP puro | Tráfego sem TLS; em produção seria HTTPS |
| Core Data (não Realm/GRDB) | Nativo, sem dependências e listado no case | API mais verbosa; exige disciplina de contexto com Swift 6 |
| Filtro e busca em memória (não `NSPredicate`) | Regra pura no Domain, testável sem banco; volume pequeno de dados | Com milhares de dispositivos, migraria para predicates/paginação |
| Escritas exigem conexão (por enquanto) | Mantém o servidor como dono dos ids e das regras de unicidade (409) | Sem fila offline ainda: planejada como diferencial |
| SF Pro e SF Symbols no lugar de Open Sans e dos ícones do guia | Dynamic Type, acessibilidade e aparência nativa | Diferença visual pequena em relação ao protótipo |

Notas da análise da API e do protótipo: [docs/discovery.md](docs/discovery.md).

## Pendências e melhorias

_(em breve)_
