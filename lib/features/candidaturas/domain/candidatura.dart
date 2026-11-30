import 'contraproposta.dart';

export 'contraproposta.dart';

enum EstadoCandidatura { pendente, aceita, recusada }

class Candidatura {
  const Candidatura({
    required this.pedidoId,
    required this.prestadorUid,
    required this.estado,
    this.valorOriginalCentavos,
    this.pedidoTitulo,
    this.contraproposta,
  });

  final String pedidoId;
  final String prestadorUid;
  final EstadoCandidatura estado;

  /// Valor do pedido no momento da candidatura; null em candidaturas
  /// anteriores à 003, que usam o valor do pedido.
  final int? valorOriginalCentavos;

  /// Título do pedido no momento da candidatura (003 research D6).
  final String? pedidoTitulo;

  /// No máximo uma, informada junto com a candidatura (003 FR-002, FR-003).
  final Contraproposta? contraproposta;

  bool get temContrapropostaEnviada =>
      contraproposta?.estado == EstadoContraproposta.enviada;

  Candidatura copyWith({
    EstadoCandidatura? estado,
    Contraproposta? contraproposta,
  }) => Candidatura(
    pedidoId: pedidoId,
    prestadorUid: prestadorUid,
    estado: estado ?? this.estado,
    valorOriginalCentavos: valorOriginalCentavos,
    pedidoTitulo: pedidoTitulo,
    contraproposta: contraproposta ?? this.contraproposta,
  );
}
