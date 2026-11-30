import 'package:bicolocal/features/candidaturas/domain/candidatura.dart';
import 'package:bicolocal/features/candidaturas/domain/candidatura_repository.dart';
import 'package:bicolocal/features/candidaturas/domain/candidatura_service.dart';
import 'package:bicolocal/features/conta/domain/conta.dart';
import 'package:bicolocal/features/conta/domain/perfil.dart';
import 'package:bicolocal/features/pedidos/domain/pedido.dart';
import 'package:bicolocal/features/perfil/domain/foto_perfil.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/builders/test_data.dart';
import '../../../support/fakes/fake_repositories.dart';

void main() {
  group('CandidaturaService', () {
    test(
      'prestador pode candidatar-se uma vez a pedido aberto e vigente',
      () async {
        final repository = _CandidaturaRepositoryFalso();
        final service = CandidaturaService(repository);
        final agora = DateTime.utc(2026, 10, 27, 12);

        await service.candidatar(
          pedido: _pedido(),
          prestador: _prestador,
          agoraUtc: agora,
        );

        expect(repository.candidaturas, hasLength(1));
        expect(repository.candidaturas.single.prestadorUid, _prestador.uid);
        expect(
          repository.candidaturas.single.estado,
          EstadoCandidatura.pendente,
        );
      },
    );

    test('recusa perfil contratante, pedido expirado e duplicidade', () async {
      final repository = _CandidaturaRepositoryFalso();
      final service = CandidaturaService(repository);
      final agora = DateTime.utc(2026, 10, 27, 12);

      await expectLater(
        service.candidatar(
          pedido: _pedido(),
          prestador: _contratante,
          agoraUtc: agora,
        ),
        throwsA(isA<CandidaturaPermissaoErro>()),
      );
      await expectLater(
        service.candidatar(
          pedido: _pedido(validadeAte: DateTime.utc(2026, 10, 26)),
          prestador: _prestador,
          agoraUtc: agora,
        ),
        throwsA(isA<CandidaturaPermissaoErro>()),
      );

      await service.candidatar(
        pedido: _pedido(),
        prestador: _prestador,
        agoraUtc: agora,
      );
      await expectLater(
        service.candidatar(
          pedido: _pedido(),
          prestador: _prestador,
          agoraUtc: agora,
        ),
        throwsA(isA<CandidaturaDuplicadaErro>()),
      );
    });

    test(
      'somente o contratante autor aceita candidatura pendente uma vez',
      () async {
        final repository = _CandidaturaRepositoryFalso();
        final service = CandidaturaService(repository);
        final pedido = _pedido();
        final candidatura = Candidatura(
          pedidoId: pedido.id,
          prestadorUid: _prestador.uid,
          estado: EstadoCandidatura.pendente,
        );
        repository.candidaturas.add(candidatura);
        repository.candidaturas.add(
          const Candidatura(
            pedidoId: 'pedido-1',
            prestadorUid: 'prestador-2',
            estado: EstadoCandidatura.pendente,
          ),
        );

        await expectLater(
          service.aceitar(
            pedido: pedido,
            candidatura: candidatura,
            contratante: const Conta(
              uid: 'intruso',
              email: 'intruso@example.com',
              nome: 'Intruso',
              cidade: 'São Paulo',
              bairro: 'Centro',
              perfil: Perfil.contratante,
            ),
            agoraUtc: DateTime.utc(2026, 10, 27, 12),
          ),
          throwsA(isA<CandidaturaPermissaoErro>()),
        );
        await service.aceitar(
          pedido: pedido,
          candidatura: candidatura,
          contratante: _contratante,
          agoraUtc: DateTime.utc(2026, 10, 27, 12),
        );
        expect(repository.pedidoAceito, pedido.id);
        expect(repository.prestadorAceito, _prestador.uid);
        expect(
          repository.candidaturas
              .where((item) => item.estado == EstadoCandidatura.aceita)
              .map((item) => item.prestadorUid),
          [_prestador.uid],
        );
        expect(
          repository.candidaturas
              .where((item) => item.estado == EstadoCandidatura.recusada)
              .map((item) => item.prestadorUid),
          ['prestador-2'],
        );
      },
    );

    group('contraproposta no envio (003 US1)', () {
      final agora = DateTime.utc(2026, 10, 27, 12);

      test(
        'com proposta grava valor original, título e proposta enviada',
        () async {
          final pedidos = FakePedidoRepository(pedidos: [_pedido()]);
          final repository = FakeCandidaturaRepository(pedidos: pedidos);

          await CandidaturaService(repository).candidatar(
            pedido: _pedido(),
            prestador: _prestador,
            agoraUtc: agora,
            contrapropostaCentavos: 15000,
          );

          final candidatura = repository.itens.single;
          expect(candidatura.estado, EstadoCandidatura.pendente);
          expect(candidatura.valorOriginalCentavos, 12000);
          expect(candidatura.pedidoTitulo, 'Montagem');
          expect(candidatura.contraproposta?.valorCentavos, 15000);
          expect(
            candidatura.contraproposta?.estado,
            EstadoContraproposta.enviada,
          );
          expect(pedidos.pedidos.single.totalCandidaturas, 1);
        },
      );

      test('sem proposta segue pelo valor original', () async {
        final repository = FakeCandidaturaRepository();

        await CandidaturaService(
          repository,
        ).candidatar(pedido: _pedido(), prestador: _prestador, agoraUtc: agora);

        final candidatura = repository.itens.single;
        expect(candidatura.contraproposta, isNull);
        expect(candidatura.valorOriginalCentavos, 12000);
      });

      test('recusa proposta igual ao original, zero ou negativa', () async {
        final repository = FakeCandidaturaRepository();
        final service = CandidaturaService(repository);

        for (final valor in [12000, 0, -100]) {
          await expectLater(
            service.candidatar(
              pedido: _pedido(),
              prestador: _prestador,
              agoraUtc: agora,
              contrapropostaCentavos: valor,
            ),
            throwsA(isA<ContrapropostaInvalidaErro>()),
            reason: '$valor',
          );
        }
        expect(repository.itens, isEmpty);
      });

      test('recusa proposta em pedido que não está aberto', () async {
        final repository = FakeCandidaturaRepository();

        await expectLater(
          CandidaturaService(repository).candidatar(
            pedido: _pedido().copyWith(estado: EstadoPedido.emAndamento),
            prestador: _prestador,
            agoraUtc: agora,
            contrapropostaCentavos: 15000,
          ),
          throwsA(isA<CandidaturaPermissaoErro>()),
        );
        expect(repository.itens, isEmpty);
      });

      test('não há segunda candidatura para acrescentar proposta', () async {
        final repository = FakeCandidaturaRepository();
        final service = CandidaturaService(repository);
        await service.candidatar(
          pedido: _pedido(),
          prestador: _prestador,
          agoraUtc: agora,
        );

        await expectLater(
          service.candidatar(
            pedido: _pedido(),
            prestador: _prestador,
            agoraUtc: agora,
            contrapropostaCentavos: 15000,
          ),
          throwsA(isA<CandidaturaDuplicadaErro>()),
        );
        expect(repository.itens.single.contraproposta, isNull);
      });
    });

    group('decisão do contratante (003 US2)', () {
      final agora = DateTime.utc(2026, 10, 27, 12);
      late FakePedidoRepository pedidos;
      late FakeCandidaturaRepository repository;
      late CandidaturaService service;

      Candidatura comProposta() => criarCandidaturaTeste(
        pedidoId: 'pedido-1',
        prestadorUid: _prestador.uid,
        valorOriginalCentavos: 12000,
        propostaCentavos: 15000,
      );
      Candidatura outra({int? proposta}) => criarCandidaturaTeste(
        pedidoId: 'pedido-1',
        prestadorUid: 'prestador-2',
        valorOriginalCentavos: 12000,
        propostaCentavos: proposta,
      );

      setUp(() {
        pedidos = FakePedidoRepository(
          pedidos: [_pedido().copyWith(totalCandidaturas: 2)],
        );
        repository = FakeCandidaturaRepository(
          itens: [comProposta(), outra(proposta: 11000)],
          pedidos: pedidos,
        );
        service = CandidaturaService(repository);
      });

      Candidatura daLista(String uid) =>
          repository.itens.singleWhere((item) => item.prestadorUid == uid);

      test('aceitar pela proposta: valor acordado é o proposto', () async {
        await service.aceitar(
          pedido: pedidos.pedidos.single,
          candidatura: comProposta(),
          contratante: _contratante,
          agoraUtc: agora,
          pelaContraproposta: true,
        );

        final pedido = pedidos.pedidos.single;
        expect(pedido.estado, EstadoPedido.emAndamento);
        expect(pedido.prestadorEscolhidoUid, _prestador.uid);
        expect(pedido.valorAcordadoCentavos, 15000);
        expect(pedido.valorCentavos, 12000);
        expect(daLista(_prestador.uid).estado, EstadoCandidatura.aceita);
        expect(
          daLista(_prestador.uid).contraproposta?.estado,
          EstadoContraproposta.aceita,
        );
        expect(daLista('prestador-2').estado, EstadoCandidatura.recusada);
        expect(
          daLista('prestador-2').contraproposta?.estado,
          EstadoContraproposta.recusada,
        );
      });

      test('aceitar pelo original: proposta enviada vira recusada', () async {
        await service.aceitar(
          pedido: pedidos.pedidos.single,
          candidatura: comProposta(),
          contratante: _contratante,
          agoraUtc: agora,
        );

        expect(pedidos.pedidos.single.valorAcordadoCentavos, 12000);
        expect(daLista(_prestador.uid).estado, EstadoCandidatura.aceita);
        expect(
          daLista(_prestador.uid).contraproposta?.estado,
          EstadoContraproposta.recusada,
        );
      });

      test('não aceita pela proposta recusada ou inexistente', () async {
        for (final candidatura in [
          comProposta().copyWith(
            contraproposta: const Contraproposta(
              valorCentavos: 15000,
              estado: EstadoContraproposta.recusada,
            ),
          ),
          outra(),
        ]) {
          await expectLater(
            service.aceitar(
              pedido: pedidos.pedidos.single,
              candidatura: candidatura,
              contratante: _contratante,
              agoraUtc: agora,
              pelaContraproposta: true,
            ),
            throwsA(isA<CandidaturaPermissaoErro>()),
          );
        }
        expect(pedidos.pedidos.single.estado, EstadoPedido.aberto);
      });

      test('recusar proposta mantém a candidatura pendente', () async {
        await service.recusarContraproposta(
          pedido: pedidos.pedidos.single,
          candidatura: comProposta(),
          contratante: _contratante,
          agoraUtc: agora,
        );

        expect(daLista(_prestador.uid).estado, EstadoCandidatura.pendente);
        expect(
          daLista(_prestador.uid).contraproposta?.estado,
          EstadoContraproposta.recusada,
        );
        expect(pedidos.pedidos.single.estado, EstadoPedido.aberto);
      });

      test('recusar proposta exige proposta enviada', () async {
        await expectLater(
          service.recusarContraproposta(
            pedido: pedidos.pedidos.single,
            candidatura: outra(),
            contratante: _contratante,
            agoraUtc: agora,
          ),
          throwsA(isA<CandidaturaPermissaoErro>()),
        );
      });

      test(
        'recusar prestador recusa candidatura e proposta; pedido segue aberto',
        () async {
          await service.recusar(
            pedido: pedidos.pedidos.single,
            candidatura: comProposta(),
            contratante: _contratante,
            agoraUtc: agora,
          );

          expect(daLista(_prestador.uid).estado, EstadoCandidatura.recusada);
          expect(
            daLista(_prestador.uid).contraproposta?.estado,
            EstadoContraproposta.recusada,
          );
          expect(pedidos.pedidos.single.estado, EstadoPedido.aberto);
          expect(daLista('prestador-2').estado, EstadoCandidatura.pendente);
        },
      );

      test(
        'só o contratante autor, com pedido aberto e candidatura pendente',
        () async {
          const intruso = Conta(
            uid: 'intruso',
            email: 'intruso@example.com',
            nome: 'Intruso',
            cidade: 'São Paulo',
            bairro: 'Centro',
            perfil: Perfil.contratante,
          );
          final emAndamento = pedidos.pedidos.single.copyWith(
            estado: EstadoPedido.emAndamento,
          );
          final recusada = comProposta().copyWith(
            estado: EstadoCandidatura.recusada,
          );
          final casos = <(Pedido, Candidatura, Conta)>[
            (pedidos.pedidos.single, comProposta(), intruso),
            (pedidos.pedidos.single, comProposta(), _prestador),
            (emAndamento, comProposta(), _contratante),
            (pedidos.pedidos.single, recusada, _contratante),
          ];
          for (final (pedido, candidatura, conta) in casos) {
            await expectLater(
              service.recusarContraproposta(
                pedido: pedido,
                candidatura: candidatura,
                contratante: conta,
                agoraUtc: agora,
              ),
              throwsA(isA<CandidaturaPermissaoErro>()),
            );
            await expectLater(
              service.recusar(
                pedido: pedido,
                candidatura: candidatura,
                contratante: conta,
                agoraUtc: agora,
              ),
              throwsA(isA<CandidaturaPermissaoErro>()),
            );
            await expectLater(
              service.aceitar(
                pedido: pedido,
                candidatura: candidatura,
                contratante: conta,
                agoraUtc: agora,
                pelaContraproposta: true,
              ),
              throwsA(isA<CandidaturaPermissaoErro>()),
            );
          }
          expect(daLista(_prestador.uid).estado, EstadoCandidatura.pendente);
          expect(
            daLista(_prestador.uid).contraproposta?.estado,
            EstadoContraproposta.enviada,
          );
        },
      );

      test(
        'aceite simultâneo: o segundo recebe a mensagem de corrida',
        () async {
          repository.pedidoJaAceito = true;

          await expectLater(
            service.aceitar(
              pedido: pedidos.pedidos.single,
              candidatura: comProposta(),
              contratante: _contratante,
              agoraUtc: agora,
            ),
            throwsA(
              isA<CandidaturaPermissaoErro>().having(
                (erro) => erro.mensagem,
                'mensagem',
                'Este pedido já tem um prestador escolhido. Atualize a lista.',
              ),
            ),
          );
          expect(daLista(_prestador.uid).estado, EstadoCandidatura.pendente);
        },
      );
    });

    group('cópias da foto (research D4)', () {
      test('candidatura envia a foto do prestador', () async {
        final repository = _CandidaturaRepositoryFalso();
        final foto = criarFotoTeste(marca: 3);

        await CandidaturaService(repository).candidatar(
          pedido: _pedido(),
          prestador: _prestador,
          agoraUtc: DateTime.utc(2026, 10, 27, 12),
          foto: foto,
        );

        expect(repository.fotoCandidatura, same(foto));
      });

      test('aceite envia a foto do contratante', () async {
        final repository = _CandidaturaRepositoryFalso();
        final pedido = _pedido();
        final candidatura = Candidatura(
          pedidoId: pedido.id,
          prestadorUid: _prestador.uid,
          estado: EstadoCandidatura.pendente,
        );
        repository.candidaturas.add(candidatura);
        final foto = criarFotoTeste(marca: 4);

        await CandidaturaService(repository).aceitar(
          pedido: pedido,
          candidatura: candidatura,
          contratante: _contratante,
          agoraUtc: DateTime.utc(2026, 10, 27, 12),
          fotoContratante: foto,
        );

        expect(repository.fotoAceite, same(foto));
      });

      test(
        'cópia guardada não muda quando a foto é trocada depois (FR-019)',
        () async {
          final repository = FakeCandidaturaRepository();
          final service = CandidaturaService(repository);
          final agora = DateTime.utc(2026, 10, 27, 12);
          final antiga = criarFotoTeste(marca: 5);

          await service.candidatar(
            pedido: _pedido(),
            prestador: _prestador,
            agoraUtc: agora,
            foto: antiga,
          );
          await service.candidatar(
            pedido: _pedido(id: 'pedido-2'),
            prestador: _prestador,
            agoraUtc: agora,
            foto: criarFotoTeste(marca: 6),
          );

          expect(
            await repository.carregarFotoDoPrestador(
              pedidoId: 'pedido-1',
              prestadorUid: _prestador.uid,
            ),
            same(antiga),
          );
        },
      );
    });
  });
}

