# Implementation Plan: Contraproposta de valor na candidatura

**Branch**: `003-contraproposta-valor` | **Date**: 2026-11-29 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/003-contraproposta-valor/spec.md`

## Summary

O prestador pode propor um valor diferente do oferecido, uma única vez, no próprio envio da
candidatura. A proposta fica em campos da candidatura (`contrapropostaCentavos`,
`contrapropostaEstado`), junto com uma cópia do valor original e do título do pedido. O pedido
mantém `valorCentavos` como valor original e ganha `valorAcordadoCentavos`, gravado uma única vez
na transação do aceite, e `totalCandidaturas`, incrementado na transação da candidatura. Esse
contador trava o valor após a primeira candidatura e fecha a corrida do aceite. O contratante
aceita pela proposta ou pelo valor original, recusa só a proposta ou recusa o prestador. O
prestador acompanha tudo numa seção nova "Minhas candidaturas" em Meus pedidos, alimentada por uma
consulta de grupo de coleções. `firestore.rules` impõe todas as garantias, sem Cloud Functions (ver
[research.md](research.md)).

## Technical Context

**Language/Version**: Dart 3.13 (null safety), Flutter estável

**Primary Dependencies**: Provider, go_router, firebase_core, firebase_auth, cloud_firestore,
image_picker, characters (todas já existentes). **Nenhuma dependência nova.**

**Storage**: Cloud Firestore. Campos novos em `requests` e `applications`; uma regra recursiva de
`list` e um `fieldOverride` de índice para `applications.prestadorUid` (grupo de coleções).

**Testing**: `flutter test` com `FakeCandidaturaRepository` e `FakePedidoRepository` estendidos;
testes de widget; teste estático de `firestore.rules` (`test/firestore_rules_003_test.dart`) e de
`firestore.indexes.json`

**Target Platform**: Android e iOS; web para desenvolvimento

**Project Type**: mobile-app

**Performance Goals**: candidaturas e Minhas candidaturas visíveis em até 2 s em conexão móvel
comum; aceite concluído em até 3 s, incluindo até 3 tentativas da transação

**Constraints**: toda garantia do FR-016 também em `firestore.rules`; `allow get` e `allow list`
separados; sem `request.time` em regra de `list`; `mayEdit`, `mayManage` e as regras de foto da
002 preservadas; valores em centavos inteiros, nunca `double`

**Scale/Scope**: 1 tela nova (Candidatar-se), 3 telas alteradas (Candidaturas, Meus pedidos,
Gerenciar); 2 campos novos no pedido e 4 na candidatura

## Precedência sobre a 001 e a 002

| Ponto | Antes | 003 (prevalece) |
|---|---|---|
| Valor do pedido | 001 FR-006: valor único, editável enquanto aberto ou em andamento | `valorCentavos` é o original e fica travado a partir da primeira candidatura; `valorAcordadoCentavos` é definido no aceite |
| Aceite | 001 FR-017/FR-022: aceitar uma candidatura recusa as demais | Aceite escolhe também o valor (proposta ou original); o contratante também pode recusar só a proposta ou recusar um prestador com o pedido aberto |
| Candidatar-se | 001: botão direto na lista | Tela Candidatar-se, com proposta opcional |
| Meus pedidos do prestador | 001/002: só pedidos em que foi escolhido | Também "Minhas candidaturas", com o estado da proposta |

Continuam iguais: 002 FR-029 (o prestador escolhido só vê e cancela), 002 FR-020 (foto só depois
do aceite) e os contatos da 001.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Princípio | Situação | Como o plano atende |
|---|---|---|
| I. Simplicidade e legibilidade | ✅ | Tudo em `candidaturas` e `pedidos`, nas camadas `data`, `domain` e `presentation`; nomes do domínio em português (`Contraproposta`, `valorAcordadoCentavos`); campos simples em vez de subcoleção (D1) |
| II. Teste primeiro | ✅ | Cada tarefa começa por teste com fakes; o teste estático das regras é escrito antes de editar `firestore.rules`; nenhum teste usa o Firebase real |
| III. Dependências justificadas | ✅ | Nenhuma nova; parse de valor em Dart puro (D7), sem `intl` |
| IV. Comunicação clara em português | ✅ | Mensagens em [contracts/telas-e-rotas.md](contracts/telas-e-rotas.md) e research D7; valores em R$ no formato brasileiro |
| V. Privacidade e contato protegido | ✅ | Proposta legível só pelo dono e pelo contratante; consulta recursiva só das próprias candidaturas; a cópia do título evita abrir pedidos encerrados a candidatos (D6); foto e contato inalterados |
| Restrições (repositórios, estados de lista) | ✅ | Widgets só falam com os controllers; Candidaturas, Minhas candidaturas e Candidatar-se têm estados de carregando, vazio e erro |
| Fluxo (spec manda, `flutter test` e `flutter analyze`) | ✅ | Escopo limitado à spec 003; deploy de regras e `git push` pedem confirmação |

**Re-check pós-design**: sem violações. Ponto de atenção registrado em research D3: o prestador
escreve `totalCandidaturas` no pedido (+1, só junto com a própria candidatura). É mais que "só o
campo da própria contraproposta", pedido pelo usuário, mas é a única forma de o servidor travar o
valor sem Functions. A escrita é limitada a esse campo.

## Project Structure

### Documentation (this feature)

```text
specs/003-contraproposta-valor/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   ├── firestore-security.md
│   └── telas-e-rotas.md
├── checklists/requirements.md
└── tasks.md             # gerado por $speckit-tasks
```

### Source Code (repository root)

```text
lib/
├── core/router.dart                               # rota /pedidos/:pedidoId/candidatar (só prestador)
├── features/
│   ├── candidaturas/
│   │   ├── data/firestore_candidatura_repository.dart   # create com proposta + contador; aceite com valor;
│   │   │                                                # recusas; listarDoPrestador (collectionGroup); retry D5
│   │   ├── domain/
│   │   │   ├── candidatura.dart                   # + valorOriginalCentavos, pedidoTitulo, contraproposta
│   │   │   ├── contraproposta.dart                # NOVO: Contraproposta, EstadoContraproposta
│   │   │   ├── contraproposta_validator.dart      # NOVO (D7)
│   │   │   ├── candidatura_repository.dart        # operações novas
│   │   │   └── candidatura_service.dart           # candidatar(proposta), aceitar(pelaContraproposta),
│   │   │                                          # recusarContraproposta, recusar, listarMinhas
│   │   └── presentation/
│   │       ├── candidatura_controller.dart        # estados de Minhas candidaturas e das ações
│   │       ├── candidatar_page.dart               # NOVA
│   │       ├── valores_da_candidatura.dart        # NOVO: valores lado a lado, acessível
│   │       └── revisar_candidaturas_page.dart     # ações e confirmações novas
│   └── pedidos/
│       ├── data/pedido_dto.dart                   # campos novos
│       ├── domain/pedido.dart                     # valorAcordadoCentavos, totalCandidaturas, getters
│       ├── domain/pedido_service.dart             # trava do valor
│       └── presentation/
│           ├── lista_pedidos_page.dart            # "Candidatar-se" → push da tela nova
│           ├── meus_pedidos_page.dart             # seção Minhas candidaturas; valor acordado
│           ├── pedido_card.dart                   # valor oferecido e acordado
│           └── gerenciar_pedido_page.dart         # valor somente leitura quando travado
test/
├── support/fakes/fake_repositories.dart           # fakes estendidos
├── features/candidaturas/domain/contraproposta_validator_test.dart
├── features/candidaturas/domain/candidatura_service_test.dart
├── features/candidaturas/presentation/candidatar_page_test.dart
├── features/candidaturas/presentation/revisar_candidaturas_page_test.dart
├── features/pedidos/domain/pedido_edicao_test.dart
├── features/pedidos/presentation/meus_pedidos_page_test.dart
├── features/pedidos/presentation/gerenciar_pedido_page_test.dart
├── features/pedidos/data/firestore_index_configuration_test.dart
├── core/rotas_por_perfil_test.dart                # /candidatar só prestador
└── firestore_rules_003_test.dart                  # NOVO, estático
firestore.rules
firestore.indexes.json
```

**Structure Decision**: Projeto Flutter único organizado por funcionalidade, como na 001 e na 002.
A contraproposta é parte da candidatura (`candidaturas`). Os valores original e acordado são do
pedido (`pedidos`). Não há pasta nova de funcionalidade.

## Fases de implementação (resumo para `$speckit-tasks`)

1. **Base**:
   - `Contraproposta`, `EstadoContraproposta` e `ContrapropostaValidator` (teste primeiro);
   - campos novos em `Candidatura`, `Pedido` e nos DTOs, com leitura tolerante de documentos
     antigos;
   - fakes estendidos;
   - `test/firestore_rules_003_test.dart` escrito primeiro (falhando), cobrindo cada linha do
     contrato e a permanência de `mayEdit`, `mayManage` e das regras de foto.
2. **Regras e índices**:
   - editar `firestore.rules` conforme [contracts/firestore-security.md](contracts/firestore-security.md),
     separando `get` e `list` de `applications`;
   - `fieldOverrides` no `firestore.indexes.json`;
   - testes estáticos verdes.
3. **História 1 – Enviar proposta (P1)**:
   - `CandidaturaService.candidatar` com proposta;
   - transação do repositório: candidatura + contador + contato + cópia da foto;
   - tela Candidatar-se e rota;
   - card da lista abre a tela.
4. **História 2 – Decisão do contratante (P1)**:
   - `aceitar(pelaContraproposta)` com `valorAcordadoCentavos` e retry de concorrência (D5);
   - `recusarContraproposta` e `recusar`;
   - `ValoresDaCandidatura` e as ações e confirmações em Candidaturas;
   - trava do valor em `PedidoService` e em Gerenciar.
5. **História 3 – Acompanhamento (P2)**:
   - `listarDoPrestador` (consulta de grupo);
   - seção Minhas candidaturas com estados;
   - valor acordado nos cards.
6. **Fechamento**:
   - `flutter analyze` e `flutter test`;
   - deploy de regras e índices junto com a versão do app, com confirmação do usuário;
   - roteiro manual do [quickstart.md](quickstart.md).

## Decisões confirmadas pelo usuário (2026-11-29)

- **Contador de candidaturas**: aceito como desvio justificado da regra "o prestador só escreve a
  própria contraproposta" (research D3). Fica coberto por `test/firestore_rules_003_test.dart`:
  o ramo do contador só permite `totalCandidaturas` +1, atrelado à criação da própria candidatura.
- **Minhas candidaturas**: aceita. O `fieldOverride` de `applications.prestadorUid` em
  `firestore.indexes.json` vai no mesmo deploy das regras.
- **Pedidos abertos antigos**: não são usados na demonstração. Ela usa pedidos criados depois do
  deploy, para que o contador funcione.
- **Ordem de entrega**:
  1. implementar;
  2. `flutter analyze` e `flutter test` verdes;
  3. `firebase deploy --only firestore:rules,firestore:indexes`, com confirmação;
  4. teste manual com duas contas, conforme o [quickstart.md](quickstart.md).

## Complexity Tracking

Sem violações da constituição. A escrita do prestador em `totalCandidaturas` (research D3) foi
registrada no Constitution Check como desvio do pedido do usuário, não da constituição.
