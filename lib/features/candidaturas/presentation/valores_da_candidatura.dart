import 'package:flutter/material.dart';

import '../../pedidos/domain/data_civil.dart';
import '../domain/candidatura.dart';

/// Valor oferecido e proposta do prestador lado a lado (003 FR-006). Em
/// tela estreita ou com texto ampliado, vira coluna (001 FR-028).
class ValoresDaCandidatura extends StatelessWidget {
  const ValoresDaCandidatura({
    super.key,
    required this.valorOferecidoCentavos,
    this.contraproposta,
  });

  final int valorOferecidoCentavos;
  final Contraproposta? contraproposta;

  static String situacao(EstadoContraproposta estado) => switch (estado) {
    EstadoContraproposta.enviada => 'Aguardando sua decisão',
    EstadoContraproposta.aceita => 'Proposta aceita',
    EstadoContraproposta.recusada => 'Proposta recusada',
  };

  @override
  Widget build(BuildContext context) {
    final oferecido = DataCivil.formatarValor(valorOferecidoCentavos);
    final caixas = <Widget>[
      _Caixa(
        rotulo: 'Valor oferecido',
        valor: oferecido,
        semantica: 'Valor oferecido: $oferecido',
      ),
      if (contraproposta case final proposta?)
        _Caixa(
          rotulo: 'Proposta do prestador',
          valor: DataCivil.formatarValor(proposta.valorCentavos),
          situacao: situacao(proposta.estado),
          destaque: proposta.estado == EstadoContraproposta.enviada,
          semantica:
              'Proposta do prestador: '
              '${DataCivil.formatarValor(proposta.valorCentavos)}, '
              '${situacao(proposta.estado).toLowerCase()}',
        ),
    ];
    return LayoutBuilder(
      builder: (context, restricoes) {
        final escala = MediaQuery.textScalerOf(context).scale(1);
        final coluna =
            caixas.length < 2 || restricoes.maxWidth < 360 || escala > 1.5;
        if (coluna) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < caixas.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                caixas[i],
              ],
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: caixas[0]),
              const SizedBox(width: 8),
              Expanded(child: caixas[1]),
            ],
          ),
        );
      },
    );
  }
}

class _Caixa extends StatelessWidget {
  const _Caixa({
    required this.rotulo,
    required this.valor,
    required this.semantica,
    this.situacao,
    this.destaque = false,
  });

  final String rotulo;
  final String valor;
  final String semantica;
  final String? situacao;
  final bool destaque;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final texto = Theme.of(context).textTheme;
    return Semantics(
      // Nó próprio: o rótulo não se mistura ao do cartão.
      container: true,
      label: semantica,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: destaque
              ? cores.secondaryContainer
              : cores.surfaceContainerHighest,
          borderRadius: const BorderRadius.all(Radius.circular(12)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(rotulo, style: texto.labelLarge),
            Text(valor, style: texto.titleLarge),
            if (situacao != null) Text(situacao!, style: texto.bodySmall),
          ],
        ),
      ),
    );
  }
}
