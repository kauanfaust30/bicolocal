import 'package:bicolocal/features/pedidos/data/pedido_dto.dart';
import 'package:bicolocal/features/pedidos/domain/pedido.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/builders/test_data.dart';

/// Valor original, valor acordado e trava do valor (003 FR-008, FR-021;
/// data-model.md).
void main() {
  group('Pedido', () {
    test('valor vigente é o acordado, ou o original sem acordo', () {
      final pedido = criarPedidoTeste(valorCentavos: 10000);
      expect(pedido.valorAcordadoCentavos, isNull);
      expect(pedido.totalCandidaturas, 0);
      expect(pedido.valorVigenteCentavos, 10000);
      expect(
        pedido.copyWith(valorAcordadoCentavos: 12000).valorVigenteCentavos,
        12000,
      );
    });

    test('valor travado com candidatura ou fora de aberto', () {
      final aberto = criarPedidoTeste();
      expect(aberto.valorTravado, isFalse);
      expect(aberto.copyWith(totalCandidaturas: 1).valorTravado, isTrue);
      for (final estado in [
        EstadoPedido.emAndamento,
        EstadoPedido.concluido,
        EstadoPedido.cancelado,
      ]) {
        expect(aberto.copyWith(estado: estado).valorTravado, isTrue);
      }
    });
  });

  group('PedidoDto', () {
    Map<String, dynamic> documento([Map<String, dynamic> extra = const {}]) => {
      'contratanteUid': 'c1',
      'titulo': 'Pintar muro',
      'dataDesejada': '2026-12-10',
      'validadeAte': '2026-12-09',
      'valorCentavos': 10000,
      'estado': 'aberto',
      ...extra,
    };

    test('documento antigo sem campos novos', () {
      final pedido = PedidoDto.fromDocument('r1', documento());
      expect(pedido.valorAcordadoCentavos, isNull);
      expect(pedido.totalCandidaturas, 0);
    });

    test('lê valor acordado e total de candidaturas', () {
      final pedido = PedidoDto.fromDocument(
        'r1',
        documento({
          'estado': 'em_andamento',
          'valorAcordadoCentavos': 12000,
          'totalCandidaturas': 2,
        }),
      );
      expect(pedido.valorCentavos, 10000);
      expect(pedido.valorAcordadoCentavos, 12000);
      expect(pedido.totalCandidaturas, 2);
    });

    test('criação grava contador zerado e sem valor acordado', () {
      final dados = PedidoDto.toDocument(criarPedidoTeste());
      expect(dados['totalCandidaturas'], 0);
      expect(dados.containsKey('valorAcordadoCentavos'), isTrue);
      expect(dados['valorAcordadoCentavos'], isNull);
    });
  });
}
