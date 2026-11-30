import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Volta para a tela anterior da pilha. Sem pilha (rota aberta por link ou
/// por redirect), vai para [destino], que por padrão é o Início
/// (contracts/telas-e-rotas.md, "Navegação").
///
/// [resultado] é devolvido a quem abriu a tela com `context.push`.
void voltar(
  BuildContext context, {
  String destino = '/inicio',
  Object? resultado,
}) {
  if (context.canPop()) {
    context.pop(resultado);
  } else {
    context.go(destino);
  }
}

/// Botão voltar da barra do topo (`AppBar.leading`), com rótulo acessível
/// "Voltar" e alvo de toque de 48 dp. Usado em toda tela, exceto Início e
/// Entrar.
class BotaoVoltar extends StatelessWidget {
  const BotaoVoltar({super.key, this.destino = '/inicio'});

  /// Para onde ir quando não há tela anterior na pilha.
  final String destino;

  @override
  Widget build(BuildContext context) {
    void aoTocar() => voltar(context, destino: destino);
    // Um só nó acessível, com o rótulo "Voltar" e a ação de toque; o
    // tooltip continua visível ao manter pressionado.
    return Semantics(
      label: 'Voltar',
      button: true,
      excludeSemantics: true,
      onTap: aoTocar,
      child: IconButton(
        icon: const BackButtonIcon(),
        tooltip: 'Voltar',
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: aoTocar,
      ),
    );
  }
}
