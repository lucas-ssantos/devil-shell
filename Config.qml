pragma Singleton
import Quickshell
import QtQuick
import "root:/themes"     // Theme (paleta ativa); subpasta -> precisa de import explícito
import "root:/services"   // Settings (overrides do usuário, da janela de configurações)

// Configuração central (singleton). Os valores literais abaixo são os PADRÕES; cada
// um pode ser sobrescrito em runtime pela janela de configurações (3º cristal), que
// grava em ~/.config/quickshell/settings.json via Settings. A regra é sempre:
//   readonly property <t> nome: Settings.get("nome", <padrão>)
// Assim, sem override, vale o padrão; "Restaurar padrão" só apaga os overrides.
// As cores semânticas caem em Theme.<cor> (a paleta escolhida + overrides pal_*).
Singleton {
    id: cfg

    // ── Janela ──────────────────────────────────────────
    readonly property int  shellHeight: Settings.get("shellHeight", 360)   // altura da janela do shell (espaço p/ submenu)
    readonly property int  cavaHeight: Settings.get("cavaHeight", 260)     // altura da janela do cava
    readonly property int  barHeight: Settings.get("barHeight", 1)         // espessura da barra de fundo

    // ── Bola / menu ─────────────────────────────────────
    readonly property real ballRadius: Settings.get("ballRadius", 46)
    readonly property real ballPeek: Settings.get("ballPeek", 28)               // fatia visível quando recolhida
    readonly property real dotRingFactor: Settings.get("dotRingFactor", 0.74)   // raio do anel tracejado de workspaces (× ballRadius)
    readonly property real dotArcW: Settings.get("dotArcW", 3)                  // espessura do arco de workspace
    readonly property real dotArcActiveW: Settings.get("dotArcActiveW", 5)      // espessura do arco do workspace ativo
    readonly property real dotArcGapDeg: Settings.get("dotArcGapDeg", 14)       // vão entre os arcos do anel (graus)
    readonly property real dotHitR: Settings.get("dotHitR", 9)                  // meia-banda radial de clique do anel
    readonly property int  dotMinCount: Settings.get("dotMinCount", 6)          // mínimo de arcos no anel (completa com "fantasmas" vazios; o scroll passa por eles até dar a volta)
    readonly property real dotArcGapClosedDeg: Settings.get("dotArcGapClosedDeg", 26) // vão entre arcos com a bola RECOLHIDA (maior = arcos menores)
    readonly property real dotClosedScale: Settings.get("dotClosedScale", 0.6)  // escala da espessura dos arcos com a bola recolhida
    readonly property real dotOpenScale: Settings.get("dotOpenScale", 1.15)     // escala da espessura com a bola aberta (o ativo cresce junto)
    readonly property real ballSigilFactor: Settings.get("ballSigilFactor", 0.52) // raio do sigilo gravado na bola (× ballRadius)
    readonly property real gothicR: Settings.get("gothicR", 32)                 // raio dos cantos góticos (bola ↔ barra)

    // ── Cristais (escadaria ao lado da bola) ────────────
    // Ficam de pé no chão, dos dois lados da bola, em degraus: o mais alto colado
    // à bola (um pouco menor que ela) e descendo rumo às pontas. Fechado, só um
    // "peek" fica fora do chão; hover ergue um; abrir a bola ergue todos.
    readonly property real crystalW: Settings.get("crystalW", 32)
    readonly property real crystalMaxH: Settings.get("crystalMaxH", 82)                // altura do cristal colado à bola (um pouco menor que o diâmetro dela)
    readonly property real crystalStepH: Settings.get("crystalStepH", 20)              // degrau de altura por posição afastando da bola
    readonly property real crystalMinH: Settings.get("crystalMinH", 36)                // piso da escadaria
    readonly property real crystalGap: Settings.get("crystalGap", 6)                   // folga bola → 1º cristal
    readonly property real crystalSpacing: Settings.get("crystalSpacing", 7)           // folga entre cristais vizinhos
    readonly property real crystalPeek: Settings.get("crystalPeek", 12)                // fatia visível com o menu fechado ("enterrado")
    readonly property real crystalCoreFactor: Settings.get("crystalCoreFactor", 0.6)   // largura do núcleo do cristal (× crystalW)
    readonly property real crystalEdgeDarken: Settings.get("crystalEdgeDarken", 1.5)   // borda do cristal (× mais escura que o corpo)
    readonly property real crystalEngraveOpacity: Settings.get("crystalEngraveOpacity", 0.55) // opacidade dos entalhes rúnicos
    readonly property real crystalEngraveWidth: Settings.get("crystalEngraveWidth", 1) // espessura dos entalhes (px)
    readonly property real crystalGlowBlur: Settings.get("crystalGlowBlur", 12)        // raio do glow do cristal (px; hover = cheio)
    readonly property real crystalGlowRest: Settings.get("crystalGlowRest", 0.25)      // intensidade do glow em repouso (0–1)
    readonly property real crystalPulseMin: Settings.get("crystalPulseMin", 0.72)      // piso do pulso do glow no hover (0–1; 1 = sem pulso)
    readonly property real crystalHoverScale: Settings.get("crystalHoverScale", 1.2)   // crescimento no hover (a partir da base)
    readonly property real hitMargin: Settings.get("hitMargin", 8)                 // folga do hit-test em volta do cristal
    readonly property real menuMargin: Settings.get("menuMargin", 16)              // folga lateral da máscara quando aberto

    // ── Popup de energia (cristal de Sistema) ───────────
    readonly property real layoutMenuW: Settings.get("layoutMenuW", 200)   // largura do popup de energia

    // ── Cava ────────────────────────────────────────────
    // exibição da onda conforme as janelas do workspace ativo (por monitor):
    // "sempre" | "vazio" (só workspace sem janelas) | "adaptativo" (some na porção tampada)
    readonly property string cavaVisibility: Settings.get("cavaVisibility", "adaptativo")
    readonly property real cavaCoverFrac: Settings.get("cavaCoverFrac", 0.95)   // fração da largura ocupada p/ considerar a tela cheia (os gaps do niri comem o resto)
    readonly property real cavaMaxH: Settings.get("cavaMaxH", 180)              // altura máx das barras lineares
    readonly property real cavaRadMax: Settings.get("cavaRadMax", 70)           // comprimento máx dos espetos radiais (círculo)
    readonly property real cavaBarFactor: Settings.get("cavaBarFactor", 0.6)    // largura da barra (× slot)
    readonly property real cavaBarsOpacity: Settings.get("cavaBarsOpacity", 0.5)
    readonly property real cavaRingOpacity: Settings.get("cavaRingOpacity", 0.85)
    // Saídas cujos monitores são SOMADOS p/ o visualizador. O `cava` (libpulse) só
    // escuta UM monitor; o CavaService cria um null-sink `cava_mix` e liga um
    // pw-loopback do monitor de cada sink abaixo nele, e o cava lê cava_mix.monitor
    // (ver [input] em cava/cava.conf). Assim a onda reage a TODOS os dispositivos,
    // não só ao sink padrão. Nomes = node.name do PipeWire (`pactl list short sinks`).
    // Lista vazia -> usa só o sink padrão (comportamento antigo).
    readonly property var cavaMixSinks: Settings.get("cavaMixSinks", [
        "alsa_output.usb-Kingston_HyperX_Quadcast_4110-00.analog-stereo",   // HyperX QuadCast
        "alsa_output.pci-0000_0a_00.4.analog-stereo"                        // onboard (Starship HD Audio)
    ])
    // Visualizador CAVA usa o tema 'cava' do Theme.qml, de propósito diferente do resto
    // do shell. O espectro vem de Theme.cava* (interno → meio → pontas).
    readonly property color cavaColor1: Theme.cavaInner   // interno (base do espectro)
    readonly property color cavaColor2: Theme.cavaMid     // meio
    readonly property color cavaColor3: Theme.cavaTip     // pontas (picos altos, ethereal)
    readonly property color cavaWave:   Theme.cavaMid     // área das ondas lineares (CavaBars)

    // ── Áudio (cristal de áudio) ─────────────────────────
    readonly property string iconFont: Settings.get("iconFont", "JetBrainsMono Nerd Font")   // fonte dos ícones (tem os glifos + logos de distro)
    readonly property string iconOutput: Settings.get("iconOutput", "")            // volume (headphone/saída)
    readonly property string iconOutputMuted: Settings.get("iconOutputMuted", "")  // volume mudo
    readonly property string iconInput: Settings.get("iconInput", "")              // microfone (entrada)
    readonly property string iconInputMuted: Settings.get("iconInputMuted", "")    // microfone mudo
    readonly property string iconConfig: Settings.get("iconConfig", "")            // engrenagem (config)
    readonly property string iconIdle: Settings.get("iconIdle", "")     // lâmpada (nf-fa-lightbulb_o) — toggle de inibir lock/idle
    readonly property color  idleOnColor: Settings.get("idleOnColor", Theme.peach)   // lâmpada "acesa" (idle inibido = tela fica acordada)
    readonly property int    audioIconSize: Settings.get("audioIconSize", 17)            // tamanho dos ícones (no cristal rank 0; os mais baixos escalam junto)
    readonly property real   audioBtnMargin: Settings.get("audioBtnMargin", 3)           // recuo do painel de botões
    readonly property real   audioBtnDarken: Settings.get("audioBtnDarken", 1.0)         // fundo do botão (× mais escuro; 1.0 = mesmo tom cheio do cristal comum)
    readonly property real   audioBtnHoverDarken: Settings.get("audioBtnHoverDarken", 1.5)  // botão sob o cursor
    readonly property color  audioMutedColor: Settings.get("audioMutedColor", Theme.red)
    readonly property real   volStep: Settings.get("volStep", 0.05)        // passo do scroll (5%)
    readonly property real   sinkVolMax: Settings.get("sinkVolMax", 1.5)   // headphone até 150%
    readonly property real   sourceVolMax: Settings.get("sourceVolMax", 1.0)  // microfone até 100%
    readonly property real   audioSliderW: Settings.get("audioSliderW", 150)
    readonly property real   audioSliderH: Settings.get("audioSliderH", 22)
    readonly property real   audioDevW: Settings.get("audioDevW", 280)     // largura do seletor de dispositivos
    readonly property color  audioSliderBg: Settings.get("audioSliderBg", Theme.surface0)
    readonly property color  audioSliderFill: Settings.get("audioSliderFill", Theme.mauve)
    readonly property color  audioSliderText: Settings.get("audioSliderText", Theme.text)

    // ── Gravação de tela (cristal de Sistema) ────────
    readonly property string iconRecord: Settings.get("iconRecord", "")           // filmadora (gravar)
    readonly property string iconRecording: Settings.get("iconRecording", "")     // parar (enquanto grava)
    readonly property color  captureRecColor: Settings.get("captureRecColor", Theme.red)  // vermelho enquanto grava (cristal de Sistema)

    // ── Captura de tela (screenshot-path do niri; ver ThemeExport.niriContent) ──
    readonly property string screenshotDir: Settings.get("screenshotDir", Quickshell.env("HOME") + "/Imagens/Screenshots")

    // ── Bloqueio por inatividade (swayidle; cristal de Sistema → lâmpada) ──
    // Consumidos pelo services/session.sh via env vars (IdleService.sessionArgv()); mudar
    // aqui reinicia o swayidle JÁ RODANDO com os novos valores (ver Connections em
    // IdleService.qml). Não afeta o estado inibido (lâmpada) nem exige reload do qs.
    readonly property int  idleLockTimeout: Settings.get("idleLockTimeout", 300)   // segundos parado até bloquear (gtklock)
    readonly property int  idleDpmsTimeout: Settings.get("idleDpmsTimeout", 0)     // segundos parado até desligar os monitores; 0 = desativado
    readonly property bool idleLockOnSleep: Settings.get("idleLockOnSleep", true)  // também bloquear ao suspender (before-sleep)

    // ── Bandeja / system tray (cristal da bandeja) ───────
    readonly property string iconTray: Settings.get("iconTray", "󰀻")       // ícone genérico quando a bandeja está vazia
    readonly property int    trayIconSize: Settings.get("trayIconSize", 18)     // tamanho dos ícones dos apps no cristal

    // menu estilizado do clique direito (TrayMenu.qml)
    readonly property color  trayMenuBg: Settings.get("trayMenuBg", Theme.base)
    readonly property color  trayMenuBorder: Settings.get("trayMenuBorder", Theme.surface0)
    readonly property color  trayMenuHover: Settings.get("trayMenuHover", Theme.surface1)
    readonly property color  trayMenuText: Settings.get("trayMenuText", Theme.text)
    readonly property color  trayMenuTextDisabled: Settings.get("trayMenuTextDisabled", Theme.overlay0)
    readonly property real   trayMenuW: Settings.get("trayMenuW", 220)       // largura fixa do menu
    readonly property real   trayMenuRadius: Settings.get("trayMenuRadius", 10)
    readonly property real   trayMenuPad: Settings.get("trayMenuPad", 6)       // recuo interno do painel
    readonly property real   trayMenuRowH: Settings.get("trayMenuRowH", 28)
    readonly property real   trayMenuRowRadius: Settings.get("trayMenuRowRadius", 6)
    readonly property real   trayMenuSepH: Settings.get("trayMenuSepH", 9)      // altura da faixa do separador
    readonly property int    trayMenuTextSize: Settings.get("trayMenuTextSize", 13)
    readonly property int    trayMenuIconSize: Settings.get("trayMenuIconSize", 16) // ícone dentro do menu
    readonly property real   trayMenuGap: Settings.get("trayMenuGap", 21)      // folga acima do cristal (o menu abre pra cima)
    readonly property int    trayMenuAnim: Settings.get("trayMenuAnim", 140)    // duração da animação de entrada do menu (ms)

    // ── Lançador (janela própria) ─────
    readonly property real   launcherW: Settings.get("launcherW", 640)              // largura do painel
    readonly property real   launcherListMaxH: Settings.get("launcherListMaxH", 420) // teto da lista (rola além disso)
    readonly property real   launcherRowH: Settings.get("launcherRowH", 44)         // altura de cada resultado
    readonly property real   launcherRadius: Settings.get("launcherRadius", 16)
    readonly property real   launcherYFactor: Settings.get("launcherYFactor", 0.16) // posição vertical (fração da tela)
    readonly property int    launcherAnim: Settings.get("launcherAnim", 170)        // animação de abrir/fechar (ms)
    readonly property int    launcherResizeAnim: Settings.get("launcherResizeAnim", 150) // animação de crescer/encolher da lista (ms)
    readonly property int    launcherFontSize: Settings.get("launcherFontSize", 13)
    readonly property int    launcherInputSize: Settings.get("launcherInputSize", 16) // texto do campo de busca
    readonly property int    launcherIconSize: Settings.get("launcherIconSize", 24)  // ícone/miniatura das linhas
    readonly property int    launcherTopUsed: Settings.get("launcherTopUsed", 6)     // nº de "mais usados" no topo
    readonly property string launcherTerminal: Settings.get("launcherTerminal", "kitty") // p/ .desktop Terminal=true
    readonly property int    launcherColorHistoryMax: Settings.get("launcherColorHistoryMax", 20) // itens guardados no histórico do /color-picker
    // modo /notes: uma nota = um .txt nesta pasta; o "nome" da nota é a 1ª linha do arquivo.
    // O editor é EMBUTIDO no lançador (números de linha, Salvar/Voltar, rascunhos).
    readonly property string launcherNotesDir: Settings.get("launcherNotesDir", Quickshell.env("HOME") + "/.local/share/quickshell/notes")
    readonly property real   launcherNotesW: Settings.get("launcherNotesW", 780)        // largura do painel no editor de notas
    readonly property real   launcherNotesEditorH: Settings.get("launcherNotesEditorH", 340) // altura da área de edição
    readonly property color  launcherBg: Settings.get("launcherBg", Theme.base)
    readonly property color  launcherBorder: Settings.get("launcherBorder", Theme.surface0)
    readonly property color  launcherSel: Settings.get("launcherSel", Theme.surface1)   // linha selecionada
    readonly property color  launcherText: Settings.get("launcherText", Theme.text)
    readonly property color  launcherSub: Settings.get("launcherSub", Theme.subtext0)   // texto secundário/dicas

    // ── Notificações (topo-centro da tela) ──────────────
    readonly property real   notifWidth: Settings.get("notifWidth", 360)       // largura do toast
    readonly property real   notifTopMargin: Settings.get("notifTopMargin", 12)    // folga do topo da tela
    readonly property real   notifSpacing: Settings.get("notifSpacing", 8)       // espaço entre toasts
    readonly property real   notifPad: Settings.get("notifPad", 12)          // recuo interno do card
    readonly property real   notifRadius: Settings.get("notifRadius", 14)
    readonly property int    notifTimeout: Settings.get("notifTimeout", 5000)    // auto-dismiss (ms); urgência crítica não some
    readonly property int    notifAnim: Settings.get("notifAnim", 160)       // animação de entrada do toast (ms)
    readonly property real   notifIconSize: Settings.get("notifIconSize", 38)     // ícone do app no toast
    readonly property int    notifAppSize: Settings.get("notifAppSize", 11)      // tamanho do nome do app
    readonly property int    notifSummarySize: Settings.get("notifSummarySize", 13)  // título (negrito)
    readonly property int    notifBodySize: Settings.get("notifBodySize", 12)     // corpo
    readonly property int    notifBodyMaxLines: Settings.get("notifBodyMaxLines", 6)  // limite de linhas do corpo
    readonly property color  notifBg: Settings.get("notifBg", Theme.base)
    readonly property color  notifBorder: Settings.get("notifBorder", Theme.surface0)
    readonly property color  notifAppText: Settings.get("notifAppText", Theme.subtext0)
    readonly property color  notifSummary: Settings.get("notifSummary", Theme.text)
    readonly property color  notifBody: Settings.get("notifBody", Theme.subtext1)
    readonly property color  notifLow: Settings.get("notifLow", Theme.overlay0)      // faixa de urgência baixa
    readonly property color  notifNormal: Settings.get("notifNormal", Theme.mauve)      // normal (acento)
    readonly property color  notifCritical: Settings.get("notifCritical", Theme.red)      // crítica (vermelho)

    // ── Autenticação polkit (diálogo modal automático; ver PolkitService/PolkitWindow) ──
    readonly property string iconPolkitLock: Settings.get("iconPolkitLock", "󰌾")   // cadeado (nf-md-lock)
    readonly property real   polkitW: Settings.get("polkitW", 380)               // largura do painel
    readonly property real   polkitRadius: Settings.get("polkitRadius", 16)
    readonly property int    polkitIconSize: Settings.get("polkitIconSize", 26)     // cadeado no topo do diálogo
    readonly property color  polkitBg: Settings.get("polkitBg", Theme.base)
    readonly property color  polkitBorder: Settings.get("polkitBorder", Theme.surface0)
    readonly property color  polkitText: Settings.get("polkitText", Theme.text)
    readonly property color  polkitSub: Settings.get("polkitSub", Theme.subtext0)     // mensagem suplementar / dica
    readonly property color  polkitError: Settings.get("polkitError", Theme.red)      // falha de autenticação

    // ── Janela de configurações (SettingsWindow; as cores vêm direto de Theme) ──
    readonly property real   settingsRadius: Settings.get("settingsRadius", 16)   // cantos do painel (no draco vale dracoRadius, ver windowRadius)

    // ── Cápsulas do topo (mídia à esquerda, clima à direita) ──
    readonly property real   capsuleW: Settings.get("capsuleW", 230)         // largura da cápsula (a direita cabe 3 botões: RAM/calendário/CPU)
    readonly property real   capsuleH: Settings.get("capsuleH", 32)          // altura (quando estendida)
    readonly property real   capsulePeek: Settings.get("capsulePeek", 6)        // fatia visível quando retraída
    readonly property real   capsuleEdge: Settings.get("capsuleEdge", 0.10)     // distância das margens (10%)
    readonly property real   capsuleRadius: Settings.get("capsuleRadius", 12)     // cantos inferiores
    readonly property int    capsuleAnim: Settings.get("capsuleAnim", 200)      // animação de descida (ms)
    readonly property int    capsuleIconSize: Settings.get("capsuleIconSize", 14)
    readonly property int    capsuleTextSize: Settings.get("capsuleTextSize", 12)
    readonly property color  capsuleBg: Settings.get("capsuleBg", Theme.base)
    readonly property color  capsuleText: Settings.get("capsuleText", Theme.text)
    readonly property string iconMedia: Settings.get("iconMedia", "")   // nota musical (nf-fa-music)
    readonly property string iconMediaPrevious: Settings.get("iconMediaPrevious", "\uf04a")
    readonly property string iconMediaPlay: Settings.get("iconMediaPlay", "\uf04b")
    readonly property string iconMediaPause: Settings.get("iconMediaPause", "\uf04c")
    readonly property string iconMediaNext: Settings.get("iconMediaNext", "\uf04e")
    readonly property string iconWeather: Settings.get("iconWeather", "") // termômetro (nf-weather-thermometer)
    readonly property string iconCalendar: Settings.get("iconCalendar", "")  // calendário (nf-fa-calendar)
    readonly property string iconGpu: Settings.get("iconGpu", "󰝰")  // placa de video (nf-md-expansion_card_variant)
    readonly property string iconRam: Settings.get("iconRam", "󰍛")  // pente de memória (nf-md-memory)

    // ── Cápsula direita: RAM (botão popup RAM/CPU/VRAM) + data/hora (botão calendário) + CPU (botão popup temperatura) ──
    // mesma largura da cápsula de mídia (Config.capsuleW)
    readonly property string clockCapsuleFormat: Settings.get("clockCapsuleFormat", "dd/MM HH:mm")

    // ── Clima (cápsula direita → popup de temperatura, linha "Local") ──
    readonly property string weatherLocation: Settings.get("weatherLocation", "")   // local p/ wttr.in; VAZIO = auto por IP
    readonly property int    weatherInterval: Settings.get("weatherInterval", 1800000)  // atualiza a cada 30 min (ms)

    // ── Sensores: CPU/GPU/RAM/VRAM (cápsula direita → botões RAM/CPU + popups) ──
    readonly property int    sensorsInterval: Settings.get("sensorsInterval", 5000)  // intervalo de leitura (ms)

    // ── Popup de calendário (botão data/hora da cápsula direita) ──
    readonly property real   calendarCellSize: Settings.get("calendarCellSize", 34)  // célula do dia (grade 7 colunas); popup precisa ficar MAIS LARGO que capsuleW p/ o canto gótico (ver CalendarPopup) ter D > 0

    // ── Popups de temperatura e RAM (botões CPU/RAM da cápsula direita) ──
    readonly property real   tempPopupW: Settings.get("tempPopupW", 190)


    // ── Modos do shell ─────────────────────────────────
    // São três estados independentes: Devil (bola), Draco (barra completa) e DracoIsland
    // (cápsula recolhida, sem widgets interativos). O estado fica persistido no Settings.
    readonly property string shellMode: Settings.get("shellMode", "dracoIsland")
    readonly property bool   isDevil: shellMode === "devil"
    readonly property bool   isDraco: shellMode === "draco"
    readonly property bool   isDracoIsland: shellMode === "dracoIsland"
    // Raio dos cantos de uma janela do shell (lançador, configurações, notificações, polkit,
    // menus da bandeja/áudio) conforme o modo: no draco TODAS usam o raio da barra
    // (dracoRadius) — o mesmo que o niri aplica às janelas dos apps (window-rule gerada pelo
    // ThemeExport.niriContent) — p/ tudo casar; no devil cada uma mantém o raio próprio (`own`).
    // É função (e não N properties "efetivas") de propósito: o binding que a chama reavalia
    // sozinho quando isDraco/dracoRadius mudam (o QML rastreia as properties lidas na função).
    function windowRadius(own) { return isDraco ? dracoRadius : own }

    // ── Barra Draco (modo draco; windows/draco/DracoBar.qml + capsules/draco/DracoCapsule.qml) ──
    // Barra COLADA no topo, ocupando uma fração da largura da tela (centralizada), cantos
    // arredondados só embaixo, fundo translúcido e SOMBRA difusa por trás (Canvas). Os widgets
    // são "chapados" (sem pílula própria) dentro de três chips discretos (esquerda / centro /
    // direita). Reserva espaço (exclusive zone) p/ as janelas do niri ficarem abaixo — o niri
    // ainda soma os `gaps` dele entre a barra e a janela; dracoGap é folga EXTRA além disso.
    readonly property real   dracoBarH: Settings.get("dracoBarH", 30)              // altura da barra
    readonly property real   dracoWidthFrac: Settings.get("dracoWidthFrac", 0.8)   // fração da largura da tela (centralizada)
    readonly property real   dracoMarginTop: Settings.get("dracoMarginTop", 0)     // folga do topo (0 = colada; > 0 arredonda também em cima)
    // modo DracoIsland: a cápsula recolhida (e a barra expandida) flutua essa distância do topo
    readonly property real   dracoIslandMarginTop: Settings.get("dracoIslandMarginTop", 8)
    readonly property real   dracoIslandW: Settings.get("dracoIslandW", 260)       // largura fixa da DracoIsland recolhida
    readonly property bool   dracoIslandOverlay: Settings.get("dracoIslandOverlay", true) // ilha sobrepõe as janelas quando recolhida
    // menu do lançador embutido na DracoIsland: metade do painel padrão (a altura é
    // calculada no LauncherMenu como metade da altura natural com a lista cheia)
    // O launcher embutido começa em metade do tamanho normal; +25% deixa a DracoIsland
    // mais confortável sem alterar a janela própria do launcher.
    readonly property real   dracoIslandMenuW: Settings.get("dracoIslandMenuW", Math.round(launcherW * 0.625))
    readonly property real   dracoIslandMenuNotesW: Settings.get("dracoIslandMenuNotesW", Math.round(launcherNotesW * 0.625))
    readonly property real   dracoGap: Settings.get("dracoGap", 0)                 // folga extra barra → janelas (além dos gaps do niri)
    readonly property real   dracoRadius: Settings.get("dracoRadius", 10)          // cantos (de baixo) da barra e dos popups flutuantes; no draco, também de TODAS as janelas (shell: windowRadius; niri: dracoRoundNiri)
    readonly property bool   dracoRoundNiri: Settings.get("dracoRoundNiri", true)  // no draco, arredonda também as janelas do NIRI: window-rule `geometry-corner-radius <dracoRadius>` + `clip-to-geometry` no theme.kdl (ThemeExport.niriContent/exportNiri)
    readonly property real   dracoPad: Settings.get("dracoPad", 6)                 // recuo interno (laterais)
    readonly property real   dracoSpacing: Settings.get("dracoSpacing", 2)         // espaço entre widgets dentro de um chip
    readonly property real   dracoChipRadius: Settings.get("dracoChipRadius", 8)   // cantos dos chips (grupos) e do hover dos widgets
    readonly property real   dracoChipPad: Settings.get("dracoChipPad", 3)         // recuo interno dos chips
    readonly property real   dracoChipOpacity: Settings.get("dracoChipOpacity", 0.7) // opacidade dos chips (0–1)
    readonly property real   dracoCapsuleH: Settings.get("dracoCapsuleH", 20)      // altura dos widgets
    readonly property real   dracoCapsulePad: Settings.get("dracoCapsulePad", 7)   // recuo interno dos widgets
    readonly property int    dracoIconSize: Settings.get("dracoIconSize", 13)
    readonly property int    dracoTextSize: Settings.get("dracoTextSize", 12)
    readonly property real   dracoTitleMaxW: Settings.get("dracoTitleMaxW", 520)   // largura máx do título da janela (corta com …)
    readonly property int    dracoWsMin: Settings.get("dracoWsMin", 3)             // mínimo de cápsulas de workspace (completa c/ fantasmas)
    readonly property real   dracoPopupGap: Settings.get("dracoPopupGap", 0)       // folga barra → popups (calendário/sistema/temperatura/menus); 0 = colados na barra, "brotando" dela como no modo devil
    // popup do YouTube Music: chaves novas com fallback nas antigas (dracoHarvPopupW/H)
    readonly property real   dracoYtmPopupW: Settings.get("dracoYtmPopupW", Settings.get("dracoHarvPopupW", 340))
    readonly property real   dracoYtmPopupH: Settings.get("dracoYtmPopupH", Settings.get("dracoHarvPopupH", 200))
    readonly property string dracoClockFormat: Settings.get("dracoClockFormat", "HH:mm")
    readonly property int    dracoAnim: Settings.get("dracoAnim", 160)             // hover/troca de estado (ms)
    readonly property int    dracoIslandAnim: Settings.get("dracoIslandAnim", 260) // DracoIsland: expandir/recolher (ms)
    readonly property real   dracoBgOpacity: Settings.get("dracoBgOpacity", 0.85)  // opacidade do fundo da barra (0–1)
    readonly property real   dracoShadowBlur: Settings.get("dracoShadowBlur", 18)  // desfoque da sombra (px; 0 = sem sombra)
    readonly property real   dracoShadowOffsetY: Settings.get("dracoShadowOffsetY", 6) // deslocamento vertical da sombra (px)
    readonly property real   dracoShadowOpacity: Settings.get("dracoShadowOpacity", 0.55) // força da sombra (0–1)
    readonly property real   dracoBorderW: Settings.get("dracoBorderW", 0)         // borda da barra (px; 0 = sem borda)
    readonly property color  dracoBg: Settings.get("dracoBg", Theme.crust)          // mesma cor da bola (Config.ball)
    readonly property color  dracoPopupBg: Qt.rgba(dracoBg.r, dracoBg.g, dracoBg.b, dracoBgOpacity)
    readonly property color  dracoBorder: Settings.get("dracoBorder", Theme.surface0)   // borda da barra (se dracoBorderW > 0) e dos popups flutuantes
    readonly property color  dracoShadow: Settings.get("dracoShadow", Theme.shadow)
    readonly property color  dracoCapsuleBg: Settings.get("dracoCapsuleBg", Theme.surface0)       // chips (grupos de widgets)
    readonly property color  dracoCapsuleHover: Settings.get("dracoCapsuleHover", Theme.surface1) // widget sob o cursor / popup aberto; pílulas de workspace
    readonly property color  dracoText: Settings.get("dracoText", Theme.text)
    readonly property color  dracoSub: Settings.get("dracoSub", Theme.subtext0)      // texto apagado (fantasmas, mudo, janela sem foco)
    readonly property color  dracoAccent: Settings.get("dracoAccent", Theme.mauve)   // workspace ativo / botão do lançador
    readonly property color  dracoAccentText: Settings.get("dracoAccentText", Theme.crust)   // texto sobre o acento
    // Visualizador CAVA da barra Draco (widgets/draco/DracoCava.qml): forma de onda estilo editor de
    // áudio — barras finas de cantos redondos ESPELHADAS no eixo horizontal, com a COR
    // variando pela amplitude (grave/baixo = frio; pico = quente). Diferente do rodapé
    // (CavaBars, área suave de uma cor só). Fica APENAS nos vãos entre o chip central e os
    // laterais (não passa por trás dos widgets): o espectro (espelhado, grave nas pontas /
    // agudo no centro) é partido ao meio — metade em cada vão, com o chip central no lugar
    // da quebra do meio.
    readonly property bool   dracoCavaEnabled: Settings.get("dracoCavaEnabled", true)
    readonly property real   dracoCavaBarFrac: Settings.get("dracoCavaBarFrac", 0.5)  // largura da barra (× slot); resto vira vão
    readonly property real   dracoCavaOpacity: Settings.get("dracoCavaOpacity", 0.9)
    readonly property real   dracoCavaFloor: Settings.get("dracoCavaFloor", 0.05)     // altura mín. (fração) — linha "viva" mesmo no silêncio
    readonly property real   dracoCavaMinW: Settings.get("dracoCavaMinW", 40)         // largura mín. do vão p/ desenhar
    // paradas do gradiente por amplitude (frio → quente); do tema do shell, sobrescrevíveis
    readonly property color  dracoCavaC0: Settings.get("dracoCavaC0", Theme.sky)      // silêncio / base
    readonly property color  dracoCavaC1: Settings.get("dracoCavaC1", Theme.blue)
    readonly property color  dracoCavaC2: Settings.get("dracoCavaC2", Theme.mauve)
    readonly property color  dracoCavaC3: Settings.get("dracoCavaC3", Theme.red)
    readonly property color  dracoCavaC4: Settings.get("dracoCavaC4", Theme.peach)    // pico
    readonly property string iconLauncher: Settings.get("iconLauncher", "")   // logo do Debian (nf-linux-debian) — botão do lançador
    readonly property string iconClock: Settings.get("iconClock", "")         // relógio (nf-fa-clock_o)
    readonly property string iconCpu: Settings.get("iconCpu", "󰘚")             // chip (nf-md-chip) — uso de CPU

    // ── Transição de modo (devil ↔ draco) ──
    // Devil→Draco: cristais afundam no chão de fora p/ dentro (modeStaggerMs entre ranks), a bola
    // por último, e só então a barra Draco desce da borda superior (dracoSlideMs). Draco→Devil: a
    // barra sobe e some, depois a bola emerge e os cristais de dentro p/ fora. Ver ShellWindow
    // (sunk/ballSinkOffset), Crystal (sinkOffset) e DracoBar (shown/panel.y).
    readonly property int  modeSinkMs: Settings.get("modeSinkMs", 280)        // afundar/emergir de cada peça (ms)
    readonly property int  modeStaggerMs: Settings.get("modeStaggerMs", 60)   // escalonamento entre ranks de cristais (ms)
    readonly property int  dracoSlideMs: Settings.get("dracoSlideMs", 320)    // barra Draco deslizando do/para o topo (ms)
    // duração total do afundar/emergir com n cristais: (ranks por lado + a bola) escalonados + a animação
    // O último cristal usa no máximo `ranks * modeStaggerMs`; a bola também
    // termina nesse mesmo instante. Não há um escalonamento adicional depois
    // dela, então somá-lo criava uma pausa visível antes da DracoBar entrar.
    function modeSinkTotal(n) { return Math.ceil(n / 2) * modeStaggerMs + modeSinkMs }

    // ── Fontes (px) ─────────────────────────────────────
    readonly property int  crystalIconSize: Settings.get("crystalIconSize", 13)
    readonly property int  ballNumberSize: Settings.get("ballNumberSize", 18)
    readonly property int  layoutTextSize: Settings.get("layoutTextSize", 12)   // texto dos sliders de áudio

    // ── Cores (semânticas → paleta em Theme.qml; override por nome do componente) ──
    readonly property color ball: Settings.get("ball", Theme.crust)
    readonly property color crystal: Settings.get("crystal", Theme.maroon)
    readonly property color crystalHover: Settings.get("crystalHover", Theme.red)
    readonly property color crystalIcon: Settings.get("crystalIcon", Theme.rosewater)   // ícones claros ("branco" da paleta)
    readonly property color crystalEngrave: Settings.get("crystalEngrave", Theme.mauve)  // entalhes rúnicos do cristal (nervura/arcos)
    readonly property color crystalGlow: Settings.get("crystalGlow", Theme.red)          // glow do cristal (forte no hover)
    readonly property color accent: Settings.get("accent", Theme.mauve)
    readonly property color ballText: Settings.get("ballText", Theme.red)          // nº do workspace
    readonly property color ballSigil: Settings.get("ballSigil", Theme.dimGreen)   // sigilo (pentáculo) gravado na bola
    readonly property color dotActive: Settings.get("dotActive", Theme.red)         // arco do workspace atual
    readonly property color dotUrgent: Settings.get("dotUrgent", Theme.peach)        // urgente
    readonly property color dotOccupied: Settings.get("dotOccupied", Theme.maroon)    // ocupado
    readonly property color dotEmpty: Settings.get("dotEmpty", Theme.surface1)     // vazio

    // ── Tempos (ms) ─────────────────────────────────────
    readonly property int  ballAnim: Settings.get("ballAnim", 220)
    readonly property int  dotTravelMs: Settings.get("dotTravelMs", 200)         // velocidade da animação do anel de workspaces (ms POR ARCO; maior = mais lento)
    readonly property int  crystalRiseAnim: Settings.get("crystalRiseAnim", 260)       // emersão do cristal a partir do chão
    readonly property int  crystalOpacityAnim: Settings.get("crystalOpacityAnim", 150)
    readonly property int  crystalScaleAnim: Settings.get("crystalScaleAnim", 130)
    readonly property int  crystalFillAnim: Settings.get("crystalFillAnim", 340)      // subida do brilho base→ponta no hover
    readonly property int  crystalPulseTime: Settings.get("crystalPulseTime", 620)    // meio-período do pulso do glow no hover
    readonly property int  layoutAnim: Settings.get("layoutAnim", 180)   // sliders de áudio
    readonly property int  hoverCloseMs: Settings.get("hoverCloseMs", 130)
    readonly property int  selectMs: Settings.get("selectMs", 200)
}
