import Quickshell
import Quickshell.Wayland
import QtQuick
import "root:/services"   // LauncherService
import "root:/menus"      // LauncherMenu (painel reutilizável)
import "root:/"           // Config

// Janela do lançador próprio (overlay no monitor focado). O painel em si vive
// em menus/LauncherMenu.qml, compartilhado com o menu embutido na DracoIsland da Draco
// Bar. No modo DracoIsland esta janela fica DESATIVADA: o launcher abre dentro da DracoIsland.
PanelWindow {
    id: win
    property var niri   // NiriService, p/ achar o monitor focado

    // no draco-DracoIsland o menu é embutido na barra; a janela só serve ao modo barra/devil
    readonly property bool enabledLauncher: !Config.isDracoIsland

    // ── Animação de abrir/fechar ────────────────────────
    // `reveal` anima 0↔1 seguindo LauncherService.open; a janela só some de fato
    // quando o fade-out termina (senão o Wayland destruiria a surface na hora).
    property real reveal: (LauncherService.open && enabledLauncher) ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: Config.launcherAnim; easing.type: Easing.OutCubic } }
    visible: enabledLauncher && (LauncherService.open || reveal > 0.001)

    // monitor focado NO MOMENTO DE ABRIR (fallback: o primeiro), travado numa
    // property — igual à SettingsWindow: um binding vivo em `niri.monitors` faria
    // a janela seguir o mouse p/ o outro monitor. O latch acontece no
    // onIsOpenChanged, antes do fade-in terminar.
    property var openScreen: null
    screen: openScreen ?? (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null)

    WlrLayershell.layer: WlrLayer.Overlay
    // solta o teclado assim que começa a fechar (não espera o fade-out)
    WlrLayershell.keyboardFocus: (enabledLauncher && LauncherService.open)
        ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    // Ignore (não `exclusiveZone: 0`): com zona 0 o niri EMPURRA a surface p/ fora da zona
    // exclusiva da barra Draco — o escurecido não cobria a faixa do topo (barra + laterais).
    // Ignore = ocupa o output inteiro, passando por baixo da barra. No devil não há zona a
    // ignorar, então não muda nada.
    exclusionMode: ExclusionMode.Ignore

    readonly property bool isOpen: LauncherService.open
    onIsOpenChanged: {
        if (!isOpen || !enabledLauncher) return
        // trava o monitor focado agora; não muda mais enquanto aberto
        const mons = niri ? (niri.monitors ?? []) : []
        const act = mons.find(m => m.active)
        const scr = act ? Quickshell.screens.find(sc => sc.name === act.name) : undefined
        openScreen = scr ?? (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null)
    }

    LauncherMenu {
        anchors.fill: parent
        reveal: win.reveal
        active: win.enabledLauncher
    }
}
