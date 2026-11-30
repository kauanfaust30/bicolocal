# Feature Specification: Contraproposta de valor na candidatura

**Feature Branch**: `003-contraproposta-valor`

**Created**: 2026-11-29

**Status**: Draft

**Input**: User description: "Contraproposta de valor na candidatura. Quando o prestador se candidata a um pedido aberto, ele pode, se quiser, informar um valor diferente do que o contratante ofereceu (contraproposta). Se não quiser, a candidatura segue com o valor original do pedido, como hoje. Regras: Só o prestador dono da candidatura pode enviar a contraproposta, e só enquanto o pedido estiver aberto e a candidatura pendente. Cada candidatura tem no máximo uma contraproposta (sem negociação em vai e vem). O valor deve ser maior que zero, em reais, e diferente do valor original. O contratante, ao ver as candidaturas, vê o valor original e o valor da contraproposta lado a lado, com o perfil e a foto do prestador. O contratante pode aceitar ou recusar. Aceitar a contraproposta aceita o prestador pelo valor proposto: o pedido vai para em andamento e o valor acordado passa a ser o da contraproposta (o valor original continua registrado). Recusar a contraproposta mantém a candidatura pendente pelo valor original, e o contratante ainda pode aceitar o prestador por esse valor ou recusá-lo. O prestador vê o estado da sua contraproposta (enviada, aceita, recusada) em Meus pedidos. O contratante pode aceitar sem a contraproposta, pelo valor original. Continuam valendo as regras atuais: o prestador só pode cancelar (não edita nem gerencia o pedido) e a cópia da foto só é liberada após o aceite. Regras do Firestore devem garantir tudo isso no servidor: o prestador só escreve o campo da própria contraproposta; só o contratante altera o estado e o valor acordado; pedidos que não estão abertos não aceitam contraproposta. Telas com estados de carregando, vazio e erro, e botão de voltar como nas outras telas. Fora do escopo: chat, várias rodadas de negociação, notificações."

## Clarifications

### Session 2026-11-29

- Q: Na lista de candidaturas, antes do aceite, o contratante vê a foto do prestador ou só a
  inicial do nome? → A: Só a inicial do nome; a foto aparece somente depois do aceite (002,
  FR-020 sem alteração). A menção a "foto do prestador" na descrição segue essa regra (FR-006).
- Q: O prestador pode enviar a contraproposta depois de já ter se candidatado, ou só no momento da
  candidatura? → A: Somente no momento da candidatura; depois não é possível acrescentar
  (FR-001, FR-002).
- Q: Depois que o pedido já recebeu candidaturas, o contratante ainda pode mudar o valor do pedido?
  → A: Não. O valor fica travado a partir da primeira candidatura; os demais campos continuam
  editáveis enquanto o pedido estiver aberto (FR-021).
- Q: Deve haver um limite para o quanto a contraproposta pode se afastar do valor original? → A:
  Não. Não há limite relativo; vale a mesma regra do valor do pedido na 001: maior que zero, sem
  teto (FR-004).

## Relação com as funcionalidades 001 e 002

Esta funcionalidade depende de `specs/001-cadastro-e-pedidos` (pedidos, valor, candidaturas e
aceite) e de `specs/002-perfil-e-avaliacoes` (perfil, foto e gerenciamento depois do aceite), e
altera três pontos:

- **Valor do pedido**: na 001 o pedido tem um único valor (FR-006). Aqui o pedido passa a ter o
  **valor original** (o publicado pelo contratante) e, depois do aceite, o **valor acordado**. Sem
  contraproposta aceita, o valor acordado é igual ao original.
- **Aceite da candidatura**: na 001 o contratante aceita ou não a candidatura (FR-017 e FR-022).
  Aqui, quando a candidatura tem contraproposta, o contratante escolhe também por qual valor aceita.
- **Edição do pedido aberto**: na 001 o contratante edita todos os campos do pedido aberto
  (FR-016). Aqui o valor deixa de ser editável a partir da primeira candidatura (FR-021).

Continuam valendo sem alteração: o prestador escolhido só vê e cancela o pedido (002, FR-029); a
foto do prestador só aparece ao contratante depois do aceite, com a inicial do nome no lugar antes
disso (002, FR-020), conforme a sessão de esclarecimentos de 2026-11-29.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Prestador envia contraproposta (Priority: P1)

