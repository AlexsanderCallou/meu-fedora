import assert from "node:assert/strict";
import { execSync } from "node:child_process";
import { existsSync, lstatSync, mkdirSync, readFileSync, readdirSync, symlinkSync } from "node:fs";
import { join } from "node:path";
import test from "node:test";
import { makeSandbox, put, repo, runScript } from "./sandbox.mjs";

const run = (sb, opts) => runScript(sb, ["--atualizar"], opts);
const localBin = (sb, f) => join(sb.home, ".local/bin", f);
const comandos = (sb) => join(sb.home, ".config/meu-fedora/comandos.txt");
const backups = (sb) => execSync(`find '${sb.dir}' -name '*.bak-*'`, { encoding: "utf8" }).trim().split("\n").filter(Boolean);
const gitEnv = {
  GIT_AUTHOR_NAME: "t", GIT_AUTHOR_EMAIL: "t@t", GIT_COMMITTER_NAME: "t", GIT_COMMITTER_EMAIL: "t@t",
  GIT_CONFIG_GLOBAL: "/dev/null", GIT_CONFIG_NOSYSTEM: "1",
};

// Cópia do repositório sem o .git, para rodar o instalador "baixado".
function copyRepo(sb) {
  const dest = join(sb.dir, "checkout");
  mkdirSync(dest);
  execSync(`tar -C '${repo}' --exclude=.git --exclude=.superpowers -cf - . | tar -C '${dest}' -xf -`);
  return dest;
}

test("cheatsheet pessoal vira comandos.txt e a original fica em backup", () => {
  const sb = makeSandbox();
  put(localBin(sb, "cheatsheet"), "#!/bin/sh\necho 'MEU-COMANDO   faz algo'\n", 0o755);
  const r = run(sb);
  assert.equal(r.status, 0, r.stderr);
  assert.equal(readFileSync(comandos(sb), "utf8"), "MEU-COMANDO   faz algo\n");
  assert.ok(!existsSync(localBin(sb, "cheatsheet")));
  assert.ok(readdirSync(join(sb.home, ".local/bin")).some((f) => f.startsWith("cheatsheet.bak-")));
});

test("comandos.txt existente nunca é sobrescrito", () => {
  const sb = makeSandbox();
  put(localBin(sb, "cheatsheet"), "#!/bin/sh\necho outra coisa\n", 0o755);
  put(comandos(sb), "meus comandos\n");
  const r = run(sb);
  assert.equal(r.status, 0, r.stderr);
  assert.equal(readFileSync(comandos(sb), "utf8"), "meus comandos\n");
  assert.ok(existsSync(localBin(sb, "cheatsheet")));
});

test("instala o comando e o manual", () => {
  const sb = makeSandbox();
  const r = run(sb);
  assert.equal(r.status, 0, r.stderr);
  assert.equal(readFileSync(localBin(sb, "meu-fedora"), "utf8"), readFileSync(join(repo, "bin/meu-fedora"), "utf8"));
  assert.equal(
    readFileSync(join(sb.home, ".local/share/meu-fedora/manual.md"), "utf8"),
    readFileSync(join(repo, "docs/guides/manual.md"), "utf8"),
  );
});

test("sem git na pasta do instalador: avisa, pula o clone e termina com 0", () => {
  const sb = makeSandbox({ stubs: { git: null } });
  const checkout = copyRepo(sb);
  const r = run(sb, { script: join(checkout, "meu-fedora.sh") });
  assert.equal(r.status, 0, r.stderr);
  assert.match(r.stderr, /clone/);
  assert.ok(!existsSync(join(sb.home, ".local/share/meu-fedora/repo")));
});

test("pasta do instalador com origin: cria o clone usado pelo 'meu-fedora atualizar'", () => {
  const sb = makeSandbox({ stubs: { git: null } });
  const checkout = copyRepo(sb);
  const git = (cwd, a) => execSync(`git ${a}`, { cwd, env: { ...process.env, ...gitEnv }, encoding: "utf8" });
  git(checkout, "init -q -b main");
  git(checkout, "add -A && git commit -q -m base");
  const bare = join(sb.dir, "origin.git");
  git(sb.dir, `clone -q --bare '${checkout}' '${bare}'`);
  git(checkout, `remote add origin '${bare}'`);
  const r = run(sb, { script: join(checkout, "meu-fedora.sh"), env: gitEnv });
  assert.equal(r.status, 0, r.stderr);
  const clone = join(sb.home, ".local/share/meu-fedora/repo");
  assert.equal(git(clone, "remote get-url origin").trim(), bare);
});

