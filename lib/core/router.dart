import 'package:go_router/go_router.dart';

import '../features/avaliacoes/presentation/avaliar_page.dart';
import '../features/conta/domain/perfil.dart';
import '../features/conta/presentation/cadastro_page.dart';
import '../features/conta/presentation/conta_controller.dart';
import '../features/conta/presentation/entrada_page.dart';
import '../features/conta/presentation/inicio_page.dart';
import '../features/candidaturas/presentation/candidatar_page.dart';
import '../features/candidaturas/presentation/revisar_candidaturas_page.dart';
import '../features/pedidos/presentation/concluir_pedido_page.dart';
import '../features/pedidos/presentation/lista_pedidos_page.dart';
import '../features/pedidos/presentation/gerenciar_pedido_page.dart';
import '../features/pedidos/presentation/meus_pedidos_page.dart';
import '../features/pedidos/presentation/publicar_pedido_page.dart';
import '../features/perfil/presentation/adicionar_foto_page.dart';
import '../features/perfil/presentation/meu_perfil_page.dart';
import '../features/perfil/presentation/perfil_pessoa_page.dart';

GoRouter criarRouter({
  String initialLocation = '/cadastro',
  required ContaController contaController,
}) => GoRouter(
  initialLocation: initialLocation,
  refreshListenable: contaController,
  redirect: (context, state) {
    if (contaController.carregandoSessao) return null;
    final conta = contaController.conta;
    final caminho = state.matchedLocation;
    final rotaPublica = caminho == '/cadastro' || caminho == '/entrar';
    if (conta == null) return rotaPublica ? null : '/entrar';
    // FR-018: conta sem foto (ou sem perfil público) só usa Adicionar foto.
    if (!conta.temFoto) return caminho == '/foto' ? null : '/foto';
    if (rotaPublica || caminho == '/' || caminho == '/foto') return '/inicio';
    final somentePrestador =
        caminho == '/pedidos' ||
        state.fullPath == '/pedidos/:pedidoId/candidatar';
    if (somentePrestador && conta.perfil != Perfil.prestador) {
      return '/inicio';
    }
    final somenteContratante =
        caminho == '/pedidos/novo' ||
        state.fullPath == '/pedidos/:pedidoId/candidaturas' ||
        state.fullPath == '/pedidos/:pedidoId/concluir';
    if (somenteContratante && conta.perfil != Perfil.contratante) {
      return '/inicio';
    }
    return null;
  },
  routes: [
    GoRoute(
      path: '/',
      redirect: (_, _) =>
          contaController.conta == null ? '/cadastro' : '/inicio',
    ),
    GoRoute(path: '/cadastro', builder: (_, _) => const CadastroPage()),
    GoRoute(path: '/entrar', builder: (_, _) => const EntradaPage()),
    GoRoute(path: '/inicio', builder: (_, _) => const InicioPage()),
    GoRoute(path: '/foto', builder: (_, _) => const AdicionarFotoPage()),
    GoRoute(path: '/perfil', builder: (_, _) => const MeuPerfilPage()),
    GoRoute(
      path: '/perfis/:uid',
      // O perfil de outra pessoa só é oferecido a partir de um pedido
      // (FR-015).
      redirect: (_, state) =>
          (state.uri.queryParameters['pedido'] ?? '').isEmpty
          ? '/inicio'
          : null,
      builder: (_, state) => PerfilPessoaPage(
        uid: state.pathParameters['uid']!,
        pedidoId: state.uri.queryParameters['pedido'] ?? '',
      ),
    ),
    GoRoute(path: '/pedidos', builder: (_, _) => const ListaPedidosPage()),
    GoRoute(path: '/meus-pedidos', builder: (_, _) => const MeusPedidosPage()),
    GoRoute(
      path: '/pedidos/:pedidoId/candidaturas',
      builder: (_, state) =>
          RevisarCandidaturasPage(pedidoId: state.pathParameters['pedidoId']!),
    ),
    GoRoute(
      path: '/pedidos/:pedidoId/candidatar',
      builder: (_, state) =>
          CandidatarPage(pedidoId: state.pathParameters['pedidoId']!),
    ),
    GoRoute(
      path: '/pedidos/:pedidoId/gerenciar',
      builder: (_, state) =>
          GerenciarPedidoPage(pedidoId: state.pathParameters['pedidoId']!),
    ),
    GoRoute(
      path: '/pedidos/:pedidoId/concluir',
      builder: (_, state) =>
          ConcluirPedidoPage(pedidoId: state.pathParameters['pedidoId']!),
    ),
    GoRoute(
      path: '/pedidos/:pedidoId/avaliar',
      builder: (_, state) =>
          AvaliarPage(pedidoId: state.pathParameters['pedidoId']!),
    ),
    GoRoute(
      path: '/pedidos/novo',
      builder: (_, _) => const PublicarPedidoPage(),
    ),
  ],
);
