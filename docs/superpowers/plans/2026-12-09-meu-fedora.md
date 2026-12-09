# meu-fedora.sh — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans para implementar tarefa a tarefa. Passos usam checkbox (`- [ ]`).

**Goal:** Escrever o `meu-fedora.sh` — orquestrador único que configura um Fedora KDE recém-formatado, delegando o terminal ao `meu-terminal`.

**Architecture:** Arquivo único bash (`set -euo pipefail`) no estilo do `script-linux.sh`: helpers + uma função por etapa + `main()` que as chama na ordem. Prompt-driven (Enter/≤3). Modo máquina nova.

**Tech Stack:** Bash puro; `dnf`, `flatpak`, `kwriteconfig6`, `snapper`, `hostnamectl`.

**Spec:** `docs/superpowers/specs/2026-12-09-meu-fedora-design.md` (+ `AGENTS.md`, `docs/inventario.md`).

## Global Constraints

- Bash puro, idempotente, **sem segredos**; `bash -n meu-fedora.sh` limpo a cada tarefa.
- Prompt-driven: **Enter = default**, decisões objetivas, **≤3 opções**. Não-interativo (`[ ! -t 0 ]`) = usa defaults, nunca trava.
- Backups `*.bak-<timestamp>` antes de sobrescrever; **não forçar** reboot/chsh.
- **Nenhuma credencial** no repo/arquivo (login sempre interativo).
- Scripts genéricos (`bin/*`): sem caminhos/hosts/usuários chumbados (usar `$HOME`/`$(id -un)`/perguntas).

## Review Focus

- Fora de **Fedora/KDE** → `detect_system` avisa/recusa sem quebrar.
- Idempotência das escritas de Plasma/snapper (rodar 2× não duplica/corrompe).
- Prompt em modo não-interativo → cai no default.
- OneDrive/FortiClient: instala/configura, login só interativo (nada salvo).
- Plasma só reflete após reiniciar `plasmashell` → dito no relatório.

---

### Task 1: Scaffold + helpers + detecção + pré-requisitos (etapa 0)

**Files:** Create `meu-fedora.sh`.

**Interfaces — Produces:** `info warn step die`, `have`, `as_root`, `backup_file`, `ensure_local_bin`, `ask_yn <pergunta> <default:s|n>`, `ask_choice <pergunta> <opt1> [opt2] [opt3]` (Enter=1ª), `detect_system` (define `IS_FEDORA`,`IS_KDE`), `preflight`, `main`.

- [ ] Shebang + `set -euo pipefail` + cores/`info/warn/step/die` (espelhar `script-linux.sh`).
- [ ] `have`, `as_root`, `backup_file`, `ensure_local_bin` (iguais ao meu-terminal).
- [ ] `ask_yn`/`ask_choice`: respeitam `[ ! -t 0 ]` (default) e Enter=default.
- [ ] `detect_system`: Fedora via `/etc/os-release`; KDE via `$XDG_CURRENT_DESKTOP`. Se não-Fedora → `die`; se não-KDE → `warn` e seguir (ou `die`, ver spec).
- [ ] `preflight`: avisa que drivers (GPU/áudio/vídeo) são manuais; garante `git curl flatpak` (instala via dnf se faltar).
- [ ] `main`: chama na ordem — `detect_system; preflight; step_terminal; step_dnf_apps; step_flatpaks; step_onedrive; step_kde; step_commands; step_snapshots; step_hostname; print_report`. Stubs vazios por ora.
- [ ] `bash -n meu-fedora.sh` → OK. Commit.

### Task 2: Etapa 1 — terminal delegado (`step_terminal`)

- [ ] `step_terminal`: `git clone`/`pull` do `meu-terminal` em `~/.cache/meu-fedora/meu-terminal` e roda `bash script-linux.sh` (modo instalação nova; perfil desktop auto). Idempotente (pull se já clonado). `bash -n`. Commit.

### Task 3: Etapa 2 — apps dnf de terceiros (`step_dnf_apps`)

