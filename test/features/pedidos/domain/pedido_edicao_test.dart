import 'package:bicolocal/features/pedidos/domain/pedido.dart';
import 'package:bicolocal/features/pedidos/domain/pedido_permissions.dart';
import 'package:bicolocal/features/pedidos/domain/pedido_service.dart';
import 'package:bicolocal/features/pedidos/domain/pedido_validacao_erro.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/builders/test_data.dart';
import '../../../support/fakes/fake_repositories.dart';

/// Depois do aceite, só o contratante edita; o prestador escolhido ainda
/// cancela (002 FR-029, prevalece sobre 001 FR-016).
void main() {
  final agora = DateTime.utc(2026, 10, 27, 12);
  final emAndamento =
      criarPedidoTeste(
        id: 'pedido-1',
        contratanteUid: 'contratante-1',
        dataDesejada: DateTime.utc(2099, 1, 3),
        validadeAte: DateTime.utc(2099, 1, 2),
      ).copyWith(
        estado: EstadoPedido.emAndamento,
        prestadorEscolhidoUid: 'prestador-1',
      );

  late FakePedidoRepository repository;
  late PedidoService service;

  setUp(() {
    repository = FakePedidoRepository(pedidos: [emAndamento]);
    service = PedidoService(repository);
  });

  test('prestador escolhido não edita o pedido em andamento', () async {
    await expectLater(
      service.atualizar(
        original: emAndamento,
        alterado: emAndamento.copyWith(titulo: 'Outro título'),
        editorUid: 'prestador-1',
        agoraUtc: agora,
      ),
      throwsA(isA<PedidoPermissaoErro>()),
    );
    expect(repository.pedidos.single.titulo, emAndamento.titulo);
  });

  test('contratante edita o pedido em andamento', () async {
    await service.atualizar(
      original: emAndamento,
      alterado: emAndamento.copyWith(titulo: 'Outro título'),
      editorUid: 'contratante-1',
      agoraUtc: agora,
    );

    expect(repository.pedidos.single.titulo, 'Outro título');
  });

  test('prestador escolhido cancela o pedido em andamento', () async {
    await service.cancelar(
      pedido: emAndamento,
      editorUid: 'prestador-1',
      agoraUtc: agora,
    );

    expect(repository.pedidos.single.estado, EstadoPedido.cancelado);
  });

  group('valor travado a partir da primeira candidatura (003 FR-021)', () {
    final aberto = criarPedidoTeste(
      id: 'pedido-2',
      contratanteUid: 'contratante-1',
      dataDesejada: DateTime.utc(2099, 1, 3),
      validadeAte: DateTime.utc(2099, 1, 2),
      valorCentavos: 10000,
    );

    test('com candidatura, recusa mudar o valor com erro no campo', () async {
      final travado = aberto.copyWith(totalCandidaturas: 1);
      repository.pedidos.add(travado);

      await expectLater(
        service.atualizar(
          original: travado,
          alterado: travado.copyWith(valorCentavos: 9000),
          editorUid: 'contratante-1',
          agoraUtc: agora,
        ),
        throwsA(
          isA<PedidoValidacaoErro>().having(
            (erro) => erro.campos['valorCentavos'],
            'erro do valor',
            'O valor não pode mais ser mudado porque o pedido já recebeu '
                'candidaturas.',
          ),
        ),
      );
      expect(repository.pedidos.last.valorCentavos, 10000);
    });

    test('com candidatura, os outros campos continuam editáveis', () async {
      final travado = aberto.copyWith(totalCandidaturas: 1);
      repository.pedidos.add(travado);

      await service.atualizar(
        original: travado,
        alterado: travado.copyWith(titulo: 'Outro título'),
        editorUid: 'contratante-1',
        agoraUtc: agora,
      );
      expect(repository.pedidos.last.titulo, 'Outro título');
    });

    test('em andamento, o valor também não muda', () async {
      await expectLater(
        service.atualizar(
          original: emAndamento,
          alterado: emAndamento.copyWith(valorCentavos: 9000),
          editorUid: 'contratante-1',
          agoraUtc: agora,
        ),
        throwsA(isA<PedidoValidacaoErro>()),
      );
    });

    test('aberto e sem candidatura, o valor é editável', () async {
      repository.pedidos.add(aberto);

      await service.atualizar(
        original: aberto,
        alterado: aberto.copyWith(valorCentavos: 9000),
        editorUid: 'contratante-1',
        agoraUtc: agora,
      );
      expect(repository.pedidos.last.valorCentavos, 9000);
    });
  });
}
