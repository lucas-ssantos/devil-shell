import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import Quickshell.Io
import QtQuick
import "root:/capsules/draco"   // DracoCapsule
import "root:/widgets/draco"    // DracoCava
import "root:/popups"           // CalendarPopup, TempPopup, RamPopup, YouTubeMusicPopup, TranslatePopup
import "root:/menus"            // TrayMenu, AudioDevices
import "root:/services"         // AudioService, CaptureService, IdleService, LauncherService, MediaService, SensorsService, Settings
import "root:/"                 // Config (raiz)

// Barra do modo DRACO (uma por monitor): substitui bola/cristais/cápsulas por uma barra
// no topo, estilo Noctalia — ocupa uma fração da largura da tela (centralizada), fundo
// translúcido e uma SOMBRA difusa por trás — e reserva espaço (exclusive zone) p/ as
// janelas do niri ficarem abaixo dela; o niri ainda soma os `gaps` dele entre a barra e a
// janela (Config.dracoGap é folga EXTRA).
//
// O modo `draco` é sempre a barra completa. O modo `dracoIsland` é somente a cápsula recolhida;
// seus indicadores não recebem input e um clique esquerdo entra no modo Draco.
// Os widgets são "chapados" (sem pílula própria) dentro de três chips discretos:
//   Esquerda: lançador · relógio (popup do calendário) · recursos RAM/CPU (popup do
//             sistema) · temperatura da CPU (popup de temperaturas)
//   Centro:   título da janela FOCADA da sessão (igual nos dois monitores, com o ícone do
//             app); sem nenhuma janela focada, as pílulas dos workspaces DESTE monitor
//             (clique troca; mín. Config.dracoWsMin)
//   Direita:  saída/microfone (esquerdo = mudo, scroll = volume, direito = dispositivos) ·
//             gravação de tela DESTE monitor · lock/idle (lâmpada) · configurações · bandeja
//             (esquerdo = foca a janela do app, direito = menu do app)
// Scroll no fundo da barra troca o workspace deste monitor (wrap 1↔N), como na bola.
// Só existe (visible) nos modos Draco e DracoIsland; fora disso não reserva espaço nenhum.
PanelWindow {
    id: bar
    property var modelData      // a screen (monitor)
    property var niri           // NiriService
    property var levels: []     // níveis do CavaService (mini-visualizador nos vãos da barra)
    property int menuCount: 0   // nº de cristais do modo devil (p/ esperar o afundar deles antes de entrar)

    // ── Modo DRACOISLAND ──
    // A DracoIsland é um modo próprio, não uma variação interativa da DracoBar.
    readonly property bool dracoIslandMode: Config.isDracoIsland
    property bool dracoIslandExpanded: false   // barra inteira (esquerdo)
    // largura do editor de notas dentro do menu (o LauncherMenu avisa quando entra/sai)
    property bool dracoIslandMenuNotesFull: false
    readonly property bool dracoIslandMenuOpen: bar.dracoIslandMode && LauncherService.open
        && LauncherService.openScreenName === bar.modelData.name
    readonly property bool dracoIslandCollapsed: dracoIslandMode && !dracoIslandExpanded && !dracoIslandMenuOpen
    readonly property bool fullscreenOnMonitor: dracoIslandMode && niri && modelData
        ? niri.outputHasFullscreen(modelData.name, modelData.width, modelData.height) : false
    readonly property bool islandOverlay: dracoIslandMode && Config.dracoIslandOverlay && !fullscreenOnMonitor
    readonly property bool islandSuppressed: dracoIslandMode && fullscreenOnMonitor
    // A ilha overlay nunca reserva espaço no layout do Niri. Isso precisa depender
    // apenas do modo/configuração, não da largura da ilha nem de popups.
    readonly property bool islandNeedsSpace: !dracoIslandMode || !islandOverlay
    property bool modeTransitioning: false
    // Ao sair para o Devil, a ilha não deve morphar para a largura da DracoBar:
    // ela apenas desliza para cima, mantendo a largura congelada até desaparecer.
    property bool leavingToDevil: false
    onFullscreenOnMonitorChanged: {
        if (fullscreenOnMonitor) {
            closePopups()
            dracoIslandExpanded = false
            LauncherService.hide()
            visible = false
        } else if (!Config.isDevil) {
            visible = true
        }
    }
    // no modo DracoIsland a barra flutua; no modo barra continua valendo dracoMarginTop
    readonly property real topInset: dracoIslandMode ? Config.dracoIslandMarginTop : Config.dracoMarginTop
    // os chips só aparecem quando a barra já cresceu quase toda (evita conteúdo
    // transbordando a cápsula durante a expansão)
    readonly property bool contentReveal: !modeTransitioning && !dracoIslandAnimating
        && !dracoIslandCollapsed && !dracoIslandMenuOpen
        && (!dracoIslandMode || panel.width >= panel.fullW * 0.85)
    // enquanto a DracoIsland está aberta (barra ou menu) ou há popup, a surface cobre a
    // tela inteira p/ capturar o clique FORA da barra. Só depois que a animação
    // termina: durante o morph a surface fica do tamanho do menu/barra.
    readonly property bool captureOutside: bar.popupOpen
        || ((bar.dracoIslandExpanded || bar.dracoIslandMenuOpen) && bar.dracoIslandSettled)
    // true durante a animação de largura: esconde a sombra (Canvas) e deixa só o
    // corpo em Rectangle, que redimensiona barato. Ao terminar, a sombra volta.
    property bool dracoIslandAnimating: false
    property bool dracoIslandSettled: false
    // morph do menu: a surface precisa cobrir a altura do menu (senão a lista é
    // cortada). Fica em tela cheia até o fim da animação p/ não redimensionar
    // a surface no meio dela; depois `captureOutside` assume.
    property bool dracoIslandMenuMorphing: false
    // conteúdo do menu só surge no fim da expansão (seja crescendo da cápsula,
    // seja encolhendo da barra inteira); fica visível enquanto aberto, inclusive
    // quando o editor de notas muda a largura.
    property bool dracoIslandMenuContentReveal: false
    Timer {
        id: dracoIslandMenuRevealTimer
        interval: Math.max(0, Config.dracoIslandAnim - 60)
        onTriggered: bar.dracoIslandMenuContentReveal = bar.dracoIslandMenuOpen
    }
    Timer {
        id: dracoIslandSettleTimer
        interval: Config.dracoIslandAnim + 40
        onTriggered: {
            bar.dracoIslandAnimating = false
            bar.dracoIslandMenuMorphing = false
            bar.dracoIslandSettled = bar.dracoIslandExpanded || bar.dracoIslandMenuOpen
        }
    }
    property bool pendingYtmPopup: false
    Timer {
        id: ytmAfterLauncherTimer
        interval: Config.dracoIslandAnim + 40
        onTriggered: {
            if (!bar.pendingYtmPopup) return
            bar.pendingYtmPopup = false
            bar.toggleYtmPopup()
        }
    }
    function beginDracoIslandMorph() {
        if (!bar.shown || (Config.isDevil)) return false
        bar.dracoIslandAnimating = true
        bar.dracoIslandSettled = false
        dracoIslandSettleTimer.restart()
        return true
    }
    function beginMenuMorph() {
        if (!bar.beginDracoIslandMorph()) return
        bar.dracoIslandMenuMorphing = true
    }

    // A DracoIsland só captura o teclado enquanto o launcher embutido está aberto.
    property bool dracoIslandKeyboardReleasing: false
    Timer {
        id: dracoIslandKeyboardReleaseTimer
        interval: 80
        onTriggered: bar.dracoIslandKeyboardReleasing = false
    }
    function releaseDracoIslandKeyboard() {
        if (!dracoIslandMode) return
        dracoIslandKeyboardReleasing = true
        dracoIslandKeyboardReleaseTimer.restart()
    }

    function setDracoIslandExpanded(v) {
        if (!dracoIslandMode) { dracoIslandExpanded = false; return }
        if (dracoIslandExpanded === v) return
        if (v) {
            dracoIslandKeyboardReleaseTimer.stop()
            dracoIslandKeyboardReleasing = false
            if (dracoIslandMenuOpen) LauncherService.hide()   // a barra inteira fecha o menu
        } else {
            closePopups()
            releaseDracoIslandKeyboard()
        }
        dracoIslandExpanded = v
    }
    function toggleDracoIsland() { setDracoIslandExpanded(!dracoIslandExpanded) }
    // menu do lançador embutido (direito na DracoIsland / botão do lançador)
    function openDracoIslandMenu() {
        if (!dracoIslandMode) { LauncherService.show(); return }
        if (dracoIslandExpanded) setDracoIslandExpanded(false)
        beginMenuMorph()
        LauncherService.show(modelData.name)
    }
    function closeDracoIslandMenu() {
        if (!dracoIslandMenuOpen) return
        beginMenuMorph()
        LauncherService.hide()
    }
    function toggleDracoIslandMenu() {
        if (dracoIslandMenuOpen) closeDracoIslandMenu()
        else openDracoIslandMenu()
    }
    onDracoIslandMenuOpenChanged: {
        // abre/fecha por qualquer caminho (botão, ESC, app lançado, IPC…): garante
        // o estado de animação e a surface alta antes do primeiro frame
        if (bar.dracoIslandMenuOpen) {
            if (bar.dracoIslandExpanded) bar.setDracoIslandExpanded(false)
            bar.dracoIslandMenuContentReveal = false
            dracoIslandMenuRevealTimer.restart()
        } else {
            dracoIslandMenuRevealTimer.stop()
            bar.dracoIslandMenuContentReveal = false
            bar.releaseDracoIslandKeyboard()
        }
        bar.beginMenuMorph()
    }
    // IPC / atalho sem tela: a barra do monitor focado reivindica o menu
    readonly property bool isFocusedMonitor: {
        const mons = bar.niri ? (bar.niri.monitors ?? []) : []
        const act = mons.find(m => m.active)
        if (act) return act.name === bar.modelData.name
        return Quickshell.screens.length > 0
            && Quickshell.screens[0].name === bar.modelData.name
    }
    Connections {
        target: LauncherService
        function onOpenChanged() {
            if (!LauncherService.open) return
            if (LauncherService.openScreenName === "" && bar.isFocusedMonitor
                && (Config.isDraco || Config.isDracoIsland))
                LauncherService.openScreenName = bar.modelData.name
        }
    }
    Connections {
        target: LauncherService
        function onCommandSeqChanged() {
            if (!bar.isFocusedMonitor || (!Config.isDraco && !Config.isDracoIsland)) return
            const command = LauncherService.pendingCommand
            // Conteúdo de widgets e menus não deve sair do LauncherMenu em um
            // PopupWindow solto. A seleção permanece no launcher; estas ações são
            // encaminhadas para a barra.
            if (command === "/record") {
                CaptureService.toggleRecording(bar.modelData.name)
                LauncherService.setCommandStatus(CaptureService.recording
                    ? "Gravação iniciada" : "Gravação parada")
            } else if (command === "/musica") {
                bar.openYtmPopupAfterLauncher()
            }
        }
    }
    // O atalho global Mod+Ctrl+X chega pelo niri sem saber qual monitor deve agir.
    // O contador permite que a troca DracoBar ↔ DracoIsland aconteça sem foco na surface.
    Connections {
        target: ModeService
        function onDracoIslandExpandSeqChanged() {
            if (bar.isFocusedMonitor && Config.isDraco)
                bar.setDracoIslandExpanded(true)
        }
    }
    // qualquer troca de largura (expandir/recolher ou trocar o formato) passa pelo estado
    // "animando": corpo em Rectangle, sem sombra; a sombra e a captura de clique fora só
    // entram quando a animação termina.
    onDracoIslandExpandedChanged: {
        if (!bar.shown || !Config.isDraco) return
        bar.beginDracoIslandMorph()
        if (bar.dracoIslandExpanded) Qt.callLater(() => keyCatcher.forceActiveFocus())
    }
    // trocou barra ↔ DracoIsland: recolhe (o binding de width anima até o novo tamanho)
    onDracoIslandModeChanged: {
        bar.setDracoIslandExpanded(false)
        if (LauncherService.open) LauncherService.hide()
        if (!bar.shown || Config.isDevil) return
        // O binding de dracoIslandCollapsed já mudou neste ponto; marque o morph
        // explicitamente para esconder a sombra e sincronizar a captura da surface.
        bar.beginDracoIslandMorph()
    }

    screen: modelData
    // visibilidade gerida pela TRANSIÇÃO de modo (ver abaixo)
    visible: false
    WlrLayershell.layer: WlrLayer.Top
    // Popup/menu aberto = Exclusive (o ESC e o teclado do menu precisam dele). Modo DracoIsland =
    // OnDemand: só recebe teclado depois de um clique na própria barra (o clique que
    // expande), então o ESC recolhe sem prender o teclado dos apps no uso normal.
    WlrLayershell.keyboardFocus: (bar.popupOpen || bar.dracoIslandMenuOpen)
        ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    // a surface vai de ponta a ponta no topo: a barra (fração da largura) fica centralizada
    // dentro dela e a sombra cabe nas laterais/embaixo. Começa na BORDA da tela (sem margem)
    // p/ a barra poder deslizar de lá; a folga do topo (se houver) é desenhada dentro.
    anchors { top: true; left: true; right: true }
    // faixa extra p/ a sombra (embaixo): desfoque + deslocamento
    readonly property real shadowPad: Config.dracoShadowBlur > 0 ? Config.dracoShadowBlur + Config.dracoShadowOffsetY + 2 : 0
    readonly property real barSurfaceH: bar.topInset + Config.dracoBarH + shadowPad
    // com popup/menu aberto OU DracoIsland expandida a surface cresce até a tela inteira p/ capturar
    // o clique FORA (o niri não fecha sozinho xdg_popup de uma layer-shell); fechado, volta a
    // ser só a barra. Durante o morph do menu já fica cheia (a lista precisa caber).
    implicitHeight: ((bar.captureOutside || bar.dracoIslandMenuOpen || bar.dracoIslandMenuMorphing)
                     && bar.screen) ? bar.screen.height : bar.barSurfaceH
    // reserva folga do topo + barra + folga extra enquanto a barra está em cena (shown); a zona
    // cai junto com o deslizar de saída → as janelas do niri voltam a subir. Escondida → nada.
    // A faixa da sombra NÃO é reservada: ela cai sobre o gap/janelas, como uma sombra de verdade.
    exclusionMode: ExclusionMode.Normal
    // Não altere a zona exclusiva ao expandir a ilha ou abrir um popup: qualquer
    // mudança aqui faz o Niri redimensionar/reposicionar as janelas tiled.
    exclusiveZone: shown && !islandSuppressed && bar.islandNeedsSpace
        ? Math.round(bar.topInset + Config.dracoBarH + Config.dracoGap) : 0
    // só a barra recebe input; as laterais e a faixa da sombra são click-through.
    // Com popup aberto, a surface inteira vira catcher (clique fora fecha — ver o
    // MouseArea de fundo logo abaixo do `panel`).
    mask: Region {
        x: bar.captureOutside ? 0 : Math.round(panel.x)
        y: bar.captureOutside ? 0 : Math.round(panel.y)
        width: bar.islandSuppressed ? 0 : (bar.captureOutside ? bar.width : Math.round(panel.width))
        height: bar.islandSuppressed ? 0 : (bar.captureOutside ? bar.height : Math.round(panel.height))
    }

    // ── Transição de modo (Devil ↔ Draco/DracoIsland) ──
    // Ao sair do Devil, espera a bola/cristais afundarem e entra pela borda superior.
    property bool shown: false
    property bool entering: false   // sentido do deslize em curso (setado ANTES de `shown`, p/ o easing)
    Component.onCompleted: if (!Config.isDevil) visible = true
    // entrar: mostra a janela e só COMEÇA o deslize quando a surface estiver mapeada de fato
    // (backingWindowVisible) — senão a animação roda no vazio e a barra já aparece no lugar
    Timer {
        id: enterTimer
        interval: Config.modeSinkTotal(bar.menuCount)
        onTriggered: if (!bar.fullscreenOnMonitor) bar.visible = true
    }
    Timer {
        id: enterStartTimer
        interval: 40
        onTriggered: {
            bar.entering = true
            bar.shown = true
            modeTransitionEndTimer.restart()
        }
    }
    Timer {
        id: modeTransitionEndTimer
        interval: Config.dracoSlideMs
        onTriggered: bar.modeTransitioning = false
    }
    Timer {
        id: leaveTimer
        interval: Config.dracoSlideMs + 40
        onTriggered: {
            bar.visible = false
            bar.modeTransitioning = false
        }
    }
    onBackingWindowVisibleChanged: if (backingWindowVisible && !shown && !Config.isDevil) enterStartTimer.restart()
    Connections {
        target: Config
        function onShellModeChanged() {
            if (!Config.isDevil) {
                bar.leavingToDevil = false
                bar.modeTransitioning = Config.isDraco
                leaveTimer.stop()
                modeTransitionEndTimer.stop()
                enterTimer.stop()
                enterStartTimer.stop()
                bar.dracoIslandExpanded = false
                if (Config.isDracoIsland && LauncherService.open) LauncherService.hide()
                if (bar.visible && bar.backingWindowVisible) {
                    bar.shown = true
                    if (Config.isDraco) enterStartTimer.restart()
                }
                else enterTimer.restart()
            } else {
                bar.leavingToDevil = true
                bar.modeTransitioning = true
                enterTimer.stop(); enterStartTimer.stop(); modeTransitionEndTimer.stop()
                dracoIslandSettleTimer.stop()
                bar.dracoIslandAnimating = false
                bar.dracoIslandMenuMorphing = false
                bar.dracoIslandSettled = false
                bar.closePopups(); trayMenu.visible = false; audioDevices.visible = false
                bar.dracoIslandExpanded = false
                bar.entering = false; bar.shown = false
                leaveTimer.restart()
            }
        }
    }

    // ── Estado do niri p/ ESTE monitor ──
    readonly property var monData: (niri && modelData) ? niri.monitorByName(modelData.name) : null
    readonly property var tags: (monData && monData.tags) ? monData.tags : []
    readonly property int activeTag: {
        for (let i = 0; i < tags.length; i++)
            if (tags[i].is_active) return tags[i].index
        return 0
    }
    // pílulas de workspace: os reais + "fantasmas" até Config.dracoWsMin (só visuais)
    readonly property var wsList: {
        const out = tags.slice()
        for (let i = out.length; i < Config.dracoWsMin; i++)
            out.push({ index: i + 1, id: -1, is_active: false, is_urgent: false, client_count: 0, ghost: true })
        return out
    }
    // janela com o foco da SESSÃO (NiriService.focusedWin) — a mesma nos dois monitores, não
    // a janela ativa do workspace deste monitor especificamente
    readonly property var activeWin: niri ? niri.focusedWin : null
    readonly property bool hasWin: activeWin !== null
    // ícone do app pela .desktop (heurística do Quickshell); "" se não achar
    readonly property string appIcon: {
        if (!activeWin || !activeWin.appId) return ""
        const e = DesktopEntries.heuristicLookup(activeWin.appId)
        return (e && e.icon) ? Quickshell.iconPath(e.icon, true) : ""
    }
    // troca de workspace por scroll (só entre os reais, wrap 1↔N)
    function switchWorkspace(dir) {
        const total = tags.length
        if (total === 0 || !niri) return
        const cur = activeTag > 0 ? activeTag : 1
        const next = ((cur - 1 + dir + total) % total) + 1
        if (next !== cur) niri.focusWorkspaceOn(modelData.name, next)
    }

    // relógio: precisão de segundos só se o formato mostrar segundos
    SystemClock {
        id: sysClock
        precision: Config.dracoClockFormat.indexOf("s") >= 0 ? SystemClock.Seconds : SystemClock.Minutes
    }

    // ── Popups (brotam abaixo do widget que os abre, centralizados nele) ──
    // ponto de ancoragem: centro da cápsula principal, limitado à largura da barra
    // para que popups largos não ultrapassem suas bordas.
    function anchorOf(capsule, popup) {
        const p = capsule.mapToItem(panel, capsule.width / 2, 0)
        const halfPopup = popup.implicitWidth / 2
        const fits = popup.implicitWidth <= panel.width
        const minX = fits ? panel.x + halfPopup : panel.x + panel.width / 2
        const maxX = fits ? panel.x + panel.width - halfPopup : minX
        return {
            x: Math.max(minX, Math.min(maxX, panel.x + p.x)),
            y: panel.y + panel.height
        }
    }
    function popupTouchesEdge(side) {
        const popups = [calendarPopup, tempPopup, ramPopup, ytmPopup, trayMenu, audioDevices, translatePopup]
        for (let i = 0; i < popups.length; i++) {
            const popup = popups[i]
            if (!popup.visible) continue
            const left = popup.px - popup.implicitWidth / 2
            const right = left + popup.implicitWidth
            if (side === "left" && left <= panel.x + 1) return true
            if (side === "right" && right >= panel.x + panel.width - 1) return true
        }
        return false
    }
    readonly property bool popupOpen: calendarPopup.visible || tempPopup.visible || ramPopup.visible
                                     || ytmPopup.visible || trayMenu.visible || audioDevices.visible
                                     || translatePopup.visible
    function closePopups(exceptPopup) {
        if (calendarPopup !== exceptPopup) calendarPopup.close()
        if (tempPopup !== exceptPopup) tempPopup.close()
        if (ramPopup !== exceptPopup) ramPopup.close()
        if (ytmPopup !== exceptPopup) ytmPopup.close()
        if (trayMenu !== exceptPopup) trayMenu.close()
        if (audioDevices !== exceptPopup) audioDevices.visible = false
        if (translatePopup !== exceptPopup) translatePopup.visible = false
    }
    function togglePopup(popup) {
        const wasOpen = popup.visible
        closePopups(popup)
        if (!wasOpen) { const a = anchorOf(leftChip, popup); popup.openAt(a.x, a.y) }
        else popup.close()
    }
    // O clique-direito que fecha o popup de dispositivos QUEBRA o grabFocus dele (o niri
    // some com a superfície) e ainda é reentregue ao widget — sem guarda, esse 2º evento
    // cairia aqui de novo com `audioDevices.visible` já falso e REABRIRIA o popup. Guardamos
    // quando/qual dispositivo fechou por último: um novo toggle do MESMO tipo logo em
    // seguida (mesma ação de clique) apenas mantém fechado; de outro tipo ainda troca.
    property double audioClosedAt: 0
    property string audioClosedKind: ""
    Connections {
        target: audioDevices
        function onVisibleChanged() {
            if (!audioDevices.visible) { bar.audioClosedAt = Date.now(); bar.audioClosedKind = audioDevices.kind }
        }
    }
    function toggleDevices(kind) {
        const justClosedSame = bar.audioClosedKind === kind && (Date.now() - bar.audioClosedAt) < 250
        if ((audioDevices.visible && audioDevices.kind === kind) || justClosedSame) {
            audioDevices.visible = false
            return
        }
        closePopups(audioDevices)
        const a = anchorOf(rightChip, audioDevices)
        audioDevices.openAt(kind, a.x, a.y)
    }
    function openTrayCommand(names) {
        const wanted = names.map(name => name.toLowerCase())
        const items = SystemTray.items.values
        for (let i = 0; i < items.length; i++) {
            const item = items[i]
            const text = ((item.id || "") + " " + (item.title || "") + " "
                         + (item.tooltip || "")).toLowerCase()
            if (!wanted.some(name => text.indexOf(name) >= 0)) continue
            if (!item.menu) {
                console.warn("O aplicativo está aberto, mas não oferece menu na bandeja:",
                    item.id || item.title || wanted[0])
                return
            }
            closePopups(trayMenu)
            const a = anchorOf(rightChip, trayMenu)
            trayMenu.openAt(item, a.x, a.y)
            return
        }
        console.warn("Aplicativo não está aberto na bandeja:", wanted.join(", "))
    }
    function openTrayMenu(item, anchorItem) {
        if (!item || !item.menu) return
        closePopups(trayMenu)
        if (bar.dracoIslandCollapsed) {
            trayMenu.openAt(item, panel.x + panel.width / 2, panel.y + panel.height)
            return
        }
        const p = anchorItem.mapToItem(panel, anchorItem.width / 2, anchorItem.height)
        trayMenu.openAt(item, panel.x + p.x, panel.y + p.y)
    }
    function toggleYtmPopup() {
        if (ytmPopup.visible) {
            ytmPopup.close()
            return
        }

        closePopups(ytmPopup)
        ytmPopup.openAt(panel.x + panel.width / 2, panel.y + panel.height)
        // Só abre uma aba se não houver nenhuma do YTM (o serviço consulta o
        // estado da ponte/MPRIS antes de lançar o navegador).
        MediaService.startYtmIfNeeded()
    }
    function openYtmPopupAfterLauncher() {
        if (bar.dracoIslandMenuOpen) {
            bar.pendingYtmPopup = true
            bar.closeDracoIslandMenu()
            ytmAfterLauncherTimer.restart()
        } else {
            LauncherService.hide()
            Qt.callLater(() => bar.toggleYtmPopup())
        }
    }
    function toggleTranslation() {
        if (Date.now() - bar.translationClosedAt < 250) {
            translatePopup.visible = false
            return
        }
        const wasOpen = translatePopup.visible
        closePopups(translatePopup)
        if (wasOpen) translatePopup.visible = false
        else { const a = anchorOf(settingsCap, translatePopup); translatePopup.openAt(a.x, a.y) }
    }
    property double translationClosedAt: 0
    Connections {
        target: translatePopup
        function onVisibleChanged() {
            if (!translatePopup.visible) bar.translationClosedAt = Date.now()
        }
    }
    CalendarPopup { id: calendarPopup; ctx: bar; floating: true }
    TempPopup     { id: tempPopup;     ctx: bar; floating: true }
    RamPopup      { id: ramPopup;      ctx: bar; floating: true }
    YouTubeMusicPopup { id: ytmPopup;  ctx: bar }
    TrayMenu      { id: trayMenu;      ctx: bar; below: true }
    AudioDevices  { id: audioDevices;  ctx: bar; below: true }
    TranslatePopup { id: translatePopup; ctx: bar; below: true }

    // ── Fechar por clique FORA / ESC ──
    // Os PopupWindow usam `grabFocus`, mas o niri não trata esse grab em popups de uma
    // layer-shell: nem o clique fora fecha nem o teclado chega neles. Com popup aberto,
    // DracoIsland expandida ou menu aberto a surface da barra cobre a tela (ver `implicitHeight`/`mask`)
    // e este MouseArea de fundo captura o clique fora — fica atrás do `panel`, então clique
    // nos widgets continua chegando neles normalmente.
    MouseArea {
        anchors.fill: parent
        z: -1
        enabled: bar.captureOutside
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: {
            if (bar.popupOpen) bar.closePopups()
            if (bar.dracoIslandMenuOpen) bar.closeDracoIslandMenu()          // clique fora = fecha o menu
            else if (bar.dracoIslandExpanded) bar.setDracoIslandExpanded(false)   // clique fora = recolhe
        }
    }
    // ESC fecha os popups/menu; sem nada aberto, recolhe a DracoIsland. O foco de teclado OnDemand
    // é entregue pelo clique que abriu a DracoIsland (ver `WlrLayershell.keyboardFocus`).
    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: bar.popupOpen || bar.dracoIslandExpanded || bar.dracoIslandMenuOpen
        Keys.onEscapePressed: {
            if (bar.popupOpen) bar.closePopups()
            else if (bar.dracoIslandMenuOpen && LauncherService.panel !== "") {
                dracoIslandMenu.returnToLauncher()
            } else if (bar.dracoIslandMenuOpen) bar.closeDracoIslandMenu()
            else if (bar.dracoIslandExpanded) bar.setDracoIslandExpanded(false)
        }
    }

    // chip: fundo discreto de um GRUPO de widgets (esquerda / centro / direita); os filhos
    // declarados dentro dele caem na Row interna
    component Chip: Rectangle {
        default property alias content: chipRow.data
        property bool revealed: true   // modo DracoIsland: só quando a barra já está aberta
        implicitWidth: chipRow.implicitWidth + 2 * Config.dracoChipPad
        implicitHeight: Config.dracoCapsuleH + 2 * Config.dracoChipPad
        radius: Config.dracoChipRadius
        color: Qt.rgba(Config.dracoCapsuleBg.r, Config.dracoCapsuleBg.g, Config.dracoCapsuleBg.b, Config.dracoChipOpacity)
        opacity: revealed ? 1 : 0
        visible: revealed
        enabled: revealed
        Behavior on opacity { NumberAnimation { duration: Config.dracoAnim } }
        Row { id: chipRow; anchors.centerIn: parent; spacing: Config.dracoSpacing }
    }

    // ── Corpo da barra ──
    Item {
        id: panel
        // largura inteira = fração da tela; recolhida (DracoIsland) = largura fixa configurável;
        // menu aberto = largura do painel do lançador (compacta, limitada à tela).
        // A largura anima no lugar (o x acompanha p/ manter o centro).
        readonly property real fullW: Math.round(bar.width * Config.dracoWidthFrac)
        readonly property real dracoIslandBaseW: Config.dracoIslandW
        readonly property real dracoIslandContentW: dracoIslandStatusRow.implicitWidth
            + dracoIslandClockText.implicitWidth + dracoIslandTrayRow.implicitWidth + 64
        readonly property real cavaPeak: {
            const values = bar.levels
            let peak = 0
            if (values) {
                for (let i = 0; i < values.length; i++)
                    peak = Math.max(peak, Number(values[i]) || 0)
            }
            return peak
        }
        readonly property bool dracoIslandCavaActive: (bar.dracoIslandCollapsed || bar.leavingToDevil)
            && Config.dracoCavaEnabled
            && cavaPeak > 0.02
        readonly property real dracoIslandW: Math.min(fullW,
            Math.max(0, Math.max(dracoIslandBaseW, dracoIslandContentW)
                * (dracoIslandCavaActive ? 2 : 1.0)))
        onDracoIslandCavaActiveChanged: {
            if (bar.shown && Config.isDraco && bar.dracoIslandCollapsed)
                bar.beginDracoIslandMorph()
        }
        readonly property real calendarW: 7 * Config.calendarCellSize
            + 2 * Config.trayMenuPad + 24
        readonly property real menuW: Math.min(bar.width - 80,
            LauncherService.panel === "calendar" ? calendarW
            : bar.dracoIslandMenuNotesFull ? Config.dracoIslandMenuNotesW : Config.dracoIslandMenuW)
        width: bar.leavingToDevil ? dracoIslandW
            : bar.dracoIslandMenuOpen ? menuW
            : (bar.dracoIslandCollapsed ? dracoIslandW : fullW)
        x: Math.round((bar.width - width) / 2)
        // altura: barra/DracoIsland = dracoBarH; menu = altura natural do conteúdo do launcher
        // (o State/Transition abaixo anima a entrada/saída; mudanças de filtro já chegam
        // animadas pela lista e atualizam direto, sem uma 2ª animação)
        height: Config.dracoBarH
        states: State {
            name: "menu"
            when: bar.dracoIslandMenuOpen
            PropertyChanges { target: panel; height: dracoIslandMenu.contentHeight }
        }
        transitions: Transition {
            NumberAnimation { properties: "height"; duration: Config.dracoIslandAnim; easing.type: Easing.InOutCubic }
        }
        // cápsula recolhida = cantos totalmente arredondados (pílula); menu = raio do
        // painel do lançador (no draco, o mesmo da barra); aberta = raio da barra.
        // Usa dracoBarH/2 (e não height/2) p/ o raio não explodir durante o morph.
        property real cornerRadius: bar.dracoIslandMenuOpen ? Config.windowRadius(Config.launcherRadius)
            : bar.dracoIslandCollapsed ? Config.dracoBarH / 2 : Config.dracoRadius
        // raios do corpo (Rectangle): acompanham a animação de cornerRadius
        readonly property real bodyTopRadius: (bar.dracoIslandCollapsed || bar.dracoIslandMenuOpen) ? cornerRadius
            : (bar.topInset > 0 ? Config.dracoRadius : 0)
        readonly property real bodyBottomRadius: (bar.dracoIslandCollapsed || bar.dracoIslandMenuOpen) ? cornerRadius
            : Config.dracoRadius
        // desliza da borda superior da tela: escondida, fica inteira (sombra incluída) acima da surface
        y: bar.shown ? bar.topInset : -(Config.dracoBarH + bar.shadowPad + 2)
        Behavior on width {
            NumberAnimation {
                duration: bar.leavingToDevil ? 0
                    : Config.isDevil ? Config.dracoSlideMs : Config.dracoIslandAnim
                easing.type: Easing.InOutCubic
            }
        }
        Behavior on cornerRadius { NumberAnimation { duration: Config.dracoIslandAnim; easing.type: Easing.InOutCubic } }
        Behavior on y { NumberAnimation { duration: Config.dracoSlideMs; easing.type: bar.entering ? Easing.OutCubic : Easing.InCubic } }

        // Sombra. O Canvas é maior que a barra (margens negativas) p/ o halo caber; a forma
        // opaca é recortada (destination-out) p/ a sombra não escurecer o fundo translúcido.
        // Fica ESCONDIDO durante a animação de largura e com o menu aberto: repintar o Canvas
        // (shadowBlur) a cada frame era o que travava a expansão; o corpo em Rectangle abaixo
        // cobre esse período.
        Canvas {
            id: bgCanvas
            anchors.fill: parent
            anchors.margins: -bar.shadowPad
            antialiasing: true
            visible: !bar.dracoIslandAnimating && !bar.dracoIslandMenuOpen
            property color sh: Config.dracoShadow
            property real  shA: Config.dracoShadowOpacity
            property real  blur: Config.dracoShadowBlur
            property real  offY: Config.dracoShadowOffsetY
            property real  rad: panel.cornerRadius
            property real topRad: (bar.dracoIslandCollapsed || bar.dracoIslandMenuOpen) ? panel.cornerRadius
                                 : (bar.topInset > 0 ? Config.dracoRadius : 0)
            property bool popupLeft: bar.popupTouchesEdge("left")
            property bool popupRight: bar.popupTouchesEdge("right")
            property bool popupOpen: bar.popupOpen
            onShChanged: if (visible) requestPaint()
            onShAChanged: if (visible) requestPaint()
            onBlurChanged: if (visible) requestPaint()
            onOffYChanged: if (visible) requestPaint()
            onRadChanged: if (visible) requestPaint()
            onTopRadChanged: if (visible) requestPaint()
            onPopupLeftChanged: if (visible) requestPaint()
            onPopupRightChanged: if (visible) requestPaint()
            onPopupOpenChanged: if (visible) requestPaint()
            onWidthChanged: if (visible) requestPaint()
            onHeightChanged: if (visible) requestPaint()
            onVisibleChanged: if (visible) requestPaint()
            Component.onCompleted: if (visible) requestPaint()

            // caminho da barra: cantos superiores `rt` e inferiores independentes
            function shape(g, x, y, w, h, rt, rbL, rbR) {
                g.beginPath()
                g.moveTo(x + rt, y)
                g.lineTo(x + w - rt, y)
                if (rt > 0) g.arcTo(x + w, y, x + w, y + rt, rt)
                g.lineTo(x + w, y + h - rbR)
                if (rbR > 0) g.arcTo(x + w, y + h, x + w - rbR, y + h, rbR)
                else g.lineTo(x + w, y + h)
                g.lineTo(x + rbL, y + h)
                if (rbL > 0) g.arcTo(x, y + h, x, y + h - rbL, rbL)
                else g.lineTo(x, y + h)
                g.lineTo(x, y + rt)
                if (rt > 0) g.arcTo(x, y, x + rt, y, rt)
                g.closePath()
            }
            onPaint: {
                const g = getContext("2d")
                g.reset()
                const p = bar.shadowPad
                const x = p, y = p, w = width - 2 * p, h = height - 2 * p
                if (w <= 0 || h <= 0) return
                if (popupOpen || blur <= 0 || shA <= 0) return
                const rbL = popupLeft ? 0 : Math.max(0, Math.min(rad, w / 2, h / 2))
                const rbR = popupRight ? 0 : Math.max(0, Math.min(rad, w / 2, h / 2))
                const rt = Math.max(0, Math.min(topRad, w / 2, h / 2))
                // sombra: forma opaca com shadow; depois a forma é recortada -> sobra só o halo
                g.save()
                g.shadowColor = Qt.rgba(sh.r, sh.g, sh.b, shA)
                g.shadowBlur = blur
                g.shadowOffsetY = offY
                g.fillStyle = "#000000"   // qualquer cor opaca: só a sombra sobrevive ao recorte
                shape(g, x, y, w, h, rt, rbL, rbR)
                g.fill()
                g.restore()
                g.globalCompositeOperation = "destination-out"
                shape(g, x, y, w, h, rt, rbL, rbR)
                g.fill()
                g.globalCompositeOperation = "source-over"
            }
        }

        // Corpo (fundo translúcido + borda). Rectangle com raio por canto: redimensionar
        // durante a animação é barato (o Canvas da sombra fica desligado até o fim).
        Rectangle {
            id: bodyRect
            anchors.fill: parent
            topLeftRadius: panel.bodyTopRadius
            topRightRadius: panel.bodyTopRadius
            bottomLeftRadius: bar.popupTouchesEdge("left") ? 0 : panel.bodyBottomRadius
            bottomRightRadius: bar.popupTouchesEdge("right") ? 0 : panel.bodyBottomRadius
            // menu aberto = mesmo fundo opaco do lançador (legibilidade); barra/DracoIsland
            // mantêm o fundo translúcido configurado
            color: bar.dracoIslandMenuOpen ? Config.launcherBg
                : Qt.rgba(Config.dracoBg.r, Config.dracoBg.g, Config.dracoBg.b, Config.dracoBgOpacity)
            border.width: bar.dracoIslandMenuOpen ? 1 : Config.dracoBorderW
            border.color: bar.dracoIslandMenuOpen ? Config.launcherBorder : Config.dracoBorder
            Behavior on color { ColorAnimation { duration: Config.dracoAnim } }
        }

        // realce discreto da cápsula recolhida (feedback de hover)
        Rectangle {
            anchors.fill: parent
            radius: panel.cornerRadius
            color: Config.dracoCapsuleHover
            opacity: !bar.leavingToDevil && bar.dracoIslandCollapsed && dracoIslandHover.hovered ? 0.35 : 0
            Behavior on opacity { NumberAnimation { duration: Config.dracoAnim } }
        }
        HoverHandler { id: dracoIslandHover }

        // scroll no fundo (e nos widgets que não consomem a roda) → workspace deste monitor.
        // Na DracoIsland, a troca de modo é feita somente pelo atalho Mod+Ctrl+X; o botão esquerdo
        // abre o launcher embutido.
        MouseArea {
            anchors.fill: parent
            enabled: !bar.leavingToDevil
            acceptedButtons: bar.popupOpen || bar.dracoIslandMode ? (Qt.LeftButton | Qt.RightButton) : Qt.NoButton
            cursorShape: bar.dracoIslandMode ? Qt.PointingHandCursor : Qt.ArrowCursor
            onWheel: (w) => { if (Config.isDraco) bar.switchWorkspace(w.angleDelta.y > 0 ? -1 : 1) }
            onClicked: (mouse) => {
                if (bar.popupOpen) {
                    bar.closePopups()
                    return
                }
                if (bar.dracoIslandMode && mouse.button === Qt.LeftButton)
                    bar.toggleDracoIslandMenu()
            }
        }

        // ══ Visualizador CAVA: forma de onda APENAS nos vãos (chip central ↔ chips laterais) ══
        // Não passa por trás dos widgets. Metade do espectro em cada vão; o chip central
        // fica no lugar da quebra do meio. Some se o vão ficar estreito demais (título de janela longo no centro).
        DracoCava {
            id: cavaLeft
            visible: Config.dracoCavaEnabled && bar.shown && bar.contentReveal && width >= Config.dracoCavaMinW
            interactive: !bar.dracoIslandMode
            levels: bar.contentReveal ? bar.levels : []
            segment: "left"
            height: parent.height
            onClicked: bar.toggleYtmPopup()
            anchors {
                left: leftChip.right; right: centerChip.left
                leftMargin: Config.dracoPad; rightMargin: Config.dracoPad
                verticalCenter: parent.verticalCenter
            }
        }
        DracoCava {
            id: cavaRight
            visible: Config.dracoCavaEnabled && bar.shown && bar.contentReveal && width >= Config.dracoCavaMinW
            interactive: !bar.dracoIslandMode
            levels: bar.contentReveal ? bar.levels : []
            segment: "right"
            height: parent.height
            onClicked: bar.toggleYtmPopup()
            anchors {
                left: centerChip.right; right: rightChip.left
                leftMargin: Config.dracoPad; rightMargin: Config.dracoPad
                verticalCenter: parent.verticalCenter
            }
        }

        // ══ Esquerda ══
        Chip {
            id: leftChip
            revealed: bar.contentReveal
            anchors { left: parent.left; leftMargin: Config.dracoPad; verticalCenter: parent.verticalCenter }

            DracoCapsule {                                   // lançador próprio
                interactive: !bar.dracoIslandMode
                icon: Config.iconLauncher
                iconColor: Config.dracoAccent
                // na DracoIsland abre o painel embutido; no Draco abre a janela própria
                active: bar.dracoIslandMenuOpen || LauncherService.open
                onClicked: {
                    if (bar.dracoIslandMode) bar.toggleDracoIslandMenu()
                    else if (Config.isDraco) LauncherService.toggle()
                }
            }
            DracoCapsule {                                   // relógio → calendário
                id: clockCap
                interactive: !bar.dracoIslandMode
                icon: Config.iconClock
                label: Qt.formatDateTime(sysClock.date, Config.dracoClockFormat)
                active: calendarPopup.visible
                onClicked: bar.togglePopup(calendarPopup)
            }
            DracoCapsule {                                   // recursos: RAM + CPU → popup do sistema
                id: resCap
                interactive: !bar.dracoIslandMode
                icon: Config.iconRam
                label: SensorsService.ramUsage
                //icon2: Config.iconCpu
                //label2: SensorsService.cpuUsage
                active: ramPopup.visible
                onClicked: bar.togglePopup(ramPopup)
            }
            DracoCapsule {                                   // temperatura da CPU → popup de temperaturas
                id: tempCap
                interactive: !bar.dracoIslandMode
                icon: Config.iconWeather
                label: SensorsService.cpuTemp
                active: tempPopup.visible
                onClicked: bar.togglePopup(tempPopup)
            }
        }

        // ══ Centro: título da janela FOCADA (igual nos 2 monitores) OU pílulas de workspaces ══
        Chip {
            id: centerChip
            revealed: bar.contentReveal
            anchors.centerIn: parent
            // o título nunca invade os chips laterais: teto = o que sobra entre os dois
            readonly property real titleMaxW: Math.max(120, Math.min(Config.dracoTitleMaxW,
                panel.width - 2 * Math.max(leftChip.width, rightChip.width) - 6 * Config.dracoPad))

            DracoCapsule {
                id: titleCap
                interactive: !bar.dracoIslandMode
                visible: bar.hasWin
                image: bar.appIcon
                label: bar.activeWin ? (bar.activeWin.title || bar.activeWin.appId || "") : ""
                labelMaxW: centerChip.titleMaxW
                textColor: Config.dracoText
                onClicked: if (bar.activeWin && bar.niri) bar.niri.focusWindow(bar.activeWin.id)
            }
            Row {
                id: wsRow
                visible: !bar.hasWin
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5
                leftPadding: 4; rightPadding: 4
                Repeater {
                    model: bar.wsList
                    delegate: Rectangle {
                        id: pill
                        required property var modelData
                        readonly property bool isActive: modelData.is_active === true
                        readonly property bool ghost: modelData.ghost === true
                        readonly property bool busy: (modelData.client_count ?? 0) > 0
                        anchors.verticalCenter: parent.verticalCenter
                        height: Config.dracoCapsuleH - 4
                        // a ativa fica alongada (pílula), as outras quase redondas
                        width: Math.max(height, num.implicitWidth + 12) + (isActive ? 14 : 0)
                        radius: height / 2
                        color: isActive ? Config.dracoAccent : Config.dracoCapsuleHover
                        opacity: (isActive || pillMA.containsMouse) ? 1.0 : 0.8
                        border.width: modelData.is_urgent ? 1 : 0
                        border.color: Config.dotUrgent
                        Behavior on width { NumberAnimation { duration: Config.dracoAnim; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: Config.dracoAnim } }
                        Text {
                            id: num
                            anchors.centerIn: parent
                            text: pill.modelData.index
                            font.pixelSize: Config.dracoTextSize
                            font.bold: pill.isActive || pill.busy
                            color: pill.isActive ? Config.dracoAccentText
                                 : pill.busy ? Config.dracoText : Config.dracoSub
                        }
                        MouseArea {
                            id: pillMA
                            anchors.fill: parent
                            enabled: !bar.dracoIslandMode
                            hoverEnabled: true
                            cursorShape: pill.ghost ? Qt.ArrowCursor : Qt.PointingHandCursor
                            onClicked: if (!pill.ghost && bar.niri) bar.niri.focusWorkspaceOn(bar.modelData.name, pill.modelData.index)
                        }
                    }
                }
            }
        }

        // ══ Direita ══
        Chip {
            id: rightChip
            revealed: bar.contentReveal
            anchors { right: parent.right; rightMargin: Config.dracoPad; verticalCenter: parent.verticalCenter }

            DracoCapsule {                                   // saída (headphone)
                id: sinkCap
                interactive: !bar.dracoIslandMode
                icon: AudioService.sinkMuted ? Config.iconOutputMuted : Config.iconOutput
                iconColor: AudioService.sinkMuted ? Config.audioMutedColor : Config.dracoText
                label: Math.round(AudioService.sinkVolume * 100) + "%"
                textColor: AudioService.sinkMuted ? Config.dracoSub : Config.dracoText
                wheelEnabled: true
                active: audioDevices.visible && audioDevices.kind === "sink"
                onClicked: AudioService.toggleSinkMute()
                onWheel: (dir) => AudioService.addSinkVolume(dir * Config.volStep)
                onRightClicked: bar.toggleDevices("sink")
            }
            DracoCapsule {                                   // microfone
                id: sourceCap
                interactive: !bar.dracoIslandMode
                icon: AudioService.sourceMuted ? Config.iconInputMuted : Config.iconInput
                iconColor: AudioService.sourceMuted ? Config.audioMutedColor : Config.dracoText
                label: Math.round(AudioService.sourceVolume * 100) + "%"
                textColor: AudioService.sourceMuted ? Config.dracoSub : Config.dracoText
                wheelEnabled: true
                active: audioDevices.visible && audioDevices.kind === "source"
                onClicked: AudioService.toggleSourceMute()
                onWheel: (dir) => AudioService.addSourceVolume(dir * Config.volStep)
                onRightClicked: bar.toggleDevices("source")
            }
            DracoCapsule {                                   // gravação de tela DESTE monitor
                interactive: !bar.dracoIslandMode
                icon: CaptureService.recording ? Config.iconRecording : Config.iconRecord
                iconColor: CaptureService.recording ? Config.captureRecColor : Config.dracoText
                onClicked: CaptureService.toggleRecording(bar.modelData.name)
            }
            DracoCapsule {                                   // lock/idle: lâmpada acesa = inibido
                interactive: !bar.dracoIslandMode
                icon: Config.iconIdle
                iconColor: IdleService.inhibited ? Config.idleOnColor : Config.dracoText
                iconOpacity: IdleService.inhibited ? 1.0 : 0.55
                onClicked: IdleService.toggle()
            }
            DracoCapsule {                                   // configurações do shell
                id: settingsCap
                interactive: !bar.dracoIslandMode
                icon: Config.iconConfig
                active: Settings.open
                onClicked: Settings.open = true
                onRightClicked: bar.toggleTranslation()
            }
            Row {                                            // bandeja (system tray): ícones chapados
                visible: SystemTray.items.values.length > 0
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                leftPadding: 5; rightPadding: 5
                Repeater {
                    model: SystemTray.items
                    delegate: Item {
                        id: trayCell
                        required property var modelData
                        width: Config.dracoIconSize + 4
                        height: Config.dracoCapsuleH
                        Image {
                            id: trayImg
                            // só aparece quando carregou (evita o ícone "quebrado" de SNIs tortos)
                            visible: status === Image.Ready
                            anchors.centerIn: parent
                            source: trayCell.modelData.icon
                            sourceSize.width: Config.dracoIconSize + 2
                            sourceSize.height: Config.dracoIconSize + 2
                            width: Config.dracoIconSize + 2
                            height: Config.dracoIconSize + 2
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }
                        Text {                               // fallback: inicial do app
                            visible: trayImg.status !== Image.Ready
                            anchors.centerIn: parent
                            text: (trayCell.modelData.title || trayCell.modelData.id || "?").charAt(0).toUpperCase()
                            font.pixelSize: Config.dracoIconSize
                            font.bold: true
                            color: Config.dracoText
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: !bar.dracoIslandMode
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (mouse) => {
                                if (mouse.button === Qt.RightButton) {
                                    if (trayMenu.visible || trayMenu.pendingOpen) { trayMenu.close(); return }   // direito de novo fecha
                                    if (trayCell.modelData.menu) {
                                        bar.closePopups(trayMenu)
                                        const a = bar.anchorOf(rightChip, trayMenu)
                                        trayMenu.openAt(trayCell.modelData, a.x, a.y)
                                    }
                                } else if (bar.niri) {
                                    bar.niri.focusTrayApp(trayCell.modelData)   // esquerdo: traz/foca a janela do app
                                }
                            }
                        }
                    }
                }
            }
        }

        // ══ DracoIsland recolhida: indicadores compactos + relógio (sem interação) ══
        Row {
            id: dracoIslandStatusRow
            anchors.right: dracoIslandClockText.left
            anchors.rightMargin: 24
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10
            visible: !bar.leavingToDevil && opacity > 0.01
            opacity: !bar.leavingToDevil && bar.dracoIslandCollapsed ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Config.dracoAnim } }

            Row {
                spacing: 4
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Config.iconRam
                    color: Config.dracoText
                    font.family: Config.iconFont
                    font.pixelSize: Config.dracoTextSize - 1
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: SensorsService.ramUsage
                    color: Config.dracoText
                    font.pixelSize: Config.dracoTextSize - 1
                    font.bold: true
                }
            }
            Row {
                spacing: 4
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Config.iconCpu
                    color: Config.dracoText
                    font.family: Config.iconFont
                    font.pixelSize: Config.dracoTextSize - 1
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: SensorsService.cpuUsage
                    color: Config.dracoText
                    font.pixelSize: Config.dracoTextSize - 1
                    font.bold: true
                    width: 30
                    horizontalAlignment: Text.AlignRight
                }
            }
        }
        Text {
            id: dracoIslandClockText
            anchors.centerIn: parent
            z: 10
            visible: !bar.leavingToDevil && opacity > 0.01
            opacity: !bar.leavingToDevil && bar.dracoIslandCollapsed ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Config.dracoAnim } }
            text: Qt.formatDateTime(sysClock.date, Config.dracoClockFormat)
            color: Config.dracoText
            font.pixelSize: Config.dracoTextSize + 1
            font.bold: true
        }
        // Ícones da bandeja à direita do relógio. Na DracoIsland continuam sendo
        // comandos: esquerdo foca/ativa o app e direito abre o menu do SNI.
        Row {
            id: dracoIslandTrayRow
            anchors.left: dracoIslandClockText.right
            anchors.leftMargin: 24
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            visible: !bar.leavingToDevil && opacity > 0.01 && SystemTray.items.values.length > 0
            opacity: !bar.leavingToDevil && bar.dracoIslandCollapsed ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Config.dracoAnim } }

            Text {
                visible: CaptureService.recording && bar.isFocusedMonitor
                anchors.verticalCenter: parent.verticalCenter
                text: Config.iconRecording
                color: Config.captureRecColor
                font.family: Config.iconFont
                font.pixelSize: Config.dracoIconSize
            }
            Repeater {
                model: SystemTray.items
                delegate: Item {
                    id: dracoIslandTrayCell
                    required property var modelData
                    width: Config.dracoIconSize + 4
                    height: Config.dracoCapsuleH

                    Image {
                        id: dracoIslandTrayImage
                        visible: status === Image.Ready
                        anchors.centerIn: parent
                        source: parent.modelData.icon
                        sourceSize.width: Config.dracoIconSize + 2
                        sourceSize.height: Config.dracoIconSize + 2
                        width: Config.dracoIconSize + 2
                        height: Config.dracoIconSize + 2
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }
                    Text {
                        visible: dracoIslandTrayImage.status !== Image.Ready
                        anchors.centerIn: parent
                        text: (parent.modelData.title || parent.modelData.id || "?").charAt(0).toUpperCase()
                        font.pixelSize: Config.dracoIconSize
                        font.bold: true
                        color: Config.dracoText
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: bar.dracoIslandCollapsed
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton) {
                                if (trayMenu.visible || trayMenu.pendingOpen) {
                                    trayMenu.close()
                                } else {
                                    bar.openTrayMenu(dracoIslandTrayCell.modelData,
                                                     dracoIslandTrayCell)
                                }
                            } else if (bar.niri) {
                                bar.niri.focusTrayApp(dracoIslandTrayCell.modelData)
                            }
                        }
                    }
                }
            }
        }
        // Os vãos laterais exibem o visualizador CAVA, mantendo RAM/CPU, relógio e tray
        // no centro da ilha.
        DracoCava {
            id: dracoIslandCavaLeft
            visible: !bar.leavingToDevil && opacity > 0.01
            interactive: true
            opacity: panel.dracoIslandCavaActive && !bar.leavingToDevil ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Config.dracoIslandAnim; easing.type: Easing.InOutCubic } }
            levels: panel.dracoIslandCavaActive && !bar.leavingToDevil ? bar.levels : []
            segment: "left"
            z: 5
            anchors {
                left: parent.left
                right: dracoIslandStatusRow.left
                leftMargin: Config.dracoPad
                rightMargin: 8
                verticalCenter: parent.verticalCenter
            }
            height: parent.height
            onClicked: bar.toggleYtmPopup()
        }
        DracoCava {
            id: dracoIslandCavaRight
            visible: !bar.leavingToDevil && opacity > 0.01
            interactive: true
            opacity: panel.dracoIslandCavaActive && !bar.leavingToDevil ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Config.dracoIslandAnim; easing.type: Easing.InOutCubic } }
            levels: panel.dracoIslandCavaActive && !bar.leavingToDevil ? bar.levels : []
            segment: "right"
            z: 5
            anchors {
                left: dracoIslandTrayRow.right
                right: parent.right
                leftMargin: 8
                rightMargin: Config.dracoPad
                verticalCenter: parent.verticalCenter
            }
            height: parent.height
            onClicked: bar.toggleYtmPopup()
        }

        // ══ Menu do lançador embutido (direito na DracoIsland / botão do lançador) ══
        // O corpo da DracoIsland cresce até o tamanho do menu; o painel em si fica transparente
        // (fundo/borda/raio vêm do bodyRect) e o conteúdo só surge no fim da expansão.
        LauncherMenu {
            id: dracoIslandMenu
            anchors.fill: parent
            z: 20
            // escondido quando fechado: o MouseArea do painel engoliria o clique na
            // cápsula; durante o morph de fechamento continua visível p/ o fade do conteúdo
            visible: !bar.leavingToDevil
                && (bar.dracoIslandMenuOpen || bar.dracoIslandMenuMorphing)
            embedded: true
            compactHeight: true   // 62,5% da altura natural; largura em Config.dracoIslandMenu*
            active: bar.dracoIslandMenuOpen
            reveal: bar.dracoIslandMenuContentReveal ? 1 : 0
            onNotesFullChanged: bar.dracoIslandMenuNotesFull = notesFull
            Component.onCompleted: bar.dracoIslandMenuNotesFull = notesFull
        }
    }
}
