# Contrato de segurança do Firestore — 003

Complementa os contratos de `specs/001-cadastro-e-pedidos/contracts/firestore-security.md` e
`specs/002-perfil-e-avaliacoes/contracts/firestore-security.md`. Os trechos são o contrato que
`firestore.rules` deve cumprir; a redação final sai na implementação e é conferida por
`test/firestore_rules_003_test.dart`.

## Princípios mantidos

- `match /{document=**}` continua negando tudo.
- `allow get` e `allow list` **separados** em `requests`, em `applications` (hoje juntos como
  `allow get, list`, separados nesta funcionalidade) e na regra recursiva nova.
- Nenhuma regra de `list` usa `request.time` (a de `requests` continua sem `validForToday`).
- `mayEdit` e `mayManage` continuam como estão: edição só pelo contratante (002 FR-029) e
  cancelamento pelas partes.
- Regras de foto da 002 (`users/{uid}/private/foto`, `applications/{uid}/private/foto`,
  `fotos/{contratanteUid}`) e de contato da 001 **não mudam**.

## Funções auxiliares novas

```text
function applicationPath(requestId, uid)
  = /databases/$(database)/documents/requests/$(requestId)/applications/$(uid)

// Contraproposta no create: ausente (null/null) ou válida e 'enviada' (FR-004).
function contrapropostaValida(d)
  = (d.contrapropostaCentavos == null && d.contrapropostaEstado == null)
    || (d.contrapropostaCentavos is int
        && d.contrapropostaCentavos > 0
        && d.contrapropostaCentavos != d.valorOriginalCentavos
        && d.contrapropostaEstado == 'enviada')

// Recusa de candidatura: contraproposta 'enviada' vira 'recusada'; outra fica igual (FR-011).
function contrapropostaRecusadaSeEnviada()
  = (resource.data.get('contrapropostaEstado', null) == 'enviada'
       && request.resource.data.contrapropostaEstado == 'recusada')
    || (resource.data.get('contrapropostaEstado', null) != 'enviada'
       && request.resource.data.get('contrapropostaEstado', null)
          == resource.data.get('contrapropostaEstado', null))

// Valor acordado no aceite (FR-008, FR-010, FR-013).
function valorAcordadoConfere(requestId, novo, antigo) {
  let c = getAfter(applicationPath(requestId, novo.prestadorEscolhidoUid)).data;
  return (c.get('contrapropostaEstado', null) == 'aceita'
            && novo.valorAcordadoCentavos == c.contrapropostaCentavos)
    || (c.get('contrapropostaEstado', null) != 'aceita'
            && novo.valorAcordadoCentavos == antigo.valorCentavos);
}
```

## `requests/{requestId}`

| Operação | Mudança |
|---|---|
| get, list | sem mudança |
| create | chaves permitidas ganham `totalCandidaturas` e `valorAcordadoCentavos`; exige `totalCandidaturas == 0` e `valorAcordadoCentavos == null` |
| update — edição (`mayEdit`) | lista de campos **sem** `totalCandidaturas` e `valorAcordadoCentavos`; além disso, `valorCentavos` igual ao anterior **ou** (`resource.data.estado == 'aberto'` e `resource.data.get('totalCandidaturas', 0) == 0`) (FR-021) |
| update — cancelamento (`mayManage`) | sem mudança |
| update — **contador (novo)** | `isProfile('prestador')`, `isOpenAndValid(resource.data)`, `affectedKeys().hasOnly(['totalCandidaturas'])`, novo valor `== resource.data.get('totalCandidaturas', 0) + 1`, `!exists(applicationPath(requestId, request.auth.uid))` e `existsAfter(applicationPath(requestId, request.auth.uid))` |
| update — aceite | como hoje, mais: `affectedKeys` inclui `valorAcordadoCentavos`; `resource.data.get('valorAcordadoCentavos', null) == null`; `request.resource.data.valorAcordadoCentavos is int`; `valorAcordadoConfere(requestId, request.resource.data, resource.data)`. Continua exigindo `estado == 'aberto'` válido, `prestadorEscolhidoUid == null` antes e candidatura escolhida `'aceita'` depois (D5) |
| update — concluir | sem mudança |
| delete | negado |

O valor original (`valorCentavos`) não está entre os campos do ramo de aceite, então o aceite não
o altera (FR-016 d).

## `requests/{requestId}/applications/{providerUid}`

