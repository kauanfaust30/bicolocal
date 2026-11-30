import 'package:bicolocal/core/app.dart';
import 'package:bicolocal/features/conta/domain/conta.dart';
import 'package:bicolocal/features/conta/domain/perfil.dart';
import 'package:bicolocal/features/pedidos/domain/pedido.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/builders/test_data.dart';
import '../../../support/fakes/fake_repositories.dart';

/// Valor travado em Gerenciar (003 FR-021) e valores oferecido e acordado nos
/// cartões (003 FR-015).
void main() {
  final contratante = criarContaTeste(
    uid: 'contratante-1',
    nome: 'Ana Silva',
    perfil: Perfil.contratante,
  );
  final prestador = criarContaTeste(uid: 'prestador-1', nome: 'Bruno Lima');
  final aberto = criarPedidoTeste(
    id: 'pedido-1',
    contratanteUid: contratante.uid,
    dataDesejada: DateTime.utc(2099, 1, 3),
    validadeAte: DateTime.utc(2099, 1, 2),
    valorCentavos: 10000,
  );
  const aviso =
      'O valor não pode mais ser mudado porque o pedido já recebeu '
      'candidaturas.';
  late FakePedidoRepository pedidos;

  Future<void> abrir(
    WidgetTester tester, {
    required Conta conta,
    required String caminho,
    required List<Pedido> lista,
  }) async {
    pedidos = FakePedidoRepository(pedidos: lista);
    await tester.pumpWidget(
      BicoLocalApp(
        contaRepository: FakeContaRepository(contaInicial: conta),
        pedidoRepository: pedidos,
        candidaturaRepository: FakeCandidaturaRepository(),
        perfilRepository: FakePerfilRepository(),
        avaliacaoRepository: FakeAvaliacaoRepository(),
        seletorFoto: FakeSeletorFoto(),
        initialLocation: caminho,
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder campoValor() => find.widgetWithText(TextField, 'Valor em reais');

  /// O campo de valor fica abaixo da dobra; a lista só constrói o visível.
  Future<void> mostrarValor(WidgetTester tester) async {
    await tester.scrollUntilVisible(
      find.text('Valor em reais'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  group('Gerenciar pedido', () {
    testWidgets('com candidatura, o valor fica somente leitura com aviso', (
      tester,
    ) async {
      await abrir(
        tester,
        conta: contratante,
        caminho: '/pedidos/pedido-1/gerenciar',
        lista: [aberto.copyWith(totalCandidaturas: 1)],
      );

      await tester.scrollUntilVisible(
        find.text('Título'),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      // Os outros campos continuam editáveis.
      expect(
        tester
            .widget<TextField>(find.widgetWithText(TextField, 'Título'))
            .readOnly,
        isFalse,
      );
      await mostrarValor(tester);
      expect(tester.widget<TextField>(campoValor()).readOnly, isTrue);
      expect(find.text(aviso), findsOneWidget);
    });

    testWidgets('sem candidatura, o valor é editável', (tester) async {
      await abrir(
        tester,
        conta: contratante,
        caminho: '/pedidos/pedido-1/gerenciar',
        lista: [aberto],
      );

      await mostrarValor(tester);
      expect(tester.widget<TextField>(campoValor()).readOnly, isFalse);
      expect(find.text(aviso), findsNothing);
    });

    testWidgets(
      'candidatura que chega durante a edição: erro no campo, dados mantidos',
      (tester) async {
        await abrir(
          tester,
          conta: contratante,
          caminho: '/pedidos/pedido-1/gerenciar',
          lista: [aberto],
        );
        // A primeira candidatura chega depois de a tela abrir.
        pedidos.pedidos[0] = aberto.copyWith(totalCandidaturas: 1);

        await tester.enterText(
          find.widgetWithText(TextField, 'Título'),
          'Pintar o muro todo',
        );
        await mostrarValor(tester);
        await tester.enterText(campoValor(), '90,00');
        final salvar = find.text('Salvar alterações');
        await tester.ensureVisible(salvar);
        await tester.pumpAndSettle();
        await tester.tap(salvar);
        await tester.pumpAndSettle();

        await mostrarValor(tester);
        expect(find.text(aviso), findsOneWidget);
        expect(find.text('90,00'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Pintar o muro todo'),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Pintar o muro todo'), findsOneWidget);
        expect(pedidos.pedidos.single.valorCentavos, 10000);
      },
    );
  });

  group('Meus pedidos', () {
    final aceito = aberto.copyWith(
      estado: EstadoPedido.emAndamento,
      prestadorEscolhidoUid: prestador.uid,
      valorAcordadoCentavos: 12000,
      totalCandidaturas: 2,
    );

    for (final (quem, conta) in [
      ('contratante', contratante),
      ('prestador escolhido', prestador),
    ]) {
      testWidgets('$quem vê valor acordado e oferecido quando diferentes', (
        tester,
      ) async {
        await abrir(
          tester,
          conta: conta,
          caminho: '/meus-pedidos',
          lista: [aceito],
        );

        expect(find.text('Valor acordado: R\$ 120,00'), findsOneWidget);
        expect(find.text('Valor oferecido: R\$ 100,00'), findsOneWidget);
      });
    }

    testWidgets('acordado igual ao oferecido mostra só o valor', (
      tester,
    ) async {
      await abrir(
        tester,
        conta: contratante,
        caminho: '/meus-pedidos',
        lista: [aceito.copyWith(valorAcordadoCentavos: 10000)],
      );

      expect(find.text('R\$ 100,00'), findsOneWidget);
      expect(find.textContaining('Valor acordado'), findsNothing);
    });

    testWidgets('prestador escolhido continua só com ver, cancelar e avaliar', (
      tester,
    ) async {
      await abrir(
        tester,
        conta: prestador,
        caminho: '/meus-pedidos',
        lista: [aceito],
      );

      expect(find.text('Gerenciar pedido'), findsNothing);
      expect(find.text('Cancelar pedido'), findsOneWidget);
    });
  });
}
