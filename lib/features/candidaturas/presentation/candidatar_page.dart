import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/botao_voltar.dart';
import '../../../core/widgets/estado_ilustrado.dart';
import '../../conta/domain/conta.dart';
import '../../conta/presentation/conta_controller.dart';
import '../../pedidos/domain/data_civil.dart';
import '../../pedidos/domain/pedido.dart';
import '../../pedidos/presentation/pedido_controller.dart';
import '../domain/contraproposta_validator.dart';
import 'candidatura_controller.dart';

/// Candidatar-se a um pedido aberto, com contraproposta de valor opcional
/// (003 US1; contracts/telas-e-rotas.md).
class CandidatarPage extends StatefulWidget {
  const CandidatarPage({super.key, required this.pedidoId});

  final String pedidoId;

  @override
  State<CandidatarPage> createState() => _CandidatarPageState();
}

typedef _Dados = ({Pedido pedido, bool jaCandidatou});

class _CandidatarPageState extends State<CandidatarPage> {
  Future<_Dados?>? _dados;

  Future<_Dados?> _carregar(Conta prestador) async {
    final pedido = await context.read<PedidoController>().buscar(
      pedidoId: widget.pedidoId,
    );
    if (pedido == null || !mounted) return null;
    final jaCandidatou = await context
        .read<CandidaturaController>()
        .jaCandidatou(pedido: pedido, prestador: prestador);
    return (pedido: pedido, jaCandidatou: jaCandidatou);
  }

  bool _aberto(Pedido pedido) =>
      pedido.estado == EstadoPedido.aberto &&
      DataCivil.chave(pedido.validadeAte).compareTo(
            DataCivil.chave(DataCivil.hojeEmSaoPaulo(DateTime.now().toUtc())),
          ) >=
          0;

  @override
  Widget build(BuildContext context) {
    final contas = context.watch<ContaController>();
    final conta = contas.conta;
    if (_dados == null && conta != null && !contas.carregandoSessao) {
      _dados = _carregar(conta);
    }
    return Scaffold(
      appBar: AppBar(
        leading: const BotaoVoltar(destino: '/pedidos'),
        title: const Text('Candidatar-se'),
      ),
      body: _dados == null || conta == null
          ? const EstadoIlustrado.carregando(titulo: 'Carregando pedido…')
          : FutureBuilder<_Dados?>(
              future: _dados,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const EstadoIlustrado.carregando(
                    titulo: 'Carregando pedido…',
                  );
                }
                if (snapshot.hasError) {
                  return EstadoIlustrado(
                    icone: Icons.cloud_off_outlined,
                    erro: true,
                    titulo:
                        'Não foi possível carregar o pedido. '
                        'Verifique sua conexão.',
                    acao: ElevatedButton.icon(
                      onPressed: () => setState(() {
                        _dados = _carregar(conta);
                      }),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Tentar novamente'),
                    ),
                  );
                }
                final dados = snapshot.data;
                if (dados == null || !_aberto(dados.pedido)) {
                  return EstadoIlustrado(
                    icone: Icons.event_busy_outlined,
                    titulo:
                        'Este pedido não está mais aberto para candidaturas.',
                    acao: OutlinedButton(
                      onPressed: () => voltar(context, destino: '/pedidos'),
                      child: const Text('Voltar'),
                    ),
                  );
                }
                if (dados.jaCandidatou) {
                  return EstadoIlustrado(
                    icone: Icons.how_to_reg_outlined,
                    titulo: 'Você já se candidatou a este pedido.',
                    acao: OutlinedButton(
                      onPressed: () => context.push('/meus-pedidos'),
                      child: const Text('Ver em Meus pedidos'),
                    ),
                  );
                }
                return _Formulario(pedido: dados.pedido, prestador: conta);
              },
            ),
    );
  }
}

class _Formulario extends StatefulWidget {
  const _Formulario({required this.pedido, required this.prestador});

  final Pedido pedido;
  final Conta prestador;

  @override
  State<_Formulario> createState() => _FormularioState();
}

class _FormularioState extends State<_Formulario> {
  final _valor = TextEditingController();
  bool _propor = false;
  String? _erroCampo;

  @override
  void initState() {
    super.initState();
    // Mensagens de outra tela não valem aqui.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CandidaturaController>().limparMensagens();
    });
  }

  @override
  void dispose() {
    _valor.dispose();
    super.dispose();
  }

  ({int? centavos, String? erro}) _validar() => ContrapropostaValidator.validar(
    texto: _valor.text,
    valorOriginalCentavos: widget.pedido.valorCentavos,
  );

  Future<void> _enviar() async {
    int? proposta;
    if (_propor) {
      final resultado = _validar();
      if (resultado.erro != null) {
        setState(() => _erroCampo = resultado.erro);
        return;
      }
      proposta = resultado.centavos;
    }
    setState(() => _erroCampo = null);
    final mensageiro = ScaffoldMessenger.of(context);
    final enviado = await context.read<CandidaturaController>().candidatar(
      pedido: widget.pedido,
      prestador: widget.prestador,
      contrapropostaCentavos: proposta,
    );
    if (!enviado || !mounted) return;
    mensageiro.showSnackBar(
      SnackBar(
        content: Text(
          proposta == null
              ? 'Candidatura enviada.'
              : 'Candidatura enviada com proposta de '
                    '${DataCivil.formatarValor(proposta)}.',
        ),
      ),
    );
    voltar(context, destino: '/pedidos');
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<CandidaturaController>();
    final texto = Theme.of(context).textTheme;
    final cores = Theme.of(context).colorScheme;
    final pedido = widget.pedido;
    final proposta = _propor ? _validar().centavos : null;
    final falha = controller.erro ?? controller.mensagem;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(pedido.titulo, style: texto.titleMedium),
                const SizedBox(height: 4),
                Text(pedido.categoriaNome),
                Text('Local: ${pedido.local}'),
                Text(
                  'Data desejada: ${DataCivil.formatar(pedido.dataDesejada)}',
                ),
                const SizedBox(height: 8),
                Text(
                  'Valor oferecido: '
                  '${DataCivil.formatarValor(pedido.valorCentavos)}',
                  style: texto.titleSmall,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Propor outro valor'),
          value: _propor,
          onChanged: controller.executando
              ? null
              : (ligado) => setState(() {
                  _propor = ligado;
                  _erroCampo = null;
                }),
        ),
        if (_propor) ...[
          TextField(
            controller: _valor,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Valor que você propõe (R\$)',
              border: const OutlineInputBorder(),
              errorText: _erroCampo ?? controller.erroCampoProposta,
              errorMaxLines: 3,
            ),
            onChanged: (_) => setState(() => _erroCampo = null),
          ),
          const SizedBox(height: 8),
          const Text(
            'Você só pode propor um valor uma vez. Depois de enviada, a '
            'proposta não pode ser alterada.',
          ),
        ],
        const SizedBox(height: 16),
        if (falha != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              falha,
              style: TextStyle(
                color: controller.erro != null ? cores.error : null,
              ),
            ),
          ),
        ElevatedButton(
          key: const Key('enviar-candidatura'),
          onPressed: controller.executando ? null : _enviar,
          child: controller.executando
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(
                  proposta == null
                      ? 'Enviar candidatura'
                      : 'Enviar com proposta de '
                            '${DataCivil.formatarValor(proposta)}',
                ),
        ),
      ],
    );
  }
}
