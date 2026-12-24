import assert from "node:assert/strict";
import { execSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import test from "node:test";
import { makeSandbox, put, repo, runScript } from "./sandbox.mjs";

const run = (sb) => runScript(sb, ["--atualizar"]);
const launcher = (sb) => join(sb.home, ".local/bin/meu-fedora-launcher");
const kwin = (sb, id, ...p) => join(sb.home, ".local/share/kwin/scripts", id, ...p);
const backups = (sb) => execSync(`find '${sb.home}' -name '*.bak-*'`, { encoding: "utf8" }).trim().split("\n").filter(Boolean);

test("Farol instalado: atualiza os arquivos sem instalar dependências nem mexer no atalho", () => {
  const sb = makeSandbox({ dbus: true });
  put(launcher(sb), "antigo", 0o755);
  const r = run(sb);
  assert.equal(r.status, 0, r.stderr);
  assert.equal(readFileSync(launcher(sb), "utf8"), readFileSync(join(repo, "launcher/start"), "utf8"));
  assert.equal(
    readFileSync(join(sb.home, ".local/share/meu-fedora/launcher/Main.qml"), "utf8"),
    readFileSync(join(repo, "launcher/Main.qml"), "utf8"),
  );
  assert.ok(existsSync(join(sb.home, ".local/share/applications/org.meufedora.launcher.desktop")));
  assert.deepEqual(r.calls.filter((c) => /dnf|setShortcut|kglobalaccel/.test(c)), []);
  assert.match(r.stdout, /Farol/);
});

test("Farol ausente: não é instalado e aparece como não instalado", () => {
  const sb = makeSandbox();
  const r = run(sb);
  assert.equal(r.status, 0, r.stderr);
  assert.ok(!existsSync(launcher(sb)));
  assert.match(r.stdout, /- Farol/);
});

test("só um script do KWin instalado: atualiza esse e não instala os outros", () => {
  const sb = makeSandbox({ dbus: true });
  put(kwin(sb, "custom-tile-60-40", "contents/code/main.js"), "antigo");
  const r = run(sb);
  assert.equal(r.status, 0, r.stderr);
  assert.equal(
    readFileSync(kwin(sb, "custom-tile-60-40", "contents/code/main.js"), "utf8"),
    readFileSync(join(repo, "kwin/custom-tile-60-40/contents/code/main.js"), "utf8"),
  );
  assert.ok(!existsSync(kwin(sb, "desktop-create-delete")));
  assert.ok(r.calls.some((c) => /unloadScript custom-tile-60-40/.test(c)), r.calls.join("\n"));
  assert.ok(r.calls.some((c) => /org\.kde\.KWin\.reconfigure/.test(c)));
});

test("scripts do KWin sem D-Bus: atualiza, avisa e termina com 0", () => {
  const sb = makeSandbox();
  put(kwin(sb, "custom-tile-60-40", "contents/code/main.js"), "antigo");
  const r = run(sb);
  assert.equal(r.status, 0, r.stderr);
  assert.match(r.stderr, /relogar/);
  assert.deepEqual(r.calls.filter((c) => /^gdbus/.test(c)), []);
});

test("atualizar não toca kwinrc nem atalhos", () => {
  const sb = makeSandbox({ dbus: true });
  put(kwin(sb, "custom-tile-60-40", "contents/code/main.js"), "antigo");
  put(join(sb.home, ".config/kwinrc"), "[Script-custom-tile-60-40]\ngap=12\n");
  const r = run(sb);
  assert.equal(r.status, 0, r.stderr);
  assert.deepEqual(r.calls.filter((c) => /kwriteconfig6|setShortcut/.test(c)), []);
  assert.equal(readFileSync(join(sb.home, ".config/kwinrc"), "utf8"), "[Script-custom-tile-60-40]\ngap=12\n");
});

test("segunda execução não cria backup novo (Farol e KWin)", () => {
  const sb = makeSandbox({ dbus: true });
  put(launcher(sb), "antigo", 0o755);
  put(kwin(sb, "custom-tile-60-40", "contents/code/main.js"), "antigo");
  assert.equal(run(sb).status, 0);
  const primeira = backups(sb).length;
  assert.ok(primeira >= 2, `esperava backups na 1ª execução, vi ${primeira}`);
  const r = run(sb);
  assert.equal(r.status, 0, r.stderr);
  assert.equal(backups(sb).length, primeira);
  assert.deepEqual(r.calls.filter((c) => /unloadScript/.test(c)).length, 1);
});
