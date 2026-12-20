import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { chmodSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import test from "node:test";

const start = fileURLToPath(new URL("../../launcher/start", import.meta.url));

// Os apps abertos pelo Farol herdam o ambiente da unidade dele. Com
// QT_WAYLAND_SHELL_INTEGRATION=layer-shell, todo app Qt vira overlay: sem barra
// de título e sem poder ser movido.
test("a unidade do Farol não recebe variáveis que os apps herdariam", () => {
  const dir = mkdtempSync(join(tmpdir(), "farol-"));
  try {
    const log = join(dir, "args");
    const stub = (name, body) => {
      writeFileSync(join(dir, name), `#!/bin/sh\n${body}\n`);
      chmodSync(join(dir, name), 0o755);
    };
    stub("systemctl", "exit 3");
    stub("systemd-run", `printf '%s\\n' "$@" > '${log}'`);

    const result = spawnSync("bash", [start], {
      env: { PATH: `${dir}:${process.env.PATH}`, HOME: dir, XDG_RUNTIME_DIR: dir },
      encoding: "utf8",
    });
    assert.equal(result.status, 0, result.stderr);

    const args = readFileSync(log, "utf8").trim().split("\n");
    assert.ok(args.includes("qml-qt6"), "o Farol deve ser iniciado");
    const environment = args.filter((arg) => /^(--setenv|-E|--property=Environment)/.test(arg));
    assert.deepEqual(environment, []);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});
