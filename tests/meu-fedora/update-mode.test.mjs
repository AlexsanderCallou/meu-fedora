import assert from "node:assert/strict";
import test from "node:test";
import { makeSandbox, runScript } from "./sandbox.mjs";

test("--atualizar numa máquina sem nada do meu-fedora: na segunda vez termina com 0 e diz que nada mudou", () => {
  const sb = makeSandbox();
  assert.equal(runScript(sb, ["--atualizar"]).status, 0);
  const r = runScript(sb, ["--atualizar"]);
  assert.equal(r.status, 0, r.stderr);
  assert.match(r.stdout, /Atualização concluída/);
  assert.match(r.stdout, /nada mudou/);
  assert.doesNotMatch(r.stderr, /\[erro\]/);
});

test("--atualizar não faz pergunta", () => {
  const r = runScript(makeSandbox(), ["--atualizar"]);
  assert.doesNotMatch(r.stdout + r.stderr, /pergunta no modo atualizar/);
});

test("--atualizar não chama dnf, flatpak nem hostnamectl", () => {
  const r = runScript(makeSandbox(), ["--atualizar"]);
  const proibidas = r.calls.filter((c) => /^(sudo )?(dnf|flatpak|hostnamectl)\b/.test(c));
  assert.deepEqual(proibidas, []);
});
