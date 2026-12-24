// Ambiente isolado para rodar o meu-fedora.sh nos testes: HOME temporário,
// caminhos de sistema em pastas temporárias e stubs no PATH que registram as
// chamadas em vez de mexer na máquina.
import { spawnSync } from "node:child_process";
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

export const repo = fileURLToPath(new URL("../../", import.meta.url));

// Comandos que nunca podem rodar de verdade num teste.
const DEFAULT_STUBS = [
  "dnf", "flatpak", "hostnamectl", "snapper", "systemctl", "kpackagetool6", "kwriteconfig6",
  "plasma-apply-desktoptheme", "plasma-apply-colorscheme", "plasma-apply-lookandfeel",
  "gdbus", "qdbus6", "kbuildsycoca6", "kquitapp6", "kstart", "restorecon", "magick", "git",
  "glow", "less", "fedora-system-snapshot",
];

export function makeSandbox({ stubs = {}, rpm = [], dbus = false, hide = [] } = {}) {
  const dir = mkdtempSync(join(tmpdir(), "meu-fedora-"));
  const sb = {
    dir,
    home: join(dir, "home"),
    bin: join(dir, "stubs"),
    calls: join(dir, "calls"),
    systemBin: join(dir, "usr-local-bin"),
    dispatcher: join(dir, "dispatcher.d"),
    fctImages: join(dir, "fct-images"),
    dbus,
    sys: null,
  };
  // hide: programas do sistema que o teste precisa ver como ausentes. O PATH
  // passa a ser os stubs mais uma cópia (em links) do /usr/bin sem eles.
  if (hide.length) {
    sb.sys = join(dir, "sys");
    mkdirSync(sb.sys);
    for (const f of readdirSync("/usr/bin")) if (!hide.includes(f)) symlinkSync(join("/usr/bin", f), join(sb.sys, f));
  }
  for (const d of [sb.home, sb.bin, sb.systemBin, sb.dispatcher]) mkdirSync(d, { recursive: true });
  const log = (name) => `#!/bin/bash\necho "${name} $*" >> '${sb.calls}'\n`;
  const all = { ...Object.fromEntries(DEFAULT_STUBS.map((n) => [n, log(n)])), ...stubs };
  // sudo só executa operações de arquivo cujos caminhos absolutos ficam dentro
  // do sandbox; o resto só fica registrado.
  // Sem root de verdade, "install -o root -g root" falharia: o stub tira o dono.
  all.sudo ??= `${log("sudo")}case "$1" in install|cp|mv|ln|mkdir|rm|tee|chmod|cmp) ;; *) exit 0 ;; esac
for a in "$@"; do case "$a" in /*) case "$a" in '${dir}'/*|'${repo}'*) ;; *) exit 0 ;; esac ;; esac; done
args=(); skip=0
for a in "$@"; do
  if [ "$skip" = 1 ]; then skip=0; continue; fi
  case "$a" in -o|-g) skip=1; continue ;; esac
  args+=("$a")
done
exec "\${args[@]}"\n`;
  all.rpm ??= `${log("rpm")}case " ${rpm.join(" ")} " in *" $2 "*) exit 0 ;; esac\nexit 1\n`;
  for (const [name, body] of Object.entries(all)) {
    if (body === null) continue;
    writeFileSync(join(sb.bin, name), body);
    chmodSync(join(sb.bin, name), 0o755);
  }
  return sb;
}

export function sandboxEnv(sb, extra = {}) {
  const env = {
    HOME: sb.home,
    PATH: sb.sys ? `${sb.bin}:${sb.sys}` : `${sb.bin}:/usr/bin:/bin`,
    LANG: "C.UTF-8",
    MEU_FEDORA_SYSTEM_BIN: sb.systemBin,
    MEU_FEDORA_NM_DISPATCHER_DIR: sb.dispatcher,
    MEU_FEDORA_FCT_IMAGES: sb.fctImages,
    ...extra,
  };
  if (sb.dbus) env.DBUS_SESSION_BUS_ADDRESS = "unix:path=/nonexistent";
  return env;
}

export function readCalls(sb) {
  return existsSync(sb.calls) ? readFileSync(sb.calls, "utf8").trim().split("\n").filter(Boolean) : [];
}

// Roda <script> (padrão: meu-fedora.sh do repositório) com stdin fechado.
export function runScript(sb, args = [], { script = join(repo, "meu-fedora.sh"), env = {} } = {}) {
  const r = spawnSync("/bin/bash", [script, ...args], {
    env: sandboxEnv(sb, env),
    input: "",
    encoding: "utf8",
    timeout: 60000,
  });
  return { status: r.status, stdout: r.stdout, stderr: r.stderr, calls: readCalls(sb) };
}

export function put(path, content, mode) {
  mkdirSync(join(path, ".."), { recursive: true });
  writeFileSync(path, content);
  if (mode) chmodSync(path, mode);
}
