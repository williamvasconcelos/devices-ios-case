# Dispositivos — case técnico iOS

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
- MVVM em 4 módulos Swift Package (Domain, Data, Presentation, DesignSystem) com Swift 6 e concorrência estrita.
- 121 testes de unidade e integração (rodam em cerca de 0,5 s com `swift test`), 6 testes de UI e testes de contrato opcionais contra a API real, que revelaram limites que a documentação da API não traz.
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

```bash
# Domain, Data e Presentation no macOS, sem simulador (~0,5 s)
cd Packages/DevicesKit && swift test

# Tudo, incluindo os testes de UI, no simulador
xcodebuild test -project Devices.xcodeproj -scheme Devices \
  -destination 'platform=iOS Simulator,name=iPhone 16'

# Opcional: testes de contrato contra a API real (criam e apagam registros de teste)
cd Packages/DevicesKit && LIVE_API_TOKEN=<token> swift test --filter LiveAPITests
```

| Camada | O que é testado | Como |
|---|---|---|
| Domain | Validação (incluindo os limites descobertos na API), MAC, filtros, regras de mescla da fila offline | Testes puros |
| Data | Mapeamento da API e dos erros (com as respostas reais), Core Data (favoritos sobrevivem ao sync, fila offline, troca de id temporário) e repositório | HTTP simulado + Core Data real em `/dev/null` |
| Presentation | Estados das telas, mensagens, validação por campo, reconexão | Repositório e rede falsos |
| UI | Listar, validar, criar, favoritar, remover com confirmação e criar offline | XCUITest com um "servidor" em memória (`-ui-testing`) |
| Contrato | CRUD completo, 409, 404, formato do 400 e limites de tamanho | API real, opcional (`LIVE_API_TOKEN`) |

Para abrir o app com dados de exemplo, sem rede, adicione `-ui-testing` aos argumentos de execução do esquema. Variações: `-ui-testing-empty` e `-ui-testing-offline`.

### Qualidade de código

```bash
swiftlint lint --strict
swiftformat --lint .     # ou `swiftformat .` para corrigir
```

O SwiftLint também roda como build phase no Xcode. O CI (GitHub Actions) roda lint, os testes do pacote e build + testes no simulador.

## Arquitetura

MVVM com camadas separadas em módulos Swift Package locais:

```
App            Views SwiftUI + AppContainer (composition root / injeção de dependência)
 ├── Presentation   ViewModels (ObservableObject) e textos para o usuário — sem SwiftUI
 ├── DesignSystem   cores, espaçamentos e componentes do style guide
 ├── Data           API (URLSession), Core Data, Repository, sincronização
 └── Domain         entidades, regras de validação/filtro e contratos (protocolos)
```

- **Domain** não conhece rede, banco nem UI: as regras de negócio são testadas isoladamente.
- **Data** implementa os contratos do Domain.
- **Presentation** contém os ViewModels. Eles não importam SwiftUI, então os testes rodam com `swift test` no Mac, sem simulador.
- **App** só conhece abstrações, com uma exceção: o `AppContainer`, o único lugar que cria tipos concretos. Isso é injeção de dependência com container próprio, sem bibliotecas. Previews e testes de UI usam o mesmo container com um store em memória e um "servidor" falso.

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
2. Um dispositivo criado offline recebe um **id temporário** (`local-<UUID>`). Quando o servidor confirma a criação, o id é trocado pelo id real numa única gravação, e o favorito acompanha a troca.
3. Há **no máximo uma operação por dispositivo**, mesclada pelas regras do Domain (`PendingOperation.merge`):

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
| Fila offline com mescla por dispositivo | O usuário não perde o que fez sem conexão, e o servidor recebe só o estado final | Mais estados para testar; a duplicidade (409) só aparece quando a conexão volta |
| Modelo Core Data em código, sem versões | `swift test` roda sem Xcode e o esquema fica legível no diff | Sem migração: se o esquema mudar, o banco local é recriado (os dispositivos voltam no sync, mas favoritos e fila antigos se perdem) |
| Cores do guia em fundos e ícones, tons mais escuros em textos | O verde `#00B26B` (2,8:1) e o cinza `#9DB3BD` (2,2:1) não atingem o contraste mínimo de 4,5:1 para texto | Textos verdes e cinzas ficam um pouco mais escuros que no protótipo (`#007A4A`, `#5F7379`) |
| Tema escuro derivado | O guia não define tema escuro | As cores escuras são uma proposta minha |
| SF Pro e SF Symbols no lugar de Open Sans e dos ícones do guia | Dynamic Type, acessibilidade e aparência nativa | Diferença visual pequena em relação ao protótipo |

Notas da análise da API e do protótipo: [docs/discovery.md](docs/discovery.md).

## Pendências e melhorias

**Pendente / limitações conhecidas**
- O CI no GitHub Actions está configurado (lint, testes do pacote, build e testes no simulador), mas ainda não rodou: no repositório privado o GitHub não inicia os jobs por uma pendência de cobrança na conta ("recent account payments have failed or your spending limit needs to be increased"). Não é um problema do workflow, e ele roda sem custo num repositório público. Lint e todos os testes passam localmente.
- Se a fila offline já tem alguma operação (por exemplo, depois de um erro 5xx), novas escritas feitas com conexão também entram na fila e só são enviadas no próximo *pull to refresh*, na volta do app para o primeiro plano ou na próxima reconexão. Enviá-las sozinhas em segundo plano exigiria um canal para avisar a tela sobre recusas, e preferi não descartar mudanças sem avisar o usuário.
- A senha dos dispositivos é guardada em texto no Core Data, como a API devolve. Num produto real ela iria para o Keychain ou nem seria armazenada.
- Se a tela de Informações de um dispositivo criado offline estiver aberta no momento em que ele é sincronizado, ela fecha, porque o id muda.
- Textos fixos em pt-BR, sem String Catalog.

**O que eu faria com mais tempo**
- Versionar o modelo do Core Data (`.xcdatamodeld` com migrações leves) antes da primeira versão publicada.
- Mover a sincronização para `BGAppRefreshTask`, para enviar a fila mesmo com o app em segundo plano.
- Testes de snapshot das telas, em claro e escuro, com o maior tamanho de fonte.
- Telemetria de erros de sync, para descobrir recusas que hoje só o usuário vê.
- Paginação e busca no servidor, caso a lista cresça muito.
