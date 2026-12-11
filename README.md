# meu-fedora

Automação para configurar um **Fedora KDE desktop** recém-formatado de forma
reproduzível. Orquestra a máquina inteira e **delega o terminal** ao
[meu-terminal](https://github.com/AlexsanderCallou/Meu-Terminal).

> ⚠️ **Experimental.** Script novo, ainda **não testado numa instalação limpa**
> de ponta a ponta — valide numa VM/máquina de descarte antes de confiar nele.
> Ele instala programas e altera configurações do sistema. Leia antes de rodar.

## O que é

Um orquestrador em **arquivo único** (`meu-fedora.sh`), bash puro, **idempotente**
e **sem segredos**. Modo **máquina nova**, dirigido por **perguntas na hora**
(Enter aceita o default; em modo não-interativo usa os defaults).

Ele **não** reconfigura o terminal: clona e roda o `meu-terminal` para isso.

## Pré-requisitos

- **Fedora** com **KDE Plasma** (Wayland). Fora disso ele avisa/recusa.
- `sudo` disponível (ele instala `git`/`curl`/`flatpak` se faltarem).
- **Drivers de hardware (GPU/áudio/vídeo) ficam por sua conta** — variam por
  máquina e versão; o script não os instala.

## Uso

```bash
git clone https://github.com/AlexsanderCallou/meu-fedora.git
cd meu-fedora
bash meu-fedora.sh
```

## O que ele faz (etapas)

1. **Pré-requisitos** — detecta Fedora/KDE e avisa sobre os drivers.
2. **Terminal** — clona e roda o `meu-terminal` (`script-linux.sh`).
3. **Programas (dnf)** — Chrome, VS Code, Docker CE, cloudflared, AnyDesk,
   FortiClient (cada um opcional, via repo oficial).
4. **Flatpaks** — Bitwarden, Teams, Spotify, Bottles, Podman Desktop,
   Audacity, FreeCAD, OnlyOffice, VLC (lista editável).
5. **Discord** — escolha na hora: **Phoenix** (RPM nativo em Rust, novidade) ou
   **Flatpak** (Flathub, cliente clássico), ou pular. Default (Enter) = Phoenix.
6. **OneDrive** — instala o cliente; login opcional (default: depois). A bandeja
   (`onedrive_tray`) é compilada do upstream só se você quiser.
7. **KDE/Plasma** — tema **Breeze Dark** e papel de parede via **Wallhaven**
   (pergunta o termo de busca).
8. **Comandos** — instala em `~/.local/bin`: `reset-forticlient`, `clima`,
   `cheatsheet` e o `fedora-system-snapshot` (em `/usr/local/bin`).
9. **Snapshots** — aplica regras do `snapper` (timeline off; retenção 7d/3m/2a).
10. **Hostname** — pergunta (default: não mexe).
10. **Relatório** — resume os próximos passos (reiniciar `plasmashell`, logins
    pendentes, drivers etc.).

## Customização (para quem forka)

- Tudo é perguntado na hora — marque o que quer, com defaults sensatos.
- Apps Flatpak: edite o array `FLATPAK_APPS` no script.
- Versão do FortiClient: variável `FORTICLIENT_VER`.
- Comandos: adicione/edite arquivos em `bin/` (são copiados para `~/.local/bin`).
- Papel de parede: o termo de busca do Wallhaven é perguntado (default neutro).

## O que fica de fora

Segredos (chaves, senhas, tokens), perfis/credenciais de conexão (login/perfil de
VPN/RDP), perfil do navegador, favoritos do painel, GNOME, modo add/rollback e
drivers de hardware. Veja o [`AGENTS.md`](AGENTS.md) para o escopo completo.

## Créditos

- Terminal: [meu-terminal](https://github.com/AlexsanderCallou/Meu-Terminal).
- Bandeja do OneDrive: [onedrive_tray](https://github.com/DanielBorgesOliveira/onedrive_tray)
  de Daniel Borges Oliveira (**GPLv3**) — compilado do upstream, não redistribuído.
- Cliente OneDrive: [abraunegg/onedrive](https://github.com/abraunegg/onedrive).

## Validar

```bash
bash -n meu-fedora.sh
```
