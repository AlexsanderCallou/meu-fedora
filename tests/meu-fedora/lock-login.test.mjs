// Identidade de bloqueio e login por tema: o passo deriva uma imagem estática
// do papel de parede ativo e a aplica no bloqueio (kscreenlockerrc), no login
// (plasmalogin, root) e configura o desligar-tela. No update, reaplica só se a
// máquina já tem a identidade. kwriteconfig6 é stub (logado): asseramos nas
// chamadas; kreadconfig6 roda de verdade sobre o config semeado.
import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import test from "node:test";
import { makeSandbox, put, runScript } from "./sandbox.mjs";

// Caminhos de sistema do login redirecionados para dentro do sandbox, mais o
// binário do plasmalogin visível como stub. Devolve o env e os caminhos.
function loginEnv(sb) {
  const confd = join(sb.dir, "plasmalogin.conf.d");
  const wdir = join(sb.dir, "login-wallpaper");
  return { confd, wdir, env: { MEU_FEDORA_PLASMALOGIN_CONF_D: confd, MEU_FEDORA_LOGIN_WALLPAPER_DIR: wdir } };
}

// Semeia o papel de parede Ciclo do Dia com um cenário e instala o still dele.
function seedCiclodia(sb, scene, { still = true } = {}) {
  const cfg = join(sb.home, ".config", "plasma-org.kde.plasma.desktop-appletsrc");
  put(
    cfg,
    `[Containments][1]\nformfactor=0\nplugin=org.kde.plasma.folder\nwallpaperplugin=org.meufedora.ciclodia\n\n` +
      `[Containments][1][Wallpaper][org.meufedora.ciclodia][General]\nScene=${scene}\n`,
  );
  const imgs = join(sb.home, ".local/share/plasma/wallpapers/org.meufedora.ciclodia/contents/images");
  if (still) put(join(imgs, scene, "crepusculo-limpo.webp"), "webp");
  return join(imgs, scene, "crepusculo-limpo.webp");
}

// Marca a identidade como já aplicada (para o modo atualizar reaplicar).
function markApplied(sb) {
  put(join(sb.home, ".config", "meu-fedora", "identidade.aplicada"), "1\n");
}

// Semeia um papel de parede de imagem estática (Wallhaven ou org.kde.image).
function seedImagePlugin(sb, plugin, imagePath) {
  const cfg = join(sb.home, ".config", "plasma-org.kde.plasma.desktop-appletsrc");
  put(
    cfg,
    `[Containments][1]\nformfactor=0\nplugin=org.kde.plasma.folder\nwallpaperplugin=${plugin}\n\n` +
      `[Containments][1][Wallpaper][${plugin}][General]\nImage=file://${imagePath}\n`,
  );
  put(imagePath, "jpg");
}

function lockCalls(r) {
  return r.calls.filter((c) => /^kwriteconfig6 .*kscreenlockerrc/.test(c));
}

test("--atualizar reaplica o bloqueio com o still do cenário ativo", () => {
  const sb = makeSandbox();
  const still = seedCiclodia(sb, "horizonte");
  markApplied(sb);
  const r = runScript(sb, ["--atualizar"]);
  assert.equal(r.status, 0, r.stderr);
  assert.ok(
    lockCalls(r).some((c) => c.includes("Image") && c.includes(`${still}`)),
    `esperava kwriteconfig6 do kscreenlockerrc com Image=${still}, vi:\n${lockCalls(r).join("\n")}`,
  );
});

test("--atualizar usa a própria imagem quando o papel de parede é Wallhaven", () => {
  const sb = makeSandbox();
  const img = join(sb.home, ".local/share/wallpapers/whatever.jpg");
  seedImagePlugin(sb, "com.plasma.wallpaper.wallhaven", img);
  markApplied(sb);
  const r = runScript(sb, ["--atualizar"]);
  assert.equal(r.status, 0, r.stderr);
  assert.ok(
    lockCalls(r).some((c) => c.includes("Image") && c.includes(`${img}`)),
    `esperava o bloqueio com Image=${img}, vi:\n${lockCalls(r).join("\n")}`,
  );
});

test("--atualizar usa sertao-vivo quando o Ciclo do Dia não gravou Scene", () => {
  const sb = makeSandbox();
  // Sem Scene no config, mas com o still do sertao-vivo presente.
  const cfg = join(sb.home, ".config", "plasma-org.kde.plasma.desktop-appletsrc");
  put(cfg, `[Containments][1]\nformfactor=0\nplugin=org.kde.plasma.folder\nwallpaperplugin=org.meufedora.ciclodia\n`);
  const still = join(
    sb.home,
    ".local/share/plasma/wallpapers/org.meufedora.ciclodia/contents/images/sertao-vivo/crepusculo-limpo.webp",
  );
  put(still, "webp");
  markApplied(sb);
  const r = runScript(sb, ["--atualizar"]);
  assert.equal(r.status, 0, r.stderr);
  assert.ok(lockCalls(r).some((c) => c.includes(`${still}`)), "esperava cair no sertao-vivo");
});

