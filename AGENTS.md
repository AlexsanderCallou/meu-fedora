# AGENTS.md

Guia para agentes de IA (Claude, Codex, etc.) que trabalhem neste repositório.

## O que é

`meu-fedora`: script de automação para deixar um **Fedora KDE desktop**
recém-formatado configurado do jeito do Alexsander, de forma
**reproduzível/automatizada** — o tempo não importa; importa **não ser manual**.
Modo **máquina nova** apenas (sem add/rollback como no meu-terminal, por ser mais
complexo; reavaliar no futuro).

É um **orquestrador**: a etapa de terminal é **delegada** ao projeto
[`meu-terminal`](https://github.com/AlexsanderCallou/Meu-Terminal) via `git clone`
+ rodar o `script-linux.sh` (que detecta o perfil *desktop* sozinho). O
meu-fedora cuida do **resto da máquina**: programas, Chrome (só settings),
personalização do KDE, papel de parede, regras de snapshot, alias/comandos
genéricos.

Escopo atual: **KDE Plasma** (Wayland). GNOME fica de fora por ora (futuro — só
se houver um GNOME montado pra isso).

## Regras ao editar

- Bash puro, **idempotente**, **sem segredos** (chaves, senhas, tokens, IPs
  corporativos/VPN).
- **Prompt-driven**: nada de arquivos de config pré-editados. As escolhas são
  perguntadas **na hora**, com UX mínima: **voto no Enter**, decisões
  **objetivas de marcar**, **no máximo 3 opções** por pergunta, com default
  sensato. (automação, não velocidade — pode levar o tempo que for)
- **Terminal = delegado**: não duplicar Ghostty/zsh/nvim/fonte. `git clone` do
  meu-terminal e rodar o script dele — é a **primeira etapa** (resolve inclusive
  o git `user.email`, perguntando).
- **Customizável / open source**: não chumbar os gostos do dono; quem forka deve
  conseguir pôr os seus (pelas próprias perguntas na hora).
- Backups com timestamp antes de sobrescrever (`*.bak-<timestamp>`).
- **Não forçar** reboot/logout; **avisar** o que precisa para aplicar (reiniciar
  `plasmashell`, relogar etc.).
- **Drivers de hardware (GPU/áudio/vídeo) ficam FORA da automação**: variam por
  máquina e por versão de software. Entram só como **pré-requisito avisado** — o
  usuário se vira pra instalar. (Ex.: a máquina de referência é **AMD**, não
  NVIDIA; automatizar driver chutaria errado.)
- Testar sintaxe após editar: `bash -n meu-fedora.sh`.
- **Inventário sempre verificado na máquina real** antes de assumir qualquer
  coisa (mesma regra do meu-terminal).

## O que é PESSOAL (fica FORA do repo)

> **Princípio (o dono cravou):** fora ficam só **segredos** (tokens, logins,
> senhas, chaves) e **dados de conexão específicos seus** (perfil/endpoint de
> VPN/RDP). A **configuração do programa para FUNCIONAR na máquina** (instalar,
> ajustar serviços/DNS, deixar pronto) **ENTRA** — é justamente o que se quer
> automatizar. Ex.: instalar e configurar o FortiClient entra; o login/perfil
> VPN dele, não.

- Segredos: `~/.ssh`, GPG, tokens, `.env`, senhas.
- **Perfil do Chrome** (cookies, senhas, histórico, sync, sessões), a **lista de
  extensões** e os **bookmarks**.
- Dados do `~` e o **conteúdo** de snapshots (o script configura *regras*, não
  copia dado).
- **Perfis/credenciais de conexão específicos** (login/token de VPN/RDP,
  endpoints internos) — a *instalação/config* do programa, não (ver princípio).
- **Aliases/cheatsheet com dado específico** (host, IP, usuário, caminho, token)
  — o alias genérico fica; a linha com dado específico sai.
- **Favoritos fixados** no painel do Plasma.

Perguntado na hora (não versionado): git `user.email` (no passo do terminal),
**hostname**, qual **papel de parede**.

## Convenções do usuário (taste) — a verificar/evoluir no inventário

> Semeado a partir de um 1º inventário da máquina; confirmar antes de codar.

- Desktop: **Fedora KDE Plasma 6 / Wayland**, tema global **Breeze Dark**.
- Papel de parede: plugin **Wallhaven** do Plasma (`com.plasma.wallpaper.wallhaven`,
  busca por **texto**).
- Snapshots: **snapper** + **btrfs-assistant** (disco btrfs + LUKS); o script
  **configura as regras**, não instala do zero (já vêm no Fedora KDE).
- Programas de terceiros habituais (repos próprios): **Google Chrome**,
  **VS Code**, **Docker CE**, **AnyDesk**, **cloudflared**, **FortiClient**.
  (NVIDIA = driver → pré-requisito manual; Steam não instalado → fora.)
- Flatpaks habituais: Bitwarden, Teams, Spotify, Bottles, Podman
  Desktop, Audacity, FreeCAD, OnlyOffice, VLC.
- **Discord**: etapa própria (não é mais só Flatpak). Pergunta na hora entre
  **Phoenix** (RPM nativo em Rust, novidade; endpoint stable oficial de `.rpm`,
  em `DISCORD_RPM_URL`) e **Flatpak** (Flathub, cliente clássico), ou pular —
  default (Enter) = Phoenix.
- Node via **asdf**; terminal **zsh + Oh My Zsh (MTSH)** — herdados do
  meu-terminal.

## Como validar

```bash
bash -n meu-fedora.sh              # sintaxe
```
