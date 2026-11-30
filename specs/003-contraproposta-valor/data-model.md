# Data Model: Contraproposta de valor na candidatura

Complementa os modelos da 001 e da 002. Só os campos novos ou com regra nova são descritos.
Valores sempre em centavos (int); exibição com `DataCivil.formatarValor` (R$ 1.250,00).

## Firestore

### `requests/{requestId}` (pedido)

| Campo | Tipo | Antes | Agora |
|---|---|---|---|
| `valorCentavos` | int > 0 | valor do pedido, editável enquanto aberto ou em andamento | **valor original**; editável só com `estado == 'aberto'` e `totalCandidaturas == 0` (FR-021); nunca muda no aceite |
| `valorAcordadoCentavos` | int > 0 ou null | — | **novo**; null na criação; gravado uma única vez no aceite: valor da contraproposta aceita ou `valorCentavos` (FR-008, FR-010, FR-013); imutável depois |
| `totalCandidaturas` | int ≥ 0 | — | **novo**; 0 na criação; +1 em cada candidatura, na mesma transação (research D3, D5) |

Pedidos antigos sem os campos novos: `totalCandidaturas` ausente vale 0 e `valorAcordadoCentavos`
ausente vale "igual ao original" (`Pedido.valorVigenteCentavos`).

### `requests/{requestId}/applications/{providerUid}` (candidatura)

Antes: `prestadorUid`, `estado`, `criadaEm`, `atualizadaEm`.

| Campo | Tipo | Quem grava | Regra |
|---|---|---|---|
| `prestadorUid` | string | prestador, no create | `== providerUid == request.auth.uid` (sem mudança) |
| `estado` | `'pendente'` \| `'aceita'` \| `'recusada'` | prestador cria `pendente`; contratante muda | ver transições |
| `valorOriginalCentavos` | int | prestador, no create | **novo**; `== get(pedido).valorCentavos`; imutável |
| `pedidoTitulo` | string | prestador, no create | **novo**; `== get(pedido).titulo`; imutável (research D6) |
| `contrapropostaCentavos` | int > 0 ou null | prestador, só no create | **novo**; se não for null: `!= valorOriginalCentavos`; imutável |
| `contrapropostaEstado` | `'enviada'` \| `'aceita'` \| `'recusada'` ou null | prestador cria (`'enviada'` ou null); contratante muda | **novo**; null se e só se `contrapropostaCentavos` for null |
| `criadaEm`, `atualizadaEm` | timestamp | — | sem mudança |

Candidaturas antigas: sem `valorOriginalCentavos`, `pedidoTitulo` e contraproposta. O DTO lê
`valorOriginalCentavos` ausente como null, e o domínio usa o valor do pedido.

Subdocumentos `private/contact` e `private/foto` da candidatura: sem mudança (002).

### Exemplo

Pedido de R$ 100,00 com duas candidaturas, a de `p1` com contraproposta de R$ 120,00:

```text
requests/r1                       { estado: 'aberto', valorCentavos: 10000,
                                    valorAcordadoCentavos: null, totalCandidaturas: 2, ... }
requests/r1/applications/p1       { prestadorUid: 'p1', estado: 'pendente',
                                    valorOriginalCentavos: 10000, pedidoTitulo: 'Pintar muro',
                                    contrapropostaCentavos: 12000, contrapropostaEstado: 'enviada' }
requests/r1/applications/p2       { prestadorUid: 'p2', estado: 'pendente',
                                    valorOriginalCentavos: 10000, pedidoTitulo: 'Pintar muro',
                                    contrapropostaCentavos: null, contrapropostaEstado: null }
```

Depois de o contratante aceitar a contraproposta de `p1`:

```text
requests/r1                       { estado: 'em_andamento', prestadorEscolhidoUid: 'p1',
                                    valorCentavos: 10000, valorAcordadoCentavos: 12000, ... }
requests/r1/applications/p1       { estado: 'aceita',   contrapropostaEstado: 'aceita', ... }
requests/r1/applications/p2       { estado: 'recusada', contrapropostaEstado: null, ... }
```

