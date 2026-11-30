import '../../pedidos/domain/data_civil.dart';

/// Valida o valor digitado da contraproposta e o converte em centavos, sem
/// `double` (003 FR-004, research D7). Aceita `120`, `120,5`, `120,50` e
/// `1.250,00`.
class ContrapropostaValidator {
  const ContrapropostaValidator._();

  static const erroVazio = 'Informe o valor que você propõe.';
  static const erroFormato =
      'Use apenas números, com até duas casas decimais. Exemplo: 120,50.';
  static const erroNaoPositivo = 'Informe um valor maior que zero.';

  static String erroIgualAoOriginal(int valorOriginalCentavos) =>
      'Informe um valor diferente do oferecido '
      '(${DataCivil.formatarValor(valorOriginalCentavos)}). '
      'Para aceitar o valor oferecido, desligue a contraproposta.';

  static final _formato = RegExp(r'^(\d{1,3}(\.\d{3})+|\d+)(,\d{1,2})?$');

  static ({int? centavos, String? erro}) validar({
    required String texto,
    required int valorOriginalCentavos,
  }) {
    var limpo = texto.trim();
    if (limpo.isEmpty) return (centavos: null, erro: erroVazio);
    final negativo = limpo.startsWith('-');
    if (negativo) limpo = limpo.substring(1).trim();
    if (!_formato.hasMatch(limpo)) return (centavos: null, erro: erroFormato);

    final partes = limpo.replaceAll('.', '').split(',');
    final reais = int.tryParse(partes[0]);
    final decimais = partes.length > 1 ? partes[1].padRight(2, '0') : '00';
    final centavosDaParte = int.tryParse(decimais);
    if (reais == null || centavosDaParte == null) {
      return (centavos: null, erro: erroFormato);
    }
    final centavos = reais * 100 + centavosDaParte;
    if (negativo || centavos <= 0) {
      return (centavos: null, erro: erroNaoPositivo);
    }
    if (centavos == valorOriginalCentavos) {
      return (centavos: null, erro: erroIgualAoOriginal(valorOriginalCentavos));
    }
    return (centavos: centavos, erro: null);
  }
}
