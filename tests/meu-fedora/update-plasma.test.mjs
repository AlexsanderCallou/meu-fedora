import assert from "node:assert/strict";
import { execSync } from "node:child_process";
import { existsSync, readFileSync, readdirSync } from "node:fs";
import { join } from "node:path";
import test from "node:test";
import { makeSandbox, put, repo, runScript } from "./sandbox.mjs";

// kpackagetool6 que instala de verdade no HOME do sandbox, para a segunda
// execução enxergar o pacote já atualizado.
const kpackagetool = `#!/bin/bash
echo "kpackagetool6 $*" >> "$CALLS"
type=""; pkg=""
while [ $# -gt 0 ]; do
  case "$1" in
    -t|--type) type="$2"; shift 2 ;;
    -u|--upgrade|-i|--install) pkg="$2"; shift 2 ;;
    *) shift ;;
  esac
done
case "$type" in Plasma/Applet) d=plasmoids ;; Plasma/Wallpaper) d=wallpapers ;; *) exit 0 ;; esac
[ -n "$pkg" ] || exit 0
dest="$HOME/.local/share/plasma/$d/$(basename "$pkg")"
rm -rf "$dest"; mkdir -p "$(dirname "$dest")"; cp -a "$pkg" "$dest"
`;

function sandbox() {
  const sb = makeSandbox({ stubs: { kpackagetool6: kpackagetool } });
  return sb;
}
const run = (sb) => runScript(sb, ["--atualizar"], { env: { CALLS: sb.calls } });
const data = (sb, ...p) => join(sb.home, ".local/share", ...p);
const backups = (sb) => execSync(`find '${sb.home}' -name '*.bak-*'`, { encoding: "utf8" }).trim().split("\n").filter(Boolean);

test("tema instalado e desatualizado: copia os arquivos novos, guarda backup e não reativa o tema", () => {
  const sb = sandbox();
  put(data(sb, "plasma/desktoptheme/meu-fedora/metadata.json"), "antigo");
  const r = run(sb);
  assert.equal(r.status, 0, r.stderr);
  assert.equal(
    readFileSync(data(sb, "plasma/desktoptheme/meu-fedora/metadata.json"), "utf8"),
    readFileSync(join(repo, "plasma-theme/meu-fedora/metadata.json"), "utf8"),
  );
  assert.ok(existsSync(data(sb, "icons/meu-fedora-line/index.theme")));
  const cache = readdirSync(join(sb.home, ".cache/meu-fedora"));
  assert.ok(cache.some((f) => f.startsWith("meu-fedora.bak-")), cache.join(","));
  assert.deepEqual(r.calls.filter((c) => /plasma-apply-desktoptheme|--group Icons/.test(c)), []);
  assert.match(r.stdout, /Reinicie o plasmashell/);
});

test("só o Nord instalado: reescreve o Nord, não cria os outros e não troca o esquema ativo", () => {
  const sb = sandbox();
  put(data(sb, "color-schemes/Nord.colors"), "antigo");
  const r = run(sb);
  assert.equal(r.status, 0, r.stderr);
  const nord = readFileSync(data(sb, "color-schemes/Nord.colors"), "utf8");
  assert.notEqual(nord, "antigo");
  assert.match(nord, /\[Colors:Window\]/);
  assert.ok(!existsSync(data(sb, "color-schemes/CatppuccinMocha.colors")));
  assert.ok(!existsSync(data(sb, "color-schemes/TokyoNight.colors")));
  assert.deepEqual(r.calls.filter((c) => /plasma-apply-colorscheme/.test(c)), []);
});

test("barra instalada: atualiza o pacote sem mexer no painel", () => {
  const sb = sandbox();
  put(data(sb, "plasma/plasmoids/org.meufedora.bar/metadata.json"), "antigo");
  const r = run(sb);
  assert.equal(r.status, 0, r.stderr);
  assert.ok(r.calls.some((c) => /^kpackagetool6 -t Plasma\/Applet -u .*org\.meufedora\.bar$/.test(c)), r.calls.join("\n"));
  assert.deepEqual(r.calls.filter((c) => /evaluateScript/.test(c)), []);
});

test("nada do Plasma instalado: lista os itens como não instalados", () => {
  const r = run(sandbox());
  assert.equal(r.status, 0, r.stderr);
  assert.match(r.stdout, /rode o instalador para adicionar/);
  assert.match(r.stdout, /tema do Plasma/);
  assert.match(r.stdout, /Ciclo do Dia/);
  assert.match(r.stdout, /barra/);
});

test("segunda execução não cria backup novo", () => {
  const sb = sandbox();
  put(data(sb, "plasma/desktoptheme/meu-fedora/metadata.json"), "antigo");
  put(data(sb, "color-schemes/Nord.colors"), "antigo");
  put(data(sb, "plasma/plasmoids/org.meufedora.bar/metadata.json"), "antigo");
  put(data(sb, "plasma/wallpapers/org.meufedora.ciclodia/metadata.json"), "antigo");
  assert.equal(run(sb).status, 0);
  const primeira = backups(sb).length;
  assert.ok(primeira >= 4, `esperava backups na 1ª execução, vi ${primeira}`);
  const r = run(sb);
  assert.equal(r.status, 0, r.stderr);
  assert.equal(backups(sb).length, primeira);
  assert.match(r.stdout, /nada mudou/);
});

test("esquema ativo atualizado: reaplica o mesmo esquema para as cores novas valerem", () => {
  const sb = sandbox();
  put(data(sb, "color-schemes/Nord.colors"), "antigo");
  put(join(sb.home, ".config/kdeglobals"), "[General]\nColorScheme=Nord\n");
  const r = run(sb);
  assert.equal(r.status, 0, r.stderr);
  const applies = r.calls.filter((c) => /^plasma-apply-colorscheme /.test(c));
  assert.equal(applies.length, 2, applies.join("\n"));
  assert.notEqual(applies[0], "plasma-apply-colorscheme Nord");
  assert.equal(applies[1], "plasma-apply-colorscheme Nord");
});
