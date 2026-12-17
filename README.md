# meu-fedora

Automação para configurar um **Fedora** recém-formatado. Para usar o tema e a
barra deste projeto, instale o **Fedora KDE Plasma Desktop**. O script também
executa as etapas gerais no Fedora com GNOME ou outro ambiente e **delega o terminal** ao
[meu-terminal](https://github.com/AlexsanderCallou/Meu-Terminal).

> ⚠️ **Experimental.** Script novo, ainda **não testado numa instalação limpa**
> de ponta a ponta — valide numa VM/máquina de descarte antes de confiar nele.
> Ele instala programas e altera configurações do sistema. Leia antes de rodar.

## O que é

Um orquestrador Bash (`meu-fedora.sh`) com recursos do tema incluídos no
repositório. Modo **máquina nova**, sem segredos e dirigido por **perguntas na hora**
(Enter aceita o default; em modo não-interativo usa os defaults).

Ele **não** reconfigura o terminal: clona e roda o `meu-terminal` para isso.

## Pré-requisitos

- **Fedora** é obrigatório. Para a personalização completa, use uma sessão
  **KDE Plasma 6**. A máquina de referência usa Wayland.
- **GNOME e outros ambientes** recebem as etapas compatíveis, como terminal,
  aplicativos, comandos, snapshots quando disponíveis e hostname. O projeto
  tem tema, painel, papéis de parede e atalhos próprios para o Plasma/KWin.
- `sudo` disponível (ele instala `git`/`curl`/`flatpak` se faltarem).
- **Drivers de hardware (GPU/áudio/vídeo) ficam por sua conta** — variam por
  máquina e versão; o script não os instala.

## Uso

```bash
git clone https://github.com/AlexsanderCallou/meu-fedora.git
cd meu-fedora
bash meu-fedora.sh
```

Execute como seu usuário, dentro da sessão gráfica. O script detecta o desktop
pelas variáveis da sessão. Se elas estiverem ausentes, pergunta entre KDE
Plasma, GNOME e outro ambiente. Sem terminal interativo e sem um desktop
identificado, roda apenas as etapas gerais.

No KDE, responda **sim** a **Aplicar o tema meu-fedora no KDE Plasma?**
(padrão com Enter) para abrir as escolhas de cor, painel, papel de parede e
KWin. Se preferir pular, o instalador segue com as etapas gerais. Em GNOME e
outros ambientes ele informa que o tema requer Plasma e segue a instalação.

## O que ele faz (etapas)

1. **Pré-requisitos** — verifica o Fedora, identifica o ambiente gráfico e
   avisa sobre os drivers.
2. **Terminal** — clona e roda o `meu-terminal` (`script-linux.sh`).
3. **Programas (dnf)** — Chrome, VS Code, Docker CE, cloudflared, AnyDesk,
   FortiClient (cada um opcional, via repo oficial). Com o tema aceito, o
   FortiClient recebe escudos de linha na bandeja. O estado VPN conectada tem
   um cadeado dentro do escudo. A instalação salva os ICOs originais com
   timestamp antes de substituí-los.
4. **Flatpaks** — Bitwarden, Teams, Spotify, Bottles, Podman Desktop,
   Audacity, FreeCAD, OnlyOffice, VLC (lista editável).
5. **Discord** — escolha na hora: **Phoenix** (RPM nativo em Rust, novidade) ou
   **Flatpak** (Flathub, cliente clássico), ou pular. Default (Enter) = Phoenix.
6. **OneDrive** — instala o cliente; login opcional (default: depois). A bandeja
   (`onedrive_tray`) é opcional. Com o tema aceito, ela mostra uma nuvem em
   repouso, uma seta circular dentro da nuvem ao sincronizar e uma nuvem cortada
   quando o cliente para. A bandeja tem seu próprio serviço de usuário
   (`onedrive-tray.service`). Para a mesma conta, use esse serviço **ou**
   `onedrive.service`.
7. **KWin — áreas** — `Meta+Tab` em ciclo (dá a volta); `Alt+Tab` fica só para
   o seletor de janelas (opt-in).
8. **KWin/Plasma — visual** (só KDE, após aceitar o tema): instala os três **esquemas de cores**
   (Catppuccin Mocha, Tokyo Night e Nord) por padrão e pergunta qual ativar.
   Se escolher instalar só um, ele é ativado na hora. Inclui a opção de janelas
   **sem barra de título** (default: não — some o botão de fechar), **gaps** do
   tiling (4/8/12px) e **altura do painel** (26/32/34px).
   Aplica ao vivo o que dá; o resto pede relogar.
9. **KWin — scripts** (opt-in, só KDE): instala os scripts de `kwin/`:
    `custom-tile-60-40` (`Meta+←/→` = tiling **60/40** no ultrawide e **50/50** no
    resto, com o gap escolhido, passando para o monitor vizinho na borda;
    `Meta+↑/↓` = metade da coluna; `Meta+PgUp` = maximizar **com gap**, de novo
    volta; a janela nunca encosta no painel flutuante), `desktop-create-delete`
    (`Ctrl+Meta+↑/↓` cria/remove área) e `quit-active-application` (`Ctrl+Meta+C`).
    As ações nativas Quick Tile e Maximizar ficam **sem tecla** para não brigarem.
10. **Barra híbrida** (opt-in, só KDE): instala o **tema de ícones de linha**
    `meu-fedora-line` (`icons/meu-fedora-line/`), o **tema do Plasma** `meu-fedora`
    (`plasma-theme/meu-fedora/`, com SVGs de linha para o painel) e o **plasmoid próprio**
    (`plasmoid/org.meufedora.bar/`, modos `clock`, `stats` e `workspaces`), e reconstrói o
    **painel do topo** com os **widgets originais do KDE** — áreas de trabalho
    (números), mídia, teclado, bluetooth, rede, volume, bateria, bandeja e Kickoff —
    mais o relógio + clima (popup com calendário + previsão + local) e CPU/RAM.
    O controlador de mídia aparece com uma faixa tocando ou pausada, com
    8 px de espaço após os números das áreas de trabalho. O instalador
    reaproveita a bandeja e o Kickoff existentes. Widgets que ganharam
    lugar no painel saem da bandeja, e as escolhas de visibilidade dos demais
    itens são preservadas.
    Lê o clima de `~/.config/meu-fedora/clima.env` (pergunta a cidade se ainda
    não existir). Reinicie o `plasmashell` para ver.
11. **Papel de parede** (só KDE) — o padrão é **Ciclo do Dia**, uma paisagem
    local que muda de cor com a hora. Também dá para buscar por texto no
    **Wallhaven** ou manter o papel de parede atual.
12. **Comandos** — instala em `~/.local/bin`: `reset-forticlient`, `clima`,
    `cheatsheet` e o `fedora-system-snapshot` (em `/usr/local/bin`).
13. **Snapshots** — aplica regras do `snapper` (timeline off; retenção 7d/3m/2a).
14. **Hostname** — pergunta (default: não mexe).
15. **Relatório** — resume os próximos passos (reiniciar `plasmashell`, logins
    pendentes, drivers etc.).

## Customização (para quem forka)

- Tudo é perguntado na hora — marque o que quer, com defaults sensatos.
- Apps Flatpak: edite o array `FLATPAK_APPS` no script.
- Versão do FortiClient: variável `FORTICLIENT_VER`.
- Comandos: adicione/edite arquivos em `bin/` (são copiados para `~/.local/bin`).
- Papel de parede: o **Ciclo do Dia** acompanha o relógio local, com tons frios
  durante o dia, quentes no fim da tarde e vinho a partir das 23h. As paletas e
  os horários ficam em `wallpapers/org.meufedora.ciclodia/contents/ui/main.qml`.
  Para trocar, clique com o botão direito na área de trabalho e abra as
  configurações de papel de parede. Se escolher Wallhaven durante a instalação,
  o script pergunta o termo de busca.
  A coleção de oito cenários em desenvolvimento está documentada em
  [`wallpapers/README.md`](wallpapers/README.md).
- Visual: as paletas ficam embutidas no script. Para alternar entre as instaladas,
  abra **Configurações do Sistema** e procure por **Cores**. O instalador também
  pergunta a distância entre janelas em mosaico e a altura do painel.
- Scripts do KWin: `kwin/<id>/` (o gap fica em `kwinrc`, grupo
  `[Script-custom-tile-60-40]`, chave `gap`).
- Barra: o tema de ícones fica em `icons/meu-fedora-line/` e o código QML em
  `plasmoid/org.meufedora.bar/` (Plasma/Applet com os modos `clock`, `stats`
  e `workspaces`). O visual acompanha o esquema de cores e a fonte é `BAR_FONT` (default
  `D2KodingLigature Nerd Font Mono`). Instale à mão para iterar:
  `kpackagetool6 -t Plasma/Applet -u plasmoid/org.meufedora.bar` e copie `icons/meu-fedora-line`
  para `~/.local/share/icons/meu-fedora-line` e `plasma-theme/meu-fedora` para
  `~/.local/share/plasma/desktoptheme/` (`plasma-apply-desktoptheme meu-fedora`).
- Ícones dos aplicativos: os SVGs do FortiClient e do OneDrive ficam em
  `icons/tray/`. Atualizações do RPM do FortiClient podem restaurar os ICOs
  originais. O OneDrive incorpora os SVGs na compilação da bandeja.

## O que fica de fora

Segredos (chaves, senhas, tokens), perfis/credenciais de conexão (login/perfil de
VPN/RDP), perfil do navegador, favoritos do painel, tema próprio para GNOME
e outros desktops, modo add/rollback e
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