| Operação | Regra |
|---|---|
| get | prestador dono **ou** contratante do pedido (igual a hoje, agora em linha própria) |
| list | prestador dono **ou** contratante do pedido (linha própria) |
| create | como hoje (dono, perfil prestador, `isOpenAndValid(get(pedido))`, `estado == 'pendente'`, datas `== request.time`), mais: chaves `hasOnly` e `hasAll` de `prestadorUid`, `estado`, `criadaEm`, `atualizadaEm`, `valorOriginalCentavos`, `pedidoTitulo`, `contrapropostaCentavos`, `contrapropostaEstado`; `valorOriginalCentavos == get(pedido).valorCentavos`; `pedidoTitulo == get(pedido).titulo`; `contrapropostaValida(request.resource.data)`; `getAfter(pedido).data.totalCandidaturas == get(pedido).data.get('totalCandidaturas', 0) + 1` |
| update | só o contratante do pedido; `resource.data.estado == 'pendente'`; `affectedKeys().hasOnly(['estado', 'contrapropostaEstado', 'atualizadaEm'])`; `atualizadaEm == request.time`; e **um** dos ramos abaixo |
| delete | negado |

Ramos de `update`:

1. **Aceite**: `estado == 'aceita'`; `getAfter(pedido)` em andamento com
   `prestadorEscolhidoUid == providerUid`; contraproposta igual à anterior **ou**
   (`'enviada'` antes e `'aceita'` ou `'recusada'` depois).
2. **Recusada pelo aceite de outra**: `estado == 'recusada'`; `getAfter(pedido)` em andamento com
   `prestadorEscolhidoUid != providerUid`; `contrapropostaRecusadaSeEnviada()`.
3. **Recusar prestador (novo)**: `estado == 'recusada'`; `isOpenAndValid(get(pedido))` e
   `getAfter(pedido).data.estado == 'aberto'`; `contrapropostaRecusadaSeEnviada()`.
4. **Recusar contraproposta (novo)**: `estado == 'pendente'`; `isOpenAndValid(get(pedido))`;
   `'enviada'` antes e `'recusada'` depois.

Como `valorOriginalCentavos`, `pedidoTitulo` e `contrapropostaCentavos` ficam fora de
`affectedKeys`, ninguém os altera depois do create. Como o `update` exige o contratante, o
prestador não muda nada na própria candidatura depois de criada (FR-003, FR-016 a).

Subcoleções `private/contact` e `private/foto`: sem mudança.

## Regra recursiva nova (Minhas candidaturas)

```text
match /{path=**}/applications/{providerUid} {
  allow list: if signedIn() && resource.data.prestadorUid == request.auth.uid;
}
```

Sem `allow get`, sem escrita e sem `request.time`. A consulta do app filtra
`where('prestadorUid', isEqualTo: uid)`, então a regra é provável para toda a consulta.

## Índices (`firestore.indexes.json`)

```json
"fieldOverrides": [
  {
    "collectionGroup": "applications",
    "fieldPath": "prestadorUid",
    "indexes": [
      { "order": "ASCENDING", "queryScope": "COLLECTION" },
      { "order": "ASCENDING", "queryScope": "COLLECTION_GROUP" }
    ]
  }
]
```

## Matriz de garantias (FR-016)

| Garantia | Onde |
|---|---|
| (a) prestador só registra a contraproposta da própria candidatura, no create, com valor válido | create de `applications` (`providerUid == auth.uid`, `contrapropostaValida`); update só do contratante |
| (a) prestador não altera outros dados do pedido | ramo contador: só `totalCandidaturas` +1, atrelado à criação da própria candidatura |
| (b) só o contratante muda o estado da contraproposta e define o valor acordado | update de `applications` e ramo de aceite do pedido exigem o contratante |
| (c) pedido não aberto não recebe candidatura nem contraproposta | `isOpenAndValid(get(pedido))` no create |
| (d) valor original não muda no aceite nem após a primeira candidatura | aceite sem `valorCentavos` em `affectedKeys`; ramo `mayEdit` com a trava |
| Aceites simultâneos | aceite exige `estado == 'aberto'` e `prestadorEscolhidoUid == null` em `resource` |
| FR-017 visibilidade | get e list de `applications` só para dono e contratante; recursiva só para o dono |

## Limite de leituras

A transação da candidatura avalia regras em até 5 documentos distintos (`users/{uid}`, o pedido,
a candidatura, `users/{uid}/private/foto` e o pedido depois). Fica abaixo do limite de 20 acessos
por operação em lote.
