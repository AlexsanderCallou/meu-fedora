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

O tema é para **KDE Plasma 6**, com Wayland na máquina de referência. Em Fedora
com GNOME ou outro desktop, o instalador executa as etapas gerais. Detecte o
desktop pela sessão, pergunte quando ela não o identificar e peça o aceite do
tema antes de aplicar as etapas do Plasma/KWin.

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
- **Protótipo é referência visual, não de comportamento.** Mudança no
  comportamento das janelas ou do KDE que o protótipo só sugere precisa do aceite
  explícito do dono, citando o efeito. O projeto não imita o Omarchy/Hyprland.
- **As janelas abrem como no KDE padrão**, com barra de título e botões. Não criar
  regra global em `kwinrulesrc` nem passar ao Farol variáveis de ambiente: os apps
  abertos por ele as herdam.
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

- Desktop: **Fedora KDE Plasma 6 / Wayland**, tema do Plasma `meu-fedora`,
  ícones `meu-fedora-line` e esquema **Catppuccin Mocha** por padrão.
- Painel superior: os números das áreas de trabalho antecedem a mídia, que
  aparece só com uma faixa tocando ou pausada. A bandeja e o Kickoff nativos
  preservam as escolhas de visibilidade e os favoritos locais ao reaplicar o tema.
- Bandeja dos apps: ícones de linha para **FortiClient** (escudo por estado,
  cadeado pequeno quando a VPN está conectada) e **OneDrive** (nuvem, seta
  circular dentro da nuvem ou nuvem cortada). Originais do FortiClient recebem
  backup com timestamp. O OneDrive incorpora os SVGs durante a compilação.
  O **Spotify** (Flatpak) pede o ícone da bandeja pelo nome
  `com.spotify.Client-symbolic`, então basta o SVG de linha no tema
  `meu-fedora-line` (contexto `apps/22`); o `com.spotify.Client` **sem** sufixo
  fica de fora, para o menu e a barra de tarefas manterem o ícone verde original.
  Tematizar a bandeja só funciona para apps que expõem um **nome** de ícone
  (`IconName` no StatusNotifierItem); apps que empurram um **pixmap** pronto não
  passam pelo tema. O **Kasts** é desse tipo: manda um pixmap a partir de um SVG
  compilado no próprio binário (`kasts-tray-light.svg` no `qrc`), então nenhum
  tema o alcança — mudá-lo exigiria repacotar o app, **fora de escopo** (não
  confundir com o FortiClient, que lê os ícones de arquivos em disco e por isso
  é substituível).
- **Comando `meu-fedora`** (`bin/meu-fedora`): `comandos`, `snapshot`,
  `manual` (`docs/guides/manual.md`) e `atualizar`. O `atualizar` avança o
  clone em `~/.local/share/meu-fedora/repo` e roda `meu-fedora.sh
  --atualizar`, que **nunca pergunta**: reaplica só o que a máquina já tem
  (pergunta nesse modo é erro, `no_questions_in_update`). Não refaz escolhas
  nem instala programas. Os comandos pessoais ficam em
  `~/.config/meu-fedora/comandos.txt`, fora do repo.
- **Restaurar snapshot no Fedora**: o sistema monta `subvol=root`, então
  `snapper rollback` não tem efeito. O manual ensina btrfs-assistant ou
  `snapper undochange`.
- **FortiClient preso após queda do túnel**: o `forticlient/recover-vpn`
  (NetworkManager-dispatcher, `no-wait.d`) reinicia o `systemd-resolved` e o
  `forticlient` só quando nenhuma interface `fctvpn*` existe e o
  `/etc/resolv.conf` ainda é o gerado pelo FortiClient. Ele nunca derruba nem
  reconecta a VPN. O `reset-forticlient` continua como recurso manual.
- Papel de parede: **Ciclo do Dia** por padrão. O cenário troca de **pintura**
  por horário (aurora, manhã, meio-dia, tarde, crepúsculo, noite) × clima
  (limpo, nublado, chuvoso), sem efeitos animados. As pinturas vizinhas se
  misturam em 60 min na virada do horário; o clima troca num fade de 20 s. Os oito cenários têm as
  18 versões; o **Sertão Vivo** é o inicial. Só a paisagem procedural usa cores.
  A coleção tem oito cenários ilustrados e a paisagem procedural. O cenário
  é selecionado nas configurações do Plasma e o clima vem desligado.
  **Wallhaven** (`com.plasma.wallpaper.wallhaven`, busca por **texto**) e manter
  o papel de parede atual continuam disponíveis no instalador.
