// Dados do modo "stats": CPU% e RAM% via ksystemstats.
// QtObject (não Item): o Sensor do KSysGuard pausa quando o Item pai está
// invisível, e o PlasmoidItem raiz não é exibido no painel.
import QtQuick
import org.kde.ksysguard.sensors as Sensors

QtObject {
    id: s
    readonly property Sensors.Sensor cpu: Sensors.Sensor { sensorId: "cpu/all/usage"; updateRateLimit: 2000 }
    readonly property Sensors.Sensor ram: Sensors.Sensor { sensorId: "memory/physical/usedPercent"; updateRateLimit: 3000 }
    readonly property int cpuPct: Math.round(cpu.value || 0)
    readonly property int ramPct: Math.round(ram.value || 0)
}
