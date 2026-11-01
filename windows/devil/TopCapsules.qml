import Quickshell
import Quickshell.Wayland
import QtQuick
import "root:/capsules/devil"   // Capsule, ClockCapsule
import "root:/popups"           // CalendarPopup, TempPopup, RamPopup
import "root:/services"         // MediaService
import "root:/"                 // Config (raiz)

// Janela do topo: duas cápsulas retráteis, MESMA largura (Config.capsuleW). Esquerda
// (10% da margem esq.) = mídia (MPRIS, texto rolando quando não cabe); direita (10% da
// margem dir.) = indicador de RAM (botão que abre popup com RAM/Processamento/VRAM) +
// data/hora (botão do calendário, ao centro) + indicador de CPU (botão que abre o
// popup com CPU/GPU/local). Camada Top; só as duas zonas das cápsulas recebem mouse (o
// resto do topo fica click-through).
PanelWindow {
    id: bar
    property var modelData

    screen: modelData
    // modo draco: some na hora (só o peek está visível); ao voltar ao devil, espera a barra
    // Draco recolher (dracoSlideMs) — senão a surface nasceria empurrada pela zona exclusiva dela
    visible: false
    property bool modeEntering: false
    Component.onCompleted: {
        modeEntering = false
        visible = Config.isDevil
    }
    Timer {
        id: modeShowTimer
        interval: Config.dracoSlideMs
        onTriggered: {
            if (!Config.isDevil) return
            bar.visible = true
            modeEnterStartTimer.restart()
        }
    }
    Timer {
        id: modeEnterStartTimer
        interval: 40
        onTriggered: bar.modeEntering = false
    }
    onBackingWindowVisibleChanged: {
        if (backingWindowVisible && visible && Config.isDevil && modeEntering)
            modeEnterStartTimer.restart()
    }
    Connections {
        target: Config
        function onShellModeChanged() {
            if (!Config.isDevil) {
                modeShowTimer.stop()
                modeEnterStartTimer.stop()
                bar.modeEntering = false
                bar.visible = false
            } else {
                modeEnterStartTimer.stop()
                bar.modeEntering = true
                modeShowTimer.restart()
            }
        }
    }
    WlrLayershell.layer: WlrLayer.Top
    color: "transparent"
    anchors { top: true; left: true; right: true }
    exclusiveZone: 0
    implicitHeight: Config.capsuleH

    readonly property int leftX:  Math.round(bar.width * Config.capsuleEdge)
    readonly property int rightX: Math.round(bar.width * (1 - Config.capsuleEdge) - Config.capsuleW)

    // só as zonas das cápsulas são clicáveis; o resto é click-through
    mask: Region {
        Region { x: bar.leftX;  y: 0; width: Config.capsuleW; height: Config.capsuleH }
        Region { x: bar.rightX; y: 0; width: Config.capsuleW; height: Config.capsuleH }
    }

    // ── esquerda: mídia (texto rola quando não cabe) ──
    Capsule {
        modeEntering: bar.modeEntering
        x: bar.leftX; y: 0
        icon: Config.iconMedia
        label: MediaService.hasMedia ? MediaService.label : "Nada tocando"
        dim: !MediaService.playing
        marquee: true
        onClicked: MediaService.toggle()    // play/pause
    }

    // ── direita: RAM (popup RAM/CPU/VRAM) + data/hora (calendário) + CPU (popup de temperatura) ──
    ClockCapsule {
        modeEntering: bar.modeEntering
        x: bar.rightX; y: 0
        calendarOpen: calendarPopup.visible
        tempOpen: tempPopup.visible
        ramOpen: ramPopup.visible
        calendarProgress: calendarPopup.progress
        tempProgress: tempPopup.progress
        ramProgress: ramPopup.progress
        onCalendarClicked: (px, py) => { tempPopup.close(); ramPopup.close(); calendarPopup.toggle(px, py) }
        onTempClicked: (px, py) => { calendarPopup.close(); ramPopup.close(); tempPopup.toggle(px, py) }
        onRamClicked: (px, py) => { calendarPopup.close(); tempPopup.close(); ramPopup.toggle(px, py) }
        onCapsuleClicked: { calendarPopup.close(); tempPopup.close(); ramPopup.close() }
    }
    CalendarPopup { id: calendarPopup; ctx: bar }
    TempPopup { id: tempPopup; ctx: bar }
    RamPopup { id: ramPopup; ctx: bar }
}
