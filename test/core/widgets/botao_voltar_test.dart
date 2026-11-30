import 'package:bicolocal/core/widgets/botao_voltar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// BotaoVoltar: volta na pilha quando dá; senão, vai ao destino final.
void main() {
  Widget app(GoRouter router) => MaterialApp.router(routerConfig: router);

  GoRouter roteador(String inicial) => GoRouter(
    initialLocation: inicial,
    routes: [
      GoRoute(
        path: '/inicio',
        builder: (context, _) => Scaffold(
          appBar: AppBar(title: const Text('Início')),
          body: TextButton(
            onPressed: () => context.push('/a'),
            child: const Text('Abrir A'),
          ),
        ),
      ),
      GoRoute(
        path: '/entrar',
        builder: (_, _) => const Scaffold(body: Text('Tela Entrar')),
      ),
      GoRoute(
        path: '/a',
        builder: (_, _) => Scaffold(
          appBar: AppBar(leading: const BotaoVoltar(), title: const Text('A')),
        ),
      ),
      GoRoute(
        path: '/b',
        builder: (_, _) => Scaffold(
          appBar: AppBar(
            leading: const BotaoVoltar(destino: '/entrar'),
            title: const Text('B'),
          ),
        ),
      ),
    ],
  );

  testWidgets('tem rótulo "Voltar" e alvo de pelo menos 48 dp', (tester) async {
    final semantica = tester.ensureSemantics();
    await tester.pumpWidget(app(roteador('/a')));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Voltar'), findsOneWidget);
    final tamanho = tester.getSize(find.byType(BotaoVoltar));
    expect(tamanho.width, greaterThanOrEqualTo(48));
    expect(tamanho.height, greaterThanOrEqualTo(48));
    semantica.dispose();
  });

  testWidgets('com pilha, volta para a tela anterior', (tester) async {
    await tester.pumpWidget(app(roteador('/inicio')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir A'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Voltar'));
    await tester.pumpAndSettle();

    expect(find.text('Início'), findsOneWidget);
    expect(find.text('A'), findsNothing);
  });

  testWidgets('sem pilha (aberta por link), vai para /inicio', (tester) async {
    await tester.pumpWidget(app(roteador('/a')));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Voltar'));
    await tester.pumpAndSettle();

    expect(find.text('Início'), findsOneWidget);
  });

  testWidgets('sem pilha, usa o destino informado', (tester) async {
    await tester.pumpWidget(app(roteador('/b')));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Voltar'));
    await tester.pumpAndSettle();

    expect(find.text('Tela Entrar'), findsOneWidget);
  });
}
