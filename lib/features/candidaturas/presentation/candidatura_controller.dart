import 'package:flutter/foundation.dart';

import '../../../core/registro_falha.dart';
import '../../conta/domain/contact_access_policy.dart';
import '../../conta/domain/conta.dart';
import '../../pedidos/domain/data_civil.dart';
import '../../pedidos/domain/pedido.dart';
import '../../pedidos/domain/pedido_permissions.dart';
import '../../perfil/domain/foto_perfil.dart';
import '../../perfil/domain/perfil_publico.dart';
import '../../perfil/domain/perfil_repository.dart';
import '../domain/candidatura.dart';
import '../domain/candidatura_repository.dart';
import '../domain/candidatura_service.dart';

class CandidaturaController extends ChangeNotifier {
  CandidaturaController(
    CandidaturaRepository repository,
    PerfilRepository perfilRepository,
  ) : _repository = repository,
      _perfis = perfilRepository,
      _service = CandidaturaService(repository);

  final CandidaturaRepository _repository;
  final PerfilRepository _perfis;
  final CandidaturaService _service;

  List<Candidatura> candidaturas = const [];
  bool carregando = false;
  bool executando = false;
  String? erro;
  String? mensagem;
  String? emailContato;

  /// Perfis públicos dos candidatos, por uid (nome no avatar).
  Map<String, PerfilPublico> perfisCandidatos = const {};

  /// Foto do prestador escolhido, só depois do aceite (FR-020).
  FotoPerfil? fotoEscolhido;

  /// Nome e foto da outra parte de um pedido aceito, para Gerenciar pedido.
  String? nomeOutraParte;
  FotoPerfil? fotoOutraParte;

  Future<FotoPerfil?> _fotoPropria() async {
    try {
      return await _perfis.carregarFotoPropria();
    } catch (_) {
      return null;
    }
  }

  Future<PerfilPublico?> _perfil(String uid) async {
    try {
      return await _perfis.carregarPerfil(uid);
    } catch (_) {
      return null;
    }
  }

  /// Erro do campo de contraproposta vindo do envio (003 FR-004).
  String? erroCampoProposta;

  void limparMensagens() {
    if (erro == null && mensagem == null && erroCampoProposta == null) return;
    erro = null;
    mensagem = null;
    erroCampoProposta = null;
    notifyListeners();
  }

  /// Se o prestador já tem candidatura neste pedido (tela Candidatar-se).
  Future<bool> jaCandidatou({
    required Pedido pedido,
    required Conta prestador,
  }) async =>
      await _repository.buscar(
        pedidoId: pedido.id,
        prestadorUid: prestador.uid,
      ) !=
      null;

  /// Envia a candidatura, com contraproposta opcional (003 US1). Devolve
  /// `true` se gravou; senão, [erro], [erroCampoProposta] ou [mensagem]
  /// (já candidatado) explicam o motivo. Ignora toques enquanto envia.
  Future<bool> candidatar({
    required Pedido pedido,
    required Conta prestador,
    int? contrapropostaCentavos,
  }) async {
    if (executando) return false;
    executando = true;
    erro = null;
    erroCampoProposta = null;
    mensagem = null;
    notifyListeners();
    try {
      await _service.candidatar(
        pedido: pedido,
        prestador: prestador,
        agoraUtc: DateTime.now().toUtc(),
        foto: await _fotoPropria(),
        contrapropostaCentavos: contrapropostaCentavos,
      );
      return true;
    } on CandidaturaDuplicadaErro {
      mensagem = 'Você já se candidatou a este pedido.';
    } on ContrapropostaInvalidaErro catch (falha) {
      erroCampoProposta = falha.mensagem;
    } on CandidaturaPermissaoErro catch (falha) {
      erro = falha.mensagem;
    } catch (falha) {
      registrarFalha('Falha ao enviar candidatura', falha);
      erro = 'Não foi possível enviar a candidatura. Tente novamente.';
    } finally {
      executando = false;
      notifyListeners();
    }
    return false;
  }

