# Contrato de telas e rotas — 003

Vale tudo da seção "Navegação" de `specs/002-perfil-e-avaliacoes/contracts/telas-e-rotas.md`:
`BotaoVoltar` na `AppBar` de toda tela nova, avançar com `context.push`, e depois de uma ação
concluída mostrar SnackBar e chamar `context.pop()`. Textos em português; alvos de toque ≥ 48 dp;
valores no formato R$ 1.250,00. Nenhum widget acessa o Firestore: as telas falam com
`CandidaturaController` e `PedidoController`.

## Rota nova

| Rota | Tela | Quem acessa | Redirect |
|---|---|---|---|
| `/pedidos/:pedidoId/candidatar` | Candidatar-se | prestador | outro perfil → `/inicio` (no `redirect` do `router.dart`, junto da regra atual de `/pedidos` só para prestador); pedido não legível ou não aberto → estado de erro com "Voltar" |

Origem: botão "Candidatar-se" do card em Pedidos por cidade, agora com
`context.push('/pedidos/${pedido.id}/candidatar')`, em vez de candidatar direto.

## Candidatar-se (nova)

- Título "Candidatar-se". Resumo do pedido: título, categoria, local, data desejada e
  "Valor oferecido: R$ 100,00".
- Interruptor "Propor outro valor" (desligado por padrão). Ligado, mostra o campo "Valor que você
  propõe (R$)" com teclado numérico e o aviso "Você só pode propor um valor uma vez. Depois de
  enviada, a proposta não pode ser alterada."
- Botão "Enviar candidatura". Desligado o interruptor, a candidatura sai pelo valor oferecido.
  Ligado, o botão mostra "Enviar com proposta de R$ X".
- Erros de campo: os de research D7, junto ao campo.
- Estados: **carregando** o pedido ("Carregando pedido…"); **erro** ao carregar (mensagem e
  "Tentar novamente"); pedido indisponível ("Este pedido não está mais aberto para
  candidaturas." e "Voltar"); **enviando** (botão desabilitado com indicador); **falha no envio**
  (mensagem acima do botão; o valor digitado é mantido; nova tentativa sem duplicar).
- Já candidatado: "Você já se candidatou a este pedido." e "Ver em Meus pedidos".
- Sucesso: SnackBar "Candidatura enviada." (ou "Candidatura enviada com proposta de R$ X.") e
  `context.pop()`.

## Candidaturas (`/pedidos/:pedidoId/candidaturas`, alterada)

Cada card de candidatura mostra:

- `AvatarPessoa` com a inicial do nome (foto só depois do aceite; 002 FR-020), o nome, a reputação
  e "Ver perfil" (sem mudança).
- **Valores lado a lado** (widget `ValoresDaCandidatura`):

  ```text
  ┌──────────────────────┬──────────────────────┐
  │ Valor oferecido      │ Proposta do prestador│
  │ R$ 100,00            │ R$ 120,00            │
  │                      │ Aguardando sua decisão│
  └──────────────────────┴──────────────────────┘
  ```

  Sem contraproposta: só "Valor oferecido". Proposta recusada: "Proposta recusada" no lugar do
  estado. Em telas estreitas (320 dp ou texto a 200%), as colunas viram linhas. Rótulos
  acessíveis: "Valor oferecido: R$ 100,00" e "Proposta do prestador: R$ 120,00, aguardando sua
  decisão".
- **Ações** (candidatura pendente com pedido aberto):
  - Com proposta enviada: "Aceitar por R$ 120,00" (principal), "Aceitar por R$ 100,00",
    "Recusar proposta" e "Recusar prestador".
  - Sem proposta, ou com proposta recusada: "Aceitar por R$ 100,00" e "Recusar prestador".
- **Confirmações** (FR-012), com `AlertDialog`:
  - Aceitar: "Aceitar {nome} por R$ X? O pedido passa a em andamento e as outras candidaturas são
    recusadas." Botões "Cancelar" e "Aceitar".
  - Recusar proposta: "Recusar a proposta de R$ X? {nome} continua na lista pelo valor oferecido."
  - Recusar prestador: "Recusar {nome}? Essa decisão não pode ser desfeita."
- Depois de aceitar: SnackBar "Prestador aceito por R$ X." e a lista recarrega; o card aceito mostra
  a foto (002) e "Valor acordado: R$ X".
- Estados da lista (sem mudança de comportamento): carregando, vazio ("Ainda não há candidaturas
  para este pedido.") e erro com "Tentar novamente".
- Erros de ação: "Este pedido já tem um prestador escolhido. Atualize a lista." (corrida, research
  D5); "Não foi possível concluir a ação. Verifique sua conexão e tente novamente."; permissão,
  conforme 001 FR-031.

## Meus pedidos (`/meus-pedidos`, alterada)

### Prestador

Duas seções, cada uma com seus estados de carregando, vazio e erro (com "Tentar novamente"):

1. **Minhas candidaturas** (nova): uma linha por candidatura pendente ou recusada, com
   `pedidoTitulo`, "Valor oferecido: R$ X" e, se houver proposta, "Sua proposta: R$ Y" e o selo:
   - `enviada` → "Contraproposta enviada"
   - `aceita` → "Contraproposta aceita"
   - `recusada` com candidatura pendente → "Contraproposta recusada · sua candidatura segue pelo
     valor oferecido"
   - candidatura recusada → "Candidatura não aceita"
   Vazio: "Você ainda não se candidatou a nenhum pedido."
   Candidaturas aceitas aparecem na seção 2.
2. **Pedidos em que fui escolhido** (seção atual): o card mostra "Valor acordado: R$ X" e, se for
   diferente, "Valor oferecido: R$ Y"; com proposta aceita, também o selo "Contraproposta aceita".
   Ações sem mudança (ver o contato, ver o contratante, cancelar e avaliar; 002 FR-029).

### Contratante

Cards de pedido em andamento ou concluído mostram "Valor acordado" e "Valor oferecido" quando
forem diferentes (FR-015). Sem outras mudanças.

## Gerenciar pedido (`/pedidos/:pedidoId/gerenciar`, alterada)

Com `pedido.valorTravado`, o campo valor fica somente leitura e mostra abaixo: "O valor não pode
mais ser mudado porque o pedido já recebeu candidaturas." Os demais campos seguem editáveis. Se o
servidor recusar a mudança de valor (a primeira candidatura chegou durante a edição), a mensagem
aparece junto ao campo e os dados preenchidos são mantidos.