Ao se candidatar a um pedido aberto, o prestador pode informar um valor diferente do oferecido.
Se não informar, a candidatura segue pelo valor original, como hoje. A contraproposta só pode ser
informada nesse momento; quem se candidatou sem contraproposta não pode acrescentar uma depois.

**Why this priority**: É o ponto de partida da funcionalidade; sem a contraproposta registrada não
há o que o contratante avaliar.

**Independent Test**: Como prestador, candidatar-se a um pedido aberto informando um valor
diferente, confirmar que a candidatura mostra a contraproposta como enviada e que não é possível
enviar uma segunda; candidatar-se a outro pedido sem informar valor e confirmar que a candidatura
segue pelo valor original.

**Acceptance Scenarios**:

1. **Given** um pedido aberto de R$ 100,00, **When** o prestador se candidata informando R$ 120,00,
   **Then** a candidatura é registrada como pendente com contraproposta de R$ 120,00 no estado
   enviada.
2. **Given** um pedido aberto, **When** o prestador se candidata sem informar outro valor, **Then**
   a candidatura é registrada como hoje, pelo valor original e sem contraproposta.
3. **Given** uma candidatura já registrada, com ou sem contraproposta, **When** o prestador tenta
   acrescentar, enviar outra ou alterar a contraproposta, **Then** a ação é recusada e a candidatura
   permanece como estava; o aplicativo não oferece essa opção.
4. **Given** o campo de contraproposta, **When** o prestador informa valor vazio, zero, negativo,
   não numérico, com mais de duas casas decimais ou igual ao valor original, **Then** a
   contraproposta não é registrada e o campo mostra o motivo e como corrigir.
5. **Given** um pedido em andamento, concluído, cancelado ou expirado, **When** o prestador tenta
   se candidatar com ou sem contraproposta, **Then** a ação é recusada e nada muda, como na 001.
6. **Given** uma candidatura de outro prestador, **When** um prestador tenta registrar uma
   contraproposta nela, **Then** a ação é recusada.

---

### User Story 2 - Contratante decide sobre a contraproposta (Priority: P1)

Nas candidaturas do pedido, o contratante vê, para cada prestador, o valor original e, quando
houver, o valor da contraproposta lado a lado, junto com o perfil do prestador. Ele pode aceitar a
contraproposta (aceitando o prestador pelo valor proposto), recusar a contraproposta (a candidatura
continua pendente pelo valor original) ou aceitar o prestador pelo valor original sem passar pela
contraproposta.

**Why this priority**: Completa o fluxo de negociação e define o valor que vale para o serviço;
tem a mesma importância da história 1, pois uma não entrega valor sem a outra.

**Independent Test**: Com um pedido aberto e candidaturas com e sem contraproposta, abrir as
candidaturas como contratante, conferir os valores lado a lado, aceitar uma contraproposta e
confirmar que o pedido fica em andamento com o valor acordado igual ao proposto e o valor original
preservado; em outro pedido, recusar a contraproposta e depois aceitar pelo valor original.

**Acceptance Scenarios**:

1. **Given** um pedido aberto com candidaturas, **When** o contratante abre as candidaturas,
   **Then** cada uma mostra nome do prestador, acesso ao perfil, a inicial do nome no lugar da foto,
   o valor original e, quando houver, o valor da contraproposta e seu estado, lado a lado.
2. **Given** uma candidatura com contraproposta enviada, **When** o contratante aceita a
   contraproposta e confirma, **Then** a candidatura é aceita, a contraproposta fica aceita, o
   pedido passa a em andamento, o valor acordado passa a ser o da contraproposta, o valor original
   continua registrado e as demais candidaturas são recusadas.
3. **Given** uma candidatura com contraproposta enviada, **When** o contratante recusa a
   contraproposta, **Then** a contraproposta fica recusada, a candidatura continua pendente pelo
   valor original e o contratante ainda pode aceitar o prestador por esse valor ou recusá-lo.
4. **Given** uma candidatura com contraproposta enviada ou recusada, **When** o contratante aceita
   o prestador pelo valor original, **Then** a candidatura é aceita, o pedido passa a em andamento,
   o valor acordado é igual ao original e a contraproposta fica recusada.
