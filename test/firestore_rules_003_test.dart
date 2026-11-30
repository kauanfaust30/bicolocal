import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Verificação estática de `firestore.rules` para a 003 (contraproposta de
/// valor). Não executa as regras (isso exigiria o emulador); confere o texto
/// contra `specs/003-contraproposta-valor/contracts/firestore-security.md`,
/// para que as cláusulas novas não sejam sobrescritas e as da 002 continuem.
void main() {
  // Sem comentários de linha: um ';' num comentário não pode cortar uma
  // regra. Os caminhos das regras não têm '//'.
  final regras = File('firestore.rules')
      .readAsStringSync()
      .replaceAll(RegExp(r'//[^\n]*'), '');

  /// Espaços em branco colapsados, para comparar trechos sem depender da
  /// indentação.
  String normal(String texto) => texto.replaceAll(RegExp(r'\s+'), ' ').trim();

  /// Texto do bloco `match <caminho> { ... }`, a partir de [desde].
  String bloco(String caminho, {int desde = 0}) {
    final inicio = regras.indexOf('match $caminho', desde);
    expect(inicio, isNot(-1), reason: 'bloco $caminho não encontrado');
    var nivel = 0;
    // ' {' abre o bloco; o '{' sem espaço é o curinga do caminho ({uid}).
    for (var i = regras.indexOf(' {', inicio) + 1; i < regras.length; i++) {
      if (regras[i] == '{') nivel++;
      if (regras[i] == '}' && --nivel == 0) {
        return regras.substring(inicio, i + 1);
      }
    }
    fail('bloco $caminho sem fechamento');
  }

  /// Corpo de `function <nome>(...) { ... }`.
  String funcao(String nome) {
    final inicio = regras.indexOf('function $nome(');
    expect(inicio, isNot(-1), reason: 'function $nome não encontrada');
    var nivel = 0;
    for (var i = regras.indexOf('{', inicio); i < regras.length; i++) {
      if (regras[i] == '{') nivel++;
      if (regras[i] == '}' && --nivel == 0) {
        return regras.substring(inicio, i + 1);
      }
    }
    fail('function $nome sem fechamento');
  }

  /// `allow <operacao> ... ;` exato (ex.: 'get:' não casa com 'get, list:').
  String regra(String texto, String operacao) {
    final inicio = texto.indexOf('allow $operacao:');
    expect(inicio, isNot(-1), reason: 'allow $operacao: não encontrado');
    final fim = texto.indexOf(';', inicio);
    return texto.substring(inicio, fim + 1);
  }

  String requests() => bloco('/requests/{requestId}');

  /// Bloco de `/applications/{providerUid}` dentro de `requests`.
  String applications() => bloco(
    '/applications/{providerUid}',
    desde: regras.indexOf('match /requests/{requestId}'),
  );

  group('preservação (002 e 001)', () {
    test(
      'mayEdit continua só do contratante, aberto válido ou em andamento',
      () {
        expect(
          normal(funcao('mayEdit')),
          normal('''
function mayEdit(data) {
  return signedIn()
    && data.contratanteUid == request.auth.uid
    && ((data.estado == 'aberto' && validForToday(data))
      || data.estado == 'em_andamento');
}'''),
        );
      },
    );

    test('mayManage continua permitindo cancelar às partes', () {
      expect(
        normal(funcao('mayManage')),
        normal('''
function mayManage(data) {
  return signedIn()
    && data.estado != 'cancelado'
    && ((data.estado == 'aberto'
          && validForToday(data)
          && data.contratanteUid == request.auth.uid)
      || (data.estado == 'em_andamento'
          && (data.contratanteUid == request.auth.uid
            || data.prestadorEscolhidoUid == request.auth.uid)));
}'''),
      );
    });

    test(
      'update de requests usa mayEdit na edição e mayManage no cancelamento',
      () {
        final update = regra(requests(), 'update');
        expect(update, contains('mayEdit(resource.data)'));
        expect(update, contains('mayManage(resource.data)'));
      },
    );

    test('regras de foto e contato da 001/002 continuam presentes', () {
      final candidatura = applications();
      expect(
        normal(
          bloco('/private/foto', desde: regras.indexOf('match /users/{uid}')),
        ),
        contains(
          "request.resource.data.keys().hasOnly(['imagem', 'atualizadaEm'])",
        ),
      );
      final fotoPrestador = bloco(
        '/private/foto',
        desde: regras.indexOf('match /applications/{providerUid}'),
      );
      expect(
        normal(regra(fotoPrestador, 'get')),
        contains('aceito(get(requestPath(requestId)).data)'),
      );
      expect(
        normal(regra(fotoPrestador, 'get')),
        contains(
          'get(requestPath(requestId)).data.prestadorEscolhidoUid == providerUid',
        ),
      );
      expect(candidatura, contains('match /private/contact'));
      final fotoContratante = bloco('/fotos/{contratanteUid}');
      expect(
        normal(regra(fotoContratante, 'get')),
        contains('aceito(get(requestPath(requestId)).data)'),
      );
      expect(
        normal(regra(fotoContratante, 'get')),
        contains('ehParte(get(requestPath(requestId)).data)'),
      );
      expect(regras, contains('match /privateContacts/{contractorUid}'));
    });

    test('list de requests não usa request.time', () {
      final list = regra(requests(), 'list');
      expect(list, isNot(contains('request.time')));
      expect(list, isNot(contains('validForToday')));
      expect(list, isNot(contains('localNow')));
    });

    test('nega tudo por padrão', () {
      expect(
        normal(bloco('/{document=**}')),
        normal('match /{document=**} { allow read, write: if false; }'),
      );
    });
  });

  group('US1: candidatura com contraproposta', () {
    test(
      'create de requests nasce com contador zerado e sem valor acordado',
      () {
        final create = normal(regra(requests(), 'create'));
        expect(create, contains("'totalCandidaturas'"));
        expect(create, contains("'valorAcordadoCentavos'"));
        expect(
          create,
          contains('request.resource.data.totalCandidaturas == 0'),
        );
        expect(
          create,
          contains('request.resource.data.valorAcordadoCentavos == null'),
        );
      },
    );

    test('applicationPath aponta para a candidatura do pedido', () {
      expect(
        normal(funcao('applicationPath')),
        contains(
          r'/databases/$(database)/documents/requests/$(requestId)/applications/$(uid)',
        ),
      );
    });

    test('contrapropostaValida: ausente, ou > 0, diferente do original e enviada', () {
      final f = normal(funcao('contrapropostaValida'));
      expect(
        f,
        contains(
          'd.contrapropostaCentavos == null && d.contrapropostaEstado == null',
        ),
      );
      expect(f, contains('d.contrapropostaCentavos is int'));
      expect(f, contains('d.contrapropostaCentavos > 0'));
      expect(
        f,
        contains('d.contrapropostaCentavos != d.valorOriginalCentavos'),
      );
      expect(f, contains("d.contrapropostaEstado == 'enviada'"));
    });

    test(
      'ramo do contador: prestador soma 1 só junto com a própria candidatura',
      () {
        final update = normal(regra(requests(), 'update'));
        final inicio = update.indexOf(
          "affectedKeys().hasOnly(['totalCandidaturas'])",
        );
        expect(inicio, isNot(-1), reason: 'ramo do contador não encontrado');
        // O ramo inteiro fica entre o "||" anterior e o próximo "||" de topo;
        // basta conferir a vizinhança.
        final ramo = update.substring(
          update.lastIndexOf('|| (', inicio),
          update.indexOf('|| (', inicio),
        );
        expect(ramo, contains("isProfile('prestador')"));
        expect(ramo, contains('isOpenAndValid(resource.data)'));
        expect(
          ramo,
          contains(
            "request.resource.data.totalCandidaturas == resource.data.get('totalCandidaturas', 0) + 1",
          ),
        );
        expect(
          ramo,
          contains('!exists(applicationPath(requestId, request.auth.uid))'),
        );
        expect(
          ramo,
          contains('existsAfter(applicationPath(requestId, request.auth.uid))'),
        );
      },
    );

    test('create de applications grava proposta, valor original e título conferidos', () {
      final create = normal(regra(applications(), 'create'));
      for (final campo in [
        'prestadorUid',
        'estado',
        'criadaEm',
        'atualizadaEm',
        'valorOriginalCentavos',
        'pedidoTitulo',
        'contrapropostaCentavos',
        'contrapropostaEstado',
      ]) {
        expect(create, contains("'$campo'"), reason: campo);
      }
      expect(create, contains('keys().hasOnly(['));
      expect(create, contains('keys().hasAll(['));
      expect(create, contains('request.auth.uid == providerUid'));
      expect(create, contains("isProfile('prestador')"));
      expect(
        create,
        contains('isOpenAndValid(get(requestPath(requestId)).data)'),
      );
      expect(create, contains("request.resource.data.estado == 'pendente'"));
      expect(
        create,
        contains(
          'request.resource.data.valorOriginalCentavos == get(requestPath(requestId)).data.valorCentavos',
        ),
      );
      expect(
        create,
        contains(
          'request.resource.data.pedidoTitulo == get(requestPath(requestId)).data.titulo',
        ),
      );
      expect(create, contains('contrapropostaValida(request.resource.data)'));
      expect(
        create,
        contains(
          "getAfter(requestPath(requestId)).data.totalCandidaturas == get(requestPath(requestId)).data.get('totalCandidaturas', 0) + 1",
        ),
      );
    });
  });

  group('US2: decisão do contratante', () {
    test('applications tem get e list em linhas separadas', () {
      final candidatura = applications();
      expect(candidatura, isNot(contains('allow get, list')));
      for (final op in ['get', 'list']) {
        final r = normal(regra(candidatura, op));
        expect(r, contains('request.auth.uid == providerUid'), reason: op);
        expect(
          r,
          contains(
            'get(requestPath(requestId)).data.contratanteUid == request.auth.uid',
          ),
          reason: op,
        );
        expect(r, isNot(contains('request.time')), reason: op);
      }
    });

    test('update de applications: só o contratante, candidatura pendente, campos limitados', () {
      final update = normal(regra(applications(), 'update'));
      expect(
        update,
        contains(
          'get(requestPath(requestId)).data.contratanteUid == request.auth.uid',
        ),
      );
      expect(update, contains("resource.data.estado == 'pendente'"));
      expect(
        update,
        contains(
          "affectedKeys().hasOnly(['estado', 'contrapropostaEstado', 'atualizadaEm'])",
        ),
      );
      expect(
        update,
        contains('request.resource.data.atualizadaEm == request.time'),
      );
    });

    test('update de applications tem os quatro ramos', () {
      final update = normal(regra(applications(), 'update'));
      // 1. aceite
      expect(
        update,
        contains(
          "request.resource.data.estado == 'aceita' && getAfter(requestPath(requestId)).data.estado == 'em_andamento' && getAfter(requestPath(requestId)).data.prestadorEscolhidoUid == providerUid",
        ),
      );
      expect(
        update,
        contains(
          "resource.data.get('contrapropostaEstado', null) == 'enviada' && request.resource.data.contrapropostaEstado in ['aceita', 'recusada']",
        ),
      );
      // 2. recusada pelo aceite de outra
      expect(
        update,
        contains(
          "request.resource.data.estado == 'recusada' && getAfter(requestPath(requestId)).data.estado == 'em_andamento' && getAfter(requestPath(requestId)).data.prestadorEscolhidoUid != providerUid && contrapropostaRecusadaSeEnviada()",
        ),
      );
      // 3. recusar prestador com o pedido aberto
      expect(
        update,
        contains(
          "request.resource.data.estado == 'recusada' && isOpenAndValid(get(requestPath(requestId)).data) && getAfter(requestPath(requestId)).data.estado == 'aberto' && contrapropostaRecusadaSeEnviada()",
        ),
      );
      // 4. recusar só a proposta
      expect(
        update,
        contains(
          "request.resource.data.estado == 'pendente' && isOpenAndValid(get(requestPath(requestId)).data) && resource.data.get('contrapropostaEstado', null) == 'enviada' && request.resource.data.contrapropostaEstado == 'recusada'",
        ),
      );
    });

    test('contrapropostaRecusadaSeEnviada', () {
      final f = normal(funcao('contrapropostaRecusadaSeEnviada'));
      expect(
        f,
        contains(
          "resource.data.get('contrapropostaEstado', null) == 'enviada' && request.resource.data.contrapropostaEstado == 'recusada'",
        ),
      );
      expect(
        f,
        contains(
          "resource.data.get('contrapropostaEstado', null) != 'enviada' && request.resource.data.get('contrapropostaEstado', null) == resource.data.get('contrapropostaEstado', null)",
        ),
      );
    });

    test('valorAcordadoConfere: proposta aceita ou valor original', () {
      final f = normal(funcao('valorAcordadoConfere'));
      expect(
        f,
        contains(
          'getAfter(applicationPath(requestId, novo.prestadorEscolhidoUid)).data',
        ),
      );
      expect(
        f,
        contains(
          "c.get('contrapropostaEstado', null) == 'aceita' && novo.valorAcordadoCentavos == c.contrapropostaCentavos",
        ),
      );
      expect(
        f,
        contains(
          "c.get('contrapropostaEstado', null) != 'aceita' && novo.valorAcordadoCentavos == antigo.valorCentavos",
        ),
      );
    });

    test('ramo de aceite do pedido grava o valor acordado uma vez', () {
      final update = normal(regra(requests(), 'update'));
      final inicio = update.indexOf(
        "request.resource.data.estado == 'em_andamento' && resource.data.prestadorEscolhidoUid == null",
      );
      expect(inicio, isNot(-1), reason: 'ramo de aceite não encontrado');
      final ramo = update.substring(
        update.lastIndexOf('|| (', inicio),
        update.indexOf('|| (', inicio),
      );
      expect(ramo, contains('isOpenAndValid(resource.data)'));
      expect(
        ramo,
        contains(
          "affectedKeys().hasOnly([ 'estado', 'prestadorEscolhidoUid', 'atualizadoEm', 'valorAcordadoCentavos' ])",
        ),
      );
      expect(ramo, isNot(contains("'valorCentavos'")));
      expect(
        ramo,
        contains("resource.data.get('valorAcordadoCentavos', null) == null"),
      );
      expect(
        ramo,
        contains('request.resource.data.valorAcordadoCentavos is int'),
      );
      expect(
        ramo,
        contains(
          'valorAcordadoConfere(requestId, request.resource.data, resource.data)',
        ),
      );
      expect(ramo, contains("data.estado == 'aceita'"));
    });

    test('edição trava o valor depois da primeira candidatura', () {
      final update = normal(regra(requests(), 'update'));
      final inicio = update.indexOf('mayEdit(resource.data)');
      final ramo = update.substring(
        inicio,
        update.indexOf('|| (mayManage', inicio),
      );
      expect(
        ramo,
        contains(
          "(request.resource.data.valorCentavos == resource.data.valorCentavos || (resource.data.estado == 'aberto' && resource.data.get('totalCandidaturas', 0) == 0))",
        ),
      );
      final campos = ramo.substring(
        ramo.indexOf('affectedKeys().hasOnly(['),
        ramo.indexOf('])', ramo.indexOf('affectedKeys().hasOnly([')),
      );
      expect(campos, contains("'valorCentavos'"));
      expect(campos, isNot(contains("'totalCandidaturas'")));
      expect(campos, isNot(contains("'valorAcordadoCentavos'")));
    });
  });
}
