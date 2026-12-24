# Identidade de bloqueio e login por tema — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Um passo do meu-fedora que põe bloqueio e login com uma identidade estática por tema (still do cenário ativo) e desliga a tela após ~8 min contra burn-in.

**Architecture:** Nova função `configure_lock_login_identity` no `meu-fedora.sh`. Detecta o papel de parede ativo (plugin + `Scene`), resolve uma imagem estática, grava o bloqueio (`kscreenlockerrc`, sessão), o login (`plasmalogin`, root), e o DPMS (`powermanagementprofilesrc`). Entra no `step_*` do instalador (com aceite) e no `--atualizar` (reaplica sem perguntar). Caminhos de sistema vêm de variáveis de ambiente, para os testes redirecionarem ao sandbox.

**Tech Stack:** Bash puro; `kreadconfig6`/`kwriteconfig6`; `as_root` (sudo); testes `node --test` via `tests/meu-fedora/sandbox.mjs`.

**Spec:** `ai/specifications/2026-12-24-identidade-lock-login-design.md`

## Global Constraints

- Bash puro, **idempotente**, sem segredos. Backups `*.bak-<timestamp>` antes de sobrescrever.
- Não forçar reboot/logout; **avisar** o efeito (bloqueio/login mudam; tela apaga em ~8 min).
- `--atualizar` **nunca pergunta** e **reaplica só o que a máquina já tem** (flag de "feito").
- Caminhos de sistema parametrizados por env, com default real:
  - `MEU_FEDORA_PLASMALOGIN_CONF_D` (default `/etc/plasmalogin.conf.d`)
  - `MEU_FEDORA_LOGIN_WALLPAPER_DIR` (default `/usr/share/wallpapers/meu-fedora-login`)
- Still padrão: `crepusculo-limpo.webp`. Desligar tela: ~**480 s**.
- Novos stubs de teste podem ser necessários: `kreadconfig6` (hoje não está em `DEFAULT_STUBS`).

## Review Focus

- **Papel de parede não é Ciclo do Dia nem imagem** (ex.: plugin desconhecido ou nenhum): o passo não deve quebrar nem gravar lixo — avisa e sai. → teste na Task 1.
- **`Scene` ausente/estranho** (Ciclo do Dia sem `Scene` gravado): cai num cenário padrão (`sertao-vivo`) em vez de caminho vazio. → teste na Task 1.
- **Still inexistente** para o `Scene` resolvido: não grava `Image=` apontando para arquivo que não existe; avisa e pula. → teste na Task 1.
- **Reaplicar duas vezes** (`--atualizar`): idempotente, sem segunda cópia nem backup desnecessário, sem pergunta. → teste na Task 4.
- **Login sem root disponível** (`sudo` falha): avisa e segue (bloqueio e DPMS ainda aplicam). → teste na Task 2.

---

### Task 1: Resolver a imagem e gravar o bloqueio

**Files:**
- Modify: `meu-fedora.sh` (nova `resolve_identity_image`, `configure_lockscreen_identity`)
- Test: `tests/meu-fedora/lock-login.test.mjs`

**Interfaces:**
- Produces:
  - `resolve_identity_image` — imprime no stdout o caminho absoluto da imagem a usar, ou vazio+status≠0 se não há imagem aplicável. Lê o plugin ativo e, se `org.meufedora.ciclodia`, a chave `Scene` (default `sertao-vivo`), montando `<plugin-instalado>/contents/images/<Scene>/crepusculo-limpo.webp`. Se `com.plasma.wallpaper.wallhaven` ou `org.kde.image`, usa a imagem configurada daquele plugin.
  - `configure_lockscreen_identity <imagem>` — grava, com backup, em `kscreenlockerrc`: `[Greeter] WallpaperPlugin=org.kde.image` e `[Greeter][Wallpaper][org.kde.image][General] Image=file://<imagem>`.

- [ ] **Step 1: Escrever os testes que falham** em `tests/meu-fedora/lock-login.test.mjs`, usando `makeSandbox`/`runScript` e um helper que chama só a função nova (ex.: rodar o script com uma flag interna de teste `--self-test=lockscreen`, ou `bash -c 'source meu-fedora.sh; ...'` no sandbox). Casos:
  - sandbox com `Scene=horizonte` no `plasma-org.kde.plasma.desktop-appletsrc` e o still presente → `kscreenlockerrc` recebe `Image=file://…/horizonte/crepusculo-limpo.webp`.
  - plugin Wallhaven com `Image` setado → usa essa imagem.
  - plugin `org.kde.image` com `Image` → usa essa imagem.
  - Ciclo do Dia **sem `Scene`** → usa `sertao-vivo`.
  - still inexistente → não grava `Image`, status≠0, aviso.
  - plugin desconhecido/nenhum → status≠0, sem gravar.