class _CandidaturaRepositoryFalso implements CandidaturaRepository {
  @override
  Future<void> recusarContraproposta({
    required String pedidoId,
    required String prestadorUid,
  }) async {}

  @override
  Future<void> recusar({
    required String pedidoId,
    required String prestadorUid,
  }) async {}

  final List<Candidatura> candidaturas = [];
  String? pedidoAceito;
  String? prestadorAceito;
  FotoPerfil? fotoCandidatura;
  FotoPerfil? fotoAceite;

  @override
  Future<Candidatura?> buscar({
    required String pedidoId,
    required String prestadorUid,
  }) async {
    for (final candidatura in candidaturas) {
      if (candidatura.pedidoId == pedidoId &&
          candidatura.prestadorUid == prestadorUid) {
        return candidatura;
      }
    }
    return null;
  }

  @override
  Future<List<Candidatura>> listar({required String pedidoId}) async =>
      candidaturas.where((c) => c.pedidoId == pedidoId).toList();

  @override
  Future<void> candidatar(
    Candidatura candidatura, {
    required String emailPrestador,
    FotoPerfil? foto,
  }) async {
    candidaturas.add(candidatura);
    fotoCandidatura = foto;
  }

  @override
  Future<void> aceitar({
    required String pedidoId,
    required String prestadorUid,
    required String emailContratante,
    required DateTime agoraUtc,
    FotoPerfil? fotoContratante,
    bool pelaContraproposta = false,
  }) async {
    fotoAceite = fotoContratante;
    pedidoAceito = pedidoId;
    prestadorAceito = prestadorUid;
    for (var index = 0; index < candidaturas.length; index++) {
      candidaturas[index] = candidaturas[index].copyWith(
        estado: candidaturas[index].prestadorUid == prestadorUid
            ? EstadoCandidatura.aceita
            : EstadoCandidatura.recusada,
      );
    }
  }

