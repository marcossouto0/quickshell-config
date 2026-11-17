# Quickshell do Antonio

Configuração do [Quickshell](https://quickshell.outfoxxed.me/) (QML) para Hyprland 0.57 com config em Lua e o
plugin split-monitor-workspaces (5 workspaces por monitor). Começou como um fork de
`doannc2212/quickshell-config`; o README original está em `README.upstream.md`.

O Quickshell **recarrega sozinho ao salvar qualquer `.qml`**. Não precisa reiniciar nada.

## Arquitetura

```
shell.qml                 ponto de entrada: cria cada módulo e passa o tema (ts.theme)
├── theme-switcher/       tema atual (cores) + painel de escolha de tema
├── bar/                  barra, popups, menu ⚙ e serviços que a barra usa
├── osd/                  OSD de volume/brilho e OSD de layout de teclado
├── overview/             visão geral dos workspaces (Alt+Tab)
├── controlcenter/        central de controle (painel da direita, SUPER+N)
├── dock/                 dock de apps embaixo da tela (fácil de remover, ver "Dock")
├── notifications/        servidor de notificações, popups e histórico
├── app-launcher/         lançador de apps
├── wallpaper/            seletor de papel de parede
├── monitor-manager/      arrumar monitores (frontend do hyprctl)
└── idle-inhibitor/       modo cafeína
```

Cada pasta é um módulo independente. Arquivos que começam com `pragma Singleton` são **serviços**: existe
uma instância só e qualquer arquivo da mesma pasta usa pelo nome (ex.: `SystemInfo.cpuUsage`). Outras
pastas usam com `import "../bar"`.

Onde ficam as coisas que você costuma querer mudar:

| Quero mudar…                                   | Onde                                                  |
|------------------------------------------------|-------------------------------------------------------|
| cores                                          | `theme-switcher/themes.json` (ou escolha outro tema)  |
| fontes, intervalos de atualização, comandos    | `bar/Config.qml`                                      |
| módulos visíveis, altura, opacidade, gaps da barra flutuante (`floatEdgeGap`, `floatSideGap`), relógio, Pomodoro | menu ⚙ da barra → salvo em `bar-settings.json`|
| valores padrão do menu ⚙                       | `bar/BarSettings.qml` (`defaults` e `JsonAdapter`)    |

## Mapa de arquivos

| Arquivo | O que faz |
|---|---|
| `shell.qml` | Ponto de entrada; liga/desliga módulos inteiros |
| `bar/Bar.qml` | A barra (uma por monitor) e todos os popups dela |
| `bar/Pill.qml`, `QuickButton.qml`, `BarButton.qml`, `InfoRow.qml`, `HistoryGraph.qml` | Peças visuais reutilizáveis |
| `bar/BarPopup.qml` | Cartão de popup preso a uma pílula |
| `bar/SettingsPanel.qml` + `SToggle/SSlider/SSegment/SStepper.qml` | Menu ⚙ "Personalizar barra" |
| `bar/BarSettings.qml` | Preferências do menu ⚙ (salvas em JSON, aplicadas ao vivo) |
| `bar/Config.qml` | Fontes, intervalos, comandos e pasta de estado |
| `bar/SystemInfo.qml` | CPU, RAM, temperatura, GPU, rede, disco, atualizações |
| `wslayout/WsLayout.qml`, `wslayout/WsLayoutOSD.qml` | Layout das janelas por workspace (dwindle/master/scrolling/monocle): estado, indicador e OSD |
| `battery/Battery.qml`, `battery/BatteryWarn.qml` | Bateria via UPower (pílula na barra) e aviso de bateria baixa |
| `dock/Dock.qml`, `dock/DockState.qml` | Dock de apps (fixados em `dock.json`, auto-ocultar) |
| `bar/NetSpeed.qml` | Velocidade da rede (↓/↑), gráfico de 60 s e totais (`/proc/net/dev`) |
| `bar/Weather.qml`, `WeatherPanel.qml` | Clima (Open-Meteo) e o popup dele |
| `bar/Time.qml` | Hora/data em português |
| `bar/Pomodoro.qml`, `GameMode.qml`, `KeyboardLayout.qml` | Serviços do Pomodoro, modo jogo e layout de teclado |
| `osd/OSD.qml`, `osd/LayoutOSD.qml` | OSD de volume/brilho e de layout de teclado |
| `overview/Overview.qml`, `OverviewScreen.qml`, `WsTile.qml` | Visão geral (estado/IPC, a tela da visão geral e um workspace desenhado) |
| `controlcenter/ControlCenter.qml`, `CCTile.qml`, `Wifi.qml`, `bar/CCState.qml` | Central de controle (painel, botão grande, Wi-Fi via nmcli, estado aberta/fechada) |
| `notifications/NotificationService.qml` | Servidor de notificações, histórico (agrupado em `groups`), Não perturbe, `relTime` |
| `notifications/NotificationData.qml` | Uma notificação ativa: ações, tempo restante (pausa com o mouse), `activate()` |
| `notifications/NotificationPopup.qml`, `NotificationCard.qml` | Cartões na tela (posição, monitores, limite "+N") e o desenho de um cartão |
| `notifications/NotificationHistory.qml` | Histórico agrupado por app (usado no sino da barra e na central) |
| `theme-switcher/Theme.qml` | Tema atual; aplica cores no Hyprland, kitty e GTK |

Todo `.qml` começa com um comentário `[cabeçalho]` dizendo o que faz, do que depende e onde é usado.

## Como fazer

**Mudar uma cor.** As cores vêm do tema. Escolha outro no menu ⚙ → Tema, ou edite o tema em
`theme-switcher/themes.json` (chaves `bgBase`, `bgSurface`, `textPrimary`, `accentPrimary`, `accentGreen`…).
Nos QML, use sempre `root.theme.<chave>` em vez de cor fixa, pra continuar funcionando com qualquer tema.

**Adicionar uma pílula na barra.** Em `bar/Bar.qml`, dentro de `rightSection` (ou `leftSection`), copie
uma pílula simples, por exemplo a de temperatura:

```qml
Pill {
  theme: root.theme
  visible: BarSettings.showMinhaCoisa      // opcional: toggle no menu ⚙
  onClicked: barWin.togglePopup("minhacoisa")
  Text { anchors.verticalCenter: parent.verticalCenter; text: "󰔏"; color: root.theme.accentRed
         font.pixelSize: BarSettings.px(14); font.family: Config.iconFont }
  Text { anchors.verticalCenter: parent.verticalCenter; text: "valor"; color: root.theme.textPrimary
         font.pixelSize: BarSettings.px(11); font.family: root.font }
}
```

Para o toggle no menu: em `bar/BarSettings.qml` adicione `property bool showMinhaCoisa: true` no
`JsonAdapter`, `property alias showMinhaCoisa: adapter.showMinhaCoisa` e `showMinhaCoisa: true` em
`defaults`; em `bar/SettingsPanel.qml` adicione uma linha na lista da aba Módulos.

**Adicionar um popup.** Em `bar/Bar.qml`, dentro de `popupRoot`, crie:

```qml
BarPopup {
  id: minhaCoisaPopup
  theme: root.theme
  anchorItem: minhaPill            // a pílula que abre
  barWindow: barWin
  popupWidth: 280
  open: barWin.openPopup === "minhacoisa"
  onCloseRequested: barWin.openPopup = ""
  Text { text: "conteúdo"; color: root.theme.textPrimary }
}
```

e acrescente `|| minhaCoisaPopup.visible` no `visible:` do `PanelWindow { id: popupLayer }`
(senão a camada fecha antes da animação). Ele já abre por IPC: `quickshell ipc call bar popup minhacoisa`.

**Mudar um intervalo de atualização.** `bar/Config.qml` (em milissegundos). Ex.: `cpuInterval: 2000`.

**Adicionar um comando IPC.** Dentro de qualquer arquivo, um `IpcHandler`:

```qml
IpcHandler {
  target: "meumodulo"
  function fazAlgo(): void { /* ... */ }    // o ": void" e os tipos dos argumentos são obrigatórios
}
```

Chame com `quickshell ipc call meumodulo fazAlgo`. Pra usar num atalho, em `~/.config/hypr/config/binds.lua`:
`hl.bind(mainMod .. " + X", hl.dsp.exec_cmd("quickshell ipc call meumodulo fazAlgo"))`.

**Rodar um comando do Hyprland.** O Hyprland usa config em Lua, então o `hyprctl dispatch` espera Lua:
`Quickshell.execDetached(["hyprctl", "dispatch", 'hl.dsp.focus({ workspace = "3" })'])`.
O formato antigo (`hyprctl dispatch workspace 3`) não funciona. Opções em tempo real: `hyprctl eval 'hl.config({...})'`.

## Dock
Barra de apps embaixo da tela, toda na pasta `dock/` (`Dock.qml` = janela/visual, `DockState.qml` = dados e ações).
- Fixados ficam em `~/.local/state/quickshell/dock.json` (lista `pins` com ids de `.desktop`, ex.: `org.kde.dolphin`).
  Na primeira vez fixa Zen, kitty, Dolphin, Spotify e Obsidian (os que estiverem instalados).
  Depois do separador aparecem os apps abertos que não estão fixados.
- Esquerdo: abre / foca / alterna entre as janelas do app. Meio: nova janela. Direito: menu (fixar/soltar,
  nova janela, fechar janelas). Pontinhos = nº de janelas (até 3); destaque = app focado.
- ⚙ → Módulos → Dock: liga/desliga e "nos dois monitores" (desligado = só no monitor principal: o mais à esquerda, ou o que estiver em `dockMonitor` no `bar/Config.qml`).
  ⚙ → Aparência → Dock: modo de ocultar e tamanho dos ícones.
  - **Sempre visível:** reserva espaço embaixo (as janelas não ficam por cima).
  - **Janela encosta:** some quando uma janela do workspace atual encosta nela.
  - **Sempre escondida:** só aparece com o mouse na borda de baixo ou pelo IPC.
- IPC: `quickshell ipc call dock toggle | open | close` (mostra/esconde na hora).
- **Desligar:** ⚙ → Módulos → Dock.
- **Remover de vez:** `git revert <hash do commit da dock>` (ou apague a pasta `dock/` e as duas linhas marcadas
  "Dock" no `shell.qml`; as opções `dock*` em `bar/BarSettings.qml`/`SettingsPanel.qml` podem ficar).
  O arquivo `~/.local/state/quickshell/dock.json` pode ser apagado depois.

## Layout das janelas (SUPER+TAB)
Tudo na pasta `wslayout/` (`WsLayout.qml` = estado e ações, `WsLayoutOSD.qml` = popup rápido), no mesmo
estilo do layout de teclado (BR/US).
- No Hyprland 0.57 o layout é **por workspace** (workspace rule). Padrão: `general.layout = "dwindle"`.
  Layouts: **Espiral** (dwindle), **Mestre** (master), **Rolagem** (scrolling), **Tela única** (monocle).
- Trocar: **SUPER+TAB** (próximo) / **SUPER+SHIFT+TAB** (anterior) no `hypr/config/binds.lua` (ordem:
  scrolling → dwindle → master → monocle, a mesma de `order` no `WsLayout.qml`).
- Indicador na barra (grupo de ícones, ao lado do BR/US), mostra o layout do workspace **daquele monitor**:
  esquerdo = próximo, meio = anterior, direito = menu pra escolher (com descrição de cada um).
- OSD: aparece ao trocar o layout. Opcional: também ao ir pra um workspace com layout diferente
  (desligado por padrão, pra não aparecer toda hora).
- ⚙ → Módulos → Layout das janelas: indicador, nome curto (ESP/MES/ROL/UMA), popup ao trocar, popup ao mudar de workspace.
- Como o Quickshell fica sabendo: os binds mandam `hl.dsp.event("wslayout>>nome")` (evento `custom` no socket)
  e o `WsLayout.qml` relê `hyprctl workspaces -j` nos eventos de workspace/monitor. Trocar por
  `hyprctl eval` à mão sem esse evento só atualiza a barra na próxima troca de workspace/janela.
- `hyprctl reload` volta todos os workspaces pro padrão (é assim que o Hyprland trata as regras criadas na hora).
- **Remover de vez:** `git revert <hash do commit>` (ou apague a pasta `wslayout/`, as duas linhas "wslayout"
  do `shell.qml`, o `import "../wslayout"`, o `wsLayoutBtn` e o `wsLayoutPopup` no `bar/Bar.qml`).

## Bateria (notebook)
Tudo na pasta `battery/` (`Battery.qml` = dados do UPower, `BatteryWarn.qml` = aviso).
- A pílula fica ao lado da temperatura e **só aparece se o PC tiver bateria** (no desktop some sozinha).
  Mostra ícone (raio quando carregando), `%` e o tempo restante/até encher quando o UPower souber.
  Cor: verde carregando, normal acima de 20%, laranja ≤ 20%, vermelho ≤ 10%.
- Aviso por notificação: uma vez ao chegar em 20% e outra (crítica) em 10%, só fora da tomada.
  Limites: `lowAt` / `criticalAt` em `battery/Battery.qml`.
- ⚙ → Módulos → Bateria (notebook): "Bateria" (pílula) e "Aviso de bateria baixa".
- Precisa do serviço `upower` (já instalado: `pacman -S upower`).
- **Remover de vez:** `git revert <hash do commit da bateria>` (ou apague a pasta `battery/`, as duas linhas
  marcadas "Bateria" no `shell.qml`, o `import "../battery"` e a pílula `batteryPill` no `bar/Bar.qml`).

## Pílula de rede
- O que a pílula mostra é configurável em ⚙ → Módulos → "Pílula de rede" (`BarSettings.netShow*`):
  ícone, nome da conexão (SSID ou interface), IP, ↓ download, ↑ upload e unidades completas
  ("1.2 MB/s") ou curtas ("1.2M"). Padrão: ícone + ↓/↑. Salvo em `bar-settings.json`; "Restaurar padrão" volta.
- Só o ícone ligado: a pílula some e o ícone vai pro grupo de botões rápidos (`netBtn` em `bar/Bar.qml`),
  com o mesmo clique (abre o popup de rede).
- Ícone conforme o estado (`SystemInfo.networkIcon`, também na central): 󰖪 sem rede, 󰤟 󰤢 󰤥 󰤨 Wi-Fi pela
  força do sinal, 󰈀 cabo. Atualiza pelo `nmcli monitor`; o sinal do Wi-Fi é relido a cada
  `wifiSignalInterval` (10 s) só quando está no Wi-Fi.
- Velocidade: `bar/NetSpeed.qml` lê `/proc/net/route` e `/proc/net/dev` (sem processos) a cada
  `netSpeedInterval` (1 s, `bar/Config.qml`). Só roda com ↓ ou ↑ ligados, ou com o popup aberto.
- O popup de rede tem "Uso da rede": interface, velocidade, gráfico dos últimos 60 s
  (verde = download, azul = upload) e total desde o boot.

## Seletor de papel de parede (SUPER+SHIFT+P)
Tudo na pasta `wallpicker/` (`WallPicker.qml` = janela, `WallState.qml` = lista/aplicar, `apply.sh` = troca e salva).
- Abre com **SUPER+SHIFT+P** ou `quickshell ipc call wallpicker toggle | open | close`.
- Miniaturas da pasta `~/Imagens/Wallpapers` (troque no campo do topo e aperte Enter; lê até 1 subpasta).
- Digite pra buscar pelo nome; setas + Enter ou clique aplicam; Esc ou clique fora fecham.
- Monitor: um botão por tela, com o nome lido do Hyprland (aqui **LG** e **TRO**), ou **Ambos**. Com uma tela só, a escolha some. O ● verde marca o que está em uso.
- "Tema segue o papel de parede" (no seletor ou ⚙ → Módulos) chama `quickshell ipc call theme wallpaper <img>` (matugen).
- Troca pelo **hyprpaper** (sem animação). Se `awww` ou `swww` estiver instalado e rodando, usa ele com transição suave.
- Salva em `~/.config/hypr/hyprpaper.local.conf` (um bloco por monitor, arquivo local fora do git),
  então volta igual depois de reiniciar. O `hyprpaper.conf` versionado nos dotfiles é o padrão genérico
  (todos os monitores) e não é tocado; o `startup.lua` usa o `.local.conf` se ele existir.
- Desligar: ⚙ → Módulos → Papel de parede. **Remover:** `git revert <hash>` (ou apague `wallpicker/` e as 2 linhas
  marcadas no `shell.qml`) e tire o bind SUPER+SHIFT+P do `binds.lua`.

## Pílula de música (barra)
- Clique esquerdo = play/pause; botão direito = abre o mini player; meio = próxima faixa; roda = volume do player.
- Código: `mediaPill` em `bar/Bar.qml` (`onClicked`). O botão direito na pílula não abre as configurações,
  só o botão direito num espaço vazio da barra faz isso.

## Área de transferência (SUPER+C)
Tudo na pasta `clipboard/` (`ClipboardPanel.qml` = janela, `ClipState.qml` = dados/ações, `paste.sh` = colar).
- Abre com **SUPER+C** ou `quickshell ipc call clipboard toggle | open | close` (o bind antigo da TUI do clipse ficou comentado no `binds.lua`).
- Usa o histórico do **clipse**, que já roda no login (`clipse -listen` no `startup.lua` liga os `wl-paste --watch` de texto e imagem).
  Não precisa do cliphist.
- Texto e imagens (miniatura); digite pra buscar; ↑/↓ escolhem.
- **Enter** (ou clique) copia e cola no app focado. Terminais recebem Ctrl+Shift+V, o resto Ctrl+V; isso vai pelo próprio Hyprland
  (`hl.dsp.send_shortcut`), sem wtype. **Shift+Enter** só copia. Dá pra desligar o colar em ⚙ → Módulos.
- **Ctrl+P** ou 󰤱 fixa (fica no topo, em `~/.local/state/quickshell/clipboard-pins.json`; imagens são copiadas pra `clipboard-pins/`).
- **Del** ou 󰆴 apaga um item; "Limpar tudo" (clique 2×) roda `clipse -clear` e os fixados ficam.
- Desligar: ⚙ → Módulos → Área de transferência. **Remover:** `git revert <hash>` (ou apague `clipboard/` e as 2 linhas marcadas
  no `shell.qml`) e no `binds.lua` volte a linha antiga do SUPER+C.

## Visão geral (Alt+Tab)

- `overview/Overview.qml` guarda o estado (aberta, seleção, arraste) e faz as chamadas ao Hyprland;
  `overview/OverviewScreen.qml` desenha a tela e calcula onde a janela arrastada vai cair (`hitTest`);
  `overview/WsTile.qml` é um workspace (grande ou pequeno) com as miniaturas e a caixa verde.
- Abre **só no monitor focado**: em cima, os 5 workspaces dele (grandes); embaixo, uma faixa pequena
  com os 5 do outro monitor (ex.: "TRO 6–10"). **M** troca quem fica grande/pequeno.
  Arrastar pro outro monitor = soltar na faixa — tudo numa superfície só (antes cada monitor era
  uma camada separada e o Wayland cortava o arraste ao cruzar a tela).
- **Shift+1..0** manda a janela selecionada pro workspace 1..10 (0 = 10; usa o scancode, então
  funciona em ABNT2 e US). **1–5** vai pro workspace do monitor grande.
- Teclado: o Alt+Tab do `binds.lua` entra no submap `overview` do Hyprland (Alt+Tab, Alt+Shift+Tab,
  Esc e Enter funcionam lá mesmo sem o Quickshell). Soltar o Alt é detectado pelo QML
  (`Keys.onReleased`), porque o Hyprland não dispara bind de soltar tecla depois de um combo.
  Ao fechar, o Quickshell faz `hl.dsp.submap("reset")`. Se ficar preso: `hyprctl dispatch 'hl.dsp.submap("reset")'`.
- Arrastar: centro de outra janela = trocar de lugar (`hl.dsp.window.swap`);
  bordas = colocar daquele lado (foca o alvo, `hl.dsp.layout("preselect l|r|u|d")` e move a janela —
  se for do mesmo workspace, ela passa um instante pelo `special:qsoverview`); área vazia = só mover;
  janela flutuante = vai pro ponto solto (`move({ x, y, relative = false })`, coordenadas globais).

## Overlay pra jogos (SUPER+G)
Tudo na pasta `gameoverlay/` (`GameOverlay.qml`).
- Caixinha transparente no canto do monitor focado: **CPU** (uso + temp), **GPU** (uso + temp), **RAM** e hora.
- Não pega clique nem teclado (o mouse passa direto pro jogo).
- **SUPER+G** ou `quickshell ipc call gameoverlay toggle | open | close`.
- "Mostrar com o modo jogo" (⚙ → Módulos, ligado por padrão): aparece/some junto com o modo jogo. O canto (↖ ↗ ↙ ↘) também fica lá.
- Leve: usa os números que o `bar/SystemInfo` já lê pra barra. Só a temperatura da GPU e o relógio são lidos a mais, e só com o overlay na tela.
- **FPS** não aparece aqui: o Quickshell não tem como saber o FPS de outro programa. Pra FPS dentro do jogo use o MangoHud
  (`sudo pacman -S mangohud lib32-mangohud`; na Steam: opções de inicialização `mangohud %command%`).
- Desligar: ⚙ → Módulos → Overlay pra jogos. **Remover:** `git revert <hash>` (ou apague `gameoverlay/` e as 2 linhas marcadas
  no `shell.qml`) e tire o bind SUPER+G do `binds.lua`.

## Central de controle (SUPER+N)

- Abre pelo botão  da barra, por **SUPER+N** (`binds.lua`) ou `quickshell ipc call controlcenter toggle`.
  O estado (aberta e em qual monitor) fica em `bar/CCState.qml`, pra barra e o painel conversarem.
- Botões grandes: Wi-Fi (sem placa Wi-Fi vira "Rede" e só mostra a cabeada), Bluetooth (`Quickshell.Bluetooth`,
  precisa do bluetoothd), modo jogo (`GameMode`), Não perturbe (`NotificationService`), microfone (Pipewire) e
  **Captura** (mesmo comando do SUPER+SHIFT+S, `Config.screenshotCommand`). Bloquear fica nos botões de energia.
- **Trocar a função do botão "Captura":** em `controlcenter/ControlCenter.qml`, no último `CCTile` da grade, mude
  `icon`/`label`/`sub` e o `onClicked` (`root.run(<comando>)` fecha a central e roda o comando; ponha o comando
  em `bar/Config.qml`). Pra um liga/desliga, use `checked:` como nos outros botões.
- Embaixo: volume/microfone, mini player (MPRIS), redes Wi-Fi (`controlcenter/Wifi.qml`: `nmcli`, só consulta com
  o painel aberto; rede nova com senha abre um campo), dispositivos Bluetooth, tema e energia.
- Comandos de energia ficam em `bar/Config.qml` (`lockCommand`, `logoutCommand`, `rebootCommand`, `poweroffCommand`).
  Reiniciar e desligar pedem confirmação.
- Menu ⚙ → Módulos: "Ícone da central na barra" só tira o botão da barra (SUPER+N e o IPC continuam
  abrindo a central). "Ocultar o que está na central" tira da barra volume, rede, microfone e modo jogo
  (`BarSettings.ccHides`), independente do ícone.

## Lançador de apps (SUPER+ESPAÇO)
Substitui o rofi do preset. Tudo na pasta `launcher/` (`Launcher.qml` = janela/busca, `scan.sh` = lista os `.desktop`).
- **SUPER+ESPAÇO** ou `quickshell ipc call launcher toggle | open | close`. Também dá pra abrir já com um texto:
  `quickshell ipc call launcher search "=2*3"`.
- Lê **todas** as pastas: `~/.local/share/applications`, as do `XDG_DATA_DIRS` (`/usr/share`, `/usr/local/share`), as do flatpak
  (`/var/lib/flatpak/exports/share` e `~/.local/share/flatpak/exports/share`) e a do snap, mesmo se não estiverem no ambiente.
- Respeita NoDisplay, Hidden, TryExec, OnlyShowIn e NotShowIn (como o rofi). Pra ver também os apps "só do KDE"
  (Info Center, Editor de menu, Seletor de emoji, Central de boas-vindas, Configurações do sistema [versão Plasma]):
  ⚙ → Módulos → "Mostrar apps só do KDE/GNOME".
- Busca aproximada no nome, nome genérico, palavras-chave (pt_BR também) e comando; sem acento conta igual.
  Os mais abertos sobem (`~/.local/state/quickshell/launcher-usage.json`).
- ↑/↓ (ou Ctrl+J/K, Ctrl+N), PgUp/PgDn, Enter abre, Esc fecha, clique abre.
- **Fixar apps:** botão direito no app ou **Ctrl+P** no selecionado (de novo pra soltar). Com a busca vazia eles ficam em
  "Fixados" no topo (com 󰐃), na ordem que você escolher com **Ctrl+Shift+↑/↓**; na busca, os fixados sobem na lista.
  Salvo em `~/.local/state/quickshell/launcher-pins.json`. (Ctrl+P agora fixa; pra subir/descer use as setas ou Ctrl+K/J/N.)
- **`=`** calculadora (`=2^10/4+sqrt(16)`, aceita vírgula; Enter copia o resultado).
- **`>`** roda um comando (Ctrl+Enter roda no kitty e espera um Enter).
- **`:`** lista as janelas abertas e pula pra ela (dá pra desligar em ⚙ → Módulos).
- Apps com `Terminal=true` abrem no kitty.
- O lançador antigo (`app-launcher/`) ficou comentado no `shell.qml` (os dois usam o IPC `launcher`).
- Desligar: ⚙ → Módulos → Lançador de apps. **Remover:** `git revert <hash>` (volta o `app-launcher/`) e no `binds.lua`
  volte a linha antiga do SUPER+SPACE (rofi).

## Notificações

- Cartão: ícone e nome do app, tempo relativo, título, texto com markup (`<b>`, `<i>`, links; "mostrar mais"
  quando é longo), imagem do app, botões de ação, X e barrinha de tempo (pausa com o mouse em cima).
  Clique = ação padrão do app (ou fecha); botão direito = fecha. Crítica: borda vermelha e fica até fechar
  (aparece até no Não perturbe).
- Menu ⚙ → **Notificações**: posição (↖ ↑ ↗ ↙ ↘), todos os monitores ou só o focado, tempo na tela (quando o app
  não define), máximo na tela (o resto vira "+N"), som (`pw-play`, arquivos em `bar/Config.qml`), Não perturbe
  e um botão de teste. Tudo em `bar-settings.json` (`notif*`).
- Histórico (sino da barra e central de controle): agrupado por app, clique no nome abre/fecha o grupo,
  X por notificação e por grupo, "Limpar tudo". Fica só na memória (some ao recarregar o Quickshell).
- Testar: `notify-send -a Teste -A ok=Legal -A default=Abrir "Título" "Texto <b>negrito</b>"`,
  `notify-send -u critical "Crítica" "fica até fechar"`, `notify-send --hint=string:image-path:/caminho.png "Com imagem" "..."`.

## Comandos IPC

Liste todos com `quickshell ipc show`.

| Comando | O que faz |
|---|---|
| `quickshell ipc call bar toggle` | Mostra/esconde a barra |
| `quickshell ipc call bar popup <nome>` | Abre um popup no monitor focado: calendar, volume, network, updates, weather, cpu, ram, gpu, notifications, media, pomodoro, settings |
| `quickshell ipc call bar settings` | Abre o menu ⚙ |
| `quickshell ipc call overview toggle \| open \| close` | Visão geral |
| `quickshell ipc call controlcenter toggle \| open \| close` | Central de controle |
| `quickshell ipc call overview altTab \| altTabPrev \| commit` | Usados pelo Alt+Tab |
| `quickshell ipc call overview drop <endereço> <ws> <zona> <alvo>` | Arruma uma janela como no arraste (zona: ws, swap, left, right, top, bottom) |
| `quickshell ipc call pomodoro toggle \| reset \| skip` | Pomodoro |
| `quickshell ipc call gamemode toggle \| on \| off` | Modo jogo |
| `quickshell ipc call notifications dismiss_all \| dnd_toggle \| history` | Notificações (history abre o histórico do sino) |
| `quickshell ipc call theme toggle \| wallpaper <imagem>` | Tema |
| `quickshell ipc call launcher toggle` | Lançador |
| `quickshell ipc call wallpaper toggle` | Papel de parede |
| `quickshell ipc call monitors toggle \| refresh` | Monitores |
| `quickshell ipc call idle toggle \| enable \| disable` | Cafeína |

## Arquivos de estado

Em `~/.local/state/quickshell/` (pode apagar qualquer um; volta ao padrão):

| Arquivo | Conteúdo |
|---|---|
| `bar-settings.json` | Tudo do menu ⚙ (dá pra editar à mão; aplica ao salvar) |
| `weather.json` | Último clima (mostra na hora após recarregar) e localização |
| `pomodoro.json` | Sessões de foco do dia |
| `gamemode.json` | Valores do Hyprland salvos antes de ligar o modo jogo |

Em `~/.config/quickshell/`: `theme.conf` (tema escolhido) e `wallpaper.conf`.

## Memória (RAM)
- Popups, central, lançador, área de transferência, papel de parede, overlay, OSDs, notificações, visão geral,
  temas e monitores ficam dentro de `LazyLoader` + `bar/LazyHold.qml`: a janela só é criada ao abrir e é destruída
  alguns segundos depois de fechar (3–10 s, pra animação e pra reabrir rápido). Janela escondida guardava todos os
  itens, textos e imagens dela na memória.
- Sempre na tela (custo fixo): as 2 barras, a dock e o quadradinho do modo cafeína (cada janela ≈ 10–35 MB com o
  contexto de GPU dela). Desligar a dock em ⚙ → Módulos economiza ≈ 35 MB.
- Como medir: `grep -E "^(Rss|Pss|Anonymous)" /proc/$(pgrep -nx quickshell)/smaps_rollup`. O RSS do monitor de sistema
  inclui bibliotecas e fontes compartilhadas (Qt, Mesa/LLVM, KDE, a fonte Maple Mono CN de 20 MB), que não são só do
  Quickshell; o número que importa é `Anonymous`/`Pss`.
- Opcionais (não ligados): `//@ pragma Env mesa_glthread=false` no topo do `shell.qml` (≈ −25 MB, sem diferença visível
  numa barra); `QSG_RENDER_LOOP=basic` no lugar de `threaded` (≈ −70 MB de RSS, mas animações podem engasgar quando
  algo pesa na thread principal).

## Recarregar e depurar

- Salvou um `.qml` → recarrega sozinho. Se algo quebrar, a barra some e o erro aparece no log.
- Ver o log: `quickshell log --pid (pgrep -x quickshell)` (fish) ou `quickshell log --pid $(pgrep -x quickshell)` (bash/zsh).
- Reiniciar de vez: `killall quickshell; quickshell & disown`.
- Erros do Hyprland: `hyprctl configerrors`.

## Voltar atrás (git)

Cada mudança é um commit separado.

```fish
cd ~/.config/quickshell
git log --oneline          # ver o histórico
git diff                   # ver o que você mudou e ainda não salvou no git
git checkout -- arquivo.qml   # descartar suas mudanças num arquivo
git revert <hash>          # desfazer um commit específico (cria um commit novo)
```

Antes de mexer em algo grande: `git add -A; git commit -m "antes de mexer"`.
