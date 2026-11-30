import 'package:bicolocal/features/candidaturas/domain/contraproposta_validator.dart';
import 'package:flutter_test/flutter_test.dart';

/// Validação do valor da contraproposta (003 FR-004, research D7).
void main() {
  const original = 10000;

  ({int? centavos, String? erro}) validar(String texto) =>
      ContrapropostaValidator.validar(
        texto: texto,
        valorOriginalCentavos: original,
      );

  group('aceita e converte em centavos inteiros', () {
    for (final (texto, centavos) in [
      ('120', 12000),
      ('120,5', 12050),
      ('120,50', 12050),
      ('1.250,00', 125000),
      (' 80,00 ', 8000),
      ('0,01', 1),
    ]) {
      test('"$texto" → $centavos', () {
        final resultado = validar(texto);
        expect(resultado.erro, isNull);
        expect(resultado.centavos, centavos);
      });
    }
  });

  test('vazio pede o valor', () {
    for (final texto in ['', '   ']) {
      final resultado = validar(texto);
      expect(resultado.centavos, isNull);
      expect(resultado.erro, 'Informe o valor que você propõe.');
    }
  });

  test('não numérico ou com mais de duas casas é recusado', () {
    for (final texto in ['120,555', 'abc', '12,3,4', '1.25', '12a', 'R\$ 10']) {
      final resultado = validar(texto);
      expect(resultado.centavos, isNull, reason: texto);
      expect(
        resultado.erro,
        'Use apenas números, com até duas casas decimais. Exemplo: 120,50.',
        reason: texto,
      );
    }
  });

  test('zero e negativo são recusados', () {
    for (final texto in ['0', '0,00', '-5']) {
      final resultado = validar(texto);
      expect(resultado.centavos, isNull, reason: texto);
      expect(resultado.erro, 'Informe um valor maior que zero.', reason: texto);
    }
  });

  test('igual ao valor oferecido é recusado', () {
    for (final texto in ['100', '100,00', '100,0']) {
      final resultado = validar(texto);
      expect(resultado.centavos, isNull, reason: texto);
      expect(
        resultado.erro,
        'Informe um valor diferente do oferecido (R\$ 100,00). '
        'Para aceitar o valor oferecido, desligue a contraproposta.',
        reason: texto,
      );
    }
  });
}
