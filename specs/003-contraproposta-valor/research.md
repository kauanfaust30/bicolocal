# Research: Contraproposta de valor na candidatura

Decisões técnicas da 003. Não restam itens NEEDS CLARIFICATION. Projeto sem Cloud Functions: toda
garantia é imposta por `firestore.rules` e pelas transações do cliente.

## D1. Contraproposta como campos da candidatura

- **Decision**: Guardar a contraproposta em `requests/{id}/applications/{uid}` nos campos
  `contrapropostaCentavos` (int ou null) e `contrapropostaEstado` (`'enviada'`, `'aceita'`,
  `'recusada'` ou null). A candidatura passa a guardar também `valorOriginalCentavos` (o valor do
  pedido no momento da candidatura) e `pedidoTitulo` (ver D6).
- **Rationale**: A contraproposta é 1:1 com a candidatura e nasce junto com ela (clarify, Q2).
  Campos no mesmo documento permitem que uma única regra de `create` valide tudo e que a regra de
  `update` diga exatamente quais campos o contratante muda. A leitura já é restrita ao prestador
  dono e ao contratante (FR-017), sem regra nova de leitura.
- **Alternatives considered**: Subcoleção `applications/{uid}/contraproposta/atual` — dobraria
  leituras e regras sem ganho, já que só existe uma por candidatura. Mapa aninhado
  `contraproposta: {valor, estado}` — `diff().affectedKeys()` só enxerga chaves de topo, o que
  enfraquece a regra "o contratante só muda o estado".

## D2. Valor original e valor acordado no pedido

- **Decision**: `valorCentavos` continua sendo o **valor original** (nome mantido para não migrar
  dados nem índices). Novo campo `valorAcordadoCentavos` (int ou null), null até o aceite e
  gravado uma única vez, na transação do aceite. O domínio expõe `Pedido.valorVigenteCentavos`
  (`valorAcordadoCentavos ?? valorCentavos`) para pedidos antigos, aceitos antes desta
  funcionalidade.
- **Rationale**: Atende "o valor original continua registrado" sem renomear campo usado pela 001
  (regras, DTO, testes e lista regional). Null em vez de cópia do original deixa claro, nas
  regras, que o valor ainda não foi acordado.
- **Alternatives considered**: Sobrescrever `valorCentavos` no aceite — perde o original (viola a
  spec). Renomear para `valorOriginalCentavos` — migração de dados e mudança nas regras da 001 sem
  benefício.

## D3. Travar o valor após a primeira candidatura com um contador no pedido

- **Decision**: O pedido ganha `totalCandidaturas` (int, 0 na criação). A candidatura é criada num
  lote/transação que também incrementa `totalCandidaturas` em 1. A regra de edição do pedido só
  aceita mudança de `valorCentavos` quando `estado == 'aberto'` e
  `resource.data.get('totalCandidaturas', 0) == 0` (FR-021). Em andamento e concluído o valor
  também fica travado, preservando o original.
- **Rationale**: Regras do Firestore não contam documentos de subcoleção; o pedido precisa
  carregar o fato "já recebeu candidatura". O mesmo contador resolve a corrida do aceite (D5). A
  regra do pedido permite ao prestador apenas `totalCandidaturas = anterior + 1`, e só se a sua
  candidatura passa a existir na mesma operação (`!exists` antes, `existsAfter` depois), então o
  prestador não consegue mexer em mais nada do pedido.
- **Exceção registrada ao pedido do usuário**: o usuário pediu que o prestador "só escreva o
  campo da própria contraproposta". Aqui ele também incrementa `totalCandidaturas` no pedido.
  Sem Cloud Functions, essa é a única forma de o servidor impor FR-021. A escrita é limitada a esse
  campo e a +1, atrelada à criação da própria candidatura.
- **Alternatives considered**: Booleano `candidaturaRecebida` — trava o valor, mas não ajuda a
  detectar candidatura nova durante o aceite (D5). Checar no cliente antes de editar — não é
  garantia do servidor (viola FR-016). Cloud Function `onCreate` — o projeto não usa Functions
  (001 e 002), e haveria uma janela em que o valor ainda poderia mudar.