5. **Given** uma candidatura pendente, com ou sem contraproposta, **When** o contratante recusa o
   prestador, **Then** a candidatura fica recusada e, se houver contraproposta enviada, ela também
   fica recusada.
6. **Given** uma contraproposta recusada, **When** o contratante tenta aceitá-la, **Then** a ação é
   recusada; só é possível aceitar o prestador pelo valor original.
7. **Given** um pedido aberto, **When** o prestador ou qualquer pessoa que não seja o contratante
   que o publicou tenta aceitar ou recusar a contraproposta ou alterar o valor acordado, **Then** a
   ação é recusada e nada muda.
8. **Given** que o contratante aceitou uma candidatura, **When** abre o pedido ou o perfil do
   prestador escolhido, **Then** vê a foto do prestador, o valor original e o valor acordado.
9. **Given** um pedido aberto sem candidaturas, **When** o contratante abre as candidaturas,
   **Then** vê a mensagem de lista vazia, como hoje.
10. **Given** um pedido aberto que já recebeu ao menos uma candidatura, **When** o contratante
    tenta mudar o valor, **Then** a alteração do valor é recusada e a tela explica que o valor não
    pode mais ser mudado porque já há candidaturas; os demais campos continuam editáveis.

---

### User Story 3 - Prestador acompanha a contraproposta em Meus pedidos (Priority: P2)

Em Meus pedidos, o prestador vê, em cada candidatura que tem contraproposta, o valor proposto e o
estado: enviada, aceita ou recusada. Nos pedidos em que foi escolhido, vê o valor acordado.

**Why this priority**: Dá retorno ao prestador sobre a negociação, mas o fluxo principal funciona
sem essa tela.

**Independent Test**: Como prestador com três candidaturas cujas contrapropostas estão enviada,
aceita e recusada, abrir Meus pedidos e confirmar o valor e o estado de cada uma.

**Acceptance Scenarios**:

1. **Given** uma candidatura com contraproposta aguardando decisão, **When** o prestador abre Meus
   pedidos, **Then** vê o valor original, o valor proposto e o estado "Contraproposta enviada".
2. **Given** uma contraproposta aceita, **When** o prestador abre Meus pedidos, **Then** vê o
   estado "Contraproposta aceita" e o valor acordado igual ao proposto.
3. **Given** uma contraproposta recusada com a candidatura ainda pendente, **When** o prestador
   abre Meus pedidos, **Then** vê "Contraproposta recusada" e que a candidatura segue pelo valor
   original.
4. **Given** uma candidatura sem contraproposta, **When** o prestador abre Meus pedidos, **Then**
   vê apenas o valor original, como hoje.
5. **Given** um pedido em andamento em que o prestador foi escolhido, **When** ele o abre, **Then**
   vê o valor acordado e pode apenas cancelá-lo, como hoje; não pode editar o pedido nem os
   valores.

---

### Edge Cases

- Se o envio da contraproposta falhar, o valor digitado permanece e o prestador pode tentar de
  novo; um toque duplo ou um reenvio após falha registra uma única contraproposta.
- Se o pedido deixar de estar aberto (aceite de outro prestador, cancelamento ou expiração)
  enquanto o prestador preenche a candidatura com contraproposta, o envio é recusado com mensagem explicando que o
  pedido não está mais aberto.
- Se o contratante tentar aceitar uma contraproposta enquanto outra candidatura do mesmo pedido é
  aceita ao mesmo tempo, só um aceite vale; o outro é recusado e o pedido mantém um único
  prestador escolhido.
- Se o contratante tentar mudar o valor de um pedido que já recebeu candidatura, a alteração do
  valor é recusada com mensagem explicando que o valor não pode mais ser mudado porque já há
  candidaturas; as alterações nos demais campos continuam permitidas.
- Se a primeira candidatura chegar enquanto o contratante edita o valor, a alteração do valor é
  recusada e os dados preenchidos são mantidos.
- Se o prestador cancelar o pedido em andamento, os valores original e acordado continuam
  registrados e o pedido segue as regras de cancelamento atuais.
- Candidaturas e pedidos anteriores a esta funcionalidade não têm contraproposta; para eles o
  valor acordado é igual ao original.
- Se a lista de candidaturas ou Meus pedidos não carregar, a tela mostra o erro e oferece nova
  tentativa.
- O valor é exibido sempre em reais no formato brasileiro (ex.: R$ 1.250,00).

