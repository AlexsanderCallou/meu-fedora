import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import vm from "node:vm";

const source = readFileSync(
  new URL("../../wallpapers/org.meufedora.ciclodia/contents/ui/Cycle.js", import.meta.url),
  "utf8"
).replace(/^\.pragma library\s*$/m, "");
const Cycle = vm.createContext({});
vm.runInContext(source, Cycle);

const PHASES = ["aurora", "manha", "meio-dia", "tarde", "crepusculo", "noite"];

test("bordas dos horários com nascer 06:00 e pôr 18:00", () => {
  const cases = [
    [299, "noite"], [300, "aurora"], [389, "aurora"], [390, "manha"],
    [629, "manha"], [630, "meio-dia"], [809, "meio-dia"], [810, "tarde"],
    [1019, "tarde"], [1020, "crepusculo"], [1119, "crepusculo"], [1120, "noite"],
    [0, "noite"], [1439, "noite"],
  ];
  for (const [minute, phase] of cases)
    assert.equal(Cycle.phaseAt(minute, 360, 1080), phase, `minuto ${minute}`);
});

test("sem nascer/pôr usa 06:00 e 18:00", () => {
  for (let m = 0; m < 1440; m++)
    assert.equal(Cycle.phaseAt(m), Cycle.phaseAt(m, 360, 1080), `minuto ${m}`);
});

test("bordas de cada horário seguem a tabela da spec para vários sóis", () => {
  for (const [rise, set] of [[360, 1080], [305, 1060], [420, 1170], [270, 1020], [0, 720]]) {
    const noon = (rise + set) / 2;
    const starts = [
      ["aurora", rise - 60], ["manha", rise + 30], ["meio-dia", noon - 90],
      ["tarde", noon + 90], ["crepusculo", set - 60], ["noite", set + 40],
    ];
    starts.forEach(([phase, start], i) => {
      const previous = starts[(i + 5) % 6][0];
      const first = Math.ceil(start);
      assert.equal(Cycle.phaseAt(((first % 1440) + 1440) % 1440, rise, set), phase, `${rise}/${set} início de ${phase}`);
      assert.equal(Cycle.phaseAt((((first - 1) % 1440) + 1440) % 1440, rise, set), previous, `${rise}/${set} antes de ${phase}`);
    });
  }
});

test("horários seguem o sol real (nascer 05:05, pôr 17:40)", () => {
  assert.equal(Cycle.phaseAt(245, 305, 1060), "aurora");
  assert.equal(Cycle.phaseAt(244, 305, 1060), "noite");
  assert.equal(Cycle.phaseAt(1000, 305, 1060), "crepusculo");
  assert.equal(Cycle.phaseAt(1100, 305, 1060), "noite");
});

test("todo minuto do dia tem horário e a sequência segue a ordem do dia", () => {
  for (const [sunrise, sunset] of [[360, 1080], [305, 1060], [420, 1170], [270, 1020]]) {
    const seen = [];
    for (let m = 0; m < 1440; m++) {
      const p = Cycle.phaseAt(m, sunrise, sunset);
      assert.ok(PHASES.includes(p), `minuto ${m}: ${p}`);
      if (seen[seen.length - 1] !== p) seen.push(p);
    }
    assert.deepEqual(seen, ["noite", ...PHASES], `${sunrise}/${sunset}`);
  }
});

const range = (a, b) => Array.from({ length: b - a + 1 }, (_, i) => a + i);

test("clima pelo código WMO, de 0 a 100", () => {
  const nublado = new Set([2, 3, 45, 48, ...range(71, 77), 85, 86]);
  const chuvoso = new Set([...range(51, 67), ...range(80, 82), ...range(95, 99)]);
  for (const code of range(0, 100)) {
    const expected = chuvoso.has(code) ? "chuvoso" : nublado.has(code) ? "nublado" : "limpo";
    assert.equal(Cycle.climateFor(code), expected, `código ${code}`);
  }
});

test("clima desconhecido ou ausente vira limpo", () => {
  for (const code of [undefined, null, NaN, -1, 4, 100, "x"])
    assert.equal(Cycle.climateFor(code), "limpo", String(code));
});

test("nome do arquivo da variação", () => {
  assert.equal(Cycle.imageName("meio-dia", "chuvoso"), "meio-dia-chuvoso.webp");
  assert.equal(Cycle.imageName("aurora", "limpo"), "aurora-limpo.webp");
});

test("hora ISO do Open-Meteo vira minuto do dia", () => {
  assert.equal(Cycle.minuteOfIso("2026-12-17T05:05"), 305);
  assert.equal(Cycle.minuteOfIso("2026-12-17T17:40"), 1060);
  assert.equal(Cycle.minuteOfIso("2026-12-17T05:05:00"), 305);
  assert.equal(Cycle.minuteOfIso("2026-12-17T00:00"), 0);
  assert.equal(Cycle.minuteOfIso("2026-12-17T23:59"), 1439);
  assert.ok(Number.isNaN(Cycle.minuteOfIso("")));
  assert.ok(Number.isNaN(Cycle.minuteOfIso(undefined)));
});

const smoothstep = (s) => s * s * (3 - 2 * s);
const SUNS = [[360, 1080], [305, 1060], [315, 1071], [420, 1170], [270, 1020], [0, 720]];

