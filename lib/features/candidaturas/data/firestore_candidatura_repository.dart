import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../conta/data/private_contact_repository.dart';
import '../../pedidos/domain/data_civil.dart';
import '../../perfil/domain/foto_perfil.dart';
import '../domain/candidatura.dart';
import 'candidatura_dto.dart';
import '../domain/candidatura_error.dart';
import '../domain/candidatura_repository.dart';
import '../domain/contraproposta_validator.dart';

class FirestoreCandidaturaRepository implements CandidaturaRepository {
  FirestoreCandidaturaRepository(this._firestore, this._auth, this._contacts);

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final PrivateContactRepository _contacts;

  DocumentReference<Map<String, dynamic>> _pedido(String id) =>
      _firestore.collection('requests').doc(id);

  CollectionReference<Map<String, dynamic>> _candidaturas(String id) =>
      _pedido(id).collection('applications');

  @override
  Future<Candidatura?> buscar({
    required String pedidoId,
    required String prestadorUid,
  }) async {
    final documento = await _candidaturas(pedidoId).doc(prestadorUid).get();
    final dados = documento.data();
    return dados == null
        ? null
        : CandidaturaDto.fromDocument(pedidoId, documento.id, dados);
  }

  @override
  Future<List<Candidatura>> listar({required String pedidoId}) async {
    final snapshot = await _candidaturas(pedidoId).orderBy('criadaEm').get();
    return snapshot.docs
        .map((doc) => CandidaturaDto.fromDocument(pedidoId, doc.id, doc.data()))
        .toList();
  }

  @override
  Future<void> candidatar(
    Candidatura candidatura, {
    required String emailPrestador,
    FotoPerfil? foto,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid != candidatura.prestadorUid) {
      throw const CandidaturaPermissaoErro(
        'Entre na sua conta para enviar uma candidatura.',
      );
    }
    final pedidoRef = _pedido(candidatura.pedidoId);
    final candidaturaRef = _candidaturas(candidatura.pedidoId)
        .doc(candidatura.prestadorUid);
    final contatoRef = _contacts.emailPrestador(
      pedidoId: candidatura.pedidoId,
      prestadorUid: candidatura.prestadorUid,
    );

    await _firestore.runTransaction((transaction) async {
      final pedidoDoc = await transaction.get(pedidoRef);
      final candidaturaDoc = await transaction.get(candidaturaRef);
      final pedidoData = pedidoDoc.data();
      if (pedidoData == null ||
          !_disponivel(pedidoData) ||
          candidaturaDoc.exists) {
        if (candidaturaDoc.exists) throw const CandidaturaDuplicadaErro();
        throw const CandidaturaPermissaoErro(
          'Este pedido não está mais aberto para candidaturas.',
        );
      }
      final valorAtual = pedidoData['valorCentavos'] as int? ?? 0;
      if (candidatura.contraproposta?.valorCentavos == valorAtual) {
        throw ContrapropostaInvalidaErro(
          ContrapropostaValidator.erroIgualAoOriginal(valorAtual),
        );
      }
      // Valor original e título vêm do pedido lido nesta transação, como a
      // regra confere (003 contracts/firestore-security.md).
      transaction.set(candidaturaRef, {
        'prestadorUid': candidatura.prestadorUid,
        'estado': 'pendente',
        'criadaEm': FieldValue.serverTimestamp(),
        'atualizadaEm': FieldValue.serverTimestamp(),
        ...CandidaturaDto.camposNovos(candidatura),
        'valorOriginalCentavos': valorAtual,
        'pedidoTitulo': pedidoData['titulo'],
      });
      // O valor do pedido trava a partir da primeira candidatura (FR-021).
      transaction.update(pedidoRef, {
        'totalCandidaturas': (pedidoData['totalCandidaturas'] as int? ?? 0) + 1,
      });
      transaction.set(contatoRef, {'email': emailPrestador});
      // Cópia da foto do prestador: o contratante só consegue lê-la se
      // aceitar esta candidatura (research D4, FR-028).
      if (foto != null) {
        transaction.set(
          candidaturaRef.collection('private').doc('foto'),
          _copiaFoto(foto),
        );
      }
    });
  }

  /// Tentativas do aceite quando chega candidatura nova durante a transação
  /// (003 research D5).
  static const _tentativasAceite = 3;

