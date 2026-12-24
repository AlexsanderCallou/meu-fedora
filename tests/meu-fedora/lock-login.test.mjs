// Identidade de bloqueio e login por tema: o passo deriva uma imagem estática
// do papel de parede ativo e a aplica no bloqueio (kscreenlockerrc), no login
// (plasmalogin, root) e configura o desligar-tela. No update, reaplica só se a
// máquina já tem a identidade. kwriteconfig6 é stub (logado): asseramos nas
// chamadas; kreadconfig6 roda de verdade sobre o config semeado.
import assert from "node:assert/strict";
import { join } from "node:path";
import test from "node:test";
import { makeSandbox, put, runScript } from "./sandbox.mjs";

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
