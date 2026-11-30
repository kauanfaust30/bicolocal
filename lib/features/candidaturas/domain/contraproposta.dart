/// Estado da contraproposta de valor de uma candidatura (003).
enum EstadoContraproposta { enviada, aceita, recusada }

/// Valor que o prestador propõe no lugar do oferecido no pedido. Existe no
/// máximo uma por candidatura e só é informada junto com ela (003 FR-002,
/// FR-003).
class Contraproposta {
  const Contraproposta({required this.valorCentavos, required this.estado});

  final int valorCentavos;
  final EstadoContraproposta estado;

  Contraproposta comEstado(EstadoContraproposta novo) =>
      Contraproposta(valorCentavos: valorCentavos, estado: novo);
}