## Requirements *(mandatory)*

### Functional Requirements

**Envio da contraproposta**

- **FR-001**: Ao se candidatar a um pedido aberto, o prestador MUST poder, opcionalmente, informar
  um valor de contraproposta. Sem esse valor, a candidatura MUST ser registrada pelo valor
  original, sem contraproposta, como na 001.
- **FR-002**: A contraproposta MUST ser informada somente no envio da candidatura, junto com ela.
  Depois de registrada a candidatura, o sistema MUST NOT permitir acrescentar uma contraproposta.
- **FR-003**: Cada candidatura MUST ter no máximo uma contraproposta. Depois de enviada, a
  contraproposta MUST NOT ser alterada, substituída nem removida pelo prestador.
- **FR-004**: O valor da contraproposta MUST ser em reais, maior que zero, com no máximo duas casas
  decimais e diferente do valor original do pedido. Não há limite relativo ao valor original nem
  teto além dos que já valem para o valor do pedido na 001. Valores inválidos MUST ser
  recusados com mensagem junto ao campo explicando o motivo e como corrigir.
- **FR-005**: O sistema MUST recusar contraproposta registrada por quem não é o prestador dono da
  candidatura, em pedido que não está aberto (em andamento, concluído, cancelado ou expirado) ou
  fora do envio da candidatura.

- **FR-021**: A partir da primeira candidatura registrada, o valor original do pedido MUST NOT
  ser alterado, também nas regras de acesso aos dados; os demais campos continuam editáveis pelo
  contratante enquanto o pedido estiver aberto. A tela de edição MUST indicar que o valor não pode
  mais ser mudado e por quê.

**Decisão do contratante**

- **FR-006**: Nas candidaturas de um pedido, o contratante MUST ver, para cada candidatura, o nome
  do prestador, o acesso ao perfil (002, FR-013), o valor original e, quando houver, o valor da
  contraproposta e seu estado, lado a lado. A foto do prestador MUST seguir a 002 (FR-020): inicial
  do nome antes do aceite e foto somente depois.
- **FR-007**: O contratante que publicou o pedido aberto MUST poder, para uma candidatura pendente
  com contraproposta enviada: aceitar a contraproposta, recusar a contraproposta ou aceitar o
  prestador pelo valor original. Para qualquer candidatura pendente MUST poder recusar o prestador.
- **FR-008**: Aceitar a contraproposta MUST, em uma única operação: aceitar a candidatura, marcar a
  contraproposta como aceita, passar o pedido a em andamento, definir o valor acordado igual ao da
  contraproposta, manter o valor original registrado e recusar as demais candidaturas (001,
  FR-022).
- **FR-009**: Recusar a contraproposta MUST marcá-la como recusada e manter a candidatura pendente
  pelo valor original. Uma contraproposta recusada MUST NOT ser aceita depois.
- **FR-010**: Aceitar o prestador pelo valor original MUST definir o valor acordado igual ao valor
  original e, se a candidatura tiver contraproposta enviada, marcá-la como recusada.
- **FR-011**: Recusar o prestador MUST recusar a candidatura e, se houver contraproposta enviada,
  marcá-la também como recusada.
- **FR-012**: Antes de aceitar, o aplicativo MUST mostrar ao contratante o valor pelo qual o
  prestador será aceito e pedir confirmação.
- **FR-013**: Somente o contratante que publicou o pedido MUST poder mudar o estado da
  contraproposta e definir o valor acordado. O valor acordado MUST ser definido somente no aceite e
  MUST ser igual ao valor da contraproposta aceita ou ao valor original; depois disso MUST NOT ser
  alterado por ninguém.

**Acompanhamento pelo prestador**

- **FR-014**: Em Meus pedidos, o prestador MUST ver, em cada candidatura com contraproposta, o valor
  original, o valor proposto e o estado: "Contraproposta enviada", "Contraproposta aceita" ou
  "Contraproposta recusada". Nos pedidos em que foi escolhido, MUST ver o valor acordado.
- **FR-015**: Depois do aceite, o pedido MUST exibir às duas partes o valor original e o valor
  acordado. O prestador escolhido continua podendo apenas ver e cancelar o pedido (002, FR-029).

**Garantias nas regras de acesso aos dados**

