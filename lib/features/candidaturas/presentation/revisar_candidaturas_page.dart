import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/avatar_pessoa.dart';
import '../../../core/widgets/botao_voltar.dart';
import '../../../core/widgets/estado_ilustrado.dart';
import '../../conta/domain/conta.dart';
import '../../conta/presentation/conta_controller.dart';
import '../../pedidos/domain/data_civil.dart';
import '../../pedidos/domain/pedido.dart';
import '../../pedidos/presentation/pedido_controller.dart';
import '../domain/candidatura.dart';
import 'candidatura_controller.dart';
import 'valores_da_candidatura.dart';

/// Candidaturas de um pedido, com a decisão do contratante sobre cada uma
/// e sobre a contraproposta (003 US2; contracts/telas-e-rotas.md).
class RevisarCandidaturasPage extends StatefulWidget {
  const RevisarCandidaturasPage({super.key, required this.pedidoId});

  final String pedidoId;

  @override
  State<RevisarCandidaturasPage> createState() =>
      _RevisarCandidaturasPageState();
}

class _RevisarCandidaturasPageState extends State<RevisarCandidaturasPage> {
  late Future<Pedido?> _pedido;
  bool _candidaturasCarregadas = false;

  @override
  void initState() {
    super.initState();
    _pedido = _buscar();
  }

  Future<Pedido?> _buscar() =>
      context.read<PedidoController>().buscar(pedidoId: widget.pedidoId);

