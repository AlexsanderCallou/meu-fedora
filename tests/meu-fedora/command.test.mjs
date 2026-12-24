import assert from "node:assert/strict";
import { execSync } from "node:child_process";
import { mkdirSync } from "node:fs";
import { join } from "node:path";
import test from "node:test";
import { makeSandbox, put, repo, runScript } from "./sandbox.mjs";

const command = join(repo, "bin/meu-fedora");
const gitEnv = {
  GIT_AUTHOR_NAME: "t", GIT_AUTHOR_EMAIL: "t@t", GIT_COMMITTER_NAME: "t", GIT_COMMITTER_EMAIL: "t@t",
  GIT_CONFIG_GLOBAL: "/dev/null", GIT_CONFIG_NOSYSTEM: "1",
};
const git = (cwd, args) => execSync(`git ${args}`, { cwd, env: { ...process.env, ...gitEnv }, encoding: "utf8" });

function run(sb, args, env = {}) {
  return runScript(sb, args, {
    script: command,
    env: {
      MEU_FEDORA_REPO: join(sb.dir, "clone"),
      MEU_FEDORA_MANUAL: join(sb.dir, "manual.md"),
      ...gitEnv,
      ...env,
    },
  });
}

// origin com um meu-fedora.sh que só anuncia como foi chamado, e um clone dele.
function withRepos(sb) {
  const origin = join(sb.dir, "origin");
  mkdirSync(origin);
  git(origin, "init -q -b main");
  put(join(origin, "meu-fedora.sh"), 'echo "RODOU $1"\n');
  git(origin, "add . && git commit -q -m inicial");
  git(sb.dir, `clone -q '${origin}' clone`);
  return origin;
}

test("comandos mostra a parte do meu-fedora e o arquivo do usuário literalmente", () => {
  const sb = makeSandbox();
  put(join(sb.home, ".config/meu-fedora/comandos.txt"), "meu-rdp   $HOME `date` 100%\n");
  const r = run(sb, ["comandos"]);
  assert.equal(r.status, 0, r.stderr);
  assert.match(r.stdout, /DO MEU-FEDORA/);
  assert.match(r.stdout, /reset-forticlient/);
  assert.ok(r.stdout.includes("meu-rdp   $HOME `date` 100%"), r.stdout);
});

test("comandos sem arquivo do usuário diz onde criar", () => {
  const r = run(makeSandbox(), ["comandos"]);
  assert.equal(r.status, 0, r.stderr);
  assert.match(r.stdout, /\.config\/meu-fedora\/comandos\.txt/);
});

test("snapshot repassa --force ao sudo e aponta o manual", () => {
  const sb = makeSandbox();
  put(join(sb.systemBin, "fedora-system-snapshot"), "#!/bin/sh\n", 0o700);
  const r = run(sb, ["snapshot", "--force"]);
  assert.equal(r.status, 0, r.stderr);
  assert.ok(r.calls.includes(`sudo ${sb.systemBin}/fedora-system-snapshot --force`), r.calls.join("\n"));
  assert.match(r.stdout, /meu-fedora manual/);
});

test("snapshot sem o fedora-system-snapshot: explica e sai com 1", () => {
  const sb = makeSandbox();
  const r = run(sb, ["snapshot"]);
  assert.equal(r.status, 1);
  assert.match(r.stderr, /instalador/);
  assert.deepEqual(r.calls.filter((c) => /^sudo/.test(c)), []);
});

test("manual usa glow quando existe e less quando não", () => {
  const comGlow = makeSandbox();
  put(join(comGlow.dir, "manual.md"), "# Manual\n");
  assert.equal(run(comGlow, ["manual"]).status, 0);
  assert.ok(run(comGlow, ["manual"]).calls.some((c) => c === `glow -p ${join(comGlow.dir, "manual.md")}`));

  // PATH só com os stubs: esconde um glow instalado de verdade na máquina.
  const semGlow = makeSandbox({ stubs: { glow: null } });
  put(join(semGlow.dir, "manual.md"), "# Manual\n");
  const r = run(semGlow, ["manual"], { PATH: semGlow.bin });
  assert.equal(r.status, 0, r.stderr);
  assert.ok(r.calls.includes(`less ${join(semGlow.dir, "manual.md")}`), r.calls.join("\n"));
});