function startsFor(rise, set) {
  const noon = (rise + set) / 2;
  return [
    ["aurora", rise - 60], ["manha", rise + 30], ["meio-dia", noon - 90],
    ["tarde", noon + 90], ["crepusculo", set - 60], ["noite", set + 40],
  ].map(([n, s]) => [n, ((s % 1440) + 1440) % 1440]);
}

function weights(b) {
  const w = Object.fromEntries(PHASES.map((p) => [p, 0]));
  w[b.from] += 1 - b.t;
  w[b.to] += b.t;
  return w;
}

test("mistura: janela de 60 min centrada em cada virada, peso em smoothstep", () => {
  for (const [rise, set] of SUNS) {
    startsFor(rise, set).forEach(([phase, start], i) => {
      const previous = PHASES[(PHASES.indexOf(phase) + 5) % 6];
      for (const d of [-30, -15, -1, 0, 1, 15, 29]) {
        const minute = ((start + d) % 1440 + 1440) % 1440;
        const b = Cycle.blendAt(minute, rise, set);
        const where = `${rise}/${set} ${phase} d=${d}`;
        assert.equal(b.from, previous, `${where} from`);
        assert.equal(b.to, phase, `${where} to`);
        assert.ok(Math.abs(b.t - smoothstep((d + 30) / 60)) < 1e-9, `${where} t=${b.t}`);
      }
    });
  }
});

test("mistura: fora das janelas mostra só o horário atual", () => {
  for (const [rise, set] of SUNS) {
    const starts = startsFor(rise, set).map(([, s]) => s);
    for (let m = 0; m < 1440; m++) {
      const far = starts.every((s) => {
        const d = ((m - s + 720) % 1440 + 1440) % 1440 - 720;
        return d < -30 || d >= 30;
      });
      if (!far) continue;
      const p = Cycle.phaseAt(m, rise, set);
      assert.deepEqual({ ...Cycle.blendAt(m, rise, set) }, { from: p, to: p, t: 1 }, `${rise}/${set} minuto ${m}`);
    }
  }
});

test("mistura: a imagem dominante é sempre a do horário atual", () => {
  for (const [rise, set] of [...SUNS, [600, 930]]) {
    for (let m = 0; m < 1440; m++) {
      const b = Cycle.blendAt(m, rise, set);
      const dominant = b.t >= 0.5 ? b.to : b.from;
      assert.equal(dominant, Cycle.phaseAt(m, rise, set), `${rise}/${set} minuto ${m}`);
      assert.ok(b.t >= 0 && b.t <= 1, `${rise}/${set} minuto ${m} t=${b.t}`);
    }
  }
});

test("mistura: sem saltos entre minutos seguidos, inclusive na meia-noite", () => {
  for (const [rise, set] of SUNS) {
    for (let m = 0; m < 1440; m++) {
      const a = weights(Cycle.blendAt(m, rise, set));
      const b = weights(Cycle.blendAt((m + 1) % 1440, rise, set));
      for (const p of PHASES)
        assert.ok(Math.abs(a[p] - b[p]) <= 0.026, `${rise}/${set} minuto ${m}→${m + 1} ${p}: ${a[p]}→${b[p]}`);
    }
  }
});

test("mistura: sem nascer/pôr usa 06:00 e 18:00", () => {
  for (let m = 0; m < 1440; m++)
    assert.deepEqual({ ...Cycle.blendAt(m) }, { ...Cycle.blendAt(m, 360, 1080) }, `minuto ${m}`);
});

test("mistura: em dia curto a janela encolhe para o horário mais curto", () => {
  const [rise, set] = [600, 930];
  const starts = startsFor(rise, set);
  const shortest = Math.min(...starts.map(([, s], i) => ((starts[(i + 1) % 6][1] - s) % 1440 + 1440) % 1440));
  assert.equal(shortest, 15);
  const half = shortest / 2;
  for (const [phase, start] of starts) {
    const previous = PHASES[(PHASES.indexOf(phase) + 5) % 6];
    const at = (d) => Cycle.blendAt(((start + d) % 1440 + 1440) % 1440, rise, set);
    assert.deepEqual({ ...at(-half) }, { from: previous, to: phase, t: 0 }, `${phase} início da janela`);
    assert.ok(Math.abs(at(0).t - 0.5) < 1e-9, `${phase} meio da janela`);
    const before = at(-half - 0.5);
    assert.equal(before.to, previous, `${phase} antes da janela: ${JSON.stringify(before)}`);
    assert.ok(before.t > 0.99, `${phase} antes da janela: t=${before.t}`);
  }
});

test("mistura: janela que atravessa a meia-noite", () => {
  const [rise, set] = [75, 800];
  const cases = [[1440 - 15, 0], [1440 - 1, 14], [0, 15], [10, 25], [44, 59]];
  for (const [minute, sinceWindow] of cases) {
    const b = Cycle.blendAt(minute, rise, set);
    assert.equal(b.from, "noite", `minuto ${minute}`);
    assert.equal(b.to, "aurora", `minuto ${minute}`);
    assert.ok(Math.abs(b.t - smoothstep(sinceWindow / 60)) < 1e-9, `minuto ${minute} t=${b.t}`);
  }
  assert.deepEqual({ ...Cycle.blendAt(1440 - 16, rise, set) }, { from: "noite", to: "noite", t: 1 });
  assert.deepEqual({ ...Cycle.blendAt(45, rise, set) }, { from: "aurora", to: "aurora", t: 1 });
});
