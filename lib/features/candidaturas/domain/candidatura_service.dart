import '../../conta/domain/conta.dart';
import '../../conta/domain/perfil.dart';
import '../../pedidos/domain/data_civil.dart';
import '../../pedidos/domain/pedido.dart';
import '../../perfil/domain/foto_perfil.dart';
import 'candidatura.dart';
import 'candidatura_error.dart';
import 'candidatura_repository.dart';
import 'contraproposta_validator.dart';

export 'candidatura_error.dart';

class CandidaturaService {
  const CandidaturaService(this._repository);

  final CandidaturaRepository _repository;

  Future<void> candidatar({
    required Pedido pedido,
    required Conta prestador,
    required DateTime agoraUtc,
    FotoPerfil? foto,
    int? contrapropostaCentavos,
  }) async {
    if (prestador.perfil != Perfil.prestador ||
        !_pedidoDisponivel(pedido, agoraUtc)) {
      throw const CandidaturaPermissaoErro(
        'Este pedido não está disponível para candidatura.',
      );
    }
    final existente = await _repository.buscar(
      pedidoId: pedido.id,
      prestadorUid: prestador.uid,
    );
    if (existente != null) throw const CandidaturaDuplicadaErro();
    if (contrapropostaCentavos != null) {
      if (contrapropostaCentavos <= 0) {
        throw const ContrapropostaInvalidaErro(
          ContrapropostaValidator.erroNaoPositivo,
        );
      }
      if (contrapropostaCentavos == pedido.valorCentavos) {
        throw ContrapropostaInvalidaErro(
          ContrapropostaValidator.erroIgualAoOriginal(pedido.valorCentavos),
        );
      }
    }

    await _repository.candidatar(
      Candidatura(
        pedidoId: pedido.id,
        prestadorUid: prestador.uid,
        estado: EstadoCandidatura.pendente,
        valorOriginalCentavos: pedido.valorCentavos,
        pedidoTitulo: pedido.titulo,
        contraproposta: contrapropostaCentavos == null
            ? null
            : Contraproposta(
                valorCentavos: contrapropostaCentavos,
                estado: EstadoContraproposta.enviada,
              ),
      ),
      emailPrestador: prestador.email,
      foto: foto,
    );
  }

  Future<List<Candidatura>> listar({
    required Pedido pedido,
    required Conta solicitante,
  }) {
    if (pedido.contratanteUid != solicitante.uid) {
      throw const CandidaturaPermissaoErro(
        'Somente quem publicou o pedido pode revisar candidaturas.',
      );
    }
    return _repository.listar(pedidoId: pedido.id);
  }

  Future<void> aceitar({
    required Pedido pedido,
    required Candidatura candidatura,
    required Conta contratante,
    required DateTime agoraUtc,
    FotoPerfil? fotoContratante,
    bool pelaContraproposta = false,
  }) async {
    _exigirDecisao(pedido, candidatura, contratante, agoraUtc);
    if (pelaContraproposta && !candidatura.temContrapropostaEnviada) {
      throw const CandidaturaPermissaoErro(
        'Esta proposta não pode mais ser aceita. Atualize a lista.',
      );
    }
    await _repository.aceitar(
      pedidoId: pedido.id,
      prestadorUid: candidatura.prestadorUid,
      emailContratante: contratante.email,
      agoraUtc: agoraUtc,
      fotoContratante: fotoContratante,
      pelaContraproposta: pelaContraproposta,
    );
  }

  /// Recusa só a proposta enviada; a candidatura segue pendente pelo valor
  /// original (003 FR-009).
  Future<void> recusarContraproposta({
    required Pedido pedido,
    required Candidatura candidatura,
    required Conta contratante,
    required DateTime agoraUtc,
  }) async {
    _exigirDecisao(pedido, candidatura, contratante, agoraUtc);
    if (!candidatura.temContrapropostaEnviada) {
      throw const CandidaturaPermissaoErro(
        'Esta proposta não pode mais ser recusada. Atualize a lista.',
      );
    }
    await _repository.recusarContraproposta(
      pedidoId: pedido.id,
      prestadorUid: candidatura.prestadorUid,
    );
  }

  /// Recusa o prestador; o pedido continua aberto (003 FR-011).
  Future<void> recusar({
    required Pedido pedido,
    required Candidatura candidatura,
    required Conta contratante,
    required DateTime agoraUtc,
  }) async {
    _exigirDecisao(pedido, candidatura, contratante, agoraUtc);
    await _repository.recusar(
      pedidoId: pedido.id,
      prestadorUid: candidatura.prestadorUid,
    );
  }

  /// Só o contratante autor decide, com o pedido aberto e a candidatura
  /// pendente (003 FR-007, FR-013).
  void _exigirDecisao(
    Pedido pedido,
    Candidatura candidatura,
    Conta contratante,
    DateTime agoraUtc,
  ) {
    if (pedido.contratanteUid != contratante.uid ||
        candidatura.pedidoId != pedido.id ||
        candidatura.estado != EstadoCandidatura.pendente ||
        !_pedidoDisponivel(pedido, agoraUtc)) {
      throw const CandidaturaPermissaoErro(
        'Não é possível concluir esta ação. Atualize o pedido e tente novamente.',
      );
    }
  }

  bool _pedidoDisponivel(Pedido pedido, DateTime agoraUtc) =>
      pedido.estado == EstadoPedido.aberto &&
      DataCivil.chave(pedido.validadeAte)
              .compareTo(DataCivil.chave(DataCivil.hojeEmSaoPaulo(agoraUtc))) >=
          0;
}
