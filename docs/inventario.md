# Inventário da máquina de referência

> Levantado em 2026-12-09 na máquina KDE do dono. **A confirmar** antes de codar.
> Dados pessoais (perfil Chrome, bookmarks, extensões, segredos, favoritos do
> painel, VPN corporativa) NÃO entram — ver `AGENTS.md`.

## Sistema

- Fedora 44 **KDE Plasma 6.8.4** / **Wayland** (KWin 6.8.4).
- Disco: **btrfs + LUKS**, subvols `/` (root) e `/home`.

## Snapshots (já instalados — configurar regras, não instalar)

- `snapper 0.13.0` + `btrfs-assistant` + `btrfs-progs 7.1`.
- timeshift: ausente.

## Programas — dnf, vendor não-Fedora (escolha deliberada)

| Vendor | Pacote(s) | Automatizar? |
|---|---|---|
| Google | `google-chrome-stable` | a confirmar |
| Microsoft | `code` (VS Code) | a confirmar |
| Docker | `docker-ce`, `-cli`, `-buildx-plugin`, `-compose-plugin`, `-rootless-extras`, `containerd.io` | a confirmar |
| Cloudflare | `cloudflared` | a confirmar |
| AnyDesk | `anydesk` | a confirmar |
| Fortinet | `forticlient` | **SIM** — instalar/configurar entra; só login/perfil VPN fica fora |
| AnyDesk | `anydesk` | **SIM** (confirmado pelo dono) |
| Copr scottames | `ghostty` | **NÃO aqui — vem do meu-terminal** |

Repos RPM Fusion **NVIDIA** e **Steam** habilitados, mas **sem pacote instalado**:
- **Steam**: não instalado (rpm nem flatpak) → **fora** por padrão.
- **NVIDIA**: não instalado; a GPU da máquina é **AMD Radeon (Krackan 840M/860M)**,
  então o repo nvidia é resíduo. **Drivers (GPU/áudio/vídeo) → pré-requisito
  manual, fora da automação** (variam por máquina/versão).

## Programas — Flatpak (10 apps)

Bitwarden, Discord, Teams (teams-for-linux), Spotify, Bottles, Podman Desktop,
Audacity, FreeCAD, OnlyOffice, VLC.

## Papel de parede

- Plugin do Plasma: **Wallhaven** (`com.plasma.wallpaper.wallhaven`) — busca por
  **texto** no wallhaven.cc. (há também `org.kde.image` no outro monitor/tela.)
- Ferramenta de imagem estática disponível: `plasma-apply-wallpaperimage`.

## KDE look & feel

Registro inicial de 2026-12-09.

- Global theme: **Breeze Dark** (`org.kde.breezedark.desktop`).
- Painéis: **3** (maioria `location=0`, um `location=3`).
- Cores/ícones/fonte/cursor: não capturados nos arquivos padrão (default do
  Breeze Dark ou em chaves diferentes) — reinspecionar se formos clonar o visual.

Verificado na sessão de referência em 2026-12-13.

- Painel superior de 34 px com áreas numeradas, mídia condicional, relógio e
  clima, CPU/RAM, indicadores nativos, bandeja e Kickoff.
- Tema do Plasma `meu-fedora` e ícones `meu-fedora-line`. O esquema ativo na
  conferência era **Nord**. O padrão do instalador é **Catppuccin Mocha**,
  com Tokyo Night e Nord também disponíveis.
- Bandeja do OneDrive recompilada com três estados. O FortiClient carrega os
  ICOs de linha de `/opt/forticlient/images/`.

## Comandos personalizados (`~/.local/bin`) — decidido com o dono

**Ficam** (genéricos / config, sem segredo):
- `reset-forticlient` — reinicia `systemd-resolved` + `forticlient`. O
  `forticlient/recover-vpn` faz o mesmo sozinho quando o túnel cai sem desconectar.
- `clima` — clima (Open-Meteo); **perguntar a localização** (hoje fixa no código).
- `onedrive_tray` — tray do OneDrive; **instala + pergunta "login agora/depois"**.
- `cheatsheet` — substituída pelo comando `meu-fedora` (2026-12-22):
  `meu-fedora comandos` mostra os comandos do projeto e o
  `~/.config/meu-fedora/comandos.txt` do usuário, para onde o instalador migra
  a `cheatsheet` existente.
- `fedora-system-snapshot` — wrapper que tira um snapshot rápido do sistema
  (recriar genérico; conteúdo exato a ler via sudo).

**Saem** (conexão específica / pessoal / sem uso):
- `*-rdp` (+ `-d`, `-s`, `-x`, `-vpn`) — RDP corporativo (servidor/domínio/usuário
  específicos; senha vem do keyring).
- `connect-ollama-local` — túnel SSH (usuário + IP de LAN específicos).
- `ydotoold-start/status/stop`; `google-chrome-limited` (no-op); `clone` (não
  existe mais na máquina).
- Seções do cheatsheet: compartilhamento de teclado/mouse e **VPS pessoal** (produção).

## Snapshots — replicar a CONFIGURAÇÃO (não os snapshots)

Config do snapper (`/etc/snapper/configs/root`) a replicar:
- `TIMELINE_CREATE="no"` — **sem snapshot automático horário** (decisão do dono).
- `TIMELINE_CLEANUP="yes"` com retenção: `DAILY=7`, `MONTHLY=3`, `YEARLY=2`
  (`HOURLY/WEEKLY/QUARTERLY=0`), `TIMELINE_MIN_AGE=3600`.
- `NUMBER_CLEANUP="yes"`: `NUMBER_LIMIT=50`, `NUMBER_LIMIT_IMPORTANT=10`,
  `NUMBER_MIN_AGE=3600`.
- `SPACE_LIMIT=0.5`, `FREE_LIMIT=0.2`, `EMPTY_PRE_POST_CLEANUP=yes`.
- `grub-btrfs`/`snapper-boot`: não instalados.

`fedora-system-snapshot` (hoje root, caminhos pessoais) faz:
1. `rsync -aAX --numeric-ids --delete` dos **dotfiles** do `$HOME` (`~/.*` só;
   exclui `.cache`, `.npm`, Trash, caches de flatpak) → `/var/lib/system-config-backup/<user>/`.
2. `snapper -c root create --type single --cleanup-algorithm timeline` com
   descrição datada.
3. Lock (`flock`), guarda de 1×/dia (`.last-successful-run`), `--force` ignora.

**Replicar no Meu-Fedora:** aplicar essas regras no snapper e instalar um
`fedora-system-snapshot` **genérico** (usar `$HOME`/`$(id -un)`, sem caminhos
chumbados). Gatilho do comando: manual (conveniência); agendamento opcional.
