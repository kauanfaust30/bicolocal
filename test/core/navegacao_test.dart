import 'package:bicolocal/core/app.dart';
import 'package:bicolocal/features/conta/domain/conta.dart';
import 'package:bicolocal/features/conta/domain/perfil.dart';
import 'package:bicolocal/features/pedidos/domain/categoria.dart';
import 'package:bicolocal/features/pedidos/domain/pedido.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/builders/test_data.dart';
import '../support/fakes/fake_repositories.dart';

/// Regra de navegação (contracts/telas-e-rotas.md, "Navegação"): avançar
/// empilha com push; Voltar desempilha; ações concluídas voltam à origem;
/// rota aberta por link volta ao Início; redirects não ficam na pilha.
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
    titulo: 'Pintar a sala',
    dataDesejada: DateTime.utc(2099, 1, 3),
    validadeAte: DateTime.utc(2099, 1, 2),
  );
  final emAndamento =
      criarPedidoTeste(
        id: 'pedido-2',
        contratanteUid: contratante.uid,
        titulo: 'Limpar o quintal',
        dataDesejada: DateTime.utc(2099, 1, 3),
        validadeAte: DateTime.utc(2099, 1, 2),
      ).copyWith(
        estado: EstadoPedido.emAndamento,
        prestadorEscolhidoUid: prestador.uid,
      );
  final concluido =
      criarPedidoTeste(
        id: 'pedido-3',
        contratanteUid: contratante.uid,
        titulo: 'Montar estante',
        dataDesejada: DateTime.utc(2099, 1, 3),
        validadeAte: DateTime.utc(2099, 1, 2),
      ).copyWith(
        estado: EstadoPedido.concluido,
        prestadorEscolhidoUid: prestador.uid,
      );

  Future<FakeContaRepository> abrir(
    WidgetTester tester, {
    required String local,
    Conta? conta,
    List<Pedido>? pedidos,
  }) async {
    final contas = FakeContaRepository(contaInicial: conta);
    await tester.pumpWidget(
      BicoLocalApp(
        contaRepository: contas,
        pedidoRepository: FakePedidoRepository(
          categorias: const [Categoria(id: 'reparos', nome: 'Reparos')],
          pedidos: pedidos ?? [aberto, emAndamento, concluido],
        ),
        candidaturaRepository: FakeCandidaturaRepository(),
        perfilRepository: FakePerfilRepository(
          perfis: {
            contratante.uid: criarPerfilTeste(
              uid: contratante.uid,
              nome: 'Ana Silva',
              perfil: Perfil.contratante,
            ),
            prestador.uid: criarPerfilTeste(
              uid: prestador.uid,
              nome: 'Bruno Lima',
            ),
          },
        ),
        avaliacaoRepository: FakeAvaliacaoRepository(),
        seletorFoto: FakeSeletorFoto(foto: criarFotoTeste()),
        initialLocation: local,
      ),
    );
    await tester.pumpAndSettle();
    return contas;
  }

  GoRouter roteador(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(Scaffold).last));

  Finder voltar() => find.byTooltip('Voltar');

  Future<void> tocar(WidgetTester tester, Finder alvo) async {
    // Itens no fim de listas longas só existem depois de rolar.
    if (alvo.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        alvo,
        250,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(alvo);
    await tester.pumpAndSettle();
    await tester.tap(alvo);
    await tester.pumpAndSettle();
  }

  void expectInicio(WidgetTester tester) {
    // Título da barra: a saudação pode ter rolado para fora da tela.
    expect(find.text('BicoLocal'), findsOneWidget);
    expect(voltar(), findsNothing);
    expect(roteador(tester).canPop(), isFalse, reason: 'Início é a base');
  }

  testWidgets('Início → Meus pedidos → Gerenciar; voltar duas vezes', (
    tester,
  ) async {
    await abrir(tester, local: '/inicio', conta: contratante);

    await tocar(tester, find.text('Meus pedidos'));
    await tocar(tester, find.text('Gerenciar pedido').first);
    expect(find.text('Salvar alterações'), findsOneWidget);

    await tocar(tester, voltar());
    expect(find.text('Meus pedidos'), findsOneWidget);

    await tocar(tester, voltar());
    expectInicio(tester);
  });

  testWidgets('depois de publicar, voltar não reabre o formulário', (
    tester,
  ) async {
    await abrir(tester, local: '/inicio', conta: contratante);
    await tocar(tester, find.text('Publicar pedido'));
    expect(find.text('Novo pedido'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Título'),
      'Trocar torneira',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Descrição'),
      'Torneira da cozinha pingando',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Local do serviço'),
      'Centro',
    );
    await tocar(tester, find.byType(DropdownButtonFormField<Categoria>));
    await tocar(tester, find.text('Reparos').last);
    await tocar(tester, find.text('Data desejada'));
    await tocar(tester, find.text('Selecionar'));
    await tocar(tester, find.text('Validade até'));
    await tocar(tester, find.text('Selecionar'));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Valor em reais'),
      '80',
    );
    await tocar(tester, find.text('Publicar pedido'));

    expect(find.text('Pedido publicado com sucesso.'), findsOneWidget);
    expect(find.text('Novo pedido'), findsNothing);
    expectInicio(tester);
  });

  testWidgets('depois de salvar a edição, volta para Meus pedidos', (
    tester,
  ) async {
    await abrir(tester, local: '/inicio', conta: contratante);
    await tocar(tester, find.text('Meus pedidos'));
    await tocar(tester, find.text('Gerenciar pedido').first);

    await tocar(tester, find.text('Salvar alterações'));

    expect(find.text('Alterações salvas.'), findsOneWidget);
    expect(find.text('Salvar alterações'), findsNothing);
    expect(find.text('Meus pedidos'), findsOneWidget);
    await tocar(tester, voltar());
    expectInicio(tester);
  });

  testWidgets('cancelar em Gerenciar volta para Meus pedidos', (tester) async {
    await abrir(
      tester,
      local: '/inicio',
      conta: contratante,
      pedidos: [aberto],
    );
    await tocar(tester, find.text('Meus pedidos'));
    await tocar(tester, find.text('Gerenciar pedido'));

    await tocar(tester, find.text('Cancelar pedido'));

    expect(find.text('Pedido cancelado.'), findsOneWidget);
    expect(find.text('Salvar alterações'), findsNothing);
    expect(find.text('Meus pedidos'), findsOneWidget);
  });

  testWidgets(
    'concluir a partir de Gerenciar volta para Meus pedidos, não para o '
    'formulário',
    (tester) async {
      await abrir(
        tester,
        local: '/inicio',
        conta: contratante,
        pedidos: [emAndamento],
      );
      await tocar(tester, find.text('Meus pedidos'));
      await tocar(tester, find.text('Gerenciar pedido'));
      await tocar(tester, find.text('Concluir pedido'));
      await tocar(tester, find.byKey(const Key('botao-concluir')));

      expect(find.text('Pedido concluído.'), findsOneWidget);
      expect(find.text('Salvar alterações'), findsNothing);
      expect(find.text('Meus pedidos'), findsOneWidget);
      expect(find.text('Avaliar'), findsOneWidget);
      await tocar(tester, voltar());
      expectInicio(tester);
    },
  );

  testWidgets('depois de avaliar, voltar não reabre a avaliação', (
    tester,
  ) async {
    await abrir(
      tester,
      local: '/inicio',
      conta: contratante,
      pedidos: [concluido],
    );
    await tocar(tester, find.text('Meus pedidos'));
    await tocar(tester, find.text('Avaliar'));
    await tocar(tester, find.byTooltip('5 estrelas'));
    await tocar(tester, find.text('Enviar avaliação'));

    expect(find.text('Você já avaliou'), findsOneWidget);
    expect(find.text('Enviar avaliação'), findsNothing);
    await tocar(tester, voltar());
    expectInicio(tester);
  });

  testWidgets('Candidaturas → Perfil; voltar retorna às candidaturas', (
    tester,
  ) async {
    await abrir(tester, local: '/inicio', conta: contratante);
    await tocar(tester, find.text('Meus pedidos'));
    await tocar(tester, find.text('Ver candidaturas'));
    expect(find.text('Candidaturas'), findsOneWidget);

    await tocar(tester, voltar());
    expect(find.text('Meus pedidos'), findsOneWidget);
  });

  testWidgets('Pedidos da cidade → Perfil do contratante; voltar duas vezes', (
    tester,
  ) async {
    await abrir(tester, local: '/inicio', conta: prestador);
    await tocar(tester, find.text('Ver pedidos da minha cidade'));
    await tocar(tester, find.text('Ver contratante').first);
    expect(find.text('Perfil'), findsOneWidget);

    await tocar(tester, voltar());
    expect(find.text('Pedidos por cidade'), findsOneWidget);
    await tocar(tester, voltar());
    expectInicio(tester);
  });

  group('rota aberta por link: voltar leva ao Início', () {
    final rotas = <String, (String, Conta)>{
      'Novo pedido': ('/pedidos/novo', contratante),
      'Meus pedidos': ('/meus-pedidos', contratante),
      'Gerenciar pedido': ('/pedidos/pedido-1/gerenciar', contratante),
      'Concluir pedido': ('/pedidos/pedido-2/concluir', contratante),
      'Candidaturas': ('/pedidos/pedido-1/candidaturas', contratante),
      'Pedidos por cidade': ('/pedidos', prestador),
      'Avaliar': ('/pedidos/pedido-3/avaliar', contratante),
      'Meu perfil': ('/perfil', contratante),
      'Perfil': ('/perfis/contratante-1?pedido=pedido-1', prestador),
    };
    for (final MapEntry(key: titulo, value: (local, conta)) in rotas.entries) {
      testWidgets(titulo, (tester) async {
        await abrir(tester, local: local, conta: conta);
        expect(find.text(titulo), findsWidgets);
        expect(roteador(tester).canPop(), isFalse);

        await tocar(tester, voltar());

        expectInicio(tester);
      });
    }
  });

  testWidgets('Cadastro volta para Entrar', (tester) async {
    await abrir(tester, local: '/entrar');
    expect(voltar(), findsNothing);

    await tocar(tester, find.text('Criar conta'));
    expect(find.text('Cadastro'), findsOneWidget);

    await tocar(tester, voltar());
    expect(find.text('Entrar'), findsWidgets);
    expect(find.text('Cadastro'), findsNothing);
  });

  testWidgets('Cadastro aberto por link também volta para Entrar', (
    tester,
  ) async {
    await abrir(tester, local: '/cadastro');

    await tocar(tester, voltar());

    expect(find.text('Cadastro'), findsNothing);
    expect(find.text('Entrar'), findsWidgets);
  });

  testWidgets('o redirect para a foto obrigatória não fica no histórico', (
    tester,
  ) async {
    final contas = await abrir(
      tester,
      local: '/meus-pedidos',
      conta: criarContaTeste(
        uid: 'sem-foto',
        perfil: Perfil.contratante,
        temFoto: false,
      ),
    );
    expect(find.text('Adicionar foto'), findsOneWidget);
    expect(find.text('Meus pedidos'), findsNothing);
    expect(roteador(tester).canPop(), isFalse);

    await tocar(tester, find.text('Escolher da galeria'));
    await tocar(tester, find.text('Usar esta foto'));

    expect(contas.fotoAdicionada, isNotNull);
    expectInicio(tester);
  });

  testWidgets('Adicionar foto tem Voltar acessível', (tester) async {
    await abrir(
      tester,
      local: '/foto',
      conta: criarContaTeste(perfil: Perfil.contratante, temFoto: false),
    );

    expect(voltar(), findsOneWidget);
    final tamanho = tester.getSize(voltar());
    expect(tamanho.width, greaterThanOrEqualTo(48));
    expect(tamanho.height, greaterThanOrEqualTo(48));
  });

  testWidgets('Início e Entrar não têm Voltar', (tester) async {
    await abrir(tester, local: '/inicio', conta: contratante);
    expect(voltar(), findsNothing);

    await abrir(tester, local: '/entrar');
    expect(voltar(), findsNothing);
  });
}
