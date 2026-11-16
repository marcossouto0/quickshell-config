// [cabeçalho] LazyHold.qml — Ajuda pra criar janelas só quando precisa (economia de RAM).
// `active` fica true enquanto `when` for true e mais `delay` ms depois que ele vira false
// (dá tempo da animação de fechar e de reabrir rápido sem recriar). Uso:
//   LazyHold { id: hold; when: root.open }
//   LazyLoader { active: hold.active; PanelWindow { ... } }
// Cada janela fechada destruída libera o contexto de GPU, a thread de render e os itens dela
// (com a janela só escondida o Qt mantém tudo isso na memória). Usado em: Bar, central, OSDs, popups.

import Quickshell
import QtQuick

Scope {
  id: h
  property bool when: false
  property int delay: 3000
  readonly property bool active: when || t.running
  onWhenChanged: if (!when) t.restart(); else t.stop()
  Timer { id: t; interval: h.delay }
}