## Transições

### Candidatura × contraproposta (só pelo contratante, pedido aberto e válido)

| Operação | `estado` | `contrapropostaEstado` | Pedido |
|---|---|---|---|
| Aceitar pela contraproposta | `pendente` → `aceita` | `enviada` → `aceita` | `aberto` → `em_andamento`; `valorAcordadoCentavos = contrapropostaCentavos` |
| Aceitar pelo valor original | `pendente` → `aceita` | `enviada` → `recusada`; `recusada` ou null sem mudança | `aberto` → `em_andamento`; `valorAcordadoCentavos = valorCentavos` |
| Recusar contraproposta | `pendente` (sem mudança) | `enviada` → `recusada` | sem mudança |
| Recusar prestador | `pendente` → `recusada` | `enviada` → `recusada`; senão sem mudança | sem mudança (continua aberto) |
| Recusada pelo aceite de outra | `pendente` → `recusada` | `enviada` → `recusada`; senão sem mudança | mesmo aceite |

Não há transição a partir de `aceita` ou `recusada`, nem de `contrapropostaEstado` `aceita` ou
`recusada` (aceitar uma contraproposta recusada é negado; cenário 6 da História 2).

### Pedido

Sem estados novos. `valorAcordadoCentavos` muda de null para valor somente na transição
`aberto → em_andamento`.

## Domínio (Dart)

`lib/features/candidaturas/domain/`

- `enum EstadoContraproposta { enviada, aceita, recusada }`
- `class Contraproposta { final int valorCentavos; final EstadoContraproposta estado; }`
- `Candidatura` ganha `int? valorOriginalCentavos`, `String? pedidoTitulo` e
  `Contraproposta? contraproposta`; `copyWith` passa a aceitar `contraproposta`.
- `ContrapropostaValidator.validar({required String texto, required int valorOriginalCentavos})`
  devolve `({int? centavos, String? erro})` (research D7).
- `CandidaturaService`: `candidatar(..., int? contrapropostaCentavos)`,
  `aceitar(..., required bool pelaContraproposta)`, `recusarContraproposta(...)`,
  `recusar(...)` e `listarMinhas({required Conta prestador})`.
- `CandidaturaRepository`: mesmas operações; `candidatar` grava contraproposta, título, valor
  original e incremento do contador na mesma transação; `listarDoPrestador({prestadorUid})`.

`lib/features/pedidos/domain/`

- `Pedido` ganha `int? valorAcordadoCentavos` e `int totalCandidaturas` (padrão 0), com os getters
  `valorVigenteCentavos` (`valorAcordadoCentavos ?? valorCentavos`) e `valorTravado`
  (`estado != aberto || totalCandidaturas > 0`).
- `PedidoService.atualizar` recusa mudança de `valorCentavos` quando `valorTravado`, com erro no
  campo: "O valor não pode mais ser mudado porque o pedido já recebeu candidaturas."
- `PedidoDto` lê os dois campos novos e grava `totalCandidaturas: 0` e
  `valorAcordadoCentavos: null` na criação.

## Validação (resumo)

| Regra | Domínio | `firestore.rules` |
|---|---|---|
| Contraproposta > 0, inteiro em centavos | `ContrapropostaValidator` | `is int && > 0` |
| Até duas casas decimais | `ContrapropostaValidator` (texto) | implícito (centavos inteiros) |
| Diferente do original | `ContrapropostaValidator` | `!= valorOriginalCentavos` |
| Só no create, só o dono | `CandidaturaService.candidatar` | create com `request.auth.uid == providerUid`; update só pelo contratante |
| Pedido aberto | `CandidaturaService` (`_pedidoDisponivel`) | `isOpenAndValid(get(pedido))` |
| Valor acordado coerente | `CandidaturaService.aceitar` | `getAfter(candidatura)` no ramo de aceite |
| Valor travado | `PedidoService.atualizar` | ramo `mayEdit` |
