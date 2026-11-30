# Quickstart: validar a contraproposta de valor

Roteiro para provar que a 003 funciona. Detalhes de dados em [data-model.md](data-model.md),
regras em [contracts/firestore-security.md](contracts/firestore-security.md) e telas em
[contracts/telas-e-rotas.md](contracts/telas-e-rotas.md).

## 1. Automático (obrigatório antes de dizer que terminou)

```powershell
flutter pub get
flutter analyze
flutter test
```

Esperado: `flutter analyze` sem problemas e todos os testes passando, incluindo:

- `test/features/candidaturas/domain/contraproposta_validator_test.dart`
- `test/features/candidaturas/domain/candidatura_service_test.dart`
- `test/features/pedidos/domain/pedido_edicao_test.dart` (valor travado)
- `test/features/candidaturas/presentation/candidatar_page_test.dart`
- `test/features/candidaturas/presentation/revisar_candidaturas_page_test.dart`
- `test/features/pedidos/presentation/meus_pedidos_page_test.dart`
- `test/firestore_rules_003_test.dart` e os testes de regras da 002 (que continuam passando)
- `test/features/pedidos/data/firestore_index_configuration_test.dart`

## 2. Publicar regras e índices (pede confirmação)

Só depois de o passo 1 passar por completo. Regras, índices e a versão nova do app vão juntos: a
regra nova de candidatura exige os campos novos, e versões antigas do app deixariam de conseguir se
candidatar. O índice novo (`fieldOverrides` de `applications.prestadorUid`) precisa ir neste
deploy, senão Minhas candidaturas falha.

```powershell
firebase deploy --only firestore:rules,firestore:indexes
```

## 3. Manual no app (dois aparelhos ou emulador e web)

Contas: contratante C e prestadores P1, P2 e P3, todos da mesma cidade. Para o teste mínimo com
duas contas, use C e P1, pule os passos 5, 12 e 13 e faça os passos 10 e 11 com P1 no lugar de P3.

**Use só pedidos criados depois do deploy.** Pedidos antigos não têm `totalCandidaturas`, e o valor
deles não trava (research D3).

| # | Passos | Esperado |
|---|---|---|
| 1 | C publica "Pintar muro" por R$ 100,00 | Pedido aberto; em Gerenciar, o valor é editável |
| 2 | P1 abre Candidatar-se, liga "Propor outro valor", digita 100,00 | Erro "Informe um valor diferente do oferecido (R$ 100,00)…" |
| 3 | P1 digita 120,555 | Erro de no máximo duas casas decimais |
| 4 | P1 envia com 120,00 | "Candidatura enviada com proposta de R$ 120,00."; em Meus pedidos aparece "Contraproposta enviada" |
| 5 | P2 se candidata sem proposta | Candidatura pelo valor oferecido |
| 6 | C abre Gerenciar | Valor somente leitura com o aviso de candidaturas |
| 7 | C abre Candidaturas | P1 com R$ 100,00 e R$ 120,00 lado a lado e inicial do nome; P2 só com R$ 100,00 |
| 8 | C toca "Recusar proposta" em P1 e confirma | P1 continua pendente; P1 vê "Contraproposta recusada · sua candidatura segue pelo valor oferecido" |
| 9 | C tenta de novo aceitar a proposta de P1 | O botão não é mais oferecido |
| 10 | Pedido novo: P3 propõe R$ 90,00; C toca "Aceitar por R$ 90,00" e confirma | Pedido em andamento; valor acordado R$ 90,00 e oferecido R$ 100,00 para as duas partes; foto liberada (002); P3 vê "Contraproposta aceita" |
| 11 | Com o pedido em andamento, P3 abre Meus pedidos | Só ver o contato, ver o contratante e cancelar; sem editar |
| 12 | Corrida: dois aparelhos com a conta C tocam "Aceitar" em candidatos diferentes ao mesmo tempo | Um aceite vale; o outro mostra "Este pedido já tem um prestador escolhido. Atualize a lista." |
| 13 | C toca "Recusar prestador" em P2 num pedido aberto | P2 vê "Candidatura não aceita"; o pedido continua aberto |
| 14 | Sem rede, P1 envia uma candidatura com proposta | Mensagem de falha; o valor digitado continua no campo; nova tentativa registra uma só candidatura |

## 4. Opcional: emulador de regras

Para quem tiver Node e Java: `firebase emulators:start --only firestore` e, num script de
`@firebase/rules-unit-testing` fora do repositório, tentar cada ramo negado da matriz FR-016 do
contrato (prestador mudando `contrapropostaEstado`, prestador acrescentando proposta a candidatura
existente, contratante mudando o valor com `totalCandidaturas > 0`, segundo aceite).