  @override
  Future<void> aceitar({
    required String pedidoId,
    required String prestadorUid,
    required String emailContratante,
    required DateTime agoraUtc,
    FotoPerfil? fotoContratante,
    bool pelaContraproposta = false,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null || _auth.currentUser?.email != emailContratante) {
      throw const CandidaturaPermissaoErro(
        'Entre na conta que publicou o pedido para aceitar a candidatura.',
      );
    }
    for (var tentativa = 1; ; tentativa++) {
      final completo = await _aceitarUmaVez(
        uid: uid,
        pedidoId: pedidoId,
        prestadorUid: prestadorUid,
        emailContratante: emailContratante,
        agoraUtc: agoraUtc,
        fotoContratante: fotoContratante,
        pelaContraproposta: pelaContraproposta,
      );
      if (completo) return;
      if (tentativa >= _tentativasAceite) {
        throw const CandidaturaPermissaoErro(
          'Chegaram candidaturas novas. Atualize a lista e tente de novo.',
        );
      }
    }
  }

  /// Uma tentativa do aceite. Devolve `false`, sem gravar nada, quando o
  /// contador do pedido mostra candidatura que a listagem não viu; a
  /// listagem é refeita na próxima tentativa (003 research D5).
  Future<bool> _aceitarUmaVez({
    required String uid,
    required String pedidoId,
    required String prestadorUid,
    required String emailContratante,
    required DateTime agoraUtc,
    required FotoPerfil? fotoContratante,
    required bool pelaContraproposta,
  }) async {
    final pedidoRef = _pedido(pedidoId);
    // O SDK não faz consulta dentro de transação; as outras candidaturas
    // são listadas antes e conferidas pelo contador dentro dela.
    final candidaturas = await _candidaturas(pedidoId).get();
    final outrasRefs = candidaturas.docs
        .map((doc) => doc.reference)
        .where((ref) => ref.id != prestadorUid)
        .toList();
    final escolhidaRef = _candidaturas(pedidoId).doc(prestadorUid);
    final emailContratanteRef = _contacts.emailContratante(
      pedidoId: pedidoId,
      contratanteUid: uid,
    );

    return _firestore.runTransaction((transaction) async {
      final pedidoDoc = await transaction.get(pedidoRef);
      final escolhidaDoc = await transaction.get(escolhidaRef);
      final outrasDocs = [
        for (final ref in outrasRefs) await transaction.get(ref),
      ];

      final pedidoData = pedidoDoc.data();
      final escolhidaData = escolhidaDoc.data();
      if (pedidoData != null && pedidoData['estado'] != 'aberto') {
        throw const CandidaturaPermissaoErro(mensagemCorrida);
      }
      if (uid != pedidoData?['contratanteUid'] ||
          pedidoData == null ||
          !_disponivel(pedidoData, agoraUtc: agoraUtc) ||
          escolhidaData?['estado'] != 'pendente') {
        throw const CandidaturaPermissaoErro(
          'Não foi possível aceitar. Atualize o pedido e tente novamente.',
        );
      }
      final total = pedidoData['totalCandidaturas'] as int? ?? 0;
      if (total > candidaturas.docs.length) return false;

      final proposta = escolhidaData == null
          ? null
          : CandidaturaDto.fromDocument(
              pedidoId,
              prestadorUid,
              escolhidaData,
            ).contraproposta;
      final enviada = proposta?.estado == EstadoContraproposta.enviada;
      if (pelaContraproposta && !enviada) {
        throw const CandidaturaPermissaoErro(
          'Esta proposta não pode mais ser aceita. Atualize a lista.',
        );
      }
      final valorAcordado = pelaContraproposta
          ? proposta!.valorCentavos
          : pedidoData['valorCentavos'] as int;

      transaction.update(pedidoRef, {
        'estado': 'em_andamento',
        'prestadorEscolhidoUid': prestadorUid,
        'valorAcordadoCentavos': valorAcordado,
        'atualizadoEm': FieldValue.serverTimestamp(),
      });
      transaction.update(escolhidaRef, {
        'estado': 'aceita',
        if (enviada)
          'contrapropostaEstado': pelaContraproposta ? 'aceita' : 'recusada',
        'atualizadaEm': FieldValue.serverTimestamp(),
      });
      for (final outra in outrasDocs) {
        final dados = outra.data();
        if (dados?['estado'] != 'pendente') continue;
        transaction.update(outra.reference, {
          'estado': 'recusada',
          if (dados?['contrapropostaEstado'] == 'enviada')
            'contrapropostaEstado': 'recusada',
          'atualizadaEm': FieldValue.serverTimestamp(),
        });
      }
      transaction.set(emailContratanteRef, {
        'email': emailContratante,
        'contratanteUid': uid,
      });
      if (fotoContratante != null) {
        transaction.set(_fotos(pedidoId).doc(uid), _copiaFoto(fotoContratante));
      }
      return true;
    });
  }

