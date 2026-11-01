pragma Singleton
import Quickshell
import Quickshell.Io
import "root:/"   // Config (os três modos efetivos)

// Modo do shell (singleton): "devil" (bola), "draco" (barra completa) ou "island"
// (cápsula recolhida). O modo fica persistido no Settings e as janelas não inferem mais
// um modo a partir do formato da barra.
//
// Troca pelo teclado: `mode toggle` percorre os três estados. `draco expand` entra
// diretamente na barra a partir da ilha.
// Também pela janela de configurações (grupo "Modo do shell / Barra Draco").
// ⚠️ nomes das funções IPC evitam subcomandos do CLI (`show`, `set`… — ver LauncherService).
Singleton {
    id: svc

    readonly property string mode: Config.shellMode
    readonly property bool draco: Config.isDraco

    function setMode(m) {
        if (m !== "devil" && m !== "draco" && m !== "island") return
        Settings.set("shellMode", m)   // mesma pasta (services): sem import
    }
    function toggle() {
        if (Config.isDevil) setMode("island")
        else if (Config.isIsland) setMode("draco")
        else setMode("devil")
    }

    // ── Controle DracoBar ↔ Ilha por atalho/IPC ──
    // A barra de cada monitor observa estes contadores; só a do monitor focado age.
    property int islandExpandSeq: 0
    property int islandToggleSeq: 0
    function toggleIsland() {
        setMode(Config.isDraco ? "island" : "draco")
        islandToggleSeq++
    }

    // No-op: o shell.qml chama isto no boot só p/ instanciar o singleton (lazy) —
    // sem isso o IpcHandler abaixo não existe até alguém tocar em ModeService.
    function init() {}

    IpcHandler {
        target: "mode"
        function toggle(): void { svc.toggle() }
        function devil(): void  { svc.setMode("devil") }
        function draco(): void  { svc.setMode("draco") }
        function island(): void { svc.setMode("island") }
        function current(): string { return svc.mode }
    }

    // Atalho global (config.kdl do niri): `qs ipc call draco toggle`
    IpcHandler {
        target: "draco"
        function toggle(): void { svc.toggleIsland() }
        function expand(): void { svc.toggleIsland() }
    }
}