  Future<void> carregar({
    required Pedido pedido,
    required Conta contratante,
  }) async {
    carregando = true;
    erro = null;
    erroAcao = null;
    mensagem = null;
    pedidoAceito = null;
    notifyListeners();
    try {
      candidaturas = await _service.listar(
        pedido: pedido,
        solicitante: contratante,
      );
      final perfis = <String, PerfilPublico>{};
      for (final candidatura in candidaturas) {
        final perfil = await _perfil(candidatura.prestadorUid);
        if (perfil != null) perfis[candidatura.prestadorUid] = perfil;
      }
      perfisCandidatos = perfis;
      fotoEscolhido = null;
      if (pedido.estado == EstadoPedido.emAndamento &&
          pedido.prestadorEscolhidoUid != null) {
        await carregarContato(pedido: pedido, visualizador: contratante);
      }
      await _carregarFotoEscolhido(pedido, contratante);
    } on CandidaturaPermissaoErro catch (falha) {
      erro = falha.mensagem;
    } catch (_) {
      erro = 'Não foi possível carregar as candidaturas. Tente novamente.';
    } finally {
      carregando = false;
      notifyListeners();
    }
  }

  /// Erro de uma decisão (aceitar ou recusar), mostrado acima da lista sem
  /// escondê-la (003 contracts/telas-e-rotas.md).
  String? erroAcao;

  /// Pedido depois do aceite, com o valor acordado (003 FR-015).
  Pedido? pedidoAceito;

  /// Aceita a candidatura pela proposta ou pelo valor original (003 FR-008,
  /// FR-010). Devolve a mensagem de sucesso, ou `null` com [erroAcao].
  Future<String?> aceitar({
    required Pedido pedido,
    required Candidatura candidatura,
    required Conta contratante,
    bool pelaContraproposta = false,
  }) => _decidir(() async {
    await _service.aceitar(
      pedido: pedido,
      candidatura: candidatura,
      contratante: contratante,
      agoraUtc: DateTime.now().toUtc(),
      fotoContratante: await _fotoPropria(),
      pelaContraproposta: pelaContraproposta,
    );
    final valor = pelaContraproposta
        ? candidatura.contraproposta!.valorCentavos
        : pedido.valorCentavos;
    final aceito = pedido.copyWith(
      estado: EstadoPedido.emAndamento,
      prestadorEscolhidoUid: candidatura.prestadorUid,
      valorAcordadoCentavos: valor,
    );
    pedidoAceito = aceito;
    await carregarContato(pedido: aceito, visualizador: contratante);
    await _carregarFotoEscolhido(aceito, contratante);
    candidaturas = [
      for (final item in candidaturas)
        if (item.pedidoId != candidatura.pedidoId)
          item
        else if (item.prestadorUid == candidatura.prestadorUid)
          item.copyWith(
            estado: EstadoCandidatura.aceita,
            contraproposta: item.temContrapropostaEnviada
                ? item.contraproposta!.comEstado(
                    pelaContraproposta
                        ? EstadoContraproposta.aceita
                        : EstadoContraproposta.recusada,
                  )
                : null,
          )
        else if (item.estado == EstadoCandidatura.pendente)
          _recusada(item)
        else
          item,
    ];
    return 'Prestador aceito por ${DataCivil.formatarValor(valor)}.';
  });

  /// Recusa só a proposta; a candidatura segue pendente (003 FR-009).
  Future<String?> recusarContraproposta({
    required Pedido pedido,
    required Candidatura candidatura,
    required Conta contratante,
  }) => _decidir(() async {
    await _service.recusarContraproposta(
      pedido: pedido,
      candidatura: candidatura,
      contratante: contratante,
      agoraUtc: DateTime.now().toUtc(),
    );
    _trocar(
      candidatura,
      (item) => item.copyWith(
        contraproposta: item.contraproposta?.comEstado(
          EstadoContraproposta.recusada,
        ),
      ),
    );
    return 'Proposta recusada. A candidatura segue pelo valor oferecido.';
  });

  /// Recusa o prestador; o pedido continua aberto (003 FR-011).
  Future<String?> recusar({
    required Pedido pedido,
    required Candidatura candidatura,
    required Conta contratante,
  }) => _decidir(() async {
    await _service.recusar(
      pedido: pedido,
      candidatura: candidatura,
      contratante: contratante,
      agoraUtc: DateTime.now().toUtc(),
    );
    _trocar(candidatura, _recusada);
    return 'Prestador recusado.';
  });

  Candidatura _recusada(Candidatura item) => item.copyWith(
    estado: EstadoCandidatura.recusada,
    contraproposta: item.temContrapropostaEnviada
        ? item.contraproposta!.comEstado(EstadoContraproposta.recusada)
        : null,
  );

