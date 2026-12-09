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
| Fortinet | `forticlient` | **NÃO — VPN corporativa (pessoal/fora)** |
| Copr scottames | `ghostty` | **NÃO aqui — vem do meu-terminal** |

Repos habilitados mas sem pacote instalado detectado: **RPM Fusion NVIDIA** e
**RPM Fusion Steam** (dependem de hardware/gosto — tratar como opcionais).

## Programas — Flatpak (10 apps)

Bitwarden, Discord, Teams (teams-for-linux), Spotify, Bottles, Podman Desktop,
Audacity, FreeCAD, OnlyOffice, VLC.

## Papel de parede

- Plugin do Plasma: **Wallhaven** (`com.plasma.wallpaper.wallhaven`) — busca por
  **texto** no wallhaven.cc. (há também `org.kde.image` no outro monitor/tela.)
- Ferramenta de imagem estática disponível: `plasma-apply-wallpaperimage`.

## KDE look & feel

- Global theme: **Breeze Dark** (`org.kde.breezedark.desktop`).
- Painéis: **3** (maioria `location=0`, um `location=3`).
- Cores/ícones/fonte/cursor: não capturados nos arquivos padrão (default do
  Breeze Dark ou em chaves diferentes) — reinspecionar se formos clonar o visual.

## Aliases / zsh pessoal

- `~/.zshrc.local` tem **1** alias: `connect-ollama-local` (valor pode ter
  host/porta → tratar como pessoal; o genérico é que entra).
- "Cheatsheet" mencionado pelo dono não encontrado no `.zshrc.local` — **perguntar
  onde vive**.
