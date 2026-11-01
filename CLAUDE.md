# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## O que é

Configuração [Quickshell](https://quickshell.org) (QML) para o compositor Wayland **Niri**
(tiling rolável) no Debian Sid. Não é uma "barra" tradicional: é uma **bola** ancorada no centro
inferior de cada monitor com uma **escadaria de cristais** fincados no chão dos dois lados
(sistema, gravação, áudio…) — hover/clique na bola faz todos "emergirem do chão"; hover num
cristal ergue só ele —, mostra os workspaces como pontos dentro da bola e tem um visualizador
de áudio **CAVA** ao fundo. Toda a configuração é hot-reloaded pelo Quickshell ao salvar.
Esse é o modo **Devil**; há também o modo **Draco** (`Mod+Ctrl+Return` alterna), em que bola,
cristais e cápsulas somem e entra a **Draco Bar** no topo — por padrão uma **DracoIsland** (cápsula pequena
no topo-centro, com só o relógio, que expande no lugar ao ser clicada) ou uma **barra** fixa
(~80% da largura, translúcida e com sombra; estilo Noctalia) — ver "Modos Devil × Draco" abaixo.

Não há build, lint ou testes — é QML interpretado. Os comentários do código são em **português**;
mantenha esse padrão.

## Rodar / desenvolver

```sh
qs                 # inicia o Quickshell carregando ./shell.qml (config padrão do usuário)
pkill quickshell; qs   # reinicia
```

- **Hot reload:** salvar qualquer `.qml` recarrega automaticamente. Um erro de QML aborta o
  carregamento inteiro (a tela some); cheque a saída do terminal. ⚠️ Copiar MUITOS arquivos de
  uma vez (rsync/cp de uma pasta inteira) pode derrubar o qs num segfault do watcher
  (`QFileSystemWatcher::files`, visto no 0.3.0) — ele reinicia sozinho, mas prefira sincronizar
  arquivo a arquivo ou testar antes numa cópia com `qs -p` (ver smoke-test abaixo).
- **Glifos Nerd Font em strings:** os ícones do `Config.qml` (`iconOutput`, `iconConfig`, `iconRecord`…)
  são caracteres da Área de Uso Privado (ex.: U+F028, U+F013). Editores/ferramentas (cat -v, alguns
  diffs) os mostram como vazios `""` — eles ESTÃO lá. Ao reescrever o `Config.qml`, NÃO apague o
  conteúdo das aspas (já aconteceu de perder todos e os ícones "sumirem"). Para conferir os
  codepoints reais: `python3 -c "..."` lendo o arquivo, ou recupere do git (`git show <commit>:Config.qml`).
- **Logs (`console.log`) só aparecem se o `qs` for iniciado por um terminal.** Em uso normal ele
  é lançado pelo niri (`spawn-at-startup "qs"` no `~/.config/niri/config.kdl`), sem terminal
  visível. Para ver os logs do qs em execução: `qs log` (lê o `.qslog` da instância ativa).
- **Inicie o `qs` de dentro da sessão do niri.** Ele precisa herdar `WAYLAND_DISPLAY` e
  `NIRI_SOCKET` do ambiente do compositor; um terminal "pelado" fora da sessão quebra
  o `niri msg`.
- **Smoke-test sem mexer na instância ativa:** `qs -p ~/.config/quickshell/shell.qml` carrega uma
  2ª instância (janelas duplicadas por alguns segundos). Erros de tipo/import aparecem no log
  imediatamente. O aviso `Could not register notification server … already registered` é ESPERADO
  (a instância ativa já segura o `org.freedesktop.Notifications`), não é erro de reorganização.

## ⚠️ Peculiaridades Niri + Quickshell (leia antes de mexer em IPC/processos)

### IPC com o niri: `niri msg`
- `niri msg --json event-stream` — stream JSON (um evento por linha, chave única = tipo do
  evento: `WorkspacesChanged`, `WorkspaceActivated`, `WorkspaceUrgencyChanged`, `WindowsChanged`,
  `WindowOpenedOrChanged`, `WindowClosed`…). Base do [NiriService.qml](services/NiriService.qml),
  que deriva `monitors` (por output, com os workspaces como "tags" 1-based via `idx`).
- `niri msg --json workspaces|windows|outputs` — one-shot. Janelas têm `app_id`/`title`/`id`
  (usado pelo foco a partir da bandeja: `focus-window --id <id>`) e `layout` (`tile_size`,
  `pos_in_scrolling_layout`). ⚠️ `layout.tile_pos_in_workspace_view` (posição em tela) vem
  **null para janelas em tile** — o niri (26.04, ver src/layout/tile.rs) só preenche para
  FLUTUANTES. Logo não dá para saber o X em tela de um tile (o offset de scroll do view não é
  exposto); o modo adaptativo do cava contorna somando larguras de colunas (tela cheia ou não).
  O evento `WindowLayoutsChanged` (rajadas durante resize) atualiza esses layouts em tempo real.
- `niri msg action focus-workspace <idx>` — age no monitor FOCADO; para trocar workspace de outro
  monitor, foque-o antes com `niri msg action focus-monitor <nome>` (aceita o nome direto, ex.: `DP-2`).
- `niri msg action spawn-sh -- '<linha de shell>'` — pede ao compositor para **lançar** um
  processo (a linha é interpretada pela shell — sem escaping manual de argv).
- Ações úteis já usadas: `screenshot` (UI nativa de print), `power-off-monitors` /
  `power-on-monitors` (dpms no swayidle), `quit --skip-confirmation` (sair da sessão).
- Workspaces do niri são **dinâmicos por monitor** (sempre há um vazio no fim); o anel tracejado
  da bola reflete isso (o nº de arcos varia).

### Lançar ferramentas Wayland (Skwd-wall/blueman/swayidle/gpu-screen-recorder): use `niri msg action spawn-sh`
Apps gráficos Wayland lançados como filhos do `Process` do Quickshell podem não receber um
ambiente Wayland utilizável. A solução do projeto é fazer o **próprio compositor** lançar o
comando via `niri msg action spawn-sh` (igual a um keybind) — aí o ambiente está correto. O
`niri msg` em si funciona pelo `Process` porque usa o **socket do niri** (`NIRI_SOCKET`), não o
Wayland. Ver [CaptureService.qml](services/CaptureService.qml) (gravação) e
[StartupService.qml](services/StartupService.qml) (daemons da sessão).

### O PATH dos processos do compositor pode ser mínimo
Pode **não** incluir `~/.cargo/bin` nem `~/.local/bin`. Binários instalados ali "somem" e scripts
que dependem deles travam silenciosamente. Por isso o `spawn()` do `CaptureService` e o
[session.sh](services/session.sh) prefixam `export PATH="$HOME/.local/bin:$HOME/bin:$HOME/.cargo/bin:$PATH"`.

### `Process` (Quickshell.Io)
- **One-shot:** use `proc.exec([argv])`. Re-rodar via `proc.running = true` num Process já
  finalizado é frágil — prefira `exec()`.
- **Long-running:** `command:` declarativo + `running: true` (ver NiriService/CavaService).
- `Process.exec` **herda o ambiente** do Quickshell (logo o `niri msg` acha o socket).
  `Quickshell.execDetached` **não** herda — não o use para comandos que dependem de env.
- `Process` precisa de `import Quickshell.Io`; `Timer`/`Canvas` precisam de `import QtQuick`.

## Estrutura de pastas e o import `root:/` (leia antes de mover arquivos)

Os `.qml` ficam organizados **por tipo** (janela / widget / cápsula / popup / menu / campo) e,
dentro dos tipos que têm partes exclusivas de um modo, **por modo** (`devil/` vs `draco/`):

```
shell.qml             ponto de entrada (raiz)
Config.qml            config central, singleton (raiz) — lê overrides do Settings
settings.json         overrides do usuário (gerado/atualizado em runtime pela SettingsWindow)
settings.default.json "padrão de fábrica" lido pelo botão Restaurar padrão
themes/               Theme (seletor) + paletas (CrimsonDevil, DragonBlanc, InfernalRose)
services/             singletons/escopos não-visuais (niri, áudio, captura, mídia, clima,
                      sensores, notificações, PolkitService, PortalService, StartupService,
                      IdleService, LauncherService, Settings, YtmBridgeService,
                      ThemeExport, ModeService (modo devil/draco + IPC)) + session.sh,
                      ytm_bridge.py e ytm_bridge.user.js (ponte do YouTube Music)
cava/                 infra compartilhada do CAVA: CavaService, CavaBars, CavaWindow
                      (rodapé, presente nos DOIS modos) + cava.conf
windows/              janelas COMPARTILHADAS pelos dois modos: NotificationWindow, PolkitWindow,
                      SettingsWindow, LauncherWindow
windows/devil/          janelas só do modo Devil: ShellWindow (bola/cristais + o "controlador"),
                        TopCapsules (cápsulas de mídia/temperatura no topo)
windows/draco/          janelas só do modo Draco: DracoBar (barra do topo)
widgets/devil/        visuais "burros" só do Devil: MenuBall, Crystal, GothicCorners,
                      AudioMenu (sliders), CavaRing (anel radial em volta da bola)
widgets/draco/        visuais "burros" só do Draco: DracoCava (visualizador embutido na barra)
capsules/devil/       Capsule (cápsula retrátil do topo), ClockCapsule (relógio/RAM/CPU)
capsules/draco/       DracoCapsule (widget "chapado" dos chips da DracoBar)
popups/               popups flutuantes COMPARTILHADOS (TopCapsules no Devil, DracoBar no
                      Draco): CalendarPopup, TempPopup, RamPopup, YouTubeMusicPopup
menus/                menus COMPARTILHADOS: TrayMenu, AudioDevices (clique-direito) e
                      LauncherMenu (painel do lançador, janela própria ou embutido na DracoIsland)
fields/               SettingsField (uma linha editável da SettingsWindow)
```

⚠️ **A auto-descoberta do Quickshell por nome só vale para a PASTA RAIZ.** Um arquivo na raiz
(`Config.qml`) é visível por toda parte sem import; um arquivo numa **subpasta NÃO** é — nem
componentes, nem singletons. Para usar um tipo de outra pasta, **importe a pasta** com o esquema
`root:/` (a raiz da config):

- `import "root:/services"` → expõe `NiriService`, `AudioService`, `CaptureService`, `StartupService`, …
- `import "root:/cava"`, `import "root:/themes"`, `import "root:/windows"`, `import "root:/popups"`,
  `import "root:/menus"`, `import "root:/fields"`
- Pastas ANINHADAS também funcionam como import: `import "root:/windows/devil"`,
  `import "root:/widgets/devil"`, `import "root:/widgets/draco"`, `import "root:/capsules/devil"`,
  `import "root:/capsules/draco"` (cada nível é uma pasta separada — importar `root:/widgets` NÃO
  traz `root:/widgets/devil`).
- `import "root:/"` → expõe os tipos da **raiz** (na prática, `Config`).
- Arquivos na **mesma pasta** se enxergam sem import (regra normal do QML).

Sintaxe verificada no Quickshell 0.3.0: tanto componentes quanto `pragma Singleton` resolvem por
`import "root:/<pasta>"`, inclusive em subpastas aninhadas (`root:/windows/devil`). **Sem o import,
um singleton/componente de subpasta dá `ReferenceError: X is not defined` ou `X is not a type`.**
Ao **mover** um arquivo entre pastas, reveja os imports dele E de quem o usa.

## Arquitetura

`qs` carrega **[shell.qml](shell.qml)** (ponto de entrada), que só conecta as peças:
1. **Serviços** (singletons/scopes globais em `services/` e `cava/`):
   [NiriService.qml](services/NiriService.qml) (estado do niri), [AudioService.qml](services/AudioService.qml)
   (Pipewire), [CaptureService.qml](services/CaptureService.qml) (gravação de tela),
   [CavaService.qml](cava/CavaService.qml) (níveis do cava), [MediaService.qml](services/MediaService.qml) (MPRIS;
   player dedicado do YouTube Music no Zen + fallback para a ponte),
   [YtmBridgeService.qml](services/YtmBridgeService.qml) (ponte HTTP local com a aba do YTM:
   sobe o Python, faz polling de `/state` e envia comandos),
   [WeatherService.qml](services/WeatherService.qml) (wttr.in),
   [NotificationService.qml](services/NotificationService.qml) (servidor freedesktop),
   [PolkitService.qml](services/PolkitService.qml) (agente polkit — pedidos de autenticação),
   [StartupService.qml](services/StartupService.qml) (sobe os daemons da sessão),
   [IdleService.qml](services/IdleService.qml) (inibe/reativa lock/idle),
   [LauncherService.qml](services/LauncherService.qml) (lançador: apps/uso/arquivos/processos/calc),
   [Settings.qml](services/Settings.qml) (overrides do usuário, persistidos), [ThemeExport.qml](services/ThemeExport.qml)
   (regenera os temas dos apps externos).
2. **Dados data-driven:** `menuItems` (cristais; flags `audio`/`tray`/`settings`/`launcher`
   marcam cristais especiais). Adicionar/remover itens reorganiza a escadaria automaticamente. (O cristal
   de Sistema (`settings`) tem 3 seções: configurações em cima, gravar/parar tela no meio,
   toggle de lock embaixo.)
3. **Uma instância por monitor** via `Variants { model: Quickshell.screens }`: uma
   [CavaWindow.qml](cava/CavaWindow.qml) (camada **Bottom**, atrás dos apps, click-through;
   a onda some conforme as janelas do workspace ativo — `Config.cavaVisibility`:
   `sempre`/`vazio`/`adaptativo` — lendo `NiriService.winsByOutput`; o CavaService descarta
   frames repetidos do cava p/ não repintar nada no silêncio), uma
   [ShellWindow.qml](windows/devil/ShellWindow.qml) (camada **Top**, a UI interativa) e uma
   [TopCapsules.qml](windows/devil/TopCapsules.qml) (cápsulas de mídia/temperatura no topo). As janelas únicas
   (monitor focado) são a [NotificationWindow.qml](windows/NotificationWindow.qml), a
   [PolkitWindow.qml](windows/PolkitWindow.qml) (diálogo de autenticação, dispara sozinha —
   ver [PolkitService.qml](services/PolkitService.qml)), a
   [SettingsWindow.qml](windows/SettingsWindow.qml) (overlay modal de configurações) e a
   [LauncherWindow.qml](windows/LauncherWindow.qml) (lançador próprio, só fora do modo DracoIsland — na
   DracoIsland o painel é o [LauncherMenu.qml](menus/LauncherMenu.qml) embutido na DracoBar).

### Modos Devil × Draco (`Mod+Ctrl+Return`)
`Config.shellMode` (`"devil"` | `"draco"` | `"dracoIsland"`, persistido no Settings como `shellMode`) e o atalho
`Config.isDraco`. [ModeService.qml](services/ModeService.qml) (singleton, `ModeService.init()` no
`shell.qml`) faz `toggle()/setMode()` via `Settings.set` e expõe o IPC **`mode`**:
`qs ipc call mode toggle|devil|draco|current`. O keybind do niri é
`Mod+Ctrl+Return { spawn "qs" "ipc" "call" "mode" "toggle"; }` (config.kdl). O grupo "Modo do
shell / Barra Draco" da SettingsWindow também troca.
- Cada janela decide sozinha se existe, com TRANSIÇÃO animada (`Connections { target: Config }` em
  `onIsDracoChanged`, `visible` gerido por código + Timers; o valor inicial vem do modo salvo em
  `Component.onCompleted`). Devil→Draco: `ShellWindow.sunk = true` → os cristais afundam no chão de
  fora p/ dentro (`Crystal.sinkOffset`, `PauseAnimation` escalonada por rank × `modeStaggerMs`), a bola
  por último (`ballSinkOffset`; `ballCY` = `ballBaseCY` + offset, cada um com seu Behavior), o anel do
  CAVA faz fade (os espetos passariam do chão), a máscara fica 0x0 (click-through) e a janela esconde ao
  fim (`Config.modeSinkTotal(n)`); só então a [DracoBar.qml](windows/draco/DracoBar.qml) (uma por monitor,
  no mesmo `Variants` do `shell.qml`) aparece deslizando da borda superior (`shown` → `panel.y`,
  `dracoSlideMs`; a surface dela começa em y=0 SEM margem no topo justamente p/ o deslize sair da
  borda — a folga `dracoMarginTop` é desenhada dentro). Draco→Devil: a barra sobe (a zona exclusiva cai
  junto), depois bola e cristais emergem em ordem inversa; `TopCapsules` também só volta depois do
  deslize. O CAVA do rodapé fica nos dois modos. Trocar de modo NÃO recarrega o qs.
  ⚠️ Duas armadilhas vistas ao vivo nessa transição: (1) uma `PauseAnimation` dentro de `Behavior`
  NÃO pode ler a mesma property que dispara o Behavior (`sunk`) — o Behavior disparava antes do
  binding da pausa atualizar e usava o sentido ANTERIOR (ordem invertida); por isso existem os flags
  `sinking` (ShellWindow) e `entering` (DracoBar), setados na linha ANTES de mudar `sunk`/`shown`.
  (2) Animação de ENTRADA numa janela recém `visible = true` roda no vazio até a surface mapear —
  espere `onBackingWindowVisibleChanged` (+40 ms) antes de mudar a property animada, senão a
  bola/barra já aparecem quase no lugar final.
- **DracoBar** = `PanelWindow` de ponta a ponta no topo (surface = folga do topo + barra + faixa da
  sombra). A barra em si é um `Item` centralizado com `dracoWidthFrac` (80%) da largura, cantos de
  baixo `dracoRadius`, fundo translúcido (`dracoBgOpacity`) e SOMBRA difusa desenhada num `Canvas`
  (`dracoShadow*`; a própria forma é recortada com `destination-out` p/ a sombra não escurecer o fundo
  translúcido por baixo). A `mask` cobre só a barra (laterais e faixa da sombra são click-through) e
  acompanha a largura animada da DracoIsland. `exclusionMode: Normal` +
  `exclusiveZone: topInset + barH + dracoGap`; o niri ainda aplica os `gaps` dele entre a barra e as
  janelas (`dracoGap` padrão 0).
- **Dois formatos (`Config.dracoStyle`):** `"dracoIsland"` (padrão) ou `"bar"`, persistido em
  `dracoStyle` e editável em "Formato da Draco Bar" na SettingsWindow. No modo DracoIsland
  (`Config.isDracoIsland`) a DracoBar nasce recolhida (`dracoIslandExpanded = false`) e só o `Text` do
  relógio fica visível. **Direito** abre o menu do lançador embutido (`dracoIslandMenuOpen`, ver
  [LauncherMenu.qml](menus/LauncherMenu.qml)); **esquerdo** abre a barra inteira
  (`dracoIslandExpanded = true`), que revela os três chips e o CAVA por `contentReveal` quando a largura
  animada passa de ~85% da barra final (evita conteúdo transbordando durante a expansão). No menu a
  largura vai de `dracoIslandW`/relógio até `Config.dracoIslandMenuW` (ou
  `dracoIslandMenuNotesW` no editor de notas) e a altura cresce até
  `LauncherMenu.effectiveMaxContentHeight` — **metade** da altura natural com a lista cheia — via
  `State`/`Transition`; a lista e o editor de notas encolhem para caber nesse teto
  (`LauncherMenu.compactHeight`). Os cantos viram pílula recolhida / `dracoRadius` na barra / raio
  do lançador no menu, animados por `dracoIslandAnim`. No formato DracoIsland a barra flutua
  `dracoIslandMarginTop` (8) do topo, inclusive aberta; no formato barra vale `dracoMarginTop`
  (0 = colada; > 0 arredonda também em cima).
  Clicar FORA ou ESC fecha o menu/popup aberto e, sem nada aberto, recolhe a DracoIsland. A surface só
  cresce até a tela toda (`captureOutside`) DEPOIS que a animação termina (`dracoIslandSettled`) p/ não
  compositar uma surface de tela cheia durante a animação; durante o morph do menu ela já fica cheia
  (`dracoIslandMenuMorphing`) p/ a lista não ser cortada. Durante a animação o fundo é um `Rectangle`
  (raios por canto) e o Canvas da sombra fica oculto (`dracoIslandAnimating`): repintar o `shadowBlur` a
  cada frame era o que travava a expansão; a sombra volta no tamanho final. O teclado fica em
  `WlrKeyboardFocus.OnDemand` no modo DracoIsland (o clique que abre entrega o foco) e em `Exclusive` com o
  menu aberto; ao recolher, um pulso em `None` solta o teclado de volta pro app. O conteúdo do menu
  só aparece no fim do morph (`dracoIslandMenuContentReveal`, um Timer), seja crescendo da cápsula, seja
  encolhendo da barra inteira. Trocar de formato ou sair/entrar no draco sempre volta a recolher. O
  resto do conteúdo e dos popups é idêntico nos dois formatos.
  Widgets "chapados" ([DracoCapsule.qml](capsules/draco/DracoCapsule.qml) só ganha
  fundo no hover/popup aberto) dentro de três chips (`dracoCapsuleBg` @ `dracoChipOpacity`,
  `component Chip` inline na DracoBar). Três blocos: esquerda (lançador, relógio →
  CalendarPopup, RAM+CPU → RamPopup, temperatura → TempPopup), centro (título da janela ATIVA deste
  monitor com ícone do app via `DesktopEntries.heuristicLookup`; sem janela, indicadores dos workspaces)
  e direita (saída/mic, gravação, idle, engrenagem e bandeja). Widgets, cápsulas, workspaces, tray e
  CAVA são somente visuais e não capturam cliques; toda seleção passa pelo `LauncherMenu`, usando
  `/calendario`, `/mic`, `/fone`, `/rec`, `/steam`, `/discord`, `/vesktop` e `/OpenRP`. A DracoCapsule
  mantém os sinais clicked/rightClicked/wheel para compatibilidade, mas a interação fica desativada
  por padrão. O fundo da DracoIsland continua aceitando clique direito para abrir o launcher e esquerdo para
  expandir a barra.
- Os popups são REUTILIZADOS: `CalendarPopup/TempPopup/RamPopup` ganharam `floating: true` (cartão solto
  abaixo da barra com `dracoPopupGap`, 4 cantos `dracoRadius`, borda, fundo `dracoBg`) e
  `TrayMenu/AudioDevices` ganharam `below: true` (abrem ABAIXO do ponto em vez de acima). O anchor
  fica alguns px fora da surface da barra (o gap) e o niri posiciona normalmente.
  Com popup aberto ou DracoIsland expandida a DracoBar cresce a surface até a tela inteira
  (`implicitHeight`/`mask`) e fecha todos por um MouseArea de fundo (clique fora) ou pelo item
  focado no ESC — o niri não dispensa sozinho xdg_popup de layer-shell, então o `grabFocus` dos
  PopupWindow não basta. Com popup o teclado fica `Exclusive`; na DracoIsland aberta, `OnDemand`.
- **Popup do YouTube Music (`YouTubeMusicPopup`):** aberto pelo clique na onda do CAVA, controla a aba do
  YTM no **Zen Browser Flatpak**. Há duas camadas:
  1. **Ponte local (preferida):** [YtmBridgeService.qml](services/YtmBridgeService.qml) sobe
     [ytm_bridge.py](services/ytm_bridge.py) em `127.0.0.1:26541` e faz polling de `/state`;
     [ytm_bridge.user.js](services/ytm_bridge.user.js), instalado no **Tampermonkey** do Zen,
     publica o estado da aba e executa os comandos. O Python lê o `zen-sessions.jsonlz4` (mozLz4)
     para saber se já existe uma aba do `music.youtube.com` aberta — inclusive antes de o
     userscript conectar — e é isso que evita abrir uma segunda aba. Os comandos são
     play/pause/toggle/next/previous/seek/volume; se não houver faixa carregada, o userscript
     tenta retomar a fila, clicar no play de um item da home ou ir para a home para iniciar alguma
     música. `MediaService` expõe um player sintético (`ytmBridgePlayer`) com a mesma interface do
     MprisPlayer usada pelo popup; `ytmToggle/ytmPrevious/ytmNext/ytmSeek/ytmSetVolume` roteiam
     para a ponte quando ela está conectada.
  2. **Fallback MPRIS:** sem o userscript, o Zen (Firefox) publica UMA Media Session por navegador
     (`Identity` "Mozilla zen", URL em `xesam:url`); `MediaService.ytmMprisPlayer` filtra por
     identidade Zen/Firefox **e** URL contendo `music.youtube.com` — um YouTube comum na mesma
     instância não é controlado. Esse caminho só alcança a Media Session ativa; por isso a ponte
     é a preferida.
  `startYtmIfNeeded()` (chamado ao abrir o popup e pelo play) só lança `music.youtube.com` no Zen
  (`niri msg action spawn-sh` + `flatpak run`, fallback `xdg-open`) se `ytmTabKnown()` for falso
  (nem ponte, nem aba no session store, nem MPRIS). Se a aba existe mas a ponte não conectou, o
  popup **não** abre outra: mostra “Instale o userscript — clique aqui”, que abre
  `http://127.0.0.1:26541/ytm_bridge.user.js` no Zen (o Tampermonkey intercepta). O play guarda
  `ytmPendingPlay` e dispara assim que a ponte/MPRIS aparecer, então “tocar” com música pausada
  retoma e sem faixa inicia alguma. Dimensões em `Config.dracoYtmPopupW/H` (fallback nas antigas
  `dracoHarvPopupW/H`).
- **Cantos arredondados casando com a barra (`Config.dracoRadius`) no modo draco:** tanto as
  janelas do SHELL quanto as janelas do NIRI seguem o mesmo raio da barra.
  - Shell: `Config.windowRadius(own)` — no draco devolve `dracoRadius`, no devil devolve o
    raio próprio do componente (`own`) — usado no painel do
    [LauncherMenu.qml](menus/LauncherMenu.qml) (painel do lançador, compartilhado com a DracoIsland), da
    [SettingsWindow.qml](windows/SettingsWindow.qml) (`settingsRadius`, novo — antes era um
    `16` fixo), do [NotificationWindow.qml](windows/NotificationWindow.qml), do
    [PolkitWindow.qml](windows/PolkitWindow.qml) e dos menus
    [TrayMenu.qml](menus/TrayMenu.qml)/[AudioDevices.qml](menus/AudioDevices.qml) (usados também no
    modo devil, pelos cristais — aí ficam com `trayMenuRadius`). `CalendarPopup`/`TempPopup`/
    `RamPopup` já resolviam isso sozinhos via `floating` (ver bullet acima).
  - Niri: `ThemeExport.niriContent()` acrescenta, SÓ com `Config.isDraco && Config.dracoRoundNiri`
    (toggle na SettingsWindow, "on" por padrão), um `window-rule` sem `match` (vale p/ todas as
    janelas) no `devil-shell/theme.kdl` com `geometry-corner-radius <dracoRadius>` +
    `clip-to-geometry true` (o 2º é o que de fato corta o CONTEÚDO da janela no formato
    arredondado, não só a borda — ver wiki `Configuration:-Window-Rules`). Quem aplica isso é
    `ThemeExport.exportNiri()`, uma função DELIBERADAMENTE mais leve que `exportAll()` (só
    reescreve o theme.kdl + `niri msg action load-config-file`, sem tocar kitty/vesktop/gtk nem
    reiniciar os portais) — é ela (via `Connections { target: Config }`, debounced) que reage a
    toda troca devil↔draco e a mudanças em `dracoRadius`/`dracoRoundNiri`, e também roda uma vez
    no boot/reload (`ThemeExport.init()`). Fullscreen ignora isso sozinho (o niri zera o raio
    nessa transição, ver `src/layout/tile.rs`).
- [NiriService.qml](services/NiriService.qml) agora guarda `title`/`appId`/`focused` por janela,
  `focusedWindowId` (evento `WindowFocusChanged`) e `activeWinByOutput` (janela ativa do workspace ativo
  de cada output, via `active_window_id` + evento `WorkspaceActiveWindowChanged`; recalculado SEM
  reatribuir `monitors`, senão a bola repintaria a cada clique). Também concentra as ações compartilhadas
  pelas duas UIs: `focusWorkspaceOn(output, idx)`, `focusWindow(id)`, `focusTrayApp(item)` (casa
  app_id/título com o `windowInfo` em memória — não roda mais `niri msg --json windows`).
- ⚠️ Surfaces layer-shell com `exclusiveZone: 0` (NotificationWindow, TopCapsules…) são EMPURRADAS pelo
  niri p/ fora da zona exclusiva da barra (protocolo: zero = "quer ser movida p/ não cobrir zonas
  exclusivas"). Logo os toasts já descem sozinhos abaixo da barra — não some offset manual (dobra).
  Janela em fullscreen cobre a barra (camada Top), como qualquer barra.

### Inicialização da sessão centralizada no Quickshell
Os daemons da sessão (applet do bluetooth, idle/lock/dpms, proxy de tray XEmbed) rodam
de **dentro do quickshell**:
- [StartupService.qml](services/StartupService.qml) (singleton) é chamado uma vez por `shell.qml`
  (`Component.onCompleted: StartupService.start()`). Ele pede ao compositor (via `niri msg action
  spawn-sh`) para rodar [session.sh](services/session.sh), que sobe `blueman-applet`, `swayidle`
  e `xembedsniproxy` (proxy StatusNotifierItem → XEmbed, p/ tray icons XEmbed puro — ex.: launchers de
  jogos via Proton/Wine — aparecerem na bandeja SNI do shell) (com guardas `pgrep` para não
  duplicar a cada reload, e `setsid` para sobreviverem).
- Wallpapers são gerenciados pelo **Skwd-wall v2**, fora do ciclo de vida do Quickshell. O comando
  `/bg` no lançador abre `skwd-wall-v2` via [LauncherService.qml](services/LauncherService.qml)
  e `niri msg action spawn-sh` para herdar o ambiente Wayland correto. O daemon `skwd-walld`
  deve ser habilitado conforme a instalação do Skwd-wall (normalmente
  `systemctl --user enable --now skwd-walld.service`); o próprio gerenciador restaura a seleção
  no boot e controla wallpapers por monitor e agendamentos. A instalação Debian está marcada como
  WIP pelo upstream. O shell não mantém mais o seletor `/bg`, o carrossel, wallpapers associados
  a temas nem a cópia borrada do wallpaper no gtklock.
- O próprio `qs` é lançado pelo niri: `spawn-at-startup "qs"` no `~/.config/niri/config.kdl`.
  Certifique-se de que nenhum outro daemon de notificação (swaync/mako/dunst) suba antes do qs,
  senão o qs não registra o servidor de notificações.
- Mesma lógica vale para o **agente polkit**: só pode haver UM registrado por sessão. Não suba
  `polkit-gnome-authentication-agent-1`/`polkit-kde-authentication-agent-1`/`lxqt-policykit-agent`
  junto — o [PolkitService.qml](services/PolkitService.qml) (`PolkitAgent` de
  `Quickshell.Services.Polkit`) se registra sozinho ao ser referenciado (é lazy; a
  [PolkitWindow.qml](windows/PolkitWindow.qml) já o referencia). Se outro agente já estiver rodando,
  o registro falha silenciosamente (`PolkitService.isRegistered` fica `false`, sem erro fatal).
- **Acoplamento aceito:** se o qs não carregar, o `StartupService` não roda → sem idle nessa
  sessão. (Trade-off escolhido em prol da centralização.) Um futuro caminho 100% QML seria
  `IdleMonitor` + `WlSessionLock` no lugar do swayidle/gtklock.

### ShellWindow é o "controlador"
Concentra **geometria, estado e TODA a lógica de interação**; os componentes visuais são burros e
recebem o controlador na propriedade `ctx`. Pontos-chave:
- **Um único `MouseArea` + um `WheelHandler`** no topo fazem **hit-testing geométrico** em vez de
  MouseAreas por elemento (isso resolveu instabilidades de hover): `crystalAt` (coluna mais
  próxima em X + altura conforme o estado), `dotAt` (setor do anel tracejado de workspaces),
  `overBallAt`, `crystalSectionAt` (faixas verticais, p/ os cristais multi-botão),
  `audioSliderAt`. Os cristais formam uma **escadaria** ao lado da bola: pares à direita,
  ímpares à esquerda; rank 0 colado à bola com `crystalMaxH` (pouco menor que a bola) e
  descendo `crystalStepH` por posição. Fechado, cada cristal mostra só `crystalPeek` fora do
  chão (hoverável — hover ergue SÓ ele; abrir a bola ergue todos).
- **Hover com debounce** (`hoverOpen` + `hoverCloseTimer`) para evitar o loop de feedback
  máscara↔abertura que colapsava o menu.
- **Máscara de input** (`mask: Region`) muda com `open`: fechado, a bola + a faixa dos cristais
  no chão (o peek é hoverável; a faixa cresce enquanto um cristal está erguido); aberto, a
  região central inteira; o resto é click-through.
- **Scroll por região:** troca workspace (com wrap 1↔N); sobre um slider de áudio ajusta o volume.
- Estado central: `pinned`/`dismissed`/`hoverOpen` (→ `open`), `hoverIndex`, `selectedIndex`,
  `audioMode`, `crystalSection`.
- `monData`/`tags`/`activeTag` derivam de `niri.monitorByName(modelData.name)` — `modelData.name`
  (a screen) **bate com o nome do output no niri** (ex.: `DP-2`, `HDMI-A-1`), o que também é usado
  para gravar um monitor específico (`gpu-screen-recorder -w <name>`).

### Componentes visuais (recebem `ctx`)
[MenuBall.qml](widgets/devil/MenuBall.qml) (bola: sigilo/pentáculo gravado, nº do workspace e o anel
TRACEJADO de workspaces — um arco por workspace, desenhado em `Canvas` casando com o `dotAt`),
[Crystal.qml](widgets/devil/Crystal.qml) (um cristal/runa desenhado em `Canvas` — borda
escura, núcleo e entalhes finos; renderiza ícone único, ou painel multi-seção conforme as flags
do item: áudio 3 seções, sistema 3 seções, bandeja N seções — as divisórias são os entalhes),
[AudioMenu.qml](widgets/devil/AudioMenu.qml) (sliders), [AudioDevices.qml](menus/AudioDevices.qml)
(seletor de dispositivo), [TrayMenu.qml](menus/TrayMenu.qml) (menu do item da bandeja),
[SettingsField.qml](fields/SettingsField.qml) (uma linha editável da janela de configurações: cor/número/texto/seletor/toggle),
[GothicCorners.qml](widgets/devil/GothicCorners.qml) (filetes côncavos `Canvas` que fundem a bola na barra fina),
[Capsule.qml](capsules/devil/Capsule.qml)/[TopCapsules.qml](windows/devil/TopCapsules.qml) (cápsulas retráteis do topo),
[CavaRing.qml](widgets/devil/CavaRing.qml)/[CavaBars.qml](cava/CavaBars.qml) (visualizador radial/linear).

### Config centralizada + Tema + overrides em runtime
**[Config.qml](Config.qml)** é um singleton (na raiz) com TODOS os valores ajustáveis (geometria,
fontes, tempos, ângulos dos cristais, áudio, gravação, clima) e os nomes **semânticos** de cor
(`ball`, `crystal`, `accent`…). Cada property segue o padrão `Settings.get("nome", <padrão>)`: o literal
é o PADRÃO, e o usuário pode sobrescrever em runtime pela janela de configurações (ver abaixo).
**[Theme.qml](themes/Theme.qml)** é o **seletor de tema**: escolhe qual paleta crua vai para o shell e
qual para o CAVA — agora pelo nome guardado no Settings (`themeShell`/`themeCava`), e cada cor crua aceita
override `pal_<nome>`. As paletas (a única fonte dos hex) são [CrimsonDevil.qml](themes/CrimsonDevil.qml)
e [InfernalRose.qml](themes/InfernalRose.qml) (mesmos nomes: `base`, `text`, `mauve`, `red`, `surface0`,
`cavaInner`…). Regra do projeto: **nada de valores hardcoded na lógica** — cor nova vem de uma paleta,
exposta por `Theme`, nomeada em `Config`, e os componentes usam `Config.<algo>` (nunca hex direto).
`Config` importa `root:/themes` e `root:/services`; `Theme` importa `root:/services` (mútuo, sem ciclo de
init — `Settings` não toca `Theme`/`ThemeExport` na construção, só em timers/funções).

### Lançador próprio (cristal "Lançador" / Mod+D)
[LauncherService.qml](services/LauncherService.qml) tem a lógica (não-visual);
[menus/LauncherMenu.qml](menus/LauncherMenu.qml) é a view reutilizável (busca/lista/modos),
usada de dois jeitos: `embedded: true` dentro da DracoIsland da DracoBar (o corpo da DracoIsland é o cartão,
`compactHeight: true` limita a altura à metade da natural e a largura vem de
`Config.dracoIslandMenuW`/`dracoIslandMenuNotesW`, 62,5% do painel padrão) e
`embedded: false` na [LauncherWindow.qml](windows/LauncherWindow.qml), um `PanelWindow` fino
(overlay no monitor focado, mesmo padrão da SettingsWindow) que fica DESATIVADO no modo DracoIsland
(`enabledLauncher = !Config.isDracoIsland`). Abertura é por `LauncherService.open`
+ `openScreenName` (output que pediu o menu): a janela usa `openScreenName` para escolher a tela, e
a barra do monitor focado reivindica um nome vazio (IPC/atalho sem tela) via `isFocusedMonitor`.
`show(screenName)`/`toggle(screenName)` são screen-aware; `toggle` no mesmo monitor fecha, em outro
move o menu. O **modo** deriva do texto digitado: apps (padrão; vazio = "mais usados" pela
contagem em `launcher-usage.json`, que está no .gitignore), `=expr` calculadora, `/dir` navegador
de mídia → VLC, `/proc` processos (ordena nome/PID/RAM/CPU; Enter TERM, Shift+Enter KILL),
`/notes` notas de texto — um `.txt` por nota em `Config.launcherNotesDir`; o nome exibido é a 1ª
linha do arquivo (`head -n1`). "Criar nota"/abrir uma nota entra num **editor embutido** (números
de linha num Flickable sem wrap, botões Salvar/Voltar, Ctrl+S, Esc). **Salvar** grava o `.txt` e
apaga o rascunho; **Voltar** sem salvar grava um RASCUNHO em `<dir>/.sketches/<arquivo>` (nota nova
sem conteúdo não chega a existir). Reabrir uma nota com rascunho mostra a tela de revisão (Manter
rascunho / Descartar → abre a versão salva). `refreshNotes` também lista rascunhos órfãos (nota
nunca salva) como `saved:false`. Escrita: `printf '%s' '<conteúdo>'` num `sh -c` (aspas simples =
UTF-8 e `\n` preservados; **não** usar `Qt.btoa`, que é Latin-1). Delete/Shift+Enter apaga a nota.
Estado do editor: properties `editorOpen/editorPath/editorLoaded/editorInitial/sketchReview*` no
`LauncherService`, observadas pela `LauncherMenu`.
`/bg` abre o seletor Skwd-wall v2, `/reload` (`Quickshell.reload(false)`),
`/config` (`Settings.open`). Pontos de atenção:
- Apps vêm de `DesktopEntries.applications.values` (API do Quickshell); o lançamento usa
  `entry.command` (argv sem field codes) via **`niri msg action spawn-sh`** — NÃO usar
  `entry.execute()` (execDetached não herda o env Wayland). `Terminal=true` → `launcherTerminal -e`.
- A calculadora é um **parser recursivo próprio** — não trocar por `eval` (o eval do QML enxerga o
  escopo global: `Settings`, singletons…). Testes de referência: ver histórico do PR/commit.
- **Não nomear função de IpcHandler de `show`**: `qs ipc call launcher show` colide com o
  subcomando `qs ipc show` do CLI e só imprime o help. Usar `toggle`/`open`/`close`.
- Keybind: `Mod+D { spawn "qs" "ipc" "call" "launcher" "toggle"; }` no config.kdl do niri.

### Configurações em runtime + export de temas (cristal "Sistema")
O cristal de Sistema tem 2 seções: **engrenagem** (cima) abre a [SettingsWindow.qml](windows/SettingsWindow.qml)
(overlay modal central com TODAS as opções por grupo, via schema → [SettingsField.qml](fields/SettingsField.qml));
**lâmpada** (baixo) inibe/reativa o lock/idle ([IdleService.qml](services/IdleService.qml)).
- A lâmpada começa **acesa** ao carregar o shell: o bootstrap passa `IDLE_INHIBITED=1` ao
  [session.sh](services/session.sh), que para qualquer `swayidle` anterior e não inicia outro.
  Clicar na lâmpada reativa o lock/idle e os timeouts configurados.
- **[Settings.qml](services/Settings.qml)** (singleton) guarda só os overrides num JSON
  (`~/.config/quickshell/settings.json`, via `FileView`). `get/set/unset/reset`; reatribui o mapa inteiro a
  cada `set` para os bindings de `Config`/`Theme` (que leem `get()`) reavaliarem. `reset()` recarrega
  `settings.default.json` (o "padrão de fábrica"; edite-o para mudar o que "Restaurar padrão" faz).
- **[ThemeExport.qml](services/ThemeExport.qml)** regenera os temas dos apps **externos** a partir da
  paleta efetiva (`Theme.*`), com **backup** (`<arquivo>.bak-<ts>`) e **reload ao vivo**. Disparado
  automaticamente quando muda `pal_*`/`theme*` (debounce no Settings) e pelo botão "Exportar temas".
  Alvos (escreve nos MESMOS arquivos que os apps já incluem → não mexe noutras linhas): **kitty**
  (`themes/crimson-devil.conf`, `include` no kitty.conf),
  **niri** (`devil-shell/theme.kdl`, `include` no config.kdl — o niri faz merge de blocos `layout`
  duplicados; as cores de fábrica do focus-ring/border ficam COMENTADAS no config.kdl p/ não competirem
  → reload via `niri msg action load-config-file`), **vesktop** (`themes/devil-shell.css`, habilitar 1x),
  **gtklock** (`config.ini`, sem imagem de fundo; cores vêm de graça do tema GTK3 nomeado abaixo,
  já que o gtklock é GTK3 puro) e
  **GTK3/GTK4** (`gtk-3.0/devil-shell.css` e `gtk-4.0/devil-shell.css` — nomes
  `@define-color` clássicos do Adwaita e libadwaita; como o `gtk.css` do usuário não tem diretiva de
  `include`, habilitar 1x adicionando `@import url("devil-shell.css");` no topo do `gtk.css` de cada
  versão). Além disso MESCLA `gtk-application-prefer-dark-theme=1`/`gtk-theme-name=devil-shell` em
  `gtk-3.0/settings.ini` e `gtk-application-prefer-dark-theme=1` em `gtk-4.0/settings.ini` (só essas
  chaves — `sed` via helper `ini_set()`, não sobrescreve o arquivo, pois ele pode ter outras configs
  do usuário) e seta via `gsettings` (systemwide, `org.gnome.desktop.interface`)
  `color-scheme=prefer-dark` e `accent-color=<red|pink por paleta, ver accentEnum()>` (usado por
  libadwaita/GTK4 em geral).

  ⚠️ **Tema GTK3 NOMEADO** (`~/.local/share/themes/devil-shell/gtk-3.0/`), além do override simples
  acima — diagnosticado ao vivo (GTK Inspector + `gresource extract` no `libgtk-3.so`) que o
  Adwaita/Adwaita-dark **de fábrica** do GTK3 hardcoda a cor de seletoras centrais em vez de usar
  `@theme_base_color`/`@view_bg_color` — ex.: `.view:backdrop, iconview:backdrop, textview
  text:backdrop { background-color: #303030; }` em `gtk-contained-dark.css`. Isso é invisível pra
  apps comuns (que respeitam nosso override em `~/.config/gtk-3.0/devil-shell.css` normalmente —
  validado com `zenity`), mas o **`xdg-desktop-portal-gtk`** (o backend que desenha o diálogo NATIVO
  de arquivo pra qualquer app que use o portal — Vesktop, VSCode, qualquer Electron no Wayland) usa
  exatamente essas seletoras hardcoded pro fundo da lista/sidebar, e nenhum `@define-color` alcança
  ali. A correção é trocar a BASE por uma que usa as variáveis de verdade: o tema **adw-gtk3-dark**
  (github.com/lassekongo83/adw-gtk3 — o mesmo "adw-gtk-theme" do Arch) reimplementa o Adwaita com
  `@view_bg_color`/`@sidebar_bg_color`/etc. de verdade. Por isso o `exportAll()`:
  1. procura a extensão Flatpak `org.gtk.Gtk3theme.adw-gtk3-dark` já instalada (**PRÉ-REQUISITO
     de instalação única**: `flatpak install --user flathub org.gtk.Gtk3theme.adw-gtk3-dark` — não dá
     pra vendorizar/gerar isso aqui, são ~8000 linhas de CSS + assets binários);
  2. copia o `gtk-3.0` dela (localizado via `find` em `~/.local/share/flatpak/runtime/…` e
     `/var/lib/flatpak/runtime/…`, o commit hash muda a cada update) pra
     `~/.local/share/themes/devil-shell/gtk-3.0/`;
  3. anexa (`>>`, cascata CSS = última definição vence) `gtk4Content() + gtk3SidebarOverrides()` no
     final de `gtk.css` E `gtk-dark.css` dessa cópia (os nomes libadwaita são os MESMOS que o
     adw-gtk3 usa; `sidebar_bg_color`/`sidebar_fg_color`/`sidebar_backdrop_color` são exclusivos
     desse tema nomeado — não existem no `gtk3Content()`/`gtk4Content()` normais);
  4. só ENTÃO seta `gtk-theme-name=devil-shell` — se a extensão não estiver instalada, tudo isso é
     pulado silenciosamente e o override "simples" de `~/.config/gtk-3.0` continua sendo o único
     mecanismo (como antes, sem quebrar nada).

  kitty recarrega com `pkill -USR1 kitty`; o export também reinicia o
  `xdg-desktop-portal-gtk.service` (é ele quem desenha o diálogo nativo de arquivos de apps Electron
  como o Vesktop — e só lê o tema na própria inicialização, precisa do restart pra pegar mudanças);
  vesktop/gtklock/gtk comuns pegam no próximo uso (o gtklock nem é daemon: lê o config.ini fresco
  a cada lock). A escrita usa
  `Qt.btoa` (base64) num único `sh -c` p/ evitar escaping → mantenha os comentários gerados em ASCII.
  Export manual pela CLI: `qs ipc call theme exportAll` (IpcHandler no ThemeExport; o singleton é
  instanciado no boot por `ThemeExport.init()` no `shell.qml`, senão o alvo IPC não existe).

## Convenções e armadilhas de QML/Quickshell

- **Auto-descoberta só na RAIZ; subpastas pedem `import "root:/<pasta>"`** (ver "Estrutura de pastas"
  acima). Na raiz, um arquivo vira componente pelo nome (`Crystal { }`) e `pragma Singleton` + `Singleton { }`
  o torna global pelo nome do arquivo (`Config.x`). Em subpasta, isso só vale APÓS importar a pasta.
- **Colisão `id` × `property`:** uma `property var x` com o mesmo nome de um `id: x` faz o lado
  direito resolver para a property (→ `undefined`). Por isso os componentes usam `property var ctx`
  (e o id do serviço em shell.qml é `niriSvc`, não `niri`). Em `Canvas.onPaint`, o contexto 2D é
  nomeado `g` (não `ctx`) para não colidir.
- **`Behavior on X`** exige que `X` **não** seja `readonly`.
- **`required property var modelData`** nos delegates de `Repeater` evita o shadow do `modelData`
  da screen (`PanelWindow`) em Qt6.
- **Singletons são lazy:** só instanciam quando referenciados. Por isso o `StartupService` é
  acionado explicitamente (`StartupService.start()` no `Component.onCompleted` do `shell.qml`).
- Use bindings/guards defensivos para o estado do niri durante a inicialização
  (`if (!niri || !modelData) return null`), pois os primeiros frames chegam antes do primeiro
  evento do `event-stream`.

## Verificar contra o sistema ao vivo

Antes de assumir uma API do niri/Pipewire, confirme no compositor rodando:

```sh
niri msg --json workspaces    # ids/idx/outputs/foco reais
niri msg --json outputs       # nomes e posições dos monitores
niri msg version
niri msg action spawn-sh -- 'echo $PATH > /tmp/p'   # inspecionar o ambiente do spawn
```

Scripts: daemons da sessão em [services/session.sh](services/session.sh) (blueman/swayidle,
disparado pelo StartupService); wallpapers e o daemon `skwd-walld` são gerenciados pelo Skwd-wall v2.
Gravação de tela usa `gpu-screen-recorder` (cristal de Sistema;
setup único: `sudo setcap cap_sys_admin+ep /usr/bin/gsr-kms-server` — sem isso, e sem pkexec,
a captura KMS falha; e `pgrep`/`pkill -x` usam o comm truncado `gpu-screen-reco`). Bootstrap da sessão: `spawn-at-startup` no `~/.config/niri/config.kdl`
(lança o qs; garanta que nenhum swaync/mako suba junto). Keybinds do shell no config.kdl: `Mod+Space`
(lançador, `qs ipc call launcher toggle`) e `Mod+Ctrl+Return` (modo devil/draco, `qs ipc call mode toggle`).