- [ ] **Step 2: Rodar e ver falhar** — `node --test tests/meu-fedora/lock-login.test.mjs` → FAIL (funções inexistentes).
- [ ] **Step 3: Implementar** `resolve_identity_image` e `configure_lockscreen_identity` em `meu-fedora.sh`. Ler config com `kreadconfig6 --file "$cfg" --group Containments --group <n> --group Wallpaper --group <plugin> --group General --key …`; achar o diretório do plugin instalado via `${XDG_DATA_HOME:-$HOME/.local/share}/plasma/wallpapers/org.meufedora.ciclodia`. Gravar com `kwriteconfig6` após `backup_file`.
- [ ] **Step 4: Rodar e ver passar** — `node --test tests/meu-fedora/lock-login.test.mjs` → PASS.
- [ ] **Step 5: Commit** — `git add meu-fedora.sh tests/meu-fedora/lock-login.test.mjs && git commit -m "feat(lock): identidade de bloqueio por tema"`.

### Task 2: Login (plasmalogin) — imagem no sistema + drop-in (root)

**Files:**
- Modify: `meu-fedora.sh` (nova `configure_login_identity`)
- Test: `tests/meu-fedora/lock-login.test.mjs`

**Interfaces:**
- Consumes: `resolve_identity_image` (Task 1).
- Produces: `configure_login_identity <imagem>` — copia `<imagem>` para `$MEU_FEDORA_LOGIN_WALLPAPER_DIR/<basename>` via `as_root install -m 0644`, e grava (via `as_root`, com backup) `"$MEU_FEDORA_PLASMALOGIN_CONF_D"/10-meu-fedora.conf` com `[Greeter] WallpaperPlugin=org.kde.image` e `[Greeter][Wallpaper][org.kde.image][General] Image=file://<destino>` + `PreviewImage=…`. Se `as_root` falhar, avisa e retorna ≠0 sem abortar o passo.

- [ ] **Step 1: Testes que falham** — no sandbox, com `MEU_FEDORA_PLASMALOGIN_CONF_D` e `MEU_FEDORA_LOGIN_WALLPAPER_DIR` apontando para pastas do sandbox: a imagem é copiada para o dir de sistema e o `10-meu-fedora.conf` contém `Image=file://<destino>`. Caso `sudo` ausente/falho (stub que sai ≠0) → aviso, sem copiar, status≠0.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar** `configure_login_identity`. Usar os defaults de env do Global Constraints; escrever o `.conf` num tmp e instalar com `as_root install`, ou `as_root kwriteconfig6 --file "$dropin" …` (decidir pelo que respeita o `sudo` do sandbox — `install`/`tee` de um arquivo montado).
- [ ] **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Commit** — `feat(login): identidade de login no plasmalogin`.

### Task 3: Desligar a tela (DPMS)

**Files:**
- Modify: `meu-fedora.sh` (nova `configure_screen_off`)
- Test: `tests/meu-fedora/lock-login.test.mjs`

**Interfaces:**
- Produces: `configure_screen_off [segundos]` (default 480) — grava, com backup, em `powermanagementprofilesrc` o `idleTime` do desligar-tela no perfil `AC` (e `Battery`, com valor menor ou igual). Chaves exatas a confirmar na execução (micro-teste), mas o teste fixa o que **nós** gravamos.

- [ ] **Step 1: Teste que falha** — `powermanagementprofilesrc` passa a conter o `idleTime=480` no grupo do DPMS/AC após o passo.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar** `configure_screen_off` com `kwriteconfig6` nos grupos do `powermanagementprofilesrc`.
- [ ] **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Commit** — `feat(dpms): desligar a tela após ~8 min`.

### Task 4: Passo do instalador + fiação no `--atualizar`

**Files:**
- Modify: `meu-fedora.sh` (nova `step_lock_login`; chamada no fluxo de install e no reaplicar do `--atualizar`)
- Test: `tests/meu-fedora/lock-login.test.mjs`

**Interfaces:**
- Consumes: `resolve_identity_image`, `configure_lockscreen_identity`, `configure_login_identity`, `configure_screen_off`.
- Produces: `step_lock_login` — no install, `ask_yn` com aceite citando o efeito; aplica os três e define a flag de "feito". No `--atualizar`, reaplica **sem perguntar** só se a flag existir; idempotente.

- [ ] **Step 1: Testes que falham** —
  - `--atualizar` numa máquina **sem** o passo feito: não aplica nada de lock/login (sem flag).
  - `--atualizar` **com** a flag: reaplica; rodar duas vezes → idempotente, sem segunda cópia/backup, `doesNotMatch(/pergunta/)`.
  - O passo cita o efeito (bloqueio/login mudam; tela apaga) no texto de aceite.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar** `step_lock_login` + a flag (ex.: arquivo-marcador em `~/.config/meu-fedora/` ou detectar o `10-meu-fedora.conf`/`kscreenlockerrc` já gravados) e ligar no install e no `--atualizar` (seguindo o padrão dos outros passos de reaplicar, p.ex. `copy_theme_files`/`REPORT_PLASMA`).
- [ ] **Step 4: Rodar e ver passar** — `node --test tests/meu-fedora/lock-login.test.mjs` e a suíte toda; `bash -n meu-fedora.sh`.
- [ ] **Step 5: Commit** — `feat(lock-login): passo do instalador e reaplicar no --atualizar`.

## Notas de aplicação (root)

As partes de login (Task 2) e DPMS/sistema usam `as_root`. Na máquina do dono, a aplicação real pedirá sudo — entregar o comando/script para ele rodar (ele pediu). Os testes cobrem o comportamento via sandbox (stub de `sudo`).
