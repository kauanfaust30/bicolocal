import 'dart:async';

import 'package:bicolocal/core/app.dart';
import 'package:bicolocal/features/candidaturas/domain/candidatura.dart';
import 'package:bicolocal/features/conta/domain/perfil.dart';
import 'package:bicolocal/features/pedidos/domain/pedido.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/builders/test_data.dart';
import '../../../support/fakes/fake_repositories.dart';

/// Contratante decide sobre a contraproposta nas candidaturas (003 US2;
/// contracts/telas-e-rotas.md, "Candidaturas").
void main() {
  final contratante = criarContaTeste(
    uid: 'contratante-1',
    nome: 'Ana Silva',
    perfil: Perfil.contratante,
  );
  final pedido = criarPedidoTeste(
    id: 'pedido-1',
    contratanteUid: contratante.uid,
    dataDesejada: DateTime.utc(2099, 1, 3),
    validadeAte: DateTime.utc(2099, 1, 2),
    valorCentavos: 10000,
    totalCandidaturas: 2,
  );
  late FakePedidoRepository pedidos;
  late FakeCandidaturaRepository candidaturas;

  Future<void> abrir(
    WidgetTester tester, {
    List<Candidatura>? itens,
    int falhasListar = 0,
    Future<void>? atrasoListar,
  }) async {
    pedidos = FakePedidoRepository(pedidos: [pedido]);
    candidaturas =
        FakeCandidaturaRepository(
            itens:
                itens ??
                [
                  criarCandidaturaTeste(
                    pedidoId: 'pedido-1',
                    prestadorUid: 'prestador-1',
                    valorOriginalCentavos: 10000,
                    propostaCentavos: 12000,
                  ),
                  criarCandidaturaTeste(
                    pedidoId: 'pedido-1',
                    prestadorUid: 'prestador-2',
                    valorOriginalCentavos: 10000,
                  ),
                ],
            pedidos: pedidos,
          )
          ..falhasListar = falhasListar
          ..atrasoListar = atrasoListar
          ..copiasFotoPrestador['pedido-1:prestador-1'] = criarFotoTeste(
            marca: 1,
          );
    await tester.pumpWidget(
      BicoLocalApp(
        contaRepository: FakeContaRepository(contaInicial: contratante),
        pedidoRepository: pedidos,
        candidaturaRepository: candidaturas,
        perfilRepository: FakePerfilRepository(
          perfis: {
            'prestador-1': criarPerfilTeste(
              uid: 'prestador-1',
              nome: 'Bruno Lima',
            ),
            'prestador-2': criarPerfilTeste(
              uid: 'prestador-2',
              nome: 'Carla Dias',
            ),
          },
          fotoPropria: criarFotoTeste(marca: 9),
        ),
        avaliacaoRepository: FakeAvaliacaoRepository(),
        seletorFoto: FakeSeletorFoto(),
        initialLocation: '/pedidos/pedido-1/candidaturas',
      ),
    );
    if (atrasoListar == null) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tocar(WidgetTester tester, Finder alvo) async {
    await tester.ensureVisible(alvo);
    await tester.pumpAndSettle();
    await tester.tap(alvo);
    await tester.pumpAndSettle();
  }

  Candidatura daLista(String uid) =>
      candidaturas.itens.singleWhere((item) => item.prestadorUid == uid);

  testWidgets('mostra valores lado a lado e as ações de cada candidatura', (
    tester,
  ) async {
    await abrir(tester);

    expect(
      find.bySemanticsLabel('Valor oferecido: R\$ 100,00'),
      findsNWidgets(2),
    );
    expect(
      find.bySemanticsLabel(
        'Proposta do prestador: R\$ 120,00, aguardando sua decisão',
      ),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Inicial de Bruno Lima'), findsOneWidget);
    expect(find.text('Aceitar por R\$ 120,00'), findsOneWidget);
    expect(find.text('Aceitar por R\$ 100,00'), findsNWidgets(2));
    expect(find.text('Recusar proposta'), findsOneWidget);
    expect(find.text('Recusar prestador'), findsNWidgets(2));
  });

  testWidgets('aceitar a proposta pede confirmação e define o valor acordado', (
    tester,
  ) async {
    await abrir(tester);

    await tocar(tester, find.text('Aceitar por R\$ 120,00'));
    expect(
      find.text(
        'Aceitar Bruno Lima por R\$ 120,00? O pedido passa a em andamento e '
        'as outras candidaturas são recusadas.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(pedidos.pedidos.single.estado, EstadoPedido.aberto);

    await tocar(tester, find.text('Aceitar por R\$ 120,00'));
    await tester.tap(find.widgetWithText(FilledButton, 'Aceitar'));
    await tester.pumpAndSettle();

    expect(pedidos.pedidos.single.estado, EstadoPedido.emAndamento);
    expect(pedidos.pedidos.single.valorAcordadoCentavos, 12000);
    expect(pedidos.pedidos.single.valorCentavos, 10000);
    expect(find.text('Prestador aceito por R\$ 120,00.'), findsOneWidget);
    expect(find.text('Valor acordado: R\$ 120,00'), findsOneWidget);
    expect(find.bySemanticsLabel('Foto de Bruno Lima'), findsOneWidget);
    expect(find.text('Recusar prestador'), findsNothing);
  });

  testWidgets('aceitar pelo valor oferecido recusa a proposta', (tester) async {
    await abrir(tester);

    await tocar(tester, find.text('Aceitar por R\$ 100,00').first);
    expect(
      find.text(
        'Aceitar Bruno Lima por R\$ 100,00? O pedido passa a em andamento e '
        'as outras candidaturas são recusadas.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Aceitar'));
    await tester.pumpAndSettle();

    expect(pedidos.pedidos.single.valorAcordadoCentavos, 10000);
    expect(
      daLista('prestador-1').contraproposta?.estado,
      EstadoContraproposta.recusada,
    );
  });

  testWidgets('recusar a proposta mantém o prestador pelo valor oferecido', (
    tester,
  ) async {
    await abrir(tester);

    await tocar(tester, find.text('Recusar proposta'));
    expect(
      find.text(
        'Recusar a proposta de R\$ 120,00? Bruno Lima continua na lista pelo '
        'valor oferecido.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Recusar proposta'));
    await tester.pumpAndSettle();

    expect(daLista('prestador-1').estado, EstadoCandidatura.pendente);
    expect(
      daLista('prestador-1').contraproposta?.estado,
      EstadoContraproposta.recusada,
    );
    expect(find.text('Proposta recusada'), findsOneWidget);
    expect(find.text('Recusar proposta'), findsNothing);
    expect(find.text('Aceitar por R\$ 120,00'), findsNothing);
    expect(find.text('Aceitar por R\$ 100,00'), findsNWidgets(2));
  });

  testWidgets('recusar o prestador não muda o pedido', (tester) async {
    await abrir(tester);

    await tocar(tester, find.text('Recusar prestador').last);
    expect(
      find.text('Recusar Carla Dias? Essa decisão não pode ser desfeita.'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Recusar'));
    await tester.pumpAndSettle();

    expect(daLista('prestador-2').estado, EstadoCandidatura.recusada);
    expect(pedidos.pedidos.single.estado, EstadoPedido.aberto);
    expect(find.text('Recusada'), findsOneWidget);
    expect(find.text('Recusar prestador'), findsOneWidget);
  });

  testWidgets('aceite simultâneo mostra a mensagem de corrida', (tester) async {
    await abrir(tester);
    candidaturas.pedidoJaAceito = true;

    await tocar(tester, find.text('Aceitar por R\$ 120,00'));
    await tester.tap(find.widgetWithText(FilledButton, 'Aceitar'));
    await tester.pumpAndSettle();

    expect(
      find.text('Este pedido já tem um prestador escolhido. Atualize a lista.'),
      findsOneWidget,
    );
    expect(find.text('Atualizar lista'), findsOneWidget);
    expect(daLista('prestador-1').estado, EstadoCandidatura.pendente);
  });

  testWidgets('estado de carregando', (tester) async {
    final atraso = Completer<void>();
    await abrir(tester, atrasoListar: atraso.future);
    expect(find.text('Carregando candidaturas…'), findsOneWidget);
    atraso.complete();
    await tester.pumpAndSettle();
    expect(find.text('Bruno Lima'), findsOneWidget);
  });

  testWidgets('estado vazio', (tester) async {
    await abrir(tester, itens: const []);
    expect(
      find.text('Ainda não há candidaturas para este pedido.'),
      findsOneWidget,
    );
  });

  testWidgets('estado de erro com nova tentativa', (tester) async {
    await abrir(tester, falhasListar: 1);
    expect(
      find.text('Não foi possível carregar as candidaturas. Tente novamente.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    expect(find.text('Bruno Lima'), findsOneWidget);
  });

  testWidgets('valores viram coluna a 320 dp com texto a 200%', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await abrir(tester);

    expect(tester.takeException(), isNull);
    final oferecido = tester.getTopLeft(
      find.bySemanticsLabel('Valor oferecido: R\$ 100,00').first,
    );
    final proposta = tester.getTopLeft(
      find.bySemanticsLabel(
        'Proposta do prestador: R\$ 120,00, aguardando sua decisão',
      ),
    );
    expect(proposta.dy, greaterThan(oferecido.dy));
  });
}