- **Farol** é o lançador opcional no Wayland. **Meta+Espaço** abre e fecha o
  Farol, que usa o mecanismo de busca do KRunner. Preserve os outros atalhos
  do KRunner.
- Snapshots: **snapper** + **btrfs-assistant** (disco btrfs + LUKS); o script
  **configura as regras**. No Fedora 45 KDE limpo o snapper não vem de
  fábrica: o script oferece instalar (validado em VM em 2026-12-18).
- Programas de terceiros habituais (repos próprios): **Google Chrome**,
  **VS Code**, **Docker CE**, **AnyDesk**, **cloudflared**, **FortiClient**.
  (NVIDIA = driver → pré-requisito manual; Steam não instalado → fora.)
- Flatpaks habituais: Bitwarden, Teams, Spotify, Bottles, Podman
  Desktop, Audacity, FreeCAD, OnlyOffice, VLC.
- **Discord**: etapa própria (não é mais só Flatpak). Pergunta na hora entre
  **RPM oficial** (download `.rpm` de `discord.com`, em `DISCORD_RPM_URL`) e
  **Flatpak** (Flathub), ou pular — default (Enter) = RPM. Os dois são o cliente
  oficial em **Electron**; muda só o empacotamento. O **Phoenix** (cliente nativo
  em Rust/GPUI da própria Discord) é **alpha liberado por rollout server-side** e
  **não** sai por essa URL — o instalador não o entrega (quando a Discord o ativar
  na conta, o próprio updater troca o client). Não rotular essa etapa de "Phoenix".
- **Meta+setas / Meta+PgUp são do script `kwin/custom-tile-60-40`** (60/40 no
  ultrawide, 50/50 no resto, gap, passa entre monitores; PgUp = maximizar com
  gap). As ações nativas *Quick Tile* e *Maximizar* ficam **sem tecla**. Antes de
  religar QUALQUER atalho, listar quem já usa a tecla (inclusive scripts do KWin).
- Node via **asdf**; terminal **zsh + Oh My Zsh (MTSH)** — herdados do
  meu-terminal.

## Como validar

```bash
bash -n meu-fedora.sh              # sintaxe
node --test 'tests/**/*.test.mjs'  # lógica pura (papel de parede etc.)
```

Mudança que afete instalação nova: validar numa VM com Fedora KDE limpo
(quickemu, snapshot "limpo" antes de rodar), com os padrões e com os
opcionais aceitos, reiniciar e rodar de novo para conferir que nada muda.
Lições da validação de 2026-12-18 (Fedora 45):

- Atualizar o sistema antes de instalar; senão um `dnf install` puxa só parte
  do Qt/KDE e o plasmashell deixa de abrir.
- Depois do upgrade, reiniciar o plasmashell antes de montar o painel.
- A ordem do painel vai no `AppletOrder` com o plasmashell parado; o `index`
  da API de script não é confiável e o plasmashell salva a ordem em memória
  ao fechar.
- Instalar só as dependências que faltam (pedir um pacote já instalado pode
  puxar a variante i686).

## Eukosmia

- Technology: other: bash (com plugins QML/JS do Plasma)
- Profile: simplificado
- Official language: pt-BR
- Conversation language: pt-BR
- Memory: ai-memory

### Baseline (adoção em 2026-12-17)

Só as regras universais valem (não há padrão Eukosmia para bash/QML).
Divergências aceitas como conhecidas:

- **Sem `src/`**: o código de produção fica em pastas por componente na raiz
  (`meu-fedora.sh`, `bin/`, `kwin/`, `launcher/`, `plasmoid/`,
  `plasma-theme/`, `icons/`, `wallpapers/`). Componente novo entra como pasta
  na raiz, no mesmo estilo.
- **`tests/`** cobre só a lógica pura testável com `node --test`; o resto
  segue validado com `bash -n` e na máquina real.

Specs ficam em `ai/specifications/`, planos em `ai/plans/`.