  void _trocar(Candidatura alvo, Candidatura Function(Candidatura) mudar) {
    candidaturas = [
      for (final item in candidaturas)
        item.pedidoId == alvo.pedidoId && item.prestadorUid == alvo.prestadorUid
            ? mudar(item)
            : item,
    ];
  }

  Future<String?> _decidir(Future<String> Function() acao) async {
    if (executando) return null;
    executando = true;
    erroAcao = null;
    mensagem = null;
    notifyListeners();
    try {
      return mensagem = await acao();
    } on CandidaturaPermissaoErro catch (falha) {
      erroAcao = falha.mensagem;
    } catch (falha) {
      registrarFalha('Falha ao decidir candidatura', falha);
      erroAcao =
          'Não foi possível concluir a ação. Verifique sua conexão e tente '
          'novamente.';
    } finally {
      executando = false;
      notifyListeners();
    }
    return null;
  }

  Future<void> _carregarFotoEscolhido(Pedido pedido, Conta contratante) async {
    final escolhido = pedido.prestadorEscolhidoUid;
    if (escolhido == null ||
        !PedidoPermissions.podeVerFotoDaParte(
          pedido: pedido,
          uid: contratante.uid,
        )) {
      fotoEscolhido = null;
      return;
    }
    fotoEscolhido = await _repository.carregarFotoDoPrestador(
      pedidoId: pedido.id,
      prestadorUid: escolhido,
    );
  }

  /// Nome (perfil público) e, se permitido, foto da outra parte de um pedido
  /// com prestador escolhido (FR-020). Pedido cancelado volta à inicial.
  Future<void> carregarOutraParte({
    required Pedido pedido,
    required Conta visualizador,
  }) async {
    final souContratante = visualizador.uid == pedido.contratanteUid;
    final outroUid = souContratante
        ? pedido.prestadorEscolhidoUid
        : pedido.contratanteUid;
    nomeOutraParte = null;
    fotoOutraParte = null;
    if (outroUid == null) return;
    nomeOutraParte = (await _perfil(outroUid))?.nome;
    if (PedidoPermissions.podeVerFotoDaParte(
      pedido: pedido,
      uid: visualizador.uid,
    )) {
      fotoOutraParte = souContratante
          ? await _repository.carregarFotoDoPrestador(
              pedidoId: pedido.id,
              prestadorUid: outroUid,
            )
          : await _repository.carregarFotoDoContratante(
              pedidoId: pedido.id,
              contratanteUid: outroUid,
            );
    }
    notifyListeners();
  }

  Future<void> carregarContato({
    required Pedido pedido,
    required Conta visualizador,
  }) async {
    emailContato = await _emailDaOutraParte(
      pedido: pedido,
      visualizador: visualizador,
    );
  }

  /// E-mail da outra parte por `uid:pedidoId`, para os cartões de Meus
  /// pedidos, onde o prestador escolhido vê o contato (001 FR-018, 002
  /// FR-029).
  final Map<String, String?> _contatosPorPedido = {};

  String? contatoDoPedido({
    required Pedido pedido,
    required Conta visualizador,
  }) => _contatosPorPedido['${visualizador.uid}:${pedido.id}'];

  Future<void> carregarContatoDoPedido({
    required Pedido pedido,
    required Conta visualizador,
  }) async {
    final chave = '${visualizador.uid}:${pedido.id}';
    try {
      _contatosPorPedido[chave] = await _emailDaOutraParte(
        pedido: pedido,
        visualizador: visualizador,
      );
    } catch (falha) {
      registrarFalha('Falha ao carregar contato do pedido', falha);
      _contatosPorPedido.remove(chave);
    }
    notifyListeners();
  }

  /// Só devolve o e-mail quando a política de contato permite (001 FR-018,
  /// FR-024); senão, `null`.
  Future<String?> _emailDaOutraParte({
    required Pedido pedido,
    required Conta visualizador,
  }) async {
    final outroUid = visualizador.uid == pedido.contratanteUid
        ? pedido.prestadorEscolhidoUid
        : pedido.contratanteUid;
    if (outroUid == null ||
        !ContactAccessPolicy.podeLerContato(
          pedido: pedido,
          leitorUid: visualizador.uid,
          donoContatoUid: outroUid,
        )) {
      return null;
    }
    return visualizador.uid == pedido.contratanteUid
        ? _repository.carregarEmailPrestador(
            pedidoId: pedido.id,
            prestadorUid: outroUid,
          )
        : _repository.carregarEmailContratante(
            pedidoId: pedido.id,
            contratanteUid: outroUid,
          );
  }
}
