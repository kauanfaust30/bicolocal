import 'dart:async';

import 'package:bicolocal/core/app.dart';
import 'package:bicolocal/core/widgets/botao_voltar.dart';
import 'package:bicolocal/features/candidaturas/domain/candidatura.dart';
import 'package:bicolocal/features/pedidos/domain/pedido.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/builders/test_data.dart';
import '../../../support/fakes/fake_repositories.dart';

/// Tela Candidatar-se (003 US1; contracts/telas-e-rotas.md).
void main() {
  final prestador = criarContaTeste(uid: 'prestador-1', nome: 'Bruno Lima');
  final pedido = criarPedidoTeste(
    id: 'pedido-1',
    contratanteUid: 'contratante-1',
    titulo: 'Pintar muro',
    dataDesejada: DateTime.utc(2099, 1, 3),
    validadeAte: DateTime.utc(2099, 1, 2),
    valorCentavos: 10000,
  );
  late FakePedidoRepository pedidos;
  late FakeCandidaturaRepository candidaturas;

  Future<void> abrir(
    WidgetTester tester, {
    String caminho = '/pedidos/pedido-1/candidatar',
    List<Pedido>? lista,
    List<Candidatura> itens = const [],
    Future<void>? atrasoBusca,
    int falhasBusca = 0,
  }) async {
    pedidos = FakePedidoRepository(pedidos: lista ?? [pedido])
      ..atrasoBusca = atrasoBusca
      ..falhasBusca = falhasBusca;
    candidaturas = FakeCandidaturaRepository(itens: itens, pedidos: pedidos);
    await tester.pumpWidget(
      BicoLocalApp(
        contaRepository: FakeContaRepository(contaInicial: prestador),
        pedidoRepository: pedidos,
        candidaturaRepository: candidaturas,
        perfilRepository: FakePerfilRepository(),
        avaliacaoRepository: FakeAvaliacaoRepository(),
        seletorFoto: FakeSeletorFoto(),
        initialLocation: caminho,
      ),
    );
    if (atrasoBusca == null) {
      await tester.pumpAndSettle();
    } else {
      // O indicador de carregamento anima sem parar; não dá para assentar.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> ligarProposta(WidgetTester tester) async {
    await tester.tap(find.text('Propor outro valor'));
    await tester.pumpAndSettle();
  }

  Future<void> enviar(WidgetTester tester) async {
    final botao = find.byKey(const Key('enviar-candidatura'));
    await tester.ensureVisible(botao);
    await tester.pumpAndSettle();
    await tester.tap(botao);
    await tester.pumpAndSettle();
  }

  testWidgets('mostra carregando e depois o resumo com o valor oferecido', (
    tester,
  ) async {
    final atraso = Completer<void>();
    await abrir(tester, atrasoBusca: atraso.future);
    // A sessão já carregou; a busca do pedido está segura pelo atraso.
    expect(find.text('Carregando pedido…'), findsOneWidget);

    atraso.complete();
    await tester.pumpAndSettle();
    expect(find.text('Candidatar-se'), findsOneWidget);
    expect(find.text('Pintar muro'), findsOneWidget);
    expect(find.text('Valor oferecido: R\$ 100,00'), findsOneWidget);
    expect(find.byType(BotaoVoltar), findsOneWidget);
    expect(find.text('Valor que você propõe (R\$)'), findsNothing);
  });

  testWidgets('erro ao carregar oferece nova tentativa', (tester) async {
    await abrir(tester, falhasBusca: 1);

    expect(
      find.text('Não foi possível carregar o pedido. Verifique sua conexão.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    expect(find.text('Valor oferecido: R\$ 100,00'), findsOneWidget);
  });

  testWidgets('pedido que não está aberto mostra indisponível', (tester) async {
    await abrir(
      tester,
      lista: [pedido.copyWith(estado: EstadoPedido.emAndamento)],
    );

    expect(
      find.text('Este pedido não está mais aberto para candidaturas.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('enviar-candidatura')), findsNothing);
  });

  testWidgets('quem já se candidatou vê o aviso, sem formulário', (
    tester,
  ) async {
    await abrir(
      tester,
      itens: [
        criarCandidaturaTeste(
          pedidoId: 'pedido-1',
          prestadorUid: prestador.uid,
        ),
      ],
    );

    expect(find.text('Você já se candidatou a este pedido.'), findsOneWidget);
    expect(find.byKey(const Key('enviar-candidatura')), findsNothing);
  });

  testWidgets('sem proposta envia pelo valor oferecido', (tester) async {
    await abrir(tester, caminho: '/pedidos');
    await tester.ensureVisible(find.text('Candidatar-se'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Candidatar-se'));
    await tester.pumpAndSettle();

    expect(find.text('Enviar candidatura'), findsOneWidget);
    await enviar(tester);

    expect(candidaturas.itens.single.contraproposta, isNull);
    expect(find.text('Candidatura enviada.'), findsOneWidget);
    // Voltou para a lista de pedidos.
    expect(find.text('Valor oferecido: R\$ 100,00'), findsNothing);
  });

  testWidgets('proposta válida é enviada uma única vez', (tester) async {
    await abrir(tester, caminho: '/pedidos');
    await tester.ensureVisible(find.text('Candidatar-se'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Candidatar-se'));
    await tester.pumpAndSettle();
    await ligarProposta(tester);

    expect(
      find.text(
        'Você só pode propor um valor uma vez. Depois de enviada, a '
        'proposta não pode ser alterada.',
      ),
      findsOneWidget,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Valor que você propõe (R\$)'),
      '120,00',
    );
    await tester.pumpAndSettle();
    expect(find.text('Enviar com proposta de R\$ 120,00'), findsOneWidget);

    final botao = find.byKey(const Key('enviar-candidatura'));
    await tester.ensureVisible(botao);
    await tester.pumpAndSettle();
    await tester.tap(botao);
    await tester.tap(botao, warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(candidaturas.itens, hasLength(1));
    expect(candidaturas.itens.single.contraproposta?.valorCentavos, 12000);
    expect(
      find.text('Candidatura enviada com proposta de R\$ 120,00.'),
      findsOneWidget,
    );
  });

  testWidgets('valor inválido mostra o erro junto ao campo e não envia', (
    tester,
  ) async {
    await abrir(tester);
    await ligarProposta(tester);
    final campo = find.widgetWithText(TextField, 'Valor que você propõe (R\$)');

    await enviar(tester);
    expect(find.text('Informe o valor que você propõe.'), findsOneWidget);

    await tester.enterText(campo, '120,555');
    await enviar(tester);
    expect(
      find.text(
        'Use apenas números, com até duas casas decimais. Exemplo: 120,50.',
      ),
      findsOneWidget,
    );

    await tester.enterText(campo, '100,00');
    await enviar(tester);
    expect(
      find.text(
        'Informe um valor diferente do oferecido (R\$ 100,00). Para aceitar '
        'o valor oferecido, desligue a contraproposta.',
      ),
      findsOneWidget,
    );
    expect(candidaturas.itens, isEmpty);
  });

  testWidgets('falha no envio mantém o valor e permite tentar de novo', (
    tester,
  ) async {
    await abrir(tester);
    candidaturas.falharEnvio = true;
    await ligarProposta(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'Valor que você propõe (R\$)'),
      '120,00',
    );
    await enviar(tester);

    expect(
      find.text('Não foi possível enviar a candidatura. Tente novamente.'),
      findsOneWidget,
    );
    expect(find.text('120,00'), findsOneWidget);
    expect(candidaturas.itens, isEmpty);

    candidaturas.falharEnvio = false;
    await enviar(tester);
    expect(candidaturas.itens, hasLength(1));
  });
}