- [ ] `step_dnf_apps`: por app (Chrome, VS Code, Docker CE, cloudflared, AnyDesk, FortiClient), `ask_yn` e, se sim, adiciona o repo oficial (com backup do `.repo` se existir) e `dnf install`. Pular o que já tem (`have`/`rpm -q`). Docker: habilitar/`enable --now docker` + grupo. `bash -n`. Commit.

### Task 4: Etapa 3 — flatpaks (`step_flatpaks`)

- [ ] `step_flatpaks`: garante Flathub; `ask_yn` pra instalar o bloco; instala a lista (Bitwarden, Discord, Teams/teams-for-linux, Spotify, Bottles, Podman Desktop, Audacity, FreeCAD, OnlyOffice, VLC), pulando os já instalados. `bash -n`. Commit.

### Task 5: Etapa 4 — OneDrive (`step_onedrive`)

- [ ] `step_onedrive`: instala o cliente `onedrive` + tray; `ask_choice "login agora/depois"`; se agora, dispara o fluxo interativo de login (sem salvar nada). `bash -n`. Commit.

### Task 6: Etapa 5 — KDE/Plasma (`step_kde`)

- [ ] `step_kde`: aplica **Breeze Dark** (`LookAndFeelPackage` via `plasma-apply-lookandfeel -a org.kde.breezedark.desktop` ou `kwriteconfig6`); configura **wallpaper Wallhaven** perguntando o termo de busca (editar `plasma-org.kde.plasma.desktop-appletsrc` com backup, plugin `com.plasma.wallpaper.wallhaven`); settings-chave. Avisar que precisa reiniciar `plasmashell`. Idempotente. `bash -n`. Commit.

### Task 7: Etapa 6 — comandos genéricos (`step_commands` + `bin/*`)

**Files:** Create `bin/reset-forticlient`, `bin/clima`, `bin/fedora-system-snapshot`, `bin/cheatsheet`.

- [ ] Escrever os 4 scripts genéricos (sem dados pessoais): `reset-forticlient` (reinicia `systemd-resolved`+`forticlient`); `clima` (Open-Meteo, **pergunta/` arg de localização**); `fedora-system-snapshot` (rsync dos dotfiles do `$HOME` → `/var/lib/system-config-backup/$(id -un)/` + `snapper -c root create`, com lock/guarda-1x-dia/`--force`); `cheatsheet` (lista só os comandos que o script instala).
- [ ] `step_commands`: `ensure_local_bin`; copia os `bin/*` pra `~/.local/bin` (com backup), `chmod +x`. `bash -n`. Commit.

### Task 8: Etapa 7 — snapshots (`step_snapshots`)

- [ ] `step_snapshots`: garante config `root` do snapper (cria se faltar: `snapper -c root create-config /`); aplica as regras (backup do `/etc/snapper/configs/root`): `TIMELINE_CREATE=no`, `TIMELINE_LIMIT_{DAILY=7,MONTHLY=3,YEARLY=2,HOURLY=0,WEEKLY=0,QUARTERLY=0}`, `NUMBER_LIMIT=50`, `NUMBER_LIMIT_IMPORTANT=10`, `SPACE_LIMIT=0.5`, `FREE_LIMIT=0.2` (via `snapper set-config` ou edição idempotente). `bash -n`. Commit.

### Task 9: Etapa 8 — hostname (`step_hostname`)

- [ ] `step_hostname`: `ask_yn` "mudar hostname?"; se sim, lê o novo e `as_root hostnamectl set-hostname`. `bash -n`. Commit.

### Task 10: Etapa 9 — relatório (`print_report`)

- [ ] `print_report`: resume o que foi feito; **próximos passos** (reiniciar `plasmashell`/relogar, logins pendentes OneDrive/FortiClient, drivers por conta do usuário); lembra dos backups `*.bak`. `bash -n`. Commit.

### Task 11: Validação final

- [ ] `bash -n meu-fedora.sh` limpo; revisar o diff inteiro (idempotência, zero segredo, `|| true` nos pontos certos).
- [ ] (Usuário) rodar numa VM/instalação Fedora KDE limpa.