test("--atualizar não grava o bloqueio quando o still do cenário não existe", () => {
  const sb = makeSandbox();
  seedCiclodia(sb, "horizonte", { still: false });
  markApplied(sb);
  const r = runScript(sb, ["--atualizar"]);
  assert.equal(r.status, 0, r.stderr);
  assert.deepEqual(lockCalls(r), [], "não deveria apontar Image para arquivo inexistente");
});

test("--atualizar não grava o bloqueio para um papel de parede que não reconhece", () => {
  const sb = makeSandbox();
  const cfg = join(sb.home, ".config", "plasma-org.kde.plasma.desktop-appletsrc");
  put(cfg, `[Containments][1]\nformfactor=0\nplugin=org.kde.plasma.folder\nwallpaperplugin=org.kde.potd\n`);
  markApplied(sb);
  const r = runScript(sb, ["--atualizar"]);
  assert.equal(r.status, 0, r.stderr);
  assert.deepEqual(lockCalls(r), [], "plugin desconhecido não deveria mexer no bloqueio");
});

// Stub que torna o plasmalogin "presente" na máquina de teste.
const PLASMALOGIN_STUB = { "plasma-login-wallpaper": "#!/bin/bash\nexit 0\n" };

test("--atualizar copia o still e grava o drop-in do plasmalogin", () => {
  const sb = makeSandbox({ stubs: PLASMALOGIN_STUB });
  seedCiclodia(sb, "horizonte");
  markApplied(sb);
  const { confd, wdir, env } = loginEnv(sb);
  const r = runScript(sb, ["--atualizar"], { env });
  assert.equal(r.status, 0, r.stderr);
  const dest = join(wdir, "meu-fedora-login.webp");
  assert.ok(existsSync(dest), `esperava a imagem copiada em ${dest}`);
  const dropin = join(confd, "10-meu-fedora.conf");
  assert.ok(existsSync(dropin), `esperava o drop-in em ${dropin}`);
  const txt = readFileSync(dropin, "utf8");
  assert.match(txt, /WallpaperPlugin=org\.kde\.image/);
  assert.ok(txt.includes(`Image=file://${dest}`), `drop-in sem Image=file://${dest}:\n${txt}`);
});

test("--atualizar avisa e segue quando não há root para o login", () => {
  const sb = makeSandbox({ stubs: { ...PLASMALOGIN_STUB, sudo: "#!/bin/bash\nexit 1\n" } });
  const still = seedCiclodia(sb, "horizonte");
  markApplied(sb);
  const { confd, env } = loginEnv(sb);
  const r = runScript(sb, ["--atualizar"], { env });
  assert.equal(r.status, 0, r.stderr);
  assert.ok(!existsSync(join(confd, "10-meu-fedora.conf")), "sem root, não deveria criar o drop-in");
  // O bloqueio (sessão, sem root) ainda é aplicado.
  assert.ok(
    r.calls.some((c) => /^kwriteconfig6 .*kscreenlockerrc/.test(c) && c.includes(still)),
    "o bloqueio deveria ser aplicado mesmo sem root para o login",
  );
});

function powerCalls(r) {
  return r.calls.filter((c) => /^kwriteconfig6 .*powerdevilrc/.test(c));
}

test("--atualizar liga o desligar-tela em ~8 min no perfil AC", () => {
  const sb = makeSandbox();
  seedCiclodia(sb, "horizonte");
  markApplied(sb);
  const r = runScript(sb, ["--atualizar"]);
  assert.equal(r.status, 0, r.stderr);
  const pc = powerCalls(r);
  assert.ok(
    pc.some((c) => /--group AC --group Display/.test(c) && c.includes("TurnOffDisplayIdleTimeoutSec") && /\b480\b/.test(c)),
    `esperava TurnOffDisplayIdleTimeoutSec=480 no AC, vi:\n${pc.join("\n")}`,
  );
  assert.ok(
    pc.some((c) => c.includes("TurnOffDisplayWhenIdle") && /\btrue\b/.test(c)),
    `esperava TurnOffDisplayWhenIdle=true, vi:\n${pc.join("\n")}`,
  );
});

test("--atualizar não aplica a identidade quando a máquina ainda não a tem", () => {
  const sb = makeSandbox();
  seedCiclodia(sb, "horizonte"); // sem markApplied: identidade nunca foi aplicada
  const r = runScript(sb, ["--atualizar"]);
  assert.equal(r.status, 0, r.stderr);
  assert.deepEqual(lockCalls(r), [], "sem marcador, não deveria mexer no bloqueio");
  assert.deepEqual(powerCalls(r), [], "sem marcador, não deveria mexer no desligar-tela");
  assert.match(r.stdout, /identidade de bloqueio e login/);
});

test("--atualizar reaplica a identidade duas vezes sem perguntar", () => {
  const sb = makeSandbox();
  seedCiclodia(sb, "horizonte");
  markApplied(sb);
  assert.equal(runScript(sb, ["--atualizar"]).status, 0);
  const r = runScript(sb, ["--atualizar"]);
  assert.equal(r.status, 0, r.stderr);
  assert.doesNotMatch(r.stdout + r.stderr, /pergunta no modo atualizar/);
  assert.ok(lockCalls(r).length > 0, "a segunda rodada ainda reaplica o bloqueio");
});
