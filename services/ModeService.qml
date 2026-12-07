pragma Singleton
import Quickshell
import Quickshell.Io
import "root:/"   // Config (os três modos efetivos)

// Modo do shell (singleton): "devil" (bola), "draco" (barra completa) ou "caprino"
// (cápsula recolhida). O modo fica persistido no Settings e as janelas não inferem mais
// um modo a partir do formato da barra.
//
// Troca pelo teclado: `mode toggle` percorre os três estados. `draco expand` entra
// diretamente na barra a partir da Caprino.
// Também pela janela de configurações (grupo "Modo do shell / Barra Draco").
// ⚠️ nomes das funções IPC evitam subcomandos do CLI (`show`, `set`… — ver LauncherService).
Singleton {
    id: svc

    readonly property string mode: Config.shellMode
    readonly property bool draco: Config.isDraco

    function setMode(m) {
        if (m !== "devil" && m !== "draco" && m !== "caprino") return
        Settings.set("shellMode", m)   // mesma pasta (services): sem import
    }
    function toggle() {
        if (Config.isDevil) setMode("draco")
        else if (Config.isDraco) setMode("caprino")
        else setMode("devil")
    }

    // ── Controle DracoBar ↔ Caprino por atalho/IPC ──
    // A barra de cada monitor observa estes contadores; só a do monitor focado age.
    property int caprinoExpandSeq: 0
    property int caprinoToggleSeq: 0
    function toggleCaprino() {
        setMode(Config.isDraco ? "caprino" : "draco")
        caprinoToggleSeq++
    }

    // No-op: o shell.qml chama isto no boot só p/ instanciar o singleton (lazy) —
    // sem isso o IpcHandler abaixo não existe até alguém tocar em ModeService.
    function init() {}

    IpcHandler {
        target: "mode"
        function toggle(): void { svc.toggle() }
        function devil(): void  { svc.setMode("devil") }
        function draco(): void  { svc.setMode("draco") }
        function caprino(): void { svc.setMode("caprino") }
        function current(): string { return svc.mode }
    }

    // Atalho global (config.kdl do niri): `qs ipc call draco toggle`
    IpcHandler {
        target: "draco"
        function toggle(): void { svc.toggleCaprino() }
        function expand(): void { svc.toggleCaprino() }
    }
}
