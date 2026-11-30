class PedidoValidacaoErro implements Exception {
  const PedidoValidacaoErro(this.campos);

  /// O valor trava a partir da primeira candidatura (003 FR-021).
  const PedidoValidacaoErro.valorTravado()
    : campos = const {'valorCentavos': mensagemValorTravado};

  static const mensagemValorTravado =
      'O valor não pode mais ser mudado porque o pedido já recebeu '
      'candidaturas.';

  final Map<String, String> campos;
}
