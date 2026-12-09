# Design — `meu-fedora.sh`

Data: 2026-12-09

> Complementa o `AGENTS.md` (escopo/regras/taste) e o `docs/inventario.md`
> (retrato real da máquina). Aqui fica a **estrutura** e as **decisões de como**.

## Intenção e porquê

Automatizar a configuração de um **Fedora KDE desktop** recém-formatado, de forma
**reproduzível** (o alvo é *não ser manual*; tempo não importa). É um
**orquestrador**: delega o terminal ao `meu-terminal` (via `git clone` + rodar o
`script-linux.sh`) e cuida do resto da máquina.

## Objetivos

- **Arquivo único** `meu-fedora.sh`, bash puro, **idempotente**, **sem segredos**.
- **Modo máquina nova** apenas (sem add/rollback).
- **Prompt-driven**: perguntas na hora, UX mínima — **voto no Enter**, decisões
  objetivas, **≤3 opções**, default sensato. Não-interativo = usa defaults.
- Delegar o terminal ao `meu-terminal`.
- Backups `*.bak-<timestamp>` antes de sobrescrever; **não forçar** reboot/chsh.

## Não-objetivos / anti-objetivos

- GNOME (só KDE por ora); add/rollback; **drivers de hardware** (GPU/áudio/vídeo
  → pré-requisito manual); conteúdo de snapshots e dados pessoais; **favoritos do
  painel**; guardar credenciais (login é interativo, nunca no repo).

## Restrições

- **KDE Plasma 6 / Wayland**, Fedora (`dnf` + `flatpak`). Deve **detectar e
  avisar/recusar** fora disso (não-Fedora, não-KDE).
- Config do Plasma só aplica de fato reiniciando `plasmashell` — avisar no fim.

## Abordagens consideradas

- **Arquivo único (escolhido):** `meu-fedora.sh` com helpers + uma função por
  etapa — consistente com o `meu-terminal`, fácil de distribuir (clone/curl).
- **Modular (`steps/*.sh`):** mais organizado pro escopo, mas mais peças e
  distribuição mais chata. Rejeitado por ora (consistência + simplicidade).

## Estrutura — etapas (na ordem)

Cada etapa é idempotente e, quando há escolha, pergunta (Enter/≤3).

0. **Pré-requisitos** — detecta Fedora + KDE; avisa que drivers (GPU/áudio/vídeo)
   são manuais; garante `git`/`curl`/`flatpak`.
1. **Terminal (delegado)** — `git clone` do `meu-terminal` num cache
   (`~/.cache/meu-fedora/`) e roda `script-linux.sh` (detecta desktop sozinho;
   resolve git `user.email` perguntando).
2. **Programas — dnf (repos de terceiros)** — Chrome, VS Code, Docker (CE),
   cloudflared, AnyDesk, FortiClient: adiciona o repo oficial de cada e instala
   (perguntando por grupo). *Instalar/configurar entra; login/perfil VPN, não.*
3. **Programas — Flatpak** — Flathub + Bitwarden, Discord, Teams, Spotify,
   Bottles, Podman Desktop, Audacity, FreeCAD, OnlyOffice, VLC (perguntando).
4. **OneDrive** — instala (`onedrive` + tray) e **pergunta "login agora/depois"**;
   credencial é digitada por você, nunca armazenada.
5. **KDE / Plasma** — tema global **Breeze Dark**; **wallpaper Wallhaven**
   (pergunta o termo de busca); settings-chave via `kwriteconfig6`. Favoritos do
   painel ficam fora.
6. **Comandos (`~/.local/bin`)** — instala genéricos (sem dados pessoais):
   `reset-forticlient`, `clima` (pergunta localização), `fedora-system-snapshot`
   (genérico, usa `$HOME`/`$(id -un)`), `cheatsheet` (esqueleto só do que o
   script instala).
7. **Snapshots** — aplica as regras do `snapper` no config `root`:
   `TIMELINE_CREATE=no`, retenção `DAILY=7/MONTHLY=3/YEARLY=2`, `NUMBER_LIMIT=50`
   (`IMPORTANT=10`), `SPACE_LIMIT=0.5`, `FREE_LIMIT=0.2`. Não cria snapshots.
8. **Hostname** — pergunta e aplica (`hostnamectl`), se você quiser mudar.
9. **Relatório / próximos passos** — o que relogar/reiniciar (`plasmashell`),
   logins pendentes (OneDrive/FortiClient), e que drivers são por sua conta.

## O que fica para o builder

- Mapear as chaves exatas de `kwriteconfig6` pro Breeze Dark e pro plugin
  **Wallhaven** (plugin `com.plasma.wallpaper.wallhaven` no
  `plasma-org.kde.plasma.desktop-appletsrc`) + reiniciar `plasmashell`.
- Reescrever genéricos: `clima` (localização por pergunta), `fedora-system-snapshot`
  (sem caminhos chumbados), `cheatsheet` (texto só do que ficou), `reset-forticlient`
  (já genérico).
- Método de aplicar a config do `snapper` (editar `/etc/snapper/configs/root` com
  backup, ou `snapper set-config`), criando o config se não existir.
- Repos oficiais de cada app dnf (Chrome/VS Code/Docker/cloudflared/AnyDesk/
  FortiClient) — verificar o método atual de cada um.

## Riscos a cobrir (Review Focus)

- Rodar fora de **Fedora/KDE** → detectar e avisar/recusar (não quebrar).
- **Idempotência** das escritas de config do Plasma e do snapper (rodar 2× não
  duplica nem corrompe).
- Prompts em **modo não-interativo** (pipe) → cair nos defaults, nunca travar.
- **Nenhuma credencial** acaba no repo/arquivo (OneDrive/FortiClient só login
  interativo).
- Plasma só reflete após reiniciar `plasmashell` → deixar claro no relatório.

## Como validar

```bash
bash -n meu-fedora.sh
```
(teste real: numa VM/instalação Fedora KDE limpa)