  @override
  Future<void> recusarContraproposta({
    required String pedidoId,
    required String prestadorUid,
  }) => _decidir(
    pedidoId: pedidoId,
    prestadorUid: prestadorUid,
    mudanca: (dados) {
      if (dados['contrapropostaEstado'] != 'enviada') {
        throw const CandidaturaPermissaoErro(
          'Esta proposta não pode mais ser recusada. Atualize a lista.',
        );
      }
      return {'contrapropostaEstado': 'recusada'};
    },
  );

  @override
  Future<void> recusar({
    required String pedidoId,
    required String prestadorUid,
  }) => _decidir(
    pedidoId: pedidoId,
    prestadorUid: prestadorUid,
    mudanca: (dados) => {
      'estado': 'recusada',
      if (dados['contrapropostaEstado'] == 'enviada')
        'contrapropostaEstado': 'recusada',
    },
  );

  /// Decisão do contratante sobre uma candidatura pendente de pedido aberto,
  /// relida na transação (003 FR-009, FR-011).
  Future<void> _decidir({
    required String pedidoId,
    required String prestadorUid,
    required Map<String, Object> Function(Map<String, dynamic>) mudanca,
  }) async {
    final uid = _auth.currentUser?.uid;
    final pedidoRef = _pedido(pedidoId);
    final candidaturaRef = _candidaturas(pedidoId).doc(prestadorUid);
    await _firestore.runTransaction((transaction) async {
      final pedidoData = (await transaction.get(pedidoRef)).data();
      final dados = (await transaction.get(candidaturaRef)).data();
      if (pedidoData != null && pedidoData['estado'] != 'aberto') {
        throw const CandidaturaPermissaoErro(mensagemCorrida);
      }
      if (uid == null ||
          pedidoData == null ||
          pedidoData['contratanteUid'] != uid ||
          !_disponivel(pedidoData) ||
          dados == null ||
          dados['estado'] != 'pendente') {
        throw const CandidaturaPermissaoErro(
          'Não é possível concluir esta ação. Atualize o pedido e tente novamente.',
        );
      }
      transaction.update(candidaturaRef, {
        ...mudanca(dados),
        'atualizadaEm': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<FotoPerfil?> carregarFotoDoPrestador({
    required String pedidoId,
    required String prestadorUid,
  }) => _lerCopia(
    _candidaturas(pedidoId).doc(prestadorUid).collection('private').doc('foto'),
  );

  @override
  Future<FotoPerfil?> carregarFotoDoContratante({
    required String pedidoId,
    required String contratanteUid,
  }) => _lerCopia(_fotos(pedidoId).doc(contratanteUid));

  CollectionReference<Map<String, dynamic>> _fotos(String pedidoId) =>
      _pedido(pedidoId).collection('fotos');

  Map<String, Object?> _copiaFoto(FotoPerfil foto) => {
    'imagem': Blob(foto.bytes),
    'copiadaEm': FieldValue.serverTimestamp(),
  };

  /// Sem cópia (candidatura anterior à 002) ou sem permissão, devolve `null`
  /// e a tela mostra a inicial do nome (FR-020).
  Future<FotoPerfil?> _lerCopia(
    DocumentReference<Map<String, dynamic>> referencia,
  ) async {
    try {
      final imagem = (await referencia.get()).data()?['imagem'];
      return imagem is Blob ? FotoPerfil(imagem.bytes) : null;
    } on FirebaseException {
      return null;
    }
  }

  @override
  Future<String?> carregarEmailPrestador({
    required String pedidoId,
    required String prestadorUid,
  }) => _contacts.carregarEmailPrestador(
    pedidoId: pedidoId,
    prestadorUid: prestadorUid,
  );

  @override
  Future<String?> carregarEmailContratante({
    required String pedidoId,
    required String contratanteUid,
  }) => _contacts.carregarEmailContratante(
    pedidoId: pedidoId,
    contratanteUid: contratanteUid,
  );

  bool _disponivel(Map<String, dynamic> data, {DateTime? agoraUtc}) =>
      data['estado'] == 'aberto' &&
      (data['validadeAte'] as String? ?? '').compareTo(
            DataCivil.chave(
              DataCivil.hojeEmSaoPaulo(agoraUtc ?? DateTime.now().toUtc()),
            ),
          ) >=
          0;
}