  @override
  Future<String?> carregarEmailPrestador({
    required String pedidoId,
    required String prestadorUid,
  }) async => null;

  @override
  Future<String?> carregarEmailContratante({
    required String pedidoId,
    required String contratanteUid,
  }) async => null;

  @override
  Future<FotoPerfil?> carregarFotoDoPrestador({
    required String pedidoId,
    required String prestadorUid,
  }) async => null;

  @override
  Future<FotoPerfil?> carregarFotoDoContratante({
    required String pedidoId,
    required String contratanteUid,
  }) async => null;
}

const _contratante = Conta(
  uid: 'contratante-1',
  email: 'ana@example.com',
  nome: 'Ana',
  cidade: 'São Paulo',
  bairro: 'Centro',
  perfil: Perfil.contratante,
);
const _prestador = Conta(
  uid: 'prestador-1',
  email: 'joao@example.com',
  nome: 'João',
  cidade: 'São Paulo',
  bairro: 'Centro',
  perfil: Perfil.prestador,
);

Pedido _pedido({String id = 'pedido-1', DateTime? validadeAte}) => Pedido(
  id: id,
  contratanteUid: _contratante.uid,
  titulo: 'Montagem',
  categoriaId: 'reparos',
  categoriaNome: 'Reparos',
  descricao: 'Montar estante',
  cidade: 'São Paulo',
  local: 'Centro',
  dataDesejada: DateTime.utc(2026, 10, 30),
  validadeAte: validadeAte ?? DateTime.utc(2026, 10, 28),
  valorCentavos: 12000,
);