test("manual ausente: erro e sai com 1", () => {
  const r = run(makeSandbox(), ["manual"]);
  assert.equal(r.status, 1);
});

test("atualizar sem clone: explica como criar e sai com 1", () => {
  const r = run(makeSandbox({ stubs: { git: null } }), ["atualizar"]);
  assert.equal(r.status, 1);
  assert.match(r.stderr, /meu-fedora\.sh --atualizar/);
});

test("atualizar sem commit novo: já está atualizado, sem rodar o instalador", () => {
  const sb = makeSandbox({ stubs: { git: null } });
  withRepos(sb);
  const r = run(sb, ["atualizar"]);
  assert.equal(r.status, 0, r.stderr);
  assert.match(r.stdout, /já está atualizado/);
  assert.doesNotMatch(r.stdout, /RODOU/);
});

test("atualizar com commit novo: mostra o commit e roda o --atualizar do clone", () => {
  const sb = makeSandbox({ stubs: { git: null } });
  const origin = withRepos(sb);
  put(join(origin, "novo.txt"), "x");
  git(origin, "add . && git commit -q -m 'tema com cores novas'");
  const r = run(sb, ["atualizar"]);
  assert.equal(r.status, 0, r.stderr);
  assert.match(r.stdout, /tema com cores novas/);
  assert.match(r.stdout, /RODOU --atualizar/);
});

test("atualizar com clone alterado: para sem descartar nada", () => {
  const sb = makeSandbox({ stubs: { git: null } });
  const origin = withRepos(sb);
  put(join(origin, "novo.txt"), "x");
  git(origin, "add . && git commit -q -m remoto");
  const clone = join(sb.dir, "clone");
  put(join(clone, "local.txt"), "y");
  git(clone, "add . && git commit -q -m 'mudança local'");
  const r = run(sb, ["atualizar"]);
  assert.equal(r.status, 1);
  assert.match(r.stderr, /nada foi descartado/);
  assert.doesNotMatch(r.stdout, /RODOU/);
  assert.match(git(clone, "log --oneline -1"), /mudança local/);
});

test("sem subcomando mostra a ajuda; subcomando desconhecido sai com 2", () => {
  const sb = makeSandbox();
  const ajuda = run(sb, []);
  assert.equal(ajuda.status, 0);
  for (const sub of ["comandos", "snapshot", "manual", "atualizar"]) assert.match(ajuda.stdout, new RegExp(sub));
  const r = run(sb, ["voar"]);
  assert.equal(r.status, 2);
  assert.match(r.stderr, /atualizar/);
});

test("atualizar que para no meio: o próximo atualizar tenta de novo até dar certo", () => {
  const sb = makeSandbox({ stubs: { git: null } });
  const origin = withRepos(sb);
  // instalador que falha enquanto existir o arquivo "falhar"
  put(join(origin, "meu-fedora.sh"), `[ -e '${join(sb.dir, "falhar")}' ] && exit 3\necho "RODOU $1"\n`);
  git(origin, "add . && git commit -q -m 'versão nova'");
  put(join(sb.dir, "falhar"), "");
  const falhou = run(sb, ["atualizar"]);
  assert.notEqual(falhou.status, 0);
  assert.match(falhou.stderr, /meu-fedora atualizar/);

  execSync(`rm '${join(sb.dir, "falhar")}'`);
  const retomou = run(sb, ["atualizar"]);
  assert.equal(retomou.status, 0, retomou.stderr);
  assert.match(retomou.stdout, /RODOU --atualizar/);

  const depois = run(sb, ["atualizar"]);
  assert.equal(depois.status, 0, depois.stderr);
  assert.match(depois.stdout, /já está atualizado/);
});
