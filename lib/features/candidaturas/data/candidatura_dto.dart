import '../domain/candidatura.dart';

/// Mapeamento de `requests/{id}/applications/{uid}` (003 data-model.md).
class CandidaturaDto {
  const CandidaturaDto._();

  static Candidatura fromDocument(
    String pedidoId,
    String uid,
    Map<String, dynamic> data,
  ) => Candidatura(
    pedidoId: pedidoId,
    prestadorUid: data['prestadorUid'] as String? ?? uid,
    estado: switch (data['estado']) {
      'aceita' => EstadoCandidatura.aceita,
      'recusada' => EstadoCandidatura.recusada,
      _ => EstadoCandidatura.pendente,
    },
    valorOriginalCentavos: data['valorOriginalCentavos'] as int?,
    pedidoTitulo: data['pedidoTitulo'] as String?,
    contraproposta: _contraproposta(data),
  );

  static Contraproposta? _contraproposta(Map<String, dynamic> data) {
    final valor = data['contrapropostaCentavos'];
    final estado = switch (data['contrapropostaEstado']) {
      'enviada' => EstadoContraproposta.enviada,
      'aceita' => EstadoContraproposta.aceita,
      'recusada' => EstadoContraproposta.recusada,
      _ => null,
    };
    if (valor is! int || estado == null) return null;
    return Contraproposta(valorCentavos: valor, estado: estado);
  }

  static String estadoContraproposta(EstadoContraproposta estado) =>
      switch (estado) {
        EstadoContraproposta.enviada => 'enviada',
        EstadoContraproposta.aceita => 'aceita',
        EstadoContraproposta.recusada => 'recusada',
      };

  /// Campos da 003 gravados no create da candidatura.
  static Map<String, Object?> camposNovos(Candidatura candidatura) => {
    'valorOriginalCentavos': candidatura.valorOriginalCentavos,
    'pedidoTitulo': candidatura.pedidoTitulo,
    'contrapropostaCentavos': candidatura.contraproposta?.valorCentavos,
    'contrapropostaEstado': switch (candidatura.contraproposta) {
      final proposta? => estadoContraproposta(proposta.estado),
      null => null,
    },
  };
}
