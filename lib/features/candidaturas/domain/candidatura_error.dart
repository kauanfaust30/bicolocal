class CandidaturaPermissaoErro implements Exception {
  const CandidaturaPermissaoErro(this.mensagem);

  final String mensagem;
}

class CandidaturaDuplicadaErro implements Exception {
  const CandidaturaDuplicadaErro();
}

/// Valor de contraproposta inválido (003 FR-004); [mensagem] vai junto ao
/// campo.
class ContrapropostaInvalidaErro implements Exception {
  const ContrapropostaInvalidaErro(this.mensagem);

  final String mensagem;
}
