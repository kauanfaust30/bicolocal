---

description: "Lista de tarefas da 003 – contraproposta de valor na candidatura"
---

# Tasks: Contraproposta de valor na candidatura

**Input**: Documentos de `specs/003-contraproposta-valor/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/, quickstart.md

**Tests**: Pedidos explicitamente (constituição §II e pedido do usuário). Em cada fase, os testes
vêm antes da implementação, são executados com `flutter test` e devem falhar antes do código.
Testes usam repositórios falsos e nunca acessam o Firebase real.

**Organization**: Duas etapas, para poder parar ao fim da primeira:

- **Etapa A – fluxo mínimo (MVP)**: Setup, Base, US1 (enviar proposta com a candidatura) e US2
  (contratante aceita ou recusa), com as regras do Firestore e os testes. Termina com testes
  verdes, deploy e teste com duas contas.
- **Etapa B – restante**: US3 (Minhas candidaturas do prestador), acabamento e documentação.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: pode rodar em paralelo (arquivos diferentes, sem dependência de tarefa incompleta)
- **[Story]**: US1, US2 ou US3
- Caminhos relativos à raiz do repositório

---

# ETAPA A — Fluxo mínimo (MVP)

## Phase 1: Setup

**Purpose**: Garantir a base limpa antes de começar

- [X] T001 Confirmar com o usuário que o trabalho pendente do botão de voltar (`lib/core/widgets/botao_voltar.dart`, telas alteradas e `test/core/navegacao_test.dart`) está commitado; rodar `flutter test` e `flutter analyze` e registrar que a base está verde antes da 003. Nenhuma dependência nova (plan.md)

---

## Phase 2: Foundational (Base)

**Purpose**: Modelos, DTOs, fakes e o esqueleto do teste das regras, usados por US1 e US2

**⚠️ CRITICAL**: Nenhuma história começa antes desta fase

### Testes primeiro

- [X] T002 [P] Escrever `test/features/candidaturas/domain/contraproposta_validator_test.dart` para `ContrapropostaValidator.validar({texto, valorOriginalCentavos})` (research D7). Aceita `120`, `120,5`, `120,50` e `1.250,00`, convertendo em centavos inteiros (12000, 12050, 12050, 125000). Recusa com a mensagem exata: vazio → "Informe o valor que você propõe."; não numérico ou mais de duas casas (`120,555`, `abc`, `12,3,4`) → "Use apenas números, com até duas casas decimais. Exemplo: 120,50."; `0` e `-5` → "Informe um valor maior que zero."; igual ao original → "Informe um valor diferente do oferecido (R$ 100,00). Para aceitar o valor oferecido, desligue a contraproposta."
- [X] T003 [P] Escrever `test/features/pedidos/domain/pedido_valores_test.dart`. `Pedido.valorVigenteCentavos` é `valorAcordadoCentavos ?? valorCentavos`. `Pedido.valorTravado` vale `estado != aberto || totalCandidaturas > 0`, e o padrão de `totalCandidaturas` é 0. Testar também `PedidoDto.fromDocument` tolerante a documento antigo (sem `valorAcordadoCentavos` e `totalCandidaturas`) e `toDocument` gravando `totalCandidaturas: 0` e `valorAcordadoCentavos: null`
- [X] T004 [P] Escrever o teste de mapeamento da candidatura em `test/features/candidaturas/data/candidatura_dto_test.dart`:
  - documento antigo → `valorOriginalCentavos`, `pedidoTitulo` e `contraproposta` null;
  - `contrapropostaEstado` `'enviada'`, `'aceita'` e `'recusada'` mapeado para `EstadoContraproposta`;
  - "`contrapropostaEstado` null se e só se `contrapropostaCentavos` for null".

### Implementação

- [X] T005 [P] Criar `lib/features/candidaturas/domain/contraproposta.dart` com `enum EstadoContraproposta { enviada, aceita, recusada }` e `class Contraproposta { final int valorCentavos; final EstadoContraproposta estado; }`
- [X] T006 [P] Criar `lib/features/candidaturas/domain/contraproposta_validator.dart` em Dart puro, sem `double` e sem `intl`, até T002 passar
- [X] T007 Estender `Candidatura` em `lib/features/candidaturas/domain/candidatura.dart` com `int? valorOriginalCentavos`, `String? pedidoTitulo` e `Contraproposta? contraproposta`; o `copyWith` passa a aceitar `contraproposta` (depende de T005)
- [X] T008 Extrair o mapeamento de `FirestoreCandidaturaRepository._fromData` para `lib/features/candidaturas/data/candidatura_dto.dart` (`fromDocument`) com os campos novos, até T004 passar (depende de T007)
- [X] T009 [P] Estender `Pedido` em `lib/features/pedidos/domain/pedido.dart` com `int? valorAcordadoCentavos`, `int totalCandidaturas = 0` e os getters `valorVigenteCentavos` e `valorTravado`. Atualizar `lib/features/pedidos/data/pedido_dto.dart` (leitura e criação) até T003 passar
- [X] T010 Estender os fakes em `test/support/fakes/fake_repositories.dart`. `FakeCandidaturaRepository` guarda proposta, valor original e título e incrementa `totalCandidaturas` do pedido no `FakePedidoRepository` compartilhado; ganha os stubs das operações novas e as flags `falharEnvio` e `pedidoJaAceito` (corrida, research D5). `FakePedidoRepository.atualizar` recusa mudança de valor com o pedido travado. Atualizar os builders de `test/support/builders/test_data.dart` (depende de T007, T009)
- [X] T011 Criar `test/firestore_rules_003_test.dart` no padrão de `test/firestore_rules_002_test.dart` (helpers `bloco` e `regra`). Começar pelos testes de preservação, que devem passar já agora:
  - `mayEdit` e `mayManage` existem e não mudam;
  - as regras de `private/foto`, `fotos/{contratanteUid}` e `private/contact` continuam presentes;
  - a regra de `list` de `requests` não contém `request.time` nem `validForToday`;
  - `match /{document=**}` nega tudo.

**Checkpoint**: `flutter test` verde com os modelos novos; nenhuma tela mudou ainda

---

## Phase 3: User Story 1 - Prestador envia contraproposta (Priority: P1) 🎯 MVP

**Goal**: Ao se candidatar, o prestador pode propor outro valor, uma única vez e só nesse
momento. Sem proposta, a candidatura segue pelo valor oferecido.

**Independent Test**: Como prestador, candidatar-se a um pedido aberto de R$ 100,00 propondo
R$ 120,00 e confirmar a candidatura pendente com proposta `enviada`; candidatar-se a outro pedido
sem proposta e confirmar que segue pelo valor original; nova tentativa no mesmo pedido é recusada.

### Testes da US1 (escrever primeiro e ver falhar)

- [X] T012 [P] [US1] Acrescentar em `test/features/candidaturas/domain/candidatura_service_test.dart` os casos de `candidatar(..., contrapropostaCentavos)`:
  - com proposta → `Contraproposta(12000, enviada)` e `valorOriginalCentavos` = valor do pedido;
  - sem proposta → `contraproposta` null;
  - proposta igual ao original, ≤ 0, pedido não aberto, expirado ou perfil contratante → `CandidaturaPermissaoErro` ou erro de validação, sem gravar;
  - segunda candidatura → `CandidaturaDuplicadaErro`;
  - `totalCandidaturas` do pedido no fake passa de 0 para 1.
- [X] T013 [P] [US1] Escrever `test/features/candidaturas/presentation/candidatar_page_test.dart` (contracts/telas-e-rotas.md, "Candidatar-se"):
  - estados de carregando ("Carregando pedido…"), erro com "Tentar novamente" e pedido indisponível com "Voltar";
  - resumo com "Valor oferecido: R$ 100,00";
  - interruptor "Propor outro valor" mostra o campo e o aviso de proposta única;
  - erros de T002 junto ao campo;
  - botão "Enviar com proposta de R$ 120,00";
  - falha mantém o valor digitado; toque duplo gera uma só candidatura;
  - sucesso mostra SnackBar e faz `pop`;
  - já candidatado mostra "Você já se candidatou a este pedido.";
  - `BotaoVoltar` presente.
- [X] T014 [P] [US1] Acrescentar em `test/core/rotas_por_perfil_test.dart`: `/pedidos/:pedidoId/candidatar` leva contratante a `/inicio` e abre para prestador. Em `test/features/pedidos/presentation/lista_pedidos_page_test.dart`: "Candidatar-se" faz `push` para a rota nova, em vez de candidatar direto
- [X] T015 [US1] Acrescentar em `test/firestore_rules_003_test.dart` (contracts/firestore-security.md):
  - `requests`, `create`: aceita `totalCandidaturas == 0` e `valorAcordadoCentavos == null`;
  - `requests`, ramo **contador**: `isProfile('prestador')`, `isOpenAndValid(resource.data)`, `affectedKeys().hasOnly(['totalCandidaturas'])`, `+ 1`, `!exists(applicationPath(` e `existsAfter(applicationPath(`;
  - `applications`, `create`: `hasOnly` e `hasAll` com `valorOriginalCentavos`, `pedidoTitulo`, `contrapropostaCentavos` e `contrapropostaEstado`; `valorOriginalCentavos == get(` com `.valorCentavos`; `pedidoTitulo == get(` com `.titulo`; `contrapropostaValida(request.resource.data)`; `getAfter(` com `totalCandidaturas` `+ 1`;
  - função `contrapropostaValida` com `> 0`, `!= d.valorOriginalCentavos` e `'enviada'`.

### Implementação da US1

- [X] T016 [US1] Em `firestore.rules`: funções `applicationPath` e `contrapropostaValida`; `create` de `requests` com os dois campos novos; ramo contador no `update` de `requests`; `create` de `applications` conforme o contrato. Não tocar em `mayEdit`, `mayManage` nem nas regras de foto. Seguir até T011 e T015 passarem
- [X] T017 [US1] Em `lib/features/candidaturas/domain/candidatura_repository.dart` e `candidatura_service.dart`: `candidatar` recebe `int? contrapropostaCentavos` e monta a `Candidatura` com `valorOriginalCentavos`, `pedidoTitulo` e `Contraproposta(valor, enviada)`. Valida no serviço proposta `> 0` e `!=` valor original, até T012 passar
- [X] T018 [US1] Em `lib/features/candidaturas/data/firestore_candidatura_repository.dart` (`candidatar`): na transação atual, gravar os campos novos e `transaction.update(pedidoRef, {'totalCandidaturas': (atual ?? 0) + 1})` junto com candidatura, contato e cópia da foto (research D3). Pedido não aberto → "Este pedido não está mais aberto para candidaturas."
- [X] T019 [US1] Em `lib/features/candidaturas/presentation/candidatura_controller.dart`: `candidatar` passa a proposta; estado de carregamento do pedido para a tela; `executando` impede envio duplo
- [X] T020 [US1] Criar `lib/features/candidaturas/presentation/candidatar_page.dart` conforme o contrato (`BotaoVoltar`, estados, interruptor, campo com `ContrapropostaValidator`, confirmação por SnackBar e `context.pop()`), até T013 passar
- [X] T021 [US1] Em `lib/core/router.dart`: rota `/pedidos/:pedidoId/candidatar`, só para prestador. Em `lib/features/pedidos/presentation/lista_pedidos_page.dart`: "Candidatar-se" faz `context.push('/pedidos/${pedido.id}/candidatar')`, até T014 passar

**Checkpoint**: US1 funciona sozinha; `flutter test` verde

---

## Phase 4: User Story 2 - Contratante decide sobre a contraproposta (Priority: P1) 🎯 MVP

**Goal**: O contratante vê os valores lado a lado; aceita pela proposta ou pelo valor original;
recusa a proposta ou o prestador. O valor do pedido trava a partir da primeira candidatura.

**Independent Test**: Com candidaturas com e sem proposta, aceitar uma proposta e conferir o
pedido em andamento com `valorAcordadoCentavos` = proposta e `valorCentavos` intacto; em outro
pedido, recusar a proposta e aceitar pelo original; tentar mudar o valor com candidaturas
(recusado).

### Testes da US2 (escrever primeiro e ver falhar)

- [X] T022 [P] [US2] Acrescentar em `test/features/candidaturas/domain/candidatura_service_test.dart`:
  - `aceitar(pelaContraproposta: true)` → candidatura `aceita`, proposta `aceita`, pedido `emAndamento` com `valorAcordadoCentavos` = proposta e `valorCentavos` sem mudança, demais candidaturas `recusada` com proposta `enviada` → `recusada`;
  - `aceitar(pelaContraproposta: false)` → valor acordado = original e proposta `enviada` → `recusada`;
  - `aceitar(pelaContraproposta: true)` com proposta `recusada` ou ausente → erro;
  - `recusarContraproposta` → só `enviada` → `recusada`, candidatura continua `pendente`;
  - `recusar` → candidatura `recusada`, proposta `enviada` → `recusada`, pedido continua aberto;
  - todas por quem não é o contratante, com pedido não aberto ou com candidatura não pendente → `CandidaturaPermissaoErro`;
  - corrida (`pedidoJaAceito`) → "Este pedido já tem um prestador escolhido. Atualize a lista."
- [X] T023 [P] [US2] Acrescentar em `test/features/pedidos/domain/pedido_edicao_test.dart`: `PedidoService.atualizar` recusa mudar `valorCentavos` quando `valorTravado`, com o erro do campo `valorCentavos` "O valor não pode mais ser mudado porque o pedido já recebeu candidaturas."; aceita mudar os outros campos; com `totalCandidaturas == 0` e pedido aberto, o valor continua editável
- [X] T024 [P] [US2] Acrescentar em `test/features/candidaturas/presentation/revisar_candidaturas_page_test.dart` (contracts/telas-e-rotas.md, "Candidaturas"):
  - `ValoresDaCandidatura` mostra "Valor oferecido" e "Proposta do prestador" com os rótulos acessíveis do contrato e vira coluna a 320 dp com texto a 200%;
  - inicial do nome no lugar da foto antes do aceite;
  - botões por situação: proposta enviada → 4 ações; sem proposta ou proposta recusada → 2 ações;
  - diálogo de confirmação com o valor em cada ação, e "Cancelar" não executa nada;
  - SnackBar "Prestador aceito por R$ X.";
  - mensagem de corrida;
  - estados de carregando, vazio ("Ainda não há candidaturas para este pedido.") e erro com "Tentar novamente".
- [X] T025 [P] [US2] Acrescentar em `test/features/pedidos/presentation/gerenciar_pedido_page_test.dart`: com `valorTravado`, o campo valor é somente leitura e mostra o aviso; recusa vinda do servidor aparece junto ao campo e mantém os dados preenchidos. Em `test/features/pedidos/presentation/meus_pedidos_page_test.dart`: card de pedido em andamento mostra "Valor acordado" e "Valor oferecido" quando diferentes, para o contratante e para o prestador escolhido, e as ações do prestador escolhido continuam só ver, cancelar e avaliar (002 FR-029)
- [X] T026 [US2] Acrescentar em `test/firestore_rules_003_test.dart`:
  - `applications`: `allow get` e `allow list` em linhas separadas (não existe mais `allow get, list`);
  - `update` de `applications`: contratante, `resource.data.estado == 'pendente'`, `affectedKeys().hasOnly(['estado', 'contrapropostaEstado', 'atualizadaEm'])` e os 4 ramos (aceite; recusada pelo aceite de outra; recusar prestador com `getAfter` aberto; recusar proposta com `'enviada'` → `'recusada'`);
  - função `contrapropostaRecusadaSeEnviada`;
  - ramo de aceite de `requests`: inclui `valorAcordadoCentavos`, `get('valorAcordadoCentavos', null) == null` e `valorAcordadoConfere(`, e mantém `prestadorEscolhidoUid == null`;
  - `valorCentavos` fora das chaves do aceite;
  - ramo `mayEdit` com `valorCentavos == resource.data.valorCentavos` **ou** `get('totalCandidaturas', 0) == 0` com `estado == 'aberto'`;
  - `totalCandidaturas` e `valorAcordadoCentavos` fora da lista de campos editáveis.

### Implementação da US2

- [X] T027 [US2] Em `firestore.rules`: separar `get` e `list` de `applications`; `update` de `applications` com os 4 ramos; funções `contrapropostaRecusadaSeEnviada` e `valorAcordadoConfere`; ramo de aceite de `requests` com o valor acordado; trava do valor no ramo `mayEdit`. Seguir até T026 passar, com T011 ainda verde
- [X] T028 [US2] Em `candidatura_repository.dart` e `candidatura_service.dart`: `aceitar(..., required bool pelaContraproposta)`, `recusarContraproposta(...)` e `recusar(...)`, com as validações de T022 até ele passar
- [X] T029 [US2] Em `firestore_candidatura_repository.dart`:
  - `aceitar` grava `valorAcordadoCentavos` e `contrapropostaEstado` na escolhida e marca como `'recusada'` a proposta `'enviada'` das demais;
  - se `totalCandidaturas` lido na transação for maior que o número listado, refazer a listagem e tentar de novo (até 3 vezes; research D5);
  - pedido já em andamento → erro de corrida.
  - `recusarContraproposta` e `recusar` são transações que leem pedido e candidatura e validam estado e `contrapropostaEstado` de novo.
- [X] T030 [US2] Em `lib/features/pedidos/domain/pedido_service.dart` e `lib/features/pedidos/data/firestore_pedido_repository.dart`: trava do valor (erro de campo) e tradução de `permission-denied` na mudança de valor para a mesma mensagem, até T023 passar
- [X] T031 [P] [US2] Criar `lib/features/candidaturas/presentation/valores_da_candidatura.dart` (valores lado a lado, `Semantics` com os rótulos do contrato, quebra para coluna em tela estreita)
- [X] T032 [US2] Em `candidatura_controller.dart` e `lib/features/candidaturas/presentation/revisar_candidaturas_page.dart`: usar `ValoresDaCandidatura`, as ações por situação, os diálogos de confirmação, recarregar depois de cada ação e mostrar as mensagens de erro do contrato, até T024 passar
- [X] T033 [US2] Em `lib/features/pedidos/presentation/gerenciar_pedido_page.dart`: campo valor somente leitura com o aviso quando `valorTravado`. Em `lib/features/pedidos/presentation/pedido_card.dart`: "Valor acordado" e "Valor oferecido" quando diferentes. Seguir até T025 passar

**Checkpoint**: US1 + US2 funcionam; todas as garantias do FR-016 cobertas pelo teste das regras

---

## Phase 5: Fechamento da Etapa A (ponto de parada seguro)

- [X] T034 Rodar `flutter analyze` e `flutter test` e registrar os resultados; corrigir até ficar tudo verde. Não seguir com falhas
- [ ] T035 Pedir confirmação ao usuário e então rodar `firebase deploy --only firestore:rules,firestore:indexes`. O índice da US3 ainda não existe; ele vai no deploy da Etapa B. Só depois de T034
- [ ] T036 Teste manual com duas contas (C e P1), só com **pedidos criados depois do deploy**: passos 1–4 e 6–11 de `specs/003-contraproposta-valor/quickstart.md`, com P1 no lugar de P3. Nos passos 4 e 8, o estado da proposta do lado do prestador só aparece na Etapa B (US3); na Etapa A, conferir pelo lado do contratante. Registrar o resultado
- [ ] T037 Pedir ao usuário para commitar a Etapa A (sugestão de mensagem: "003 Etapa A: contraproposta na candidatura e decisão do contratante"); `git push` só com confirmação

**Checkpoint MVP**: é possível parar aqui com o fluxo de proposta e decisão funcionando e
protegido no servidor.

---

**Notas da implementação (2026-11-29)**:

- Os testes de T024 ficaram em `test/features/candidaturas/presentation/decidir_contraproposta_test.dart`.
  `revisar_candidaturas_page_test.dart` só foi ajustado ao botão com valor e à confirmação.
- Os testes de T025 ficaram em `test/features/pedidos/presentation/valor_do_pedido_test.dart`.
- `test/firestore_rules_003_test.dart` ignora comentários `//` ao recortar as regras.
- Nenhum comentário novo em `firestore.rules` contém `;`, porque o recorte de
  `test/firestore_rules_002_test.dart` termina no primeiro `;`.
- T034: `flutter analyze` sem problemas; `flutter test` com 358 testes passando.
- T035–T037 aguardam o usuário.

---

# ETAPA B — Restante

## Phase 6: User Story 3 - Prestador acompanha a contraproposta (Priority: P2)

**Goal**: Em Meus pedidos, o prestador vê "Minhas candidaturas" com o valor proposto e o estado:
enviada, aceita ou recusada.

**Independent Test**: Prestador com três candidaturas (proposta enviada, aceita e recusada) abre
Meus pedidos e vê valor e estado de cada uma.

### Testes da US3 (escrever primeiro e ver falhar)

- [ ] T038 [P] [US3] Acrescentar em `candidatura_service_test.dart`: `listarMinhas` devolve as candidaturas do prestador ordenadas por `criadaEm` (mais nova primeiro) e recusa conta de contratante
- [ ] T039 [P] [US3] Acrescentar em `test/features/pedidos/presentation/meus_pedidos_page_test.dart` a seção "Minhas candidaturas":
  - um selo por situação ("Contraproposta enviada", "Contraproposta aceita", "Contraproposta recusada · sua candidatura segue pelo valor oferecido", "Candidatura não aceita");
  - `pedidoTitulo`, "Valor oferecido" e "Sua proposta";
  - sem proposta, só o valor oferecido;
  - estados de carregando, vazio ("Você ainda não se candidatou a nenhum pedido.") e erro com "Tentar novamente", independentes da outra seção;
  - contratante não vê a seção.
- [ ] T040 [US3] Acrescentar em `test/firestore_rules_003_test.dart`: `match /{path=**}/applications/{providerUid}` com só `allow list`, `resource.data.prestadorUid == request.auth.uid`, sem `request.time`, sem `allow get` nem escrita. Em `test/features/pedidos/data/firestore_index_configuration_test.dart`: `fieldOverrides` de `applications.prestadorUid` com `COLLECTION` e `COLLECTION_GROUP`

### Implementação da US3

- [ ] T041 [US3] Em `firestore.rules`: regra recursiva. Em `firestore.indexes.json`: o `fieldOverride`. Seguir até T040 passar
- [ ] T042 [US3] Em `candidatura_repository.dart`, `candidatura_service.dart` e `firestore_candidatura_repository.dart`: `listarDoPrestador({prestadorUid})` com `collectionGroup('applications').where('prestadorUid', isEqualTo: uid)` e ordenação no cliente; `listarMinhas`. Seguir até T038 passar
- [ ] T043 [US3] Em `candidatura_controller.dart` e `lib/features/pedidos/presentation/meus_pedidos_page.dart`: seção "Minhas candidaturas" com estados próprios e selos; na seção dos pedidos escolhidos, o selo "Contraproposta aceita". Seguir até T039 passar

**Checkpoint**: todas as histórias funcionam

---

## Phase 7: Polish & documentação

- [ ] T044 [P] Conferir acessibilidade (001 FR-028) nas telas novas e alteradas: alvos ≥ 48 dp, 320 dp sem rolagem horizontal, texto a 200%; acrescentar os casos que faltarem em `test/core/acessibilidade_layout_test.dart`
- [ ] T045 [P] Acrescentar notas de precedência que apontam para a 003, sem reescrever requisitos:
  - em `specs/001-cadastro-e-pedidos/spec.md`, junto de FR-006, FR-016 e FR-022;
  - em `specs/001-cadastro-e-pedidos/contracts/firestore-security.md` e `specs/002-perfil-e-avaliacoes/contracts/firestore-security.md`, apontando para `specs/003-contraproposta-valor/contracts/firestore-security.md`.
- [ ] T046 [P] Atualizar `LEIA-ME.md` e `README.md` com a contraproposta (fluxo, o deploy de regras e índices juntos e a demonstração só com pedidos novos)
- [ ] T047 Rodar `flutter analyze` e `flutter test`; pedir confirmação e então `firebase deploy --only firestore:rules,firestore:indexes` (agora com o índice da US3); rodar o roteiro completo de `quickstart.md`, incluindo os passos 12–14 se houver três contas e dois aparelhos. Registrar os resultados

---

## Dependencies & Execution Order

- **Setup (T001)** → **Base (T002–T011)** → **US1 (T012–T021)** → **US2 (T022–T033)** →
  **Fechamento A (T034–T037)** → **US3 (T038–T043)** → **Polish (T044–T047)**.
- A US2 depende da US1: só há proposta para decidir depois que a candidatura a grava. As duas
  formam o MVP juntas.
- A US3 depende só da Base e da US1 (campos gravados na candidatura). Pode ir para a Etapa B sem
  afetar o MVP.
- `test/firestore_rules_003_test.dart` e `firestore.rules` são arquivos únicos: as tarefas
  T011 → T015 → T016 → T026 → T027 → T040 → T041 são sequenciais.
- `candidatura_service_test.dart`, `candidatura_service.dart` e
  `firestore_candidatura_repository.dart` são tocados por US1, US2 e US3 em sequência.

## Parallel Opportunities

- Base: T002, T003 e T004 em paralelo; depois T005, T006 e T009 em paralelo.
- US1: T012, T013 e T014 em paralelo (arquivos de teste diferentes).
- US2: T022, T023, T024 e T025 em paralelo; T031 em paralelo com T028–T030.
- US3: T038 e T039 em paralelo.
- Polish: T044, T045 e T046 em paralelo.

## Implementation Strategy

1. **MVP (Etapa A)**: T001–T037. Ao fim, o prestador propõe e o contratante decide, com as
   garantias no servidor, testes verdes, deploy feito e teste com duas contas. **Ponto de parada
   seguro.**
2. **Incremento (Etapa B)**: T038–T047. Acompanhamento pelo prestador, acabamento, documentação
   e o segundo deploy (com o índice novo).
3. Em cada tarefa de implementação: o teste correspondente já existe e falhou antes (constituição
   §II); ao terminar, rodar `flutter test`.
