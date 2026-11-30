# Dispositivos — case técnico iOS

[![CI](https://github.com/williamvasconcelos/devices-ios-case/actions/workflows/ci.yml/badge.svg)](https://github.com/williamvasconcelos/devices-ios-case/actions/workflows/ci.yml)

App nativo iOS (Swift + SwiftUI) para listar, consultar, adicionar, editar e remover dispositivos de vídeo e alarme, com favoritos locais e banco local como fonte única de verdade. Funciona offline: as alterações entram numa fila e são enviadas quando a conexão volta.

| Lista | Ações | Validação | Informações |
|:---:|:---:|:---:|:---:|
| <img src="docs/screenshots/01-lista.png" width="180"> | <img src="docs/screenshots/02-acoes.png" width="180"> | <img src="docs/screenshots/03-validacao.png" width="180"> | <img src="docs/screenshots/04-informacoes.png" width="180"> |

| Editar | Tema escuro | Sem conexão |
|:---:|:---:|:---:|
| <img src="docs/screenshots/05-editar.png" width="180"> | <img src="docs/screenshots/06-escuro.png" width="180"> | <img src="docs/screenshots/07-offline.png" width="180"> |

**Destaques**
- Banco local (Core Data) como fonte única de verdade, observado por `AsyncStream`. Os favoritos ficam numa entidade separada que a sincronização nunca toca.
- Fila offline para criar, editar e remover, com mescla por dispositivo, troca de id temporário e tratamento das corridas.
- MVVM organizado por feature (`View` + `ViewModel` lado a lado), injeção de dependência com `@Injected` e Swift 6 com concorrência estrita.
- Navegação centralizada num Coordinator (`DevicesCoordinator`): as telas só informam a intenção do usuário.
- 167 casos de teste de unidade e integração, determinísticos (mocks por protocolo, sem `sleep` nem espera), 43 testes de snapshot das Views (claro, escuro e fonte grande), 7 testes de UI e testes de contrato opcionais contra a API real, que revelaram limites que a documentação da API não traz.
- Acessibilidade: contraste AA, Dynamic Type, VoiceOver e áreas de toque de 44 pt.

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

No Xcode: **⌘U**. Na linha de comando:

```bash
# Testes de unidade, integração e snapshot (DevicesTests). Use um iPhone 17 Pro com iOS 26,
# o mesmo aparelho em que as imagens de referência foram gravadas.
xcodebuild test -project Devices.xcodeproj -scheme Devices \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:DevicesTests

# Testes de UI (DevicesUITests)
xcodebuild test -project Devices.xcodeproj -scheme Devices \
  -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:DevicesUITests

# Opcional: testes de contrato contra a API real (criam e apagam registros de teste)
TEST_RUNNER_LIVE_API_TOKEN=<token> xcodebuild test -project Devices.xcodeproj -scheme Devices \
  -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:DevicesTests/LiveAPITests
```

| Pasta de testes | O que é testado | Como |
|---|---|---|
| `Features/` | ViewModels (estados das telas, mensagens, validação por campo, fila offline e reconexão) e o filtro dos chips | Mocks do repositório, da rede e da snackbar |
| `Repositories/` | Sync, favoritos preservados, fila offline, troca de id temporário, corridas | `DeviceServiceMock` + Core Data real em memória (`/dev/null`) |
| `Services/` | Mapeamento da API e dos erros (com as respostas reais), Core Data, snackbar | `HTTPClientMock`, Core Data em memória, `ClockMock` |
| `Snapshots/` | Aparência do card, da bottom sheet, dos estados vazio/erro, da snackbar e dos campos do formulário (vazios, com erros, editando) | swift-snapshot-testing, imagens de referência em `__Snapshots__/` |
| `Models/` | Validação (incluindo os limites descobertos na API), MAC, mescla da fila | Testes puros |
| `Coordinators/` | Rotas: push, sheets, ações da bottom sheet só depois que ela fecha, confirmação de remoção | Mocks do repositório e da snackbar |
| `DevicesUITests/` | Listar, validar, criar, favoritar, remover com confirmação (pela lista e pela tela de Informações), editar a partir de Informações e criar offline | XCUITest com um "servidor" em memória (`-ui-testing`) |
| `Services/LiveAPITests` | CRUD completo, 409, 404, formato do 400 e limites de tamanho | API real, opcional |

**Testes determinísticos.** Toda dependência é um protocolo, e cada teste usa um mock com respostas fixas (`DevicesTests/Mocks/`):

- **Tempo e ids são dependências.** `ClockProtocol` e `IDGeneratorProtocol` têm mocks: o snackbar "espera" 3 s sem tempo real passar, e o id temporário de um dispositivo criado offline é sempre `local-id-1`.
- **Streams finitos.** Os mocks de repositório e de rede emitem uma sequência fixa e terminam. Como `viewModel.start()` usa só tarefas estruturadas, ele retorna quando tudo terminou, e o teste confere o estado final logo depois do `await`. Não há `sleep`, *polling* nem timeout nos testes de ViewModel.
- **Sem estado global.** O container dos testes é *task-local* (`DependencyContainer.$scoped`), então cada teste vê só os próprios mocks e os testes rodam em paralelo.
- **Nomes no formato `test_<cenário>_<resultado esperado>`**, com o corpo em *given / when / then*.

Verificação: a suíte de unidade rodou 20 vezes seguidas, em paralelo (3.340 execuções), sem nenhuma falha.

**Testes de snapshot.** Cada componente é comparado com uma imagem de referência em três aparências: claro, escuro e fonte de acessibilidade. As imagens foram gravadas num iPhone 17 Pro com iOS 26, e o CI usa o mesmo modelo e a mesma versão principal do iOS. Para que o resultado não dependa da máquina:
- **largura, escala e aparência são fixas**, e a imagem é renderizada fora da tela, sem animações;
- **controles do sistema ficam de fora** (barra de navegação, botões da toolbar e o seletor Alarme/Vídeo), porque o desenho deles muda entre versões do iOS. Testei: as mesmas telas com esses controles falhavam ao comparar o iOS 26.0 com o 26.3;
- **pequenas diferenças de suavização** entre versões menores do iOS são absorvidas por uma tolerância (`perceptualPrecision: 0.98`). Mudanças de layout não são.

Verificação: os 43 snapshots passaram 3 vezes seguidas no iOS 26.3, junto com a suíte de unidade inteira, e também no iOS 26.0.

Para gravar de novo depois de uma mudança visual intencional, apague a imagem (ou rode com `SNAPSHOT_TESTING_RECORD=all`) e revise o PNG novo no diff. Se um snapshot falhar no CI, as imagens de diferença ficam no artefato `snapshot-failures`.

A única espera que sobrou está nos testes de integração com o Core Data, que precisam aguardar a notificação de `save` vinda de outra fila. Ali o valor chega assim que a gravação termina, e o timeout serve só como proteção contra travamento.

Para abrir o app com dados de exemplo, sem rede, adicione `-ui-testing` aos argumentos de execução do esquema. Variações: `-ui-testing-empty` e `-ui-testing-offline`.

### Qualidade de código

```bash
swiftlint lint --strict
swiftformat --lint .     # ou `swiftformat .` para corrigir
```

O SwiftLint também roda como build phase no Xcode. O CI (GitHub Actions) tem três jobs em paralelo: lint, testes de unidade e build + testes de UI no simulador.

## Arquitetura

**MVVM**, com cada camada numa pasta e cada tela com sua `View`, seu `ViewModel` e seus modelos lado a lado:

```
Devices/
├── App/
│   ├── DevicesApp.swift
│   └── DI/                      DependencyContainer, @Injected
│       └── Preview/             container de exemplo, "servidor" em memória e dados de exemplo (previews e testes de UI)
├── Coordinators/                DevicesCoordinator, DevicesCoordinatorView, DevicesRoute, DevicesSheet
├── Features/                    uma pasta por tela
│   ├── DeviceList/
│   │   ├── Views/               DeviceListView, DeviceRowView, DeviceActionsSheetView
│   │   ├── ViewModels/          DeviceListViewModel
│   │   └── Models/              DeviceListContent, DeviceListEmptyReason, DeviceFilter (chips), DeviceAction
│   ├── DeviceForm/
│   │   ├── Views/               DeviceFormView, DeviceFormFieldsView
│   │   ├── ViewModels/          DeviceFormViewModel
│   │   └── Models/              DeviceFormMode
│   └── DeviceInfo/
│       ├── Views/               DeviceInfoView
│       ├── ViewModels/          DeviceInfoViewModel
│       └── Models/              DeviceInfoRow
├── Models/                      modelos de domínio: Device, DeviceDetails, DeviceDraft (validação), DeviceError,
│                                PendingOperation (fila offline), SyncReport…
├── Repositories/                DeviceRepositoryProtocol, DeviceRepository (sync e fila offline), SyncGate
├── Services/
│   ├── Network/                 DeviceServiceProtocol, DeviceService (API), HTTPClient, um DTO por arquivo, erros
│   ├── Persistence/             DeviceLocalStoreProtocol, DeviceLocalStore (Core Data), chaves das entidades
│   ├── Connectivity/            NetworkMonitorProtocol, NetworkMonitor (NWPathMonitor)
│   └── Feedback/                SnackbarServiceProtocol, SnackbarService, SnackbarMessage
├── Utilities/                   ClockProtocol + SystemClock, IDGeneratorProtocol + UUIDGenerator
├── Shared/                      componentes e extensões usados por várias telas
└── Resources/
Packages/DesignSystem/           módulo separado: cores, espaçamentos e componentes do style guide
DevicesTests/                    Features/, Coordinators/, Repositories/, Services/, Models/, Snapshots/, Mocks/, Support/
DevicesUITests/
```

**Convenções**
- **Um tipo por arquivo**, com o nome do tipo. Protocolo e implementação ficam em arquivos separados (`DeviceServiceProtocol.swift` e `DeviceService.swift`). Não há tipos aninhados: o estado de uma tela é um tipo próprio, como `DeviceListContent`. A exceção são tipos `private` usados por um arquivo só (por exemplo, `ObserverToken` no Core Data e as `CodingKeys` de um DTO). Separá-los obrigaria a deixá-los visíveis no app inteiro.
- **Onde fica um modelo.** Se o Repository ou um Service usa o modelo, ele é de domínio e fica em `Models/`: colocá-lo dentro de uma feature faria a camada de dados depender de uma tela. Se só uma tela usa, ele fica em `Features/<Tela>/Models/` (por exemplo, `DeviceFilter`, os chips da lista).

```
View ──▶ ViewModel ──▶ Repository ──▶ Service (API)
 (SwiftUI)  (ObservableObject)   │
                                 └──▶ LocalStore (Core Data) ──▶ AsyncStream ──▶ ViewModel ──▶ View
```

- **Coordinator**: decide para onde cada ação do usuário leva (empilhar uma tela, abrir uma sheet, pedir confirmação).
- **View**: SwiftUI, só desenha o estado e repassa ações. Ações de dados vão para o ViewModel, e ações de navegação vão para o Coordinator.
- **ViewModel**: `final class … : ObservableObject` com `@Published`. Guarda o estado da tela, formata textos e chama o repositório. Não importa SwiftUI.
- **Repository**: decide de onde vêm os dados. A tela lê só do banco local, e o repositório sincroniza o banco com a API e cuida da fila offline.
- **Services**: fontes de dados remota (API) e local (Core Data), além de rede e snackbar. Cada uma atrás de um protocolo.
- **Models**: tipos `Sendable` com as regras de negócio puras (validação, mescla da fila offline). Os modelos que só uma tela usa ficam na pasta da feature.

### Navegação (Coordinator)

Nenhuma tela conhece outra. As Views avisam o `DevicesCoordinator` do que o usuário quer (`showInfo`, `showEditForm`, `requestDelete`…), e ele altera o estado de navegação:

| Estado | O que representa |
|---|---|
| `path: [Route]` | telas empilhadas no `NavigationStack` (`.info(deviceID:)`) |
| `sheet: Sheet?` | modal aberto: `.actions(device)` (bottom sheet) ou `.form(mode)` |
| `deviceToDelete: Device?` | alerta "Remover dispositivo?" aguardando confirmação |

- **Ponto de montagem.** A `DevicesCoordinatorView` é a raiz do app: ela monta o `NavigationStack`, as sheets e o alerta a partir desse estado e entrega o Coordinator às telas pelo `environmentObject`.
- **Ordem das ações da bottom sheet.** Uma ação escolhida na bottom sheet (Informações, Editar, Remover) só é executada depois que a sheet termina de fechar, porque o SwiftUI ignora uma nova apresentação enquanto outra está fechando.
- **Testes sem SwiftUI.** O Coordinator é um `ObservableObject` comum, então as regras de navegação são testadas sem interface (`DevicesCoordinatorTests`).
- **ViewModels.** O Coordinator cria o ViewModel da lista, para executar as ações que vêm do fluxo (favoritar pela bottom sheet, remover depois da confirmação). Os ViewModels não sabem nada de navegação.

### Injeção de dependência

O `DependencyContainer` é o único lugar que cria tipos concretos. O resto do app pede protocolos:

```swift
final class DeviceListViewModel: ObservableObject {
    @Injected(\.deviceRepository) private var repository   // any DeviceRepositoryProtocol
    @Injected(\.snackbar) private var snackbar             // any SnackbarServiceProtocol
    @Injected(\.networkMonitor) private var network        // any NetworkMonitorProtocol
}
```

- **`@Injected`** é um *property wrapper* que resolve a dependência uma vez, quando o ViewModel é criado.
- **No app**, ele lê `DependencyContainer.shared`: `live()` (Core Data em disco + API real) ou, com `-ui-testing`, o container de exemplo (banco em memória + "servidor" falso). Os previews usam o mesmo container de exemplo.
- **Nos testes**, o container é *task-local*: `DependencyContainer.$scoped.withValue(.mock(...)) { DeviceListViewModel() }`. Cada teste tem seus mocks sem mexer em estado global, então os testes podem rodar em paralelo.
- **As camadas de baixo** (repositório e serviços) recebem as dependências pelo `init`, montadas no container. Assim, cada dependência fica explícita na assinatura.

### Bibliotecas e ferramentas

O app **não usa bibliotecas de terceiros**. Tudo é da Apple. A única dependência externa é de teste ([swift-snapshot-testing](https://github.com/pointfreeco/swift-snapshot-testing), da Point-Free, com versão fixa), e ela não vai para o app.

| Uso | Framework |
|---|---|
| Interface | SwiftUI |
| Banco local | Core Data |
| Rede | URLSession (async/await) |
| Conectividade | Network (`NWPathMonitor`) |
| Logs | os (`Logger`) |
| Testes | Swift Testing (unidade, integração e snapshot) e XCTest/XCUITest (UI) |

Ferramentas de desenvolvimento: XcodeGen (gera o `.xcodeproj`), SwiftLint e SwiftFormat (qualidade de código) e GitHub Actions (CI).

### Telas

| Tela | Implementação |
|---|---|
| Dashboard | `NavigationStack` com título grande, `.searchable` (sempre visível, como no protótipo), chips, cards com menu kebab, *pull to refresh*, *swipe actions* (favoritar/remover) e botão "Adicionar" fixo |
| Menu de ações | *Bottom sheet* (`.sheet` + `presentationDetents`) com altura medida do conteúdo, para respeitar o Dynamic Type |
| Adicionar/Editar | Modal com X e "Salvar", seletor segmentado de tipo (só na criação), campos *outlined* do guia, foco que avança campo a campo e erros por campo |
| Informações | `List` agrupada com botões de copiar, favorito e editar na toolbar e remoção com confirmação. A tela acompanha o banco ao vivo e se fecha se o dispositivo for removido |
| Remover | `.alert` nativo com botão destrutivo (equivale ao modal do protótipo) |
| Feedback | Snackbar própria, já que o iOS não tem uma: some sozinha, é anunciada pelo VoiceOver e aparece também sobre o formulário aberto |

Estados tratados: carregando, lista vazia, sem favoritos, busca sem resultado e erro com "Tentar novamente". Quando já há dados salvos, uma falha de rede vira snackbar e a lista continua na tela.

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

### Fila de operações offline

Criar, editar e remover funcionam **sem conexão**:

1. A mudança é aplicada **no banco local na hora**, e o card ganha um ícone de "aguardando sincronização". Junto, ela entra numa fila persistida no Core Data (`PendingOperationRecord`).
2. Um dispositivo criado offline recebe um **id temporário** (`local-<UUID>`, gerado por `IDGeneratorProtocol`). Quando o servidor confirma a criação, o id é trocado pelo id real numa única gravação, e o favorito acompanha a troca.
3. Há **no máximo uma operação por dispositivo**, mescladas pela regra em `Models/PendingOperation.swift` (`PendingOperation.merge`):

   | Na fila | Nova ação | Resultado |
   |---|---|---|
   | criar | editar | criar, com os dados mais recentes |
   | criar | remover | nada: o servidor nunca fica sabendo |
   | editar | editar | editar, com os dados mais recentes |
   | editar | remover | remover |

4. Quando a conexão volta (`NWPathMonitor`), no *pull to refresh* e ao voltar para o app, a fila é enviada **em ordem**, **antes** de buscar a lista do servidor. Assim, dados do servidor nunca sobrescrevem mudanças ainda não enviadas. O sync também nunca toca em dispositivos com operação pendente.
5. **Erros transitórios** (sem conexão, timeout, 5xx, token) mantêm a fila. **Recusas** (409 duplicado, 400, 404) descartam aquela operação, desfazem o efeito local e avisam o usuário pelo nome do dispositivo.
6. Enquanto houver algo na fila, novas escritas também entram nela, mesmo online, para preservar a ordem.

Casos de corrida tratados (cada operação tem uma `revision`):
- o usuário edita o dispositivo enquanto a criação dele está a caminho do servidor: a edição vira um update no id real;
- o usuário remove o dispositivo nesse intervalo: entra na fila um delete do id real, para não deixar um registro órfão no servidor;
- dois syncs simultâneos (reconexão e *pull to refresh* ao mesmo tempo) são unificados por um `actor`, e nada é enviado duas vezes.

Só a falta de conexão **antes** do envio (`.offline`) leva uma escrita para a fila. Um **timeout** ou uma conexão perdida **no meio** da requisição mostram erro e **não** enfileiram, porque o servidor pode ter recebido a requisição, e repeti-la poderia duplicar o registro.

### Concorrência com Core Data

Objetos do Core Data nunca saem do contexto em que foram criados. As escritas passam por um único contexto em background, e por isso ficam serializadas. As leituras usam contextos curtos, e só valores `Device` (`Sendable`) atravessam threads. O modelo do Core Data é criado em código, não com `.xcdatamodeld`, para que o esquema fique legível no diff.

## Decisões técnicas e trade-offs

| Decisão | Motivo | Trade-off |
|---|---|---|
| iOS + SwiftUI, alvo iOS 16 | Exigido pelo case | Sem SwiftData e `@Observable` (iOS 17) → `ObservableObject` + Core Data |
| XcodeGen | O `.xcodeproj` não vai para o Git: sem conflitos de merge, projeto descrito em YAML legível | Um passo a mais para rodar (`xcodegen generate`) |
| MVVM por feature num único target, DesignSystem como módulo separado | Quem abre o projeto encontra cada tela com sua View e seu ViewModel, e as camadas ficam visíveis nas pastas | As fronteiras entre camadas são convenção (pastas e protocolos), não garantidas pelo compilador como seriam em módulos separados |
| Coordinator para a navegação | As telas não se conhecem; rotas testáveis sem UI; a lógica que antes estava espalhada (pilha, sheets, ação pendente da bottom sheet, alerta) fica num lugar só | Uma camada a mais para um app de 3 telas |
| DI com `@Injected` + container próprio | Sem bibliotecas; dependências trocáveis por mocks; container *task-local* nos testes | Uma dependência não registrada só aparece em execução, não na compilação (mitigado: o container tem todos os campos obrigatórios) |
| Snapshots só de componentes, sem controles do sistema | Imagens estáveis entre versões do iOS (testado no 26.0 e no 26.3) | Barra de navegação e seletor de tipo não são comparados por imagem; os testes de UI cobrem o funcionamento deles |
| Testes de unidade no simulador | Tudo num target só, com Swift Testing em paralelo | Mais lentos que testes no macOS (~2 min no CI) |
| Swift 6 + concorrência estrita | Erros de concorrência viram erros de compilação | Exige cuidado com Core Data (objetos não-`Sendable`) |
| Exceção de ATS só para o host da API | A API do case é HTTP puro | Tráfego sem TLS; em produção seria HTTPS |
| Core Data (não Realm/GRDB) | Nativo, sem dependências e listado no case | API mais verbosa; exige disciplina de contexto com Swift 6 |
| Filtro e busca em memória (não `NSPredicate`) | Regra pura em `Models`, testável sem banco; volume pequeno de dados | Com milhares de dispositivos, migraria para predicates/paginação |
| Fila offline com mescla por dispositivo | O usuário não perde o que fez sem conexão, e o servidor recebe só o estado final | Mais estados para testar; a duplicidade (409) só aparece quando a conexão volta |
| Modelo Core Data em código, sem versões | O esquema fica legível no diff e não depende de editor visual | Sem migração: se o esquema mudar, o banco local é recriado (os dispositivos voltam no sync, mas favoritos e fila antigos se perdem) |
| Cores do guia em fundos e ícones, tons mais escuros em textos | O verde `#00B26B` (2,8:1) e o cinza `#9DB3BD` (2,2:1) não atingem o contraste mínimo de 4,5:1 para texto | Textos verdes e cinzas ficam um pouco mais escuros que no protótipo (`#007A4A`, `#5F7379`) |
| Tema escuro derivado | O guia não define tema escuro | As cores escuras são uma proposta minha |
| SF Pro e SF Symbols no lugar de Open Sans e dos ícones do guia | Dynamic Type, acessibilidade e aparência nativa | Diferença visual pequena em relação ao protótipo |

Notas da análise da API e do protótipo: [docs/discovery.md](docs/discovery.md).

## Pendências e melhorias

**Pendente / limitações conhecidas**
- Se a fila offline já tem alguma operação (por exemplo, depois de um erro 5xx), novas escritas feitas com conexão também entram na fila e só são enviadas no próximo *pull to refresh*, na volta do app para o primeiro plano ou na próxima reconexão. Enviá-las sozinhas em segundo plano exigiria um canal para avisar a tela sobre recusas, e preferi não descartar mudanças sem avisar o usuário.
- A senha dos dispositivos é guardada em texto no Core Data, como a API devolve. Num produto real ela iria para o Keychain ou nem seria armazenada.
- Se a tela de Informações de um dispositivo criado offline estiver aberta no momento em que ele é sincronizado, ela fecha, porque o id muda.
- Textos fixos em pt-BR, sem String Catalog.

**O que eu faria com mais tempo**
- Versionar o modelo do Core Data (`.xcdatamodeld` com migrações leves) antes da primeira versão publicada.
- Mover a sincronização para `BGAppRefreshTask`, para enviar a fila mesmo com o app em segundo plano.
- Snapshots também das telas inteiras, com barra de navegação: exigiria fixar exatamente a mesma versão do iOS no CI e na máquina de quem grava as imagens.
- Telemetria de erros de sync, para descobrir recusas que hoje só o usuário vê.
- Paginação e busca no servidor, caso a lista cresça muito.
