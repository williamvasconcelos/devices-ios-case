# Descoberta (Fase 0)

Notas levantadas antes de escrever código: o contrato real da API e o que o protótipo pede. Elas explicam várias decisões do README.

## API

Base: `http://squadapps.ddns-intelbras.com.br:37025` · OpenAPI em `/api-json` · Swagger em `/api` · Auth: `Authorization: Bearer <token>`.

São **dois recursos independentes**, não existe um endpoint único de "dispositivos":

| Recurso | Rotas | Campos (todos obrigatórios) | Regras |
|---|---|---|---|
| Vídeo `/video-devices` | `GET` lista · `GET /{id}` · `POST` · `PATCH /{id}` · `DELETE /{id}` | `name`, `serial`, `username`, `password` | `409` se o serial já existir |
| Alarme `/alarm-centrals` | idem | `name`, `macAddress`, `password` | MAC = 12 hex **sem separadores**; senha = **4 ou 6 dígitos**; `409` se o MAC já existir |

- `id` é UUID gerado pelo servidor. Lista: `{ "count": n, "data": [...] }`.
- `PATCH` exige o corpo completo (o DTO de update tem os mesmos campos obrigatórios).
- Os dados são isolados por token (a conta começou vazia).

Comportamento observado (GET reais, 27/11):

| Situação | Status | Corpo |
|---|---|---|
| Sem token / token inválido | `401` (a doc diz 403) | `{"statusCode":401,"message":"Unauthorized"}` |
| `id` inexistente | `404` | `{"statusCode":404,"message":"Video Device not found.","error":"Not Found"}` |
| `id` malformado | `500` | `{"statusCode":500,"message":"Internal server error"}` |

### Verificado com os testes de contrato (`LiveAPITests`, 27/11)

Criar → listar → editar → duplicar (409) → remover → remover de novo (404) funcionou como esperado nos dois recursos. A conta ficou vazia ao final.

**Erro de validação (`400`)**: formato NestJS, com `message` como **array** de strings:

```json
{"statusCode":400,"message":["macAddress must be a hexadecimal number","macAddress must be longer than or equal to 12 characters","password must be longer than or equal to 4 characters"],"error":"Bad Request"}
```

**Limites que a documentação não traz** (agora validados no app, em `DeviceDraft.Limits`):

| Campo | Limite |
|---|---|
| `serial` | máx. **13** caracteres |
| `name`, `username`, `password` (vídeo) | máx. **200** caracteres |

## Protótipo (Figma)

Wireframes 360×800 em Material 3 (Android). Telas: lista (Todos/Favoritos/Câmeras/Alarmes), menu de ações em bottom sheet, novo/editar (por tipo), informações, modal de remoção e snackbars.

Style guide: Open Sans 400/600; paleta clara com 12 cores (primária `#00B26B`, texto `#253B40`, erro `#D72736`, snackbar `#1A1B1D`…); ícones de linha 24 px; campo outlined com estados vazio/preenchido/erro/foco. **Não define tema escuro.**

### Divergências entre o design, o texto do case e a API

1. O MAC aparece formatado (`A0:B1:C2:D3:E4:F5`), mas a API usa sem separadores → armazenar cru, exibir formatado, aceitar ambos na digitação.
2. "Ativo" na tela de informações não existe na API → omitido.
3. A tela de informações do alarme mostra "Tipo: Vídeo" (erro de cópia) → exibimos "Alarme".
4. Editar não tem seletor de tipo → o tipo é imutável depois da criação.
5. Informações não mostra a senha → a senha só aparece (mascarada) no formulário de edição.
6. O texto do case lista as ações da bottom sheet começando por "Editar dispositivo"; o protótipo mostra Informações, Editar, Marcar/Desmarcar favorito e Remover → seguimos a ordem do protótipo, que é a referência visual.