- **Privacidade**: o contador fica legível a quem pode ler o pedido aberto (prestadores da
  cidade). Não é dado pessoal e não é exibido no app.
- **Pedidos antigos**: sem o campo, `get('totalCandidaturas', 0)` vale 0. Um pedido aberto antigo
  que já tinha candidaturas continua com o valor editável até a próxima candidatura. Risco aceito:
  o app foi lançado há pouco e não há migração em lote sem Functions.

## D4. Aceite e recusas pelo contratante

- **Decision**: Quatro operações do contratante, todas com o pedido aberto e válido:
  1. **Aceitar pela contraproposta**: na transação atual de `aceitar`, também
     `contrapropostaEstado: 'aceita'` na escolhida e `valorAcordadoCentavos` = valor proposto no
     pedido.
  2. **Aceitar pelo valor original**: a mesma transação; `valorAcordadoCentavos` = `valorCentavos`
     e, se a contraproposta estiver `'enviada'`, ela vira `'recusada'`.
  3. **Recusar contraproposta**: atualiza só `contrapropostaEstado` de `'enviada'` para
     `'recusada'` (e `atualizadaEm`); a candidatura continua `pendente`.
  4. **Recusar prestador**: `estado: 'recusada'`; contraproposta `'enviada'` vira `'recusada'`; o
     pedido continua aberto. É novo em relação à 001, em que a recusa só acontecia como efeito do
     aceite de outra candidatura (FR-022).
  As candidaturas não escolhidas, recusadas no aceite, também têm a contraproposta `'enviada'`
  marcada como `'recusada'`.
- **Rationale**: Reaproveita a transação da 002, que já grava contato e cópia da foto do
  contratante. A regra do pedido confere `valorAcordadoCentavos` com `getAfter` da candidatura
  escolhida: igual a `contrapropostaCentavos` se ela ficou `'aceita'`, senão igual a
  `valorCentavos`.
- **Alternatives considered**: Batch sem leitura transacional — não detecta estado mudado entre a
  leitura e a escrita (D5). Gravar o valor acordado na candidatura — o valor é do pedido, e o
  prestador escolhido já lê o pedido.

## D5. Concorrência do aceite

- **Decision**:
  - **Dois aceites ao mesmo tempo** (dois aparelhos ou toque duplo): a transação lê o pedido; o
    segundo commit falha na contenção, é repetido e encontra `estado == 'em_andamento'`, então
    lança `CandidaturaPermissaoErro('Este pedido já tem um prestador escolhido. Atualize a lista.')`.
    No servidor, a regra de aceite exige `resource.data.estado == 'aberto'` e
    `prestadorEscolhidoUid == null`, e a candidatura só vira `'aceita'` se
    `getAfter(pedido).prestadorEscolhidoUid == providerUid`. Não há como existirem duas aceitas.
    Na tela, o botão fica desabilitado durante a execução (`executando`).
  - **Aceite com candidatura nova chegando**: hoje as outras candidaturas são listadas fora da
    transação (o SDK Flutter não faz consulta dentro de transação). Com D3, toda candidatura nova
    altera o pedido, então a transação do aceite, que lê o pedido, é repetida se uma chegar no
    meio. Dentro dela, se `totalCandidaturas` for maior que o número de candidaturas listadas, o
    repositório refaz a listagem e tenta de novo (até 3 vezes), para recusar todas.
  - **Aceitar e recusar a contraproposta ao mesmo tempo**: a transação lê a candidatura escolhida
    e valida `contrapropostaEstado` de novo; se mudou, a validação repetida decide (aceitar uma
    contraproposta já recusada é negado, cenário 6 da História 2).
- **Rationale**: Usa só garantias do Firestore (transações otimistas e regras com
  `resource`/`getAfter`), sem Functions.
- **Alternatives considered**: Trava (lock) em documento separado — mais escrita e mais regra para
  o mesmo resultado. Ignorar a candidatura atrasada — ela ficaria `pendente` num pedido em
  andamento.

## D6. "Minhas candidaturas" do prestador (Meus pedidos)