test("comando de bin/ ausente não é instalado no atualizar", () => {
  const sb = makeSandbox();
  const r = run(sb);
  assert.equal(r.status, 0, r.stderr);
  assert.ok(!existsSync(localBin(sb, "clima")));
  assert.match(r.stdout, /- comando clima/);
});

test("comando de bin/ desatualizado é atualizado", () => {
  const sb = makeSandbox();
  put(localBin(sb, "clima"), "antigo", 0o755);
  put(join(sb.systemBin, "fedora-system-snapshot"), "antigo", 0o700);
  const r = run(sb);
  assert.equal(r.status, 0, r.stderr);
  assert.equal(readFileSync(localBin(sb, "clima"), "utf8"), readFileSync(join(repo, "bin/clima"), "utf8"));
  assert.equal(
    readFileSync(join(sb.systemBin, "fedora-system-snapshot"), "utf8"),
    readFileSync(join(repo, "bin/fedora-system-snapshot"), "utf8"),
  );
});

test("destrave do FortiClient instalado e desatualizado: reinstala", () => {
  const sb = makeSandbox();
  const dest = join(sb.dispatcher, "no-wait.d/90-meu-fedora-forticlient");
  put(dest, "antigo", 0o755);
  symlinkSync(dest, join(sb.dispatcher, "90-meu-fedora-forticlient"));
  const r = run(sb);
  assert.equal(r.status, 0, r.stderr);
  assert.equal(readFileSync(dest, "utf8"), readFileSync(join(repo, "forticlient/recover-vpn"), "utf8"));
});

test("segunda execução não cria backup novo (comandos e FortiClient)", () => {
  const sb = makeSandbox();
  put(localBin(sb, "clima"), "antigo", 0o755);
  put(join(sb.systemBin, "fedora-system-snapshot"), "antigo", 0o700);
  put(join(sb.dispatcher, "no-wait.d/90-meu-fedora-forticlient"), "antigo", 0o755);
  symlinkSync(join(sb.dispatcher, "no-wait.d/90-meu-fedora-forticlient"), join(sb.dispatcher, "90-meu-fedora-forticlient"));
  put(localBin(sb, "cheatsheet"), "#!/bin/sh\necho x\n", 0o755);
  assert.equal(run(sb).status, 0);
  const primeira = backups(sb).length;
  assert.ok(primeira >= 4, `esperava backups na 1ª execução, vi ${primeira}`);
  const r = run(sb);
  assert.equal(r.status, 0, r.stderr);
  assert.equal(backups(sb).length, primeira);
  assert.match(r.stdout, /nada mudou/);
});

test("destrave desligado pelo usuário (sem o link) não é religado", () => {
  const sb = makeSandbox();
  const dest = join(sb.dispatcher, "no-wait.d/90-meu-fedora-forticlient");
  put(dest, "antigo", 0o755);
  const r = run(sb);
  assert.equal(r.status, 0, r.stderr);
  assert.equal(readFileSync(dest, "utf8"), "antigo");
  assert.throws(() => lstatSync(join(sb.dispatcher, "90-meu-fedora-forticlient")));
});

// Tema instalado + FortiClient instalado: o cenário em que o instalador troca os ícones.
function fortiSandbox(opts = {}) {
  const sb = makeSandbox({ rpm: ["forticlient"], ...opts });
  put(join(sb.home, ".local/share/plasma/desktoptheme/meu-fedora/metadata.json"), "{}");
  put(join(sb.fctImages, "fct_on-net.ico"), "original");
  return sb;
}

test("ícones do FortiClient que o meu-fedora nunca trocou não são tocados", () => {
  const sb = fortiSandbox();
  const r = run(sb);
  assert.equal(r.status, 0, r.stderr);
  assert.deepEqual(r.calls.filter((c) => /magick|dnf/.test(c)), []);
  assert.equal(readFileSync(join(sb.fctImages, "fct_on-net.ico"), "utf8"), "original");
});

test("ícones já trocados antes são atualizados", () => {
  const sb = fortiSandbox();
  put(join(sb.fctImages, "fct_on-net.ico.bak-20261201-000000-1"), "original");
  const r = run(sb);
  assert.equal(r.status, 0, r.stderr);
  assert.ok(r.calls.some((c) => /^magick /.test(c)), r.calls.join("\n"));
});

test("sem o magick, o atualizar não instala o ImageMagick", () => {
  const sb = fortiSandbox({ stubs: { magick: null }, hide: ["magick"] });
  put(join(sb.fctImages, "fct_on-net.ico.bak-20261201-000000-1"), "original");
  const r = run(sb);
  assert.equal(r.status, 0, r.stderr);
  assert.deepEqual(r.calls.filter((c) => /dnf/.test(c)), []);
  assert.match(r.stderr, /ImageMagick/);
});