  /// Relê o pedido e as candidaturas (depois de uma corrida de aceite).
  void _atualizar() => setState(() {
    _pedido = _buscar();
    _candidaturasCarregadas = false;
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: const BotaoVoltar(),
      title: const Text('Candidaturas'),
    ),
    body: FutureBuilder<Pedido?>(
      future: _pedido,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const EstadoIlustrado.carregando(
            titulo: 'Carregando candidaturas…',
          );
        }
        final pedido = snapshot.data;
        final conta = context.read<ContaController>().conta;
        if (pedido == null ||
            conta == null ||
            pedido.contratanteUid != conta.uid) {
          return const Center(
            child: Text('Não foi possível abrir este pedido.'),
          );
        }
        if (!_candidaturasCarregadas) {
          _candidaturasCarregadas = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              context.read<CandidaturaController>().carregar(
                pedido: pedido,
                contratante: conta,
              );
            }
          });
        }
        return _conteudo(pedido, conta);
      },
    ),
  );

  Widget _conteudo(Pedido pedido, Conta conta) =>
      Consumer<CandidaturaController>(
        builder: (context, controller, _) {
          if (controller.carregando || !_candidaturasCarregadas) {
            return const EstadoIlustrado.carregando(
              titulo: 'Carregando candidaturas…',
            );
          }
          if (controller.erro != null) {
            return EstadoIlustrado(
              icone: Icons.cloud_off_outlined,
              erro: true,
              titulo: controller.erro!,
              acao: ElevatedButton.icon(
                onPressed: () =>
                    controller.carregar(pedido: pedido, contratante: conta),
                icon: const Icon(Icons.refresh),
                label: const Text('Tentar novamente'),
              ),
            );
          }
          if (controller.candidaturas.isEmpty) {
            return const EstadoIlustrado(
              icone: Icons.people_outline,
              titulo: 'Ainda não há candidaturas para este pedido.',
            );
          }
          final atual = controller.pedidoAceito ?? pedido;
          // O erro da ação fica fixo acima da lista, visível mesmo rolada.
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (controller.erroAcao != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: _ErroAcao(
                    mensagem: controller.erroAcao!,
                    aoAtualizar: _atualizar,
                  ),
                ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    for (final candidatura in controller.candidaturas)
                      _cartao(atual, conta, candidatura, controller),
                    if (controller.emailContato != null)
                      SelectableText(
                        'E-mail do prestador: ${controller.emailContato}',
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      );

  Widget _cartao(
    Pedido pedido,
    Conta conta,
    Candidatura candidatura,
    CandidaturaController controller,
  ) {
    final perfil = controller.perfisCandidatos[candidatura.prestadorUid];
    final nome = perfil?.nome ?? 'Prestador interessado';
    final aceita = candidatura.estado == EstadoCandidatura.aceita;
    final decide =
        candidatura.estado == EstadoCandidatura.pendente &&
        pedido.estado == EstadoPedido.aberto;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Toque abre o perfil do candidato (002 FR-013).
            InkWell(
              onTap: () => context.push(
                '/perfis/${candidatura.prestadorUid}?pedido=${pedido.id}',
              ),
              child: Row(
                children: [
                  // A foto só aparece na candidatura aceita (002 FR-020).
                  AvatarPessoa(
                    nome: nome,
                    bytes: aceita ? controller.fotoEscolhido?.bytes : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nome,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if (perfil != null)
                          Text(
                            perfil.semAvaliacoes
                                ? 'Ainda sem avaliações'
                                : '${perfil.notaExibida} ★ · '
                                      '${perfil.totalExibido}',
                          ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
            const SizedBox(height: 12),
            ValoresDaCandidatura(
              valorOferecidoCentavos: pedido.valorCentavos,
              contraproposta: candidatura.contraproposta,
            ),
            const SizedBox(height: 12),
            if (decide)
              ..._acoes(pedido, conta, candidatura, nome, controller)
            else ...[
              Text(aceita ? 'Aceita' : 'Recusada'),
              if (aceita && pedido.valorAcordadoCentavos != null)
                Text(
                  'Valor acordado: '
                  '${DataCivil.formatarValor(pedido.valorAcordadoCentavos!)}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _acoes(
    Pedido pedido,
    Conta conta,
    Candidatura candidatura,
    String nome,
    CandidaturaController controller,
  ) {
    final ocupado = controller.executando;
    final oferecido = DataCivil.formatarValor(pedido.valorCentavos);
    final proposta = candidatura.temContrapropostaEnviada
        ? DataCivil.formatarValor(candidatura.contraproposta!.valorCentavos)
        : null;

    Future<void> aceitar({required bool pelaProposta}) async {
      final valor = pelaProposta ? proposta! : oferecido;
      final confirmou = await _confirmar(
        texto:
            'Aceitar $nome por $valor? O pedido passa a em andamento e as '
            'outras candidaturas são recusadas.',
        acao: 'Aceitar',
      );
      if (!confirmou || !mounted) return;
      _avisar(
        await controller.aceitar(
          pedido: pedido,
          candidatura: candidatura,
          contratante: conta,
          pelaContraproposta: pelaProposta,
        ),
      );
    }

    Future<void> recusarProposta() async {
      final confirmou = await _confirmar(
        texto:
            'Recusar a proposta de $proposta? $nome continua na lista pelo '
            'valor oferecido.',
        acao: 'Recusar proposta',
      );
      if (!confirmou || !mounted) return;
      _avisar(
        await controller.recusarContraproposta(
          pedido: pedido,
          candidatura: candidatura,
          contratante: conta,
        ),
      );
    }

    Future<void> recusarPrestador() async {
      final confirmou = await _confirmar(
        texto: 'Recusar $nome? Essa decisão não pode ser desfeita.',
        acao: 'Recusar',
      );
      if (!confirmou || !mounted) return;
      _avisar(
        await controller.recusar(
          pedido: pedido,
          candidatura: candidatura,
          contratante: conta,
        ),
      );
    }

    return [
      if (proposta != null) ...[
        ElevatedButton(
          onPressed: ocupado ? null : () => aceitar(pelaProposta: true),
          child: Text('Aceitar por $proposta'),
        ),
        const SizedBox(height: 8),
      ],
      OutlinedButton(
        onPressed: ocupado ? null : () => aceitar(pelaProposta: false),
        child: Text('Aceitar por $oferecido'),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: [
          if (proposta != null)
            TextButton(
              onPressed: ocupado ? null : recusarProposta,
              child: const Text('Recusar proposta'),
            ),
          TextButton(
            onPressed: ocupado ? null : recusarPrestador,
            child: const Text('Recusar prestador'),
          ),
        ],
      ),
    ];
  }

  Future<bool> _confirmar({
    required String texto,
    required String acao,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialogo) => AlertDialog(
          content: Text(texto),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogo).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogo).pop(true),
              child: Text(acao),
            ),
          ],
        ),
      ) ??
      false;

  void _avisar(String? mensagem) {
    if (mensagem == null || !mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(mensagem)));
  }
}

class _ErroAcao extends StatelessWidget {
  const _ErroAcao({required this.mensagem, required this.aoAtualizar});

  final String mensagem;
  final VoidCallback aoAtualizar;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Card(
      color: cores.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(mensagem, style: TextStyle(color: cores.onErrorContainer)),
            TextButton(
              onPressed: aoAtualizar,
              child: const Text('Atualizar lista'),
            ),
          ],
        ),
      ),
    );
  }
}
