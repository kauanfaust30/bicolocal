import 'package:bicolocal/features/candidaturas/data/candidatura_dto.dart';
import 'package:bicolocal/features/candidaturas/domain/candidatura.dart';
import 'package:flutter_test/flutter_test.dart';

/// Mapeamento de `requests/{id}/applications/{uid}` (003 data-model.md).
void main() {
  test('documento antigo não tem valor original, título nem proposta', () {
    final candidatura = CandidaturaDto.fromDocument('r1', 'p1', {
      'prestadorUid': 'p1',
      'estado': 'pendente',
    });
    expect(candidatura.pedidoId, 'r1');
    expect(candidatura.prestadorUid, 'p1');
    expect(candidatura.estado, EstadoCandidatura.pendente);
    expect(candidatura.valorOriginalCentavos, isNull);
    expect(candidatura.pedidoTitulo, isNull);
    expect(candidatura.contraproposta, isNull);
  });

  test('sem proposta: contrapropostaCentavos e estado null', () {
    final candidatura = CandidaturaDto.fromDocument('r1', 'p1', {
      'prestadorUid': 'p1',
      'estado': 'recusada',
      'valorOriginalCentavos': 10000,
      'pedidoTitulo': 'Pintar muro',
      'contrapropostaCentavos': null,
      'contrapropostaEstado': null,
    });
    expect(candidatura.estado, EstadoCandidatura.recusada);
    expect(candidatura.valorOriginalCentavos, 10000);
    expect(candidatura.pedidoTitulo, 'Pintar muro');
    expect(candidatura.contraproposta, isNull);
  });

  for (final (texto, estado) in [
    ('enviada', EstadoContraproposta.enviada),
    ('aceita', EstadoContraproposta.aceita),
    ('recusada', EstadoContraproposta.recusada),
  ]) {
    test('contrapropostaEstado "$texto"', () {
      final candidatura = CandidaturaDto.fromDocument('r1', 'p1', {
        'prestadorUid': 'p1',
        'estado': 'pendente',
        'valorOriginalCentavos': 10000,
        'contrapropostaCentavos': 12000,
        'contrapropostaEstado': texto,
      });
      expect(candidatura.contraproposta?.valorCentavos, 12000);
      expect(candidatura.contraproposta?.estado, estado);
    });
  }

  test('proposta sem estado ou estado sem valor é ignorada', () {
    expect(
      CandidaturaDto.fromDocument('r1', 'p1', {
        'estado': 'pendente',
        'contrapropostaCentavos': 12000,
      }).contraproposta,
      isNull,
    );
    expect(
      CandidaturaDto.fromDocument('r1', 'p1', {
        'estado': 'pendente',
        'contrapropostaEstado': 'enviada',
      }).contraproposta,
      isNull,
    );
  });

  test('para gravar no create', () {
    const candidatura = Candidatura(
      pedidoId: 'r1',
      prestadorUid: 'p1',
      estado: EstadoCandidatura.pendente,
      valorOriginalCentavos: 10000,
      pedidoTitulo: 'Pintar muro',
      contraproposta: Contraproposta(
        valorCentavos: 12000,
        estado: EstadoContraproposta.enviada,
      ),
    );
    expect(CandidaturaDto.camposNovos(candidatura), {
      'valorOriginalCentavos': 10000,
      'pedidoTitulo': 'Pintar muro',
      'contrapropostaCentavos': 12000,
      'contrapropostaEstado': 'enviada',
    });
    expect(
      CandidaturaDto.camposNovos(
        const Candidatura(
          pedidoId: 'r1',
          prestadorUid: 'p1',
          estado: EstadoCandidatura.pendente,
          valorOriginalCentavos: 10000,
          pedidoTitulo: 'Pintar muro',
        ),
      ),
      {
        'valorOriginalCentavos': 10000,
        'pedidoTitulo': 'Pintar muro',
        'contrapropostaCentavos': null,
        'contrapropostaEstado': null,
      },
    );
  });
}
