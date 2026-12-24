# meu-fedora

Automação para configurar um **Fedora** recém-formatado. Para usar o tema e a
barra deste projeto, instale o **Fedora KDE Plasma Desktop**. O script também
executa as etapas gerais no Fedora com GNOME ou outro ambiente e **delega o terminal** ao
[meu-terminal](https://github.com/AlexsanderCallou/Meu-Terminal).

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
sudo dnf install -y git   # o Fedora KDE não traz o git de fábrica
git clone https://github.com/AlexsanderCallou/meu-fedora.git
cd meu-fedora
bash meu-fedora.sh
```

Feito para o gosto do autor: instala programas e altera configurações do
sistema. Leia antes de rodar.

Execute como seu usuário, dentro da sessão gráfica. O script detecta o desktop
pelas variáveis da sessão. Se elas estiverem ausentes, pergunta entre KDE
Plasma, GNOME e outro ambiente. Sem terminal interativo e sem um desktop
identificado, roda apenas as etapas gerais.

No KDE, responda **sim** a **Aplicar o tema meu-fedora no KDE Plasma?**
(padrão com Enter) para abrir as escolhas de cor, painel, papel de parede e
KWin. Se preferir pular, o instalador segue com as etapas gerais. Em GNOME e
outros ambientes ele informa que o tema requer Plasma e segue a instalação.

## Depois da instalação: o comando `meu-fedora`

```bash
meu-fedora comandos            # os comandos do meu-fedora e os seus
meu-fedora snapshot [--force]  # cria um snapshot do sistema
meu-fedora atualizar           # baixa a versão nova e reaplica o que está instalado
meu-fedora manual              # manual, inclusive como restaurar um snapshot
```

O `atualizar` não faz perguntas e não muda suas escolhas. Ele usa uma cópia do
repositório em `~/.local/share/meu-fedora/repo`, criada pelo instalador. Numa
máquina instalada antes de o comando existir, rode uma vez
`bash meu-fedora.sh --atualizar` a partir de um clone do repositório. O manual
completo está em [docs/guides/manual.md](docs/guides/manual.md).

## O que ele faz (etapas)

1. **Pré-requisitos** — verifica o Fedora, identifica o ambiente gráfico,
   avisa sobre os drivers e oferece atualizar o sistema antes de instalar
   (recomendado: num Fedora recém-instalado, instalar sem atualizar pode
   deixar o KDE com bibliotecas de versões diferentes).
2. **Terminal** — clona e roda o `meu-terminal` (`script-linux.sh`).
3. **Programas (dnf)** — Chrome, VS Code, Docker CE (substitui o Docker do
   Fedora, se o meu-terminal o tiver instalado), cloudflared, AnyDesk,
   FortiClient (cada um opcional, via repo oficial). Com o tema aceito, o
   FortiClient recebe escudos de linha na bandeja. O estado VPN conectada tem
   um cadeado dentro do escudo. A instalação salva os ICOs originais com
   timestamp antes de substituí-los. Também pergunta se instala o **destrave
   automático**: quando o túnel cai sem desconectar, o FortiClient fica preso e
   não libera o botão de conectar. Um script do NetworkManager
   (`forticlient/recover-vpn`) percebe a queda e reinicia o `systemd-resolved` e
   o `forticlient`, como o `reset-forticlient`. Ele não reconecta: depois da
   queda, é só clicar em conectar. Os registros ficam em
   `journalctl -t meu-fedora-forticlient`.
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
   Se escolher instalar só um, ele é ativado na hora. Inclui os **gaps** do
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
11. **[Farol](#farol)** (opcional, só KDE Wayland) — **Meta+Espaço** abre e
    fecha o lançador, com resultados do KRunner e busca pelo navegador padrão.
12. **Papel de parede** (só KDE) — instala a coleção [Ciclo do Dia](#papéis-de-parede--ciclo-do-dia)
    por padrão. Também dá para buscar por texto no **Wallhaven** ou manter o
    papel de parede atual.
13. **Comandos** — instala em `~/.local/bin`: `meu-fedora`, `reset-forticlient`,
    `clima` e o `fedora-system-snapshot` (em `/usr/local/bin`). Se existir uma
    `cheatsheet` antiga, o conteúdo dela vira `~/.config/meu-fedora/comandos.txt`.
14. **Snapshots** — aplica regras do `snapper` (timeline off; retenção 7d/3m/2a).
15. **Hostname** — pergunta (default: não mexe).
16. **Relatório** — resume os próximos passos (reiniciar `plasmashell`, logins
    pendentes, drivers etc.).

## Farol

O Farol é o lançador do meu-fedora. Ele abre centralizado na tela, usa as
cores do Plasma e lista resultados dos provedores ativos do **KRunner**.
Conforme os provedores habilitados, você pode abrir aplicativos e arquivos,
executar comandos ou fazer contas no próprio campo de busca.

### Instalação e requisitos

Use **Fedora KDE Plasma 6 em uma sessão Wayland**. Execute `bash meu-fedora.sh`
dentro da sessão, aceite o tema e responda **sim** a **Usar o Farol no
Meta+Espaço?**. O padrão é pular essa etapa. O instalador adiciona as
dependências que faltarem e registra **Farol** no menu de aplicativos.

| Dependência | Para que serve |
| --- | --- |
| `qt6-qtdeclarative-devel` | Fornece o `qml-qt6`, que executa a interface. |
| `plasma-milou` | Fornece o modelo QML com os resultados do KRunner. |
| `layer-shell-qt` | Posiciona a janela e dá foco ao campo de busca no Wayland. |
| `plasma5support` | Executa a integração com o navegador a partir do QML. |

A etapa usa o D-Bus da sessão para cadastrar o atalho global. A execução
usa o `systemd` do usuário e o `flock` para alternar entre abrir e fechar
uma única instância. A busca na web usa o `xdg-mime` para identificar o
navegador padrão. Essas ferramentas vêm na instalação usual do Fedora KDE.

### Uso

| Ação | Comando |
| --- | --- |
| Abrir ou fechar | **Meta+Espaço**. Você também pode abrir pelo menu **Farol**. |
| Fechar | **Esc** ou clique fora da caixa de busca. |
| Abrir um resultado | Use **↑** e **↓** para selecionar e pressione **Enter**, ou clique no resultado. |
| Pesquisar na web | Digite a consulta e pressione **Ctrl+Enter** ou clique em **Pesquisar na web**. |

A busca na web usa o mecanismo de busca do **navegador padrão**, com
suporte a **Chrome, Chromium e Firefox**. Para escolher o navegador, abra
**Configurações do Sistema › Aplicativos padrão**. Para trocar o buscador,
use as configurações do próprio navegador. A consulta só é enviada ao
navegador quando você aciona **Pesquisar na web**.

### Atalhos e diagnóstico

Se **Meta+Espaço** pertencer ao KRunner, o instalador passa esse atalho ao
Farol e preserva os outros, como **Alt+Espaço** quando já estiver configurado.
Se o atalho pertencer a outro aplicativo, abra **Configurações do Sistema ›
Atalhos**, procure **Farol** e escolha uma combinação disponível. Também é ali
que você pode devolver **Meta+Espaço** ao KRunner.

Se o Farol não abrir pelo atalho, tente pelo menu de aplicativos ou rode
`~/.local/bin/meu-fedora-launcher` no terminal. Para ver erros de execução,
use `journalctl --user -u meu-fedora-launcher.service -b`.

## Papéis de parede — Ciclo do Dia

Cada cenário tem uma pintura para cada horário (aurora, manhã, meio-dia,
tarde, crepúsculo e noite) e clima (limpo, nublado e chuvoso). O plugin
troca a pintura sozinho, misturando as pinturas vizinhas aos poucos perto de
cada virada de horário, e funciona offline, com céu limpo e sol das 06:00
às 18:00. São oito cenários ilustrados com 18 pinturas cada; o **Sertão
Vivo** é o cenário inicial.

![Prévia da coleção Ciclo do Dia com Sertão Vivo, Sertão, Sertão Cartoon, Horizonte, Horizonte Nord, Refúgio Penthouse, Refúgio Hacker e Refúgio Pixel](wallpapers/colecao.webp)

1. No Fedora KDE, aceite o tema e escolha **Ciclo do Dia** na etapa de papel
   de parede. Depois da instalação, reinicie o Plasma Shell como indicado no
   relatório.
2. Clique com o botão direito na área de trabalho e abra **Configurar área de
   trabalho e papel de parede**. Em **Ciclo do Dia**, escolha um **Cenário** e
   clique em **Aplicar**.
3. Para seguir o tempo e o nascer e pôr do sol da sua cidade, marque **Usar o
   clima e o sol da cidade**. Se o instalador já tiver encontrado a cidade do relógio,
   ela aparecerá no campo **Localidade**. Para trocar ou definir a cidade, digite
   um nome como **Recife - PE - Brasil**, clique em **Buscar**, selecione o
   resultado e clique em **Aplicar**.

[Abra as artes individuais e veja como a coleção funciona.](wallpapers/README.md)

## Customização (para quem forka)

- Tudo é perguntado na hora — marque o que quer, com defaults sensatos.
- Apps Flatpak: edite o array `FLATPAK_APPS` no script.
- Versão do FortiClient: variável `FORTICLIENT_VER`.
- Comandos: adicione/edite arquivos em `bin/` (são copiados para `~/.local/bin`).
- Farol. A interface fica em [`launcher/Main.qml`](launcher/Main.qml) e a
  integração com o navegador em [`launcher/web-search`](launcher/web-search).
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
