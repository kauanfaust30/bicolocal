import '../../perfil/domain/foto_perfil.dart';
import 'candidatura.dart';

abstract interface class CandidaturaRepository {
  Future<Candidatura?> buscar({
    required String pedidoId,
    required String prestadorUid,
  });

  Future<List<Candidatura>> listar({required String pedidoId});

  /// Grava a candidatura (com valor original, título e, se houver, a
  /// contraproposta), o contato, a cópia da foto do prestador em
  /// `applications/{uid}/private/foto` e o contador `totalCandidaturas + 1`
  /// do pedido, na mesma transação (003 research D3).
  Future<void> candidatar(
    Candidatura candidatura, {
    required String emailPrestador,
    FotoPerfil? foto,
  });

  /// Aceita a candidatura e grava, se houver, a cópia da foto do contratante
  /// em `fotos/{contratanteUid}`, na mesma transação. Com
  /// [pelaContraproposta], o valor acordado é o da proposta; sem, é o valor
  /// original e a proposta enviada fica recusada (003 FR-008, FR-010). Se o
  /// pedido já tiver prestador escolhido, lança `CandidaturaPermissaoErro`
  /// com [mensagemCorrida].
  Future<void> aceitar({
    required String pedidoId,
    required String prestadorUid,
    required String emailContratante,
    required DateTime agoraUtc,
    FotoPerfil? fotoContratante,
    bool pelaContraproposta = false,
  });

  /// Recusa só a proposta; a candidatura segue pendente (003 FR-009).
  Future<void> recusarContraproposta({
    required String pedidoId,
    required String prestadorUid,
  });

  /// Recusa o prestador com o pedido aberto; a proposta enviada também fica
  /// recusada (003 FR-011).
  Future<void> recusar({
    required String pedidoId,
    required String prestadorUid,
  });

  /// Cópia da foto do prestador neste pedido; só legível pelo contratante
  /// depois do aceite (FR-020).
  Future<FotoPerfil?> carregarFotoDoPrestador({
    required String pedidoId,
    required String prestadorUid,
  });

  /// Cópia da foto do contratante neste pedido; só legível pelas partes
  /// depois do aceite (FR-020).
  Future<FotoPerfil?> carregarFotoDoContratante({
    required String pedidoId,
    required String contratanteUid,
  });

  Future<String?> carregarEmailPrestador({
    required String pedidoId,
    required String prestadorUid,
  });

  Future<String?> carregarEmailContratante({
    required String pedidoId,
    required String contratanteUid,
  });
}

/// Mensagem do segundo aceite simultâneo (003 research D5).
const mensagemCorrida =
    'Este pedido já tem um prestador escolhido. Atualize a lista.';