- **Decision**: Consulta de grupo de coleções `collectionGroup('applications')
  .where('prestadorUid', isEqualTo: uid)`, ordenada no cliente por `criadaEm`. Regra recursiva
  `match /{path=**}/applications/{providerUid}` com **só** `allow list` quando
  `resource.data.prestadorUid == request.auth.uid` (sem `request.time`). A candidatura guarda
  `pedidoTitulo` (cópia do título no momento da candidatura, conferida pela regra), porque o
  prestador não lê pedidos expirados, cancelados ou aceitos por outro.
- **Rationale**: Hoje Meus pedidos do prestador só lista pedidos em que ele foi escolhido; a
  História 3 exige ver contrapropostas enviadas e recusadas em candidaturas pendentes ou recusadas.
  A cópia do título evita abrir a leitura de pedidos encerrados a quem não foi escolhido
  (constituição V).
- **Índice**: consulta de grupo por igualdade num campo exige isenção de índice de campo único com
  escopo `COLLECTION_GROUP`. Ela vai em `fieldOverrides` do `firestore.indexes.json`. Sem
  `orderBy` no servidor, não há índice composto.
- **Alternatives considered**: Ler cada pedido a partir do id — negado pelas regras para pedidos
  não legíveis. Abrir `get` de pedidos a qualquer candidato — expõe mais do que o necessário.
  Coleção espelho `users/{uid}/candidaturas` — escrita duplicada e mais regras.
- **Título desatualizado**: se o contratante editar o título depois, o card de candidatura mostra
  o título do momento da candidatura. Aceito; o valor, que é o que importa aqui, está travado (D3).

## D7. Validação e formato do valor

- **Decision**: `ContrapropostaValidator` (domínio, Dart puro) recebe o texto digitado e o valor
  original em centavos e devolve centavos ou o erro do campo. Aceita `120`, `120,5`, `120,50` e
  `1.250,00`; recusa vazio, não numérico, mais de duas casas, zero, negativo e igual ao original.
  Converte texto em centavos por inteiros, sem `double`. Exibição com o
  `DataCivil.formatarValor` existente (R$ 1.250,00).
- **Mensagens**: "Informe o valor que você propõe.", "Use apenas números, com até duas casas
  decimais. Exemplo: 120,50.", "Informe um valor maior que zero.", "Informe um valor diferente do
  oferecido (R$ X). Para aceitar o valor oferecido, desligue a contraproposta."
- **Rationale**: O parse atual das telas de pedido usa `double` e arredonda silenciosamente (aceita
  três casas). FR-004 exige recusar mais de duas casas.
- **Alternatives considered**: Pacote `intl` com `NumberFormat` — dependência nova sem necessidade
  (constituição III). Reaproveitar `_valorEmCentavos` das telas — privado, usa `double` e não
  valida casas.

## D8. Testes

- **Decision**:
  - Domínio: `contraproposta_validator_test.dart`; `candidatura_service_test.dart` (candidatar com
    e sem contraproposta, aceitar por cada valor, recusar contraproposta, recusar prestador,
    permissões e estados); `pedido_edicao_test.dart` (valor travado).
  - Repositório com fakes: `FakeCandidaturaRepository` e `FakePedidoRepository` ganham os campos e
    operações novos e simulam a corrida do aceite (flag `pedidoJaAceito`) e o valor travado.
  - Widget: Candidatar (campo, validação, envio, erro, voltar), Revisar candidaturas (valores lado a
    lado, confirmação, carregando/vazio/erro), Meus pedidos do prestador (enviada/aceita/recusada,
    carregando/vazio/erro), Gerenciar (valor travado).
  - Regras: `test/firestore_rules_003_test.dart`, estático como o da 002, lendo `firestore.rules`
    e conferindo cada cláusula de [contracts/firestore-security.md](contracts/firestore-security.md),
    e que as cláusulas da 002 (`mayEdit`, `mayManage`, cópias de foto) continuam presentes.
  - Índices: estender `firestore_index_configuration_test.dart` para o `fieldOverride`.
- **Rationale**: Padrão das 001 e 002; nenhum teste acessa o Firebase real (constituição II).
- **Alternatives considered**: Emulador com `@firebase/rules-unit-testing` — exigiria Node e
  Java no fluxo de teste; fica como validação manual opcional no quickstart.