- **FR-016**: As regras de acesso aos dados MUST garantir, independentemente da interface: (a) o
  prestador só registra a contraproposta da própria candidatura, no mesmo envio que cria a
  candidatura, com valor válido (FR-004), e depois disso não altera a contraproposta nem nenhum
  outro dado da candidatura ou do pedido; (b) só o contratante que publicou o pedido muda o estado
  da contraproposta e define o valor acordado, conforme FR-008 a FR-013; (c) pedidos que não estão
  abertos não recebem candidatura nem contraproposta, e uma candidatura existente não ganha
  contraproposta depois; (d) o valor original do pedido não é alterado pelo aceite nem depois da primeira candidatura
  (FR-021).
- **FR-017**: A contraproposta e seu valor MUST ser visíveis somente ao prestador dono da
  candidatura e ao contratante que publicou o pedido.

**Telas, mensagens e acessibilidade**

- **FR-018**: As listas desta funcionalidade (candidaturas do contratante, Meus pedidos do
  prestador) MUST apresentar estados distintos de carregamento, vazio e erro, com nova tentativa no
  erro. As telas novas ou alteradas MUST ter o botão de voltar como as demais telas do aplicativo.
- **FR-019**: Todas as mensagens desta funcionalidade MUST estar em português, explicar o problema e
  indicar como continuar. Uma ação recusada por falta de permissão MUST seguir a 001 (FR-031). As
  telas MUST seguir os requisitos de acessibilidade da 001 (FR-028); os valores MUST ter rótulo
  acessível que diga qual é o original e qual é o proposto.
- **FR-020**: Se uma operação desta funcionalidade falhar, o sistema MUST manter os dados
  preenchidos e oferecer nova tentativa sem duplicar a operação (001, FR-027).

### Key Entities

- **Pedido** (da 001): passa a ter o **valor original**, publicado pelo contratante e editável por
  ele somente enquanto o pedido está aberto e sem candidaturas, e o **valor acordado**, definido uma única vez no aceite.
- **Candidatura** (da 001): pode ter no máximo uma **contraproposta**.
- **Contraproposta**: valor em reais proposto pelo prestador dono da candidatura, com o estado
  enviada, aceita ou recusada e a data de envio. Não é editável pelo prestador.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Ao menos 9 de 10 prestadores conseguem se candidatar com contraproposta em até 1
  minuto a partir do pedido aberto.
- **SC-002**: Ao menos 9 de 10 contratantes conseguem identificar, nas candidaturas, o valor
  original e o proposto de cada prestador e aceitar um deles em até 1 minuto.
- **SC-003**: Em todos os cenários de validação, o valor acordado de um pedido em andamento é igual
  ao da contraproposta aceita ou, sem contraproposta aceita, ao valor original; o valor original
  permanece registrado.
- **SC-004**: Em todos os cenários de validação, nenhuma candidatura tem mais de uma contraproposta
  e nenhuma contraproposta é enviada em pedido não aberto ou candidatura não pendente.
- **SC-005**: Em todos os cenários de validação, tentativas feitas fora do aplicativo de o
  prestador alterar o estado da contraproposta, o valor acordado ou outros dados do pedido, ou de
  terceiros lerem ou escreverem contrapropostas alheias, são recusadas.
- **SC-006**: Ao menos 9 de 10 prestadores conseguem dizer, olhando Meus pedidos, se a sua
  contraproposta foi enviada, aceita ou recusada.

## Assumptions

- O prestador não pode retirar a contraproposta; se não quiser mais o serviço, segue as regras
  atuais da candidatura.
- O valor da contraproposta pode ser maior ou menor que o original, sem limite relativo (FR-004);
  propostas fora da realidade são resolvidas pelo contratante, que pode recusá-las.
- Aceitar o prestador pelo valor original quando há contraproposta enviada equivale a recusar a
  contraproposta e aceitar a candidatura.
- Como o valor fica travado a partir da primeira candidatura (FR-021), o valor original exibido é
  sempre o que o prestador viu ao se candidatar.
- Pedidos e candidaturas anteriores não são migrados; a ausência de valor acordado num pedido em
  andamento ou concluído é tratada como igual ao valor original.
- Chat, várias rodadas de negociação e notificações estão fora do escopo; o prestador conhece a
  decisão ao abrir Meus pedidos.
- Pagamento continua fora do aplicativo; o valor acordado é informativo para as partes.
