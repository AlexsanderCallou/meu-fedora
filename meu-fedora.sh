#!/usr/bin/env bash
#
# meu-fedora.sh — automação de um Fedora KDE desktop recém-formatado.
# Orquestrador: delega o terminal ao meu-terminal e configura o resto da máquina.
# Bash puro, idempotente, sem segredos. Modo: máquina nova. Prompt-driven.
# Ver AGENTS.md e docs/ para escopo e decisões.
#
set -euo pipefail

# ---------------------------------------------------------------------------
# Saída
# ---------------------------------------------------------------------------
if [ -t 1 ]; then
  B="$(printf '\033[1m')"; G="$(printf '\033[32m')"; Y="$(printf '\033[33m')"
  R="$(printf '\033[31m')"; C="$(printf '\033[36m')"; N="$(printf '\033[0m')"
else
  B=""; G=""; Y=""; R=""; C=""; N=""
fi

info() { printf "${C}[info]${N}  %s\n" "$*"; }
step() { printf "\n${B}${G}==>${N} ${B}%s${N}\n" "$*"; }
warn() { printf "${Y}[aviso]${N} %s\n" "$*" >&2; }
die()  { printf "${R}[erro]${N}  %s\n" "$*" >&2; exit 1; }

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
have() { command -v "$1" >/dev/null 2>&1; }

# install (padrão) ou update (com --atualizar: reaplica sem perguntar).
MEU_FEDORA_MODE=install
# Caminhos de sistema; as variáveis MEU_FEDORA_* existem para os testes.
SYSTEM_BIN="${MEU_FEDORA_SYSTEM_BIN:-/usr/local/bin}"
NM_DISPATCHER_DIR="${MEU_FEDORA_NM_DISPATCHER_DIR:-/etc/NetworkManager/dispatcher.d}"
FCT_IMAGES="${MEU_FEDORA_FCT_IMAGES:-/opt/forticlient/images}"

# O modo atualizar nunca pergunta: uma pergunta ali é erro de programação.
no_questions_in_update() {
  if [ "$MEU_FEDORA_MODE" = update ]; then die "pergunta no modo atualizar: $1"; fi
}

as_root() {
  if [ "$(id -u)" -eq 0 ]; then "$@"; else sudo "$@"; fi
}

backup_file() {  # backup_file <arquivo> — copia com timestamp se já existir
  if [ -e "$1" ]; then
    cp -a -- "$1" "$1.bak-$(date +%Y%m%d-%H%M%S-%N)"
  fi
}

# install_if_changed <modo> <origem> <destino> — instala só se o conteúdo
# difere, com backup do anterior. FILES_CHANGED=1 quando instala.
FILES_CHANGED=0
install_if_changed() {
  local mode="$1" src="$2" dest="$3"
  if [ -f "$dest" ] && cmp -s -- "$src" "$dest"; then return 0; fi
  mkdir -p "$(dirname "$dest")" || return 1
  backup_file "$dest" || return 1
  install -m "$mode" -- "$src" "$dest" || return 1
  FILES_CHANGED=1
}

ensure_local_bin() {
  mkdir -p "$HOME/.local/bin"
  case ":$PATH:" in
    *":$HOME/.local/bin:"*) ;;
    *) export PATH="$HOME/.local/bin:$PATH" ;;
  esac
}

rpm_have() { rpm -q "$1" >/dev/null 2>&1; }

# write_repo <arquivo.repo> <conteúdo> — cria em /etc/yum.repos.d se não existir
# (idempotente: mantém o que já estiver lá).
write_repo() {
  local dest="/etc/yum.repos.d/$1"
  if [ -f "$dest" ]; then
    info "repo $1 já presente (mantendo)"
    return 0
  fi
  info "adicionando repo $1"
  printf '%s\n' "$2" | as_root tee "$dest" >/dev/null
}

# ask_yn <pergunta> [default:s|n] -> 0 = sim, 1 = não. Enter = default.
# Não-interativo (sem TTY) usa o default sem perguntar.
ask_yn() {
  local q="$1" def="${2:-s}" ans prompt
  no_questions_in_update "$q"
  if [ "$def" = s ]; then prompt="[S/n]"; else prompt="[s/N]"; fi
  if [ ! -t 0 ]; then
    ans="$def"
  else
    printf "  %s %s: " "$q" "$prompt"
    IFS= read -r ans || ans=""
    [ -z "$ans" ] && ans="$def"
  fi
  case "$ans" in
    s|S|sim|SIM|y|Y|yes|YES) return 0 ;;
    *)                        return 1 ;;
  esac
}

# ask_choice <pergunta> <op1> [op2] [op3] -> imprime a opção escolhida (stdout).
# Enter = 1ª opção; no máximo 3; os prompts vão pro stderr (stdout fica limpo).
ask_choice() {
  local q="$1"; shift
  local opts=("$@") i ans
  no_questions_in_update "$q"
  if [ ! -t 0 ] || [ "${#opts[@]}" -le 1 ]; then
    printf '%s\n' "${opts[0]}"; return 0
  fi
  printf "  %s\n" "$q" >&2
  for i in "${!opts[@]}"; do
    printf "    [%d] %s\n" "$((i + 1))" "${opts[$i]}" >&2
  done
  printf "  Escolha [1]: " >&2
  IFS= read -r ans || ans=""
  case "$ans" in
    2) printf '%s\n' "${opts[1]:-${opts[0]}}" ;;
    3) printf '%s\n' "${opts[2]:-${opts[0]}}" ;;
    *) printf '%s\n' "${opts[0]}" ;;
  esac
}

# ask_text <pergunta> [default] -> imprime a resposta (stdout). Enter = default.
# Para valores de texto livre (ex.: termo de busca); prompts vão pro stderr.
ask_text() {
  local q="$1" def="${2:-}" ans
  no_questions_in_update "$q"
  if [ ! -t 0 ]; then
    printf '%s\n' "$def"; return 0
  fi
  printf "  %s [%s]: " "$q" "$def" >&2
  IFS= read -r ans || ans=""
  [ -z "$ans" ] && ans="$def"
  printf '%s\n' "$ans"
}

# ---------------------------------------------------------------------------
# Detecção / pré-requisitos (etapa 0)
# ---------------------------------------------------------------------------
APPLY_PLASMA_THEME=0
REPORT_PLASMA=0   # 1 se mexemos no tema/wallpaper (precisa reiniciar o plasmashell)
REPORT_DOCKER=0   # 1 se adicionamos ao grupo docker (precisa relogar)
REPORT_UPGRADE=0  # 1 se o sistema foi atualizado (precisa reiniciar o computador)
TILE_GAP=8             # gap do tiling (px); definido no step_kwin_vibe
PANEL_HEIGHT=""        # preserva a altura se o usuário pular o ajuste

detect_system() {
  local desktop
  # shellcheck disable=SC1091
  . /etc/os-release 2>/dev/null || true
  if [ "${ID:-}" != "fedora" ] && ! printf '%s' "${ID_LIKE:-}" | grep -qw fedora; then
    die "Este script é só para Fedora. Detectado: ${PRETTY_NAME:-desconhecido}."
  fi
  desktop="${XDG_CURRENT_DESKTOP:-${XDG_SESSION_DESKTOP:-${DESKTOP_SESSION:-}}}"
  if [ -z "$desktop" ]; then
    desktop="$(ask_choice "Qual é o seu ambiente gráfico?" \
      "Outro / sem sessão gráfica" "KDE Plasma" "GNOME")"
  fi
  info "Sistema: ${PRETTY_NAME:-Fedora} | Desktop: $desktop"
  APPLY_PLASMA_THEME=0
  case ":${desktop,,}:" in
    *:kde:*|*:kde\ plasma:*|*:plasma:*|*:plasmawayland:*|*:plasmax11:*)
      if ask_yn "Aplicar o tema meu-fedora no KDE Plasma?" s; then
        APPLY_PLASMA_THEME=1
      else
        info "Personalização do Plasma pulada; seguindo com as etapas gerais."
      fi
      ;;
    *)
      warn "O tema meu-fedora requer KDE Plasma. Para $desktop, seguem as etapas gerais."
      ;;
  esac
}

# Depois do 'dnf upgrade', o plasmashell em execução ainda é o antigo, mas os
# widgets em disco já são os novos: montar o painel nele perde widgets (mídia,
# espaçadores, bluetooth — visto no Fedora 45). Reinicia para as versões
# baterem e espera a API de script voltar.
restart_plasmashell_after_upgrade() {
  [ "$APPLY_PLASMA_THEME" = 1 ] || return 0
  restart_plasmashell "para usar a versão atualizada do Plasma"
}

# apply_panel_order <id do painel> <ids separados por ;> — grava a ordem dos
# widgets com o plasmashell parado (rodando, ele salva a ordem em memória ao
# fechar e desfaz a nossa) e o inicia de novo.
apply_panel_order() {
  local cfg="${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc"
  have kwriteconfig6 || return 1
  info "reiniciando o plasmashell para carregar a barra na ordem certa"
  if systemctl --user stop plasma-plasmashell.service 2>/dev/null; then
    kwriteconfig6 --file "$cfg" --group Containments --group "$1" --group General \
      --key AppletOrder -- "$2" || warn "falha ao gravar a ordem da barra."
    systemctl --user start plasma-plasmashell.service 2>/dev/null || true
  else
    { kquitapp6 plasmashell || true; } >/dev/null 2>&1
    sleep 2
    kwriteconfig6 --file "$cfg" --group Containments --group "$1" --group General \
      --key AppletOrder -- "$2" || warn "falha ao gravar a ordem da barra."
    (setsid kstart plasmashell >/dev/null 2>&1 &)
  fi
  local i
  for i in $(seq 1 30); do
    plasma_eval 'print("ok")' | grep -q ok && return 0
    sleep 1
  done
  warn "o plasmashell não respondeu após reiniciar; confira o painel e, se preciso, relogue."
  return 1
}

# restart_plasmashell <motivo> — reinicia o plasmashell da sessão e espera a
# API de script voltar. Sem plasmashell rodando, não faz nada.
restart_plasmashell() {
  pgrep -u "$(id -u)" -x plasmashell >/dev/null 2>&1 || return 0
  info "reiniciando o plasmashell $1"
  if ! systemctl --user restart plasma-plasmashell.service 2>/dev/null; then
    { kquitapp6 plasmashell || true; } >/dev/null 2>&1
    (setsid kstart plasmashell >/dev/null 2>&1 &)
  fi
  local i
  for i in $(seq 1 30); do
    plasma_eval 'print("ok")' | grep -q ok && return 0
    sleep 1
  done
  warn "o plasmashell não respondeu após reiniciar; confira o painel e, se preciso, relogue."
  return 1
}

preflight() {
  step "Pré-requisitos"
  if [ "$(id -u)" -ne 0 ] && ! have sudo; then
    die "sudo não encontrado. Instale o sudo e adicione seu usuário ao grupo wheel."
  fi
  warn "Drivers de hardware (GPU/áudio/vídeo) NÃO são instalados aqui — variam por"
  warn "máquina/versão. Instale-os você (pré-requisito)."
  local p missing=""
  for p in git curl flatpak; do have "$p" || missing="$missing $p"; done
  if [ -n "$missing" ]; then
    info "instalando pré-requisitos:$missing"
    as_root dnf install -y $missing || warn "falha ao instalar:$missing"
  else
    info "pré-requisitos presentes: git, curl, flatpak"
  fi
  # Máquina recém-instalada: atualizar antes de instalar qualquer coisa. Sem
  # isso, um 'dnf install' pode puxar só parte do Qt/KDE para a versão nova e
  # o plasmashell deixa de abrir (visto no Fedora 45 com o Farol).
  local rc=0
  as_root dnf check-upgrade -q --refresh >/dev/null 2>&1 || rc=$?
  if [ "$rc" = 100 ]; then
    if ask_yn "Há atualizações do sistema. Atualizar antes de instalar (recomendado)?" s; then
      if as_root dnf upgrade -y; then
        REPORT_UPGRADE=1
        restart_plasmashell_after_upgrade || true
      else
        warn "falha ao atualizar o sistema; instalar programas pode deixar o Plasma inconsistente."
      fi
    else
      warn "sistema desatualizado: instalar programas pode atualizar só parte do KDE."
    fi
  fi
}

# ---------------------------------------------------------------------------
# Etapas (uma função por etapa; main() as chama na ordem)
# ---------------------------------------------------------------------------
MEU_TERMINAL_URL="https://github.com/AlexsanderCallou/Meu-Terminal.git"

step_terminal() {
  step "Terminal (delegado ao meu-terminal)"
  local cache="$HOME/.cache/meu-fedora" repo
  repo="$cache/meu-terminal"
  mkdir -p "$cache"
  if [ -d "$repo/.git" ]; then
    info "atualizando meu-terminal (git pull)"
    git -C "$repo" pull --ff-only || warn "falha no git pull; usando a cópia atual"
  else
    info "clonando meu-terminal"
    git clone --depth 1 "$MEU_TERMINAL_URL" "$repo" \
      || { warn "falha ao clonar o meu-terminal; etapa do terminal pulada"; return 0; }
  fi
  if [ -f "$repo/script-linux.sh" ]; then
    info "rodando o script-linux.sh (ele detecta o perfil desktop sozinho)"
    ( cd "$repo" && bash script-linux.sh ) \
      || warn "o script-linux.sh retornou erro; confira a saída acima"
  else
    warn "script-linux.sh não encontrado no meu-terminal; etapa pulada"
  fi
}
# Instala forticlient/recover-vpn no NetworkManager-dispatcher: quando o túnel
# cai sem desconexão, reinicia o forticlient para o botão de conectar voltar.
# Fica em no-wait.d (a espera dele não atrasa outros eventos) com o link exigido
# em dispatcher.d. O backup fica fora dessas pastas: o dispatcher executaria a
# cópia.
FORTI_RECOVER_CHANGED=0
FORTI_ICON_CHANGED=0
install_forticlient_recover() {
  local here src dir="$NM_DISPATCHER_DIR" name="90-meu-fedora-forticlient"
  local dest
  here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  src="$here/forticlient/recover-vpn"
  dest="$dir/no-wait.d/$name"
  [ -f "$src" ] && [ -d "$dir" ] || return 1
  if [ -e "$dest" ] && [ -L "$dir/$name" ] && cmp -s "$src" "$dest"; then
    return 0
  fi
  FORTI_RECOVER_CHANGED=1
  if [ -e "$dest" ] && ! cmp -s "$src" "$dest"; then
    as_root install -m 0644 "$dest" "$(dirname "$dir")/$name.bak-$(date +%Y%m%d-%H%M%S)" || return 1
  fi
  as_root install -D -m 0755 -o root -g root "$src" "$dest" &&
    as_root ln -sfn "$dest" "$dir/$name" || return 1
  if have restorecon; then
    as_root restorecon -F "$dest" || return 1
  fi
}

# Instala ícones de linha para os estados da bandeja do FortiClient.
apply_forticlient_icon() {
  local here imgdir tmp state svg dest converted stamp renderer
  here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  imgdir="$FCT_IMAGES"
  [ -d "$imgdir" ] || return 0
  renderer=magick
  if ! have "$renderer"; then
    as_root dnf install -y ImageMagick || {
      warn "não consegui instalar ImageMagick para os ícones do FortiClient"
      return 0
    }
  fi
  tmp="$(mktemp -d)" || { warn "falha ao preparar os ícones do FortiClient"; return 0; }
  stamp="$(date +%Y%m%d-%H%M%S-%N)"
  for state in off-net on-net running vpn_connected; do
    svg="$here/icons/tray/forticlient/fct_${state}.svg"
    dest="$imgdir/fct_${state}.ico"
    converted="$tmp/fct_${state}.ico"
    if [ ! -f "$dest" ] || ! "$renderer" -background none "$svg" -resize 32x32 "$converted"; then
      warn "não consegui preparar o ícone do FortiClient: $state"
      continue
    fi
    cmp -s "$converted" "$dest" && continue
    if as_root cp -a -- "$dest" "$dest.bak-$stamp" &&
       as_root cp -a -- "$dest" "$dest.new-$stamp" &&
       as_root cp -- "$converted" "$dest.new-$stamp" &&
       as_root mv -fT -- "$dest.new-$stamp" "$dest"; then
      FORTI_ICON_CHANGED=1
      info "ícone do FortiClient padronizado: $state"
    else
      warn "falha ao trocar o ícone do FortiClient: $state"
    fi
  done
  rm -rf "$tmp"
}

step_dnf_apps() {
  step "Programas — dnf (repos de terceiros)"

  # Google Chrome
  if ask_yn "Instalar Google Chrome?" s; then
    if rpm_have google-chrome-stable; then
      info "Chrome já instalado"
    else
      write_repo google-chrome.repo '[google-chrome]
name=google-chrome
baseurl=https://dl.google.com/linux/chrome/rpm/stable/x86_64
enabled=1
gpgcheck=1
gpgkey=https://dl.google.com/linux/linux_signing_key.pub'
      as_root dnf install -y google-chrome-stable || warn "falha ao instalar o Chrome"
    fi
  fi

  # Visual Studio Code
  if ask_yn "Instalar Visual Studio Code?" s; then
    if rpm_have code; then
      info "VS Code já instalado"
    else
      as_root rpm --import https://packages.microsoft.com/keys/microsoft.asc \
        || warn "falha ao importar a chave da Microsoft"
      write_repo vscode.repo '[code]
name=Visual Studio Code
baseurl=https://packages.microsoft.com/yumrepos/vscode
enabled=1
autorefresh=1
type=rpm-md
gpgcheck=1
gpgkey=https://packages.microsoft.com/keys/microsoft.asc'
      as_root dnf install -y code || warn "falha ao instalar o VS Code"
    fi
  fi

  # Docker CE
  if ask_yn "Instalar Docker CE?" s; then
    if rpm_have docker-ce; then
      info "Docker já instalado"
    else
      write_repo docker-ce.repo '[docker-ce-stable]
name=Docker CE Stable - $basearch
baseurl=https://download.docker.com/linux/fedora/$releasever/$basearch/stable
enabled=1
gpgcheck=1
gpgkey=https://download.docker.com/linux/fedora/gpg'
      # O meu-terminal (1ª etapa) pode ter trazido o Docker do Fedora
      # (moby-engine/docker-cli), que conflita com o Docker CE: troca por ele.
      local docker_swap=()
      if rpm_have moby-engine || rpm_have docker-cli; then
        info "trocando o Docker do Fedora (moby-engine) pelo Docker CE"
        docker_swap=(--allowerasing)
      fi
      as_root dnf install -y "${docker_swap[@]}" docker-ce docker-ce-cli containerd.io \
        docker-buildx-plugin docker-compose-plugin \
        || warn "falha ao instalar o Docker"
      as_root systemctl enable --now docker || warn "falha ao habilitar o serviço docker"
      if ask_yn "Adicionar seu usuário ao grupo docker (usar sem sudo)?" s; then
        as_root usermod -aG docker "$(id -un)" \
          && REPORT_DOCKER=1 || warn "falha ao adicionar ao grupo docker"
      fi
    fi
  fi

  # cloudflared
  if ask_yn "Instalar cloudflared?" n; then
    if rpm_have cloudflared; then
      info "cloudflared já instalado"
    else
      write_repo cloudflared.repo '[cloudflared-stable]
name=cloudflared-stable
baseurl=https://pkg.cloudflare.com/cloudflared/rpm
enabled=1
type=rpm
gpgcheck=1
gpgkey=https://pkg.cloudflare.com/cloudflare-ascii-pubkey.gpg'
      as_root dnf install -y cloudflared || warn "falha ao instalar o cloudflared"
    fi
  fi

  # AnyDesk
  if ask_yn "Instalar AnyDesk?" n; then
    if rpm_have anydesk; then
      info "AnyDesk já instalado"
    else
      write_repo anydesk.repo '[anydesk]
name=AnyDesk - Stable
baseurl=https://rpm.anydesk.com/$basearch/
enabled=1
gpgcheck=1
repo_gpgcheck=1
gpgkey=https://keys.anydesk.com/repos/RPM-GPG-KEY'
      as_root dnf install -y anydesk || warn "falha ao instalar o AnyDesk"
    fi
  fi

  # FortiClient VPN — sem repo na máquina de referência (instalado de .rpm avulso).
  # Usa o repo oficial do Fortinet; versão em FORTICLIENT_VER (há bug de digest
  # em Fedora recente — a etapa é resiliente e aponta o download oficial).
  if ask_yn "Instalar FortiClient VPN?" n; then
    if rpm_have forticlient; then
      info "FortiClient já instalado"
    else
      local fc_ver fc_url
      fc_ver="${FORTICLIENT_VER:-7.4}"
      # O caminho "fedora/" saiu do ar; o oficial para Fedora/RHEL é o centos/8.
      fc_url="https://repo.fortinet.com/repo/forticlient/${fc_ver}/centos/8/os/x86_64/fortinet.repo"
      if as_root dnf config-manager addrepo --overwrite --from-repofile="$fc_url" 2>/dev/null \
         || as_root dnf config-manager --add-repo "$fc_url" 2>/dev/null; then
        if ! as_root dnf install -y forticlient; then
          warn "FortiClient falhou (bug conhecido de digest em Fedora recente)."
          warn "Baixe o .rpm em https://www.fortinet.com/support/product-downloads/linux"
          as_root rm -f /etc/yum.repos.d/fortinet.repo 2>/dev/null || true
        fi
      else
        warn "não consegui adicionar o repo do Fortinet."
        warn "Baixe o .rpm em https://www.fortinet.com/support/product-downloads/linux"
      fi
    fi
    if [ "$APPLY_PLASMA_THEME" = 1 ] && rpm_have forticlient; then
      apply_forticlient_icon
    fi
    if rpm_have forticlient &&
       ask_yn "Destravar o FortiClient sozinho quando a VPN cair (reinicia o serviço; não reconecta)?" s; then
      if install_forticlient_recover; then
        info "FortiClient: destrave automático ativo. Depois de uma queda, é só conectar de novo."
      else
        warn "não consegui instalar o destrave do FortiClient; use 'reset-forticlient' quando a VPN travar."
      fi
    fi
  fi
}
FLATPAK_APPS=(
  com.bitwarden.desktop                       # Bitwarden
  com.github.IsmaelMartinez.teams_for_linux    # Teams (teams-for-linux)
  com.spotify.Client                           # Spotify
  com.usebottles.bottles                       # Bottles
  io.podman_desktop.PodmanDesktop              # Podman Desktop
  org.audacityteam.Audacity                    # Audacity
  org.freecad.FreeCAD                          # FreeCAD
  org.onlyoffice.desktopeditors                # OnlyOffice
  org.videolan.VLC                             # VLC
)

step_flatpaks() {
  step "Programas — Flatpak"
  if ! have flatpak; then
    warn "flatpak ausente; etapa pulada"
    return 0
  fi
  info "garantindo o remote Flathub"
  as_root flatpak remote-add --if-not-exists flathub \
    https://dl.flathub.org/repo/flathub.flatpakrepo || warn "falha ao adicionar o Flathub"
  printf "  Apps Flatpak previstos:\n"
  local a
  for a in "${FLATPAK_APPS[@]}"; do printf "    - %s\n" "$a"; done
  if ask_yn "Instalar esses Flatpaks?" s; then
    for a in "${FLATPAK_APPS[@]}"; do
      if flatpak info "$a" >/dev/null 2>&1; then
        info "$a já instalado"
      else
        info "instalando $a"
        as_root flatpak install -y flathub "$a" || warn "falha ao instalar $a"
      fi
    done
  fi
}

# Discord — RPM oficial (discord.com) OU Flatpak (Flathub). Os dois são o cliente
# oficial em Electron; muda só o empacotamento (RPM auto-atualiza; Flatpak fica no
# sandbox). A URL é o download .rpm stable oficial; override por DISCORD_RPM_URL se
# precisar. Enter = RPM. (O "Phoenix", cliente nativo em Rust/GPUI da própria
# Discord, é alpha liberado por rollout server-side e NÃO sai por essa URL — quando
# a Discord o ativar, o próprio updater troca o client no lugar.)
DISCORD_RPM_URL="${DISCORD_RPM_URL:-https://discord.com/api/download?platform=linux&format=rpm}"

step_discord() {
  step "Discord"
  local escolha tmp
  escolha="$(ask_choice "Como instalar o Discord?" \
    "RPM oficial (discord.com, Electron)" \
    "Flatpak (Flathub, Electron)" \
    "Pular (não instalar)")"
  case "$escolha" in
    RPM*)
      if rpm_have discord; then
        info "Discord (RPM) já instalado"
      elif flatpak info com.discordapp.Discord >/dev/null 2>&1; then
        info "Discord já instalado via Flatpak; pulando o RPM"
      else
        tmp="$(mktemp -d)"
        info "baixando o Discord (RPM oficial)"
        if curl -fSL --retry 2 -o "$tmp/Discord.rpm" "$DISCORD_RPM_URL"; then
          as_root dnf install -y "$tmp/Discord.rpm" || warn "falha ao instalar o Discord (RPM)"
        else
          warn "falha ao baixar o Discord (RPM)"
          warn "Baixe o .rpm em: $DISCORD_RPM_URL"
        fi
        rm -rf "$tmp"
      fi
      ;;
    Flatpak*)
      if ! have flatpak; then
        warn "flatpak ausente; não dá pra instalar o Discord por Flatpak"
      elif flatpak info com.discordapp.Discord >/dev/null 2>&1; then
        info "Discord (Flatpak) já instalado"
      elif rpm_have discord; then
        info "Discord já instalado via RPM; pulando o Flatpak"
      else
        info "garantindo o remote Flathub"
        as_root flatpak remote-add --if-not-exists flathub \
          https://dl.flathub.org/repo/flathub.flatpakrepo || warn "falha ao adicionar o Flathub"
        info "instalando com.discordapp.Discord"
        as_root flatpak install -y flathub com.discordapp.Discord \
          || warn "falha ao instalar o Discord (Flatpak)"
      fi
      ;;
    *)
      info "Discord: pulado"
      ;;
  esac
}
ONEDRIVE_TRAY_URL="https://github.com/DanielBorgesOliveira/onedrive_tray.git"

# Compila o onedrive_tray (GPLv3, de DanielBorgesOliveira) a partir do upstream e
# instala em ~/.local/bin. Precisa de Qt5 + ferramentas de build.
build_onedrive_tray() (
  local deps src qmake bin here od_icons stage
  deps="gcc-c++ make qt5-qtbase-devel"
  info "instalando dependências de build do tray (Qt5): $deps"
  as_root dnf install -y $deps || { warn "falha ao instalar deps do tray"; return 1; }
  here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  src="$HOME/.cache/meu-fedora/onedrive_tray"
  mkdir -p "$(dirname "$src")"
  if [ -d "$src/.git" ]; then
    git -C "$src" pull --ff-only || warn "git pull do onedrive_tray falhou; usando cópia atual"
  else
    git clone --depth 1 "$ONEDRIVE_TRAY_URL" "$src" \
      || { warn "falha ao clonar o onedrive_tray"; return 1; }
  fi
  # Compila em uma cópia para manter o clone apto a receber atualizações.
  od_icons="$here/icons/tray/onedrive"
  stage="$(mktemp -d)" || return 1
  trap 'rm -rf -- "$stage"' EXIT
  git -C "$src" archive HEAD | tar -x -C "$stage" || return 1
  if [ "$APPLY_PLASMA_THEME" = 1 ]; then
    git -C "$stage" apply --whitespace=nowarn "$od_icons/onedrive-states.patch" ||
      { warn "patch de ícones incompatível com o onedrive_tray"; return 1; }
    cp "$od_icons"/OneDrive*.svg "$stage/images/" || return 1
  fi
  qmake="qmake"
  have qmake-qt5 && qmake="qmake-qt5"
  mkdir -p "$stage/build" || return 1
  ( cd "$stage/build" && "$qmake" ../systray.pro && make -j"$(nproc 2>/dev/null || echo 2)" ) \
    || { warn "falha ao compilar o onedrive_tray"; return 1; }
  bin="$(find "$stage/build" -maxdepth 1 -type f -perm -u+x \
        \( -name onedrive_tray -o -name systray \) 2>/dev/null | head -1)"
  [ -n "$bin" ] || { warn "binário do tray não encontrado após o build"; return 1; }
  ensure_local_bin
  if [ -e "$HOME/.local/bin/onedrive_tray" ]; then
    backup_file "$HOME/.local/bin/onedrive_tray" || return 1
  fi
  install -m 0755 "$bin" "$HOME/.local/bin/onedrive_tray" || return 1
  info "onedrive_tray instalado em ~/.local/bin/onedrive_tray"
)

install_onedrive_tray_service() {
  local unit="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/onedrive-tray.service"
  local fragment
  fragment="$(systemctl --user show onedrive-tray.service --property=FragmentPath --value 2>/dev/null || true)"
  if [ ! -e "$unit" ] && [ -z "$fragment" ]; then
    mkdir -p "$(dirname "$unit")" || return 1
    cat > "$unit" <<'EOF' || return 1
[Unit]
Description=Bandeja do OneDrive
PartOf=graphical-session.target

[Service]
ExecStart=%h/.local/bin/onedrive_tray -s
Restart=on-failure
RestartSec=5
RestartPreventExitStatus=1

[Install]
WantedBy=graphical-session.target
EOF
  fi
  systemctl --user daemon-reload
}

step_onedrive() {
  step "OneDrive"
  if ask_yn "Instalar o OneDrive (cliente abraunegg)?" s; then
    if rpm_have onedrive; then
      info "onedrive já instalado"
    else
      as_root dnf install -y onedrive || { warn "falha ao instalar o onedrive"; return 0; }
    fi
  else
    return 0
  fi

  # Default (Enter) = "depois": não forçamos login. O script nunca guarda credencial.
  local when sync_unit=onedrive.service other_unit=onedrive-tray.service
  if ask_yn "Compilar e instalar a bandeja onedrive_tray (upstream GPLv3, precisa de Qt5)?" n; then
    if build_onedrive_tray && install_onedrive_tray_service; then
      sync_unit=onedrive-tray.service
      other_unit=onedrive.service
    else
      warn "não consegui preparar o serviço da bandeja do OneDrive."
    fi
  fi

  when="$(ask_choice "Autenticar no OneDrive agora?" \
    "depois — eu faço quando quiser" \
    "agora — abre o fluxo de login no navegador")"
  case "$when" in
    agora*)
      info "Autenticação interativa: vai mostrar uma URL; faça login no navegador"
      info "e cole a resposta. (Depois do login ele começa a sincronizar.)"
      if ! onedrive; then
        warn "autenticação não concluída; rode 'onedrive' quando quiser."
      elif ask_yn "Ativar a sincronização automática via $sync_unit?" s; then
        if systemctl --user is-active --quiet "$other_unit" ||
           systemctl --user is-enabled --quiet "$other_unit"; then
          warn "$other_unit já está ativo ou habilitado. Use apenas um serviço para sincronizar."
        else
          systemctl --user enable --now "$sync_unit" ||
            warn "ative depois com: systemctl --user enable --now $sync_unit"
        fi
      fi
      ;;
    *)
      info "Ok — login depois. Quando quiser: 'onedrive' para autenticar e"
      info "'systemctl --user enable --now $sync_unit' para sincronizar (use só um serviço)."
      ;;
  esac
}
# Imprime os números dos desktops em qualquer tela/atividade. Inclui layouts
# nativos que ainda não têm um wallpaperplugin gravado e ignora os painéis.
desktop_containments() {
  local cfg="$1"
  [ -f "$cfg" ] || return 0
  awk '
    function flush() { if (cur != "" && ff0 && (wp || desktop)) print cur }
    /^\[Containments\]\[[0-9]+\]$/ {
      flush(); cur = $0; gsub(/[^0-9]/, "", cur); ff0 = wp = desktop = 0; ingrp = 1; next
    }
    /^\[/ { ingrp = 0 }
    ingrp && /^formfactor=0$/    { ff0 = 1 }
    ingrp && /^wallpaperplugin=/ { wp = 1 }
    ingrp && /^plugin=org\.kde\.(plasma\.folder|desktopcontainment)$/ { desktop = 1 }
    END { flush() }
  ' "$cfg"
}

install_diurnal_wallpaper() {
  local plugin="$1" here pkg dest backups
  here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  pkg="$here/wallpapers/$plugin"
  dest="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/wallpapers/$plugin"
  if ! have kpackagetool6; then
    warn "kpackagetool6 ausente; não consegui instalar o Ciclo do Dia."
    return 1
  fi
  if [ -d "$dest" ]; then
    if diff -qr "$pkg" "$dest" >/dev/null; then
      return 0
    fi
    backups="${XDG_CACHE_HOME:-$HOME/.cache}/meu-fedora"
    mkdir -p "$backups" && cp -a "$dest" "$backups/$plugin.bak-$(date +%Y%m%d-%H%M%S-%N)" || return 1
    kpackagetool6 --type Plasma/Wallpaper --upgrade "$pkg"
  else
    kpackagetool6 --type Plasma/Wallpaper --install "$pkg"
  fi
}

configure_plasma_wallpaper() {
  local modo plugin query cfg cns n k climate lat="" lon="" place="" saved_lat saved_lon saved_place applied=0
  local data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
  cfg="${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc"
  modo="$(ask_choice "Qual papel de parede usar?" \
    "Ciclo do Dia (pinturas que mudam com o horário e o clima)" "Wallhaven (busca por texto)" "Manter o atual")"
  case "$modo" in
    "Manter o atual") return 0 ;;
    Wallhaven*)
      plugin="com.plasma.wallpaper.wallhaven"
      if [ ! -d "$data_home/plasma/wallpapers/$plugin" ] \
         && [ ! -d "/usr/share/plasma/wallpapers/$plugin" ]; then
        warn "Wallhaven ausente. Instale em 'Obter novos plugins de papel de parede' no Plasma."
        return 0
      fi
      query="$(ask_text "Termo de busca do Wallhaven" "nature")"
      ;;
    *)
      plugin="org.meufedora.ciclodia"
      if ! install_diurnal_wallpaper "$plugin"; then
        warn "falha ao instalar o papel de parede Ciclo do Dia."
        return 0
      fi
      climate="${XDG_CONFIG_HOME:-$HOME/.config}/meu-fedora/clima.env"
      if [ -r "$climate" ]; then
        lat="$(sed -n 's/^LAT=//p' "$climate" | head -1)"
        lon="$(sed -n 's/^LON=//p' "$climate" | head -1)"
        place="$(sed -n 's/^PLACE=//p' "$climate" | head -1)"
      fi
      ;;
  esac

  if ! have kwriteconfig6; then
    warn "kwriteconfig6 ausente; selecione o papel de parede nas configurações do Plasma."
    return 0
  fi
  cns="$(desktop_containments "$cfg")"
  if [ -z "$cns" ]; then
    warn "nenhuma área de trabalho identificada; selecione o papel de parede nas configurações do Plasma."
    return 0
  fi
  if ! backup_file "$cfg"; then
    warn "falha ao fazer backup da configuração do papel de parede."
    return 0
  fi
  for n in $cns; do
    if [ "$plugin" = "com.plasma.wallpaper.wallhaven" ]; then
      for k in "Query=$query" "Sorting=relevance" "PuritySFW=true" \
               "PurityNSFW=false" "FillMode=2"; do
        kwriteconfig6 --file "$cfg" --group Containments --group "$n" \
          --group Wallpaper --group "$plugin" --group General \
          --key "${k%%=*}" -- "${k#*=}" || warn "kwriteconfig falhou (${k%%=*})"
      done
    elif [ -n "$lat" ] && [ -n "$lon" ] && have kreadconfig6; then
      local -a wallpaper_config=(--file "$cfg" --group Containments --group "$n"
        --group Wallpaper --group "$plugin" --group General)
      if saved_lat="$(kreadconfig6 "${wallpaper_config[@]}" --key Latitude)" &&
         saved_lon="$(kreadconfig6 "${wallpaper_config[@]}" --key Longitude)" &&
         saved_place="$(kreadconfig6 "${wallpaper_config[@]}" --key Place)" &&
         [[ -z "$saved_lat" || "$saved_lat" == "$lat" ]] &&
         [[ -z "$saved_lon" || "$saved_lon" == "$lon" ]] && [ -z "$saved_place" ]; then
        if { [ -n "$saved_lat" ] || kwriteconfig6 "${wallpaper_config[@]}" --key Latitude -- "$lat"; } &&
           { [ -n "$saved_lon" ] || kwriteconfig6 "${wallpaper_config[@]}" --key Longitude -- "$lon"; }; then
          if [ -n "$place" ]; then
            kwriteconfig6 "${wallpaper_config[@]}" --key Place -- "$place" || warn "falha ao salvar o nome da localidade do papel de parede."
          fi
        else
          warn "falha ao salvar a localidade do papel de parede."
        fi
      fi
    fi
    if kwriteconfig6 --file "$cfg" --group Containments --group "$n" --key wallpaperplugin "$plugin"; then
      REPORT_PLASMA=1
      applied=1
      info "papel de parede configurado na área $n — $modo"
    else
      warn "falha ao configurar o papel de parede na área $n."
    fi
  done
  if [ "$applied" = 1 ] && [ "$plugin" = "org.meufedora.ciclodia" ]; then
    info "Após recarregar o Plasma, o cenário inicial é o Sertão Vivo; para trocar, use 'Configurar área de trabalho e papel de parede'."
    info "Para seguir o clima e o sol da sua cidade, marque 'Usar o clima e o sol da cidade' e confirme ou busque a cidade."
  fi
}

# ---------------------------------------------------------------------------
# Identidade de bloqueio e login: uma imagem estática por tema, derivada do
# papel de parede ativo. Bloqueio (sessão), login (plasmalogin, root) e o
# desligar-tela contra burn-in. Ver ai/specifications/2026-12-24-*.
# ---------------------------------------------------------------------------
IDENTITY_MARKER() { printf '%s/meu-fedora/identidade.aplicada' "${XDG_CONFIG_HOME:-$HOME/.config}"; }

# resolve_identity_image — imprime o caminho da imagem estática a usar no
# bloqueio/login, derivada do papel de parede ativo, ou retorna ≠0.
resolve_identity_image() {
  local cfg cns n plugin scene img data_home
  data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
  cfg="${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc"
  have kreadconfig6 || return 1
  [ -f "$cfg" ] || return 1
  cns="$(desktop_containments "$cfg")"
  for n in $cns; do
    plugin="$(kreadconfig6 --file "$cfg" --group Containments --group "$n" --key wallpaperplugin 2>/dev/null || true)"
    [ -n "$plugin" ] || continue
    img=""
    case "$plugin" in
      org.meufedora.ciclodia)
        scene="$(kreadconfig6 --file "$cfg" --group Containments --group "$n" --group Wallpaper --group "$plugin" --group General --key Scene 2>/dev/null || true)"
        [ -n "$scene" ] || scene="sertao-vivo"
        img="$data_home/plasma/wallpapers/org.meufedora.ciclodia/contents/images/$scene/crepusculo-limpo.webp"
        ;;
      org.kde.image|com.plasma.wallpaper.wallhaven)
        img="$(kreadconfig6 --file "$cfg" --group Containments --group "$n" --group Wallpaper --group "$plugin" --group General --key Image 2>/dev/null || true)"
        img="${img#file://}"
        ;;
      *) continue ;;
    esac
    if [ -n "$img" ] && [ -f "$img" ]; then printf '%s\n' "$img"; return 0; fi
  done
  return 1
}

# configure_lockscreen_identity <imagem> — grava a imagem no bloqueio (sessão).
configure_lockscreen_identity() {
  local img="$1" rc
  rc="${XDG_CONFIG_HOME:-$HOME/.config}/kscreenlockerrc"
  have kwriteconfig6 || return 1
  backup_file "$rc" || true
  kwriteconfig6 --file "$rc" --group Greeter --key WallpaperPlugin org.kde.image || return 1
  kwriteconfig6 --file "$rc" --group Greeter --group Wallpaper --group org.kde.image \
    --group General --key Image "file://$img" || return 1
}

# configure_login_identity <imagem> — copia a imagem para um caminho de sistema
# legível pelo greeter e grava o drop-in do plasmalogin (precisa de root). Se o
# plasmalogin não está instalado, não faz nada. Se falta root, avisa e segue.
configure_login_identity() {
  local img="$1" confd dir dest dropin
  have plasma-login-wallpaper || return 0
  confd="${MEU_FEDORA_PLASMALOGIN_CONF_D:-/etc/plasmalogin.conf.d}"
  dir="${MEU_FEDORA_LOGIN_WALLPAPER_DIR:-/usr/share/wallpapers/meu-fedora-login}"
  dest="$dir/meu-fedora-login.${img##*.}"
  dropin="$confd/10-meu-fedora.conf"
  if ! as_root mkdir -p "$dir" "$confd" 2>/dev/null; then
    warn "sem privilégios para configurar o login (plasmalogin); tela de login mantida."
    return 1
  fi
  if ! as_root install -m 0644 -- "$img" "$dest" 2>/dev/null; then
    warn "não consegui copiar a imagem do login para $dir."
    return 1
  fi
  if [ -e "$dropin" ]; then as_root cp -a -- "$dropin" "$dropin.bak-$(date +%Y%m%d-%H%M%S-%N)" 2>/dev/null || true; fi
  if ! printf '[Greeter]\nWallpaperPlugin=org.kde.image\n\n[Greeter][Wallpaper][org.kde.image][General]\nImage=file://%s\nPreviewImage=file://%s\n' \
       "$dest" "$dest" | as_root tee "$dropin" >/dev/null 2>&1; then
    warn "não consegui gravar o drop-in do login em $confd."
    return 1
  fi
  as_root chmod 0644 "$dropin" 2>/dev/null || true
}

# configure_screen_off [segundos] — desliga a tela após ocioso (proteção contra
# burn-in da imagem estática). Plasma 6: powerdevilrc, perfil AC. Default 480s.
configure_screen_off() {
  local secs="${1:-480}" rc
  rc="${XDG_CONFIG_HOME:-$HOME/.config}/powerdevilrc"
  have kwriteconfig6 || return 1
  backup_file "$rc" || true
  kwriteconfig6 --file "$rc" --group AC --group Display --key TurnOffDisplayWhenIdle true || return 1
  kwriteconfig6 --file "$rc" --group AC --group Display --key TurnOffDisplayIdleTimeoutSec "$secs" || return 1
}

# step_lock_login — passo do instalador: aplica a identidade de bloqueio e
# login (com aceite, citando o efeito) e marca que a máquina a tem.
step_lock_login() {
  local img marker
  step "Identidade de bloqueio e login"
  if ! resolve_identity_image >/dev/null 2>&1; then
    info "Nenhum papel de parede reconhecido ainda; pulando a identidade de bloqueio e login."
    return 0
  fi
  info "Deixa a tela de bloqueio e a de login com a imagem do tema escolhido e desliga a tela após ~8 min (proteção contra retenção de imagem). A tela de login usa o plasmalogin e pede sudo."
  ask_yn "Aplicar a identidade de bloqueio e login seguindo o papel de parede?" s || return 0
  img="$(resolve_identity_image)" || return 0
  if configure_lockscreen_identity "$img"; then REPORT_PLASMA=1; fi
  configure_login_identity "$img" || true
  configure_screen_off || true
  marker="$(IDENTITY_MARKER)"
  mkdir -p "$(dirname "$marker")" && : > "$marker"
  info "Identidade aplicada. Relogue para ver a nova tela de login; o bloqueio já usa a imagem do tema."
}

# update_lock_login — no modo atualizar, reaplica a identidade só se a máquina
# já a tem (marcador), sem perguntar.
update_lock_login() {
  local img
  if [ ! -f "$(IDENTITY_MARKER)" ]; then report_missing "identidade de bloqueio e login"; return 0; fi
  if img="$(resolve_identity_image)"; then
    if configure_lockscreen_identity "$img"; then report_updated "identidade de bloqueio e login"; REPORT_PLASMA=1; fi
    configure_login_identity "$img" || true
  else
    warn "não consegui resolver a imagem da identidade; bloqueio/login mantidos."
  fi
  configure_screen_off || true
}

# Atalhos de sessão do Plasma. Os argumentos após a ação são tipos GVariant.
kglobal_call() {
  local method="$1"
  shift
  gdbus call --session --dest org.kde.kglobalaccel --object-path /kglobalaccel \
    --method "org.kde.KGlobalAccel.$method" "$@"
}

# Aplica o atalho de uma ação do KWin via KGlobalAccel. flags=4 = aplica e
# persiste. Flags literais (não usar variável com word-splitting: o gdbus
# reparte errado e cai no "usage"). Uso: kwin_set_shortcut '<actionId>' '<keys>'.
kwin_set_shortcut() {
  kglobal_call setShortcutKeys "$1" "$2" 4 >/dev/null 2>&1
}

bind_launcher_shortcut() {
  local runner="['org.kde.krunner.desktop','_launch','KRunner','KRunner']"
  local launcher="['org.meufedora.launcher.desktop','_launch','Farol','Farol']"
  local shortcut=268435488 entry='([268435488, 0, 0, 0],)'
  local owners keys remaining result

  owners="$(kglobal_call getGlobalShortcutsByKey "$shortcut")" || return 1
  # Mais de um dono ou um componente desconhecido: mantém a escolha local.
  [[ "$owners" != *"), ("* ]] || return 1
  case "$owners" in
    *"'_launch'"*"'org.meufedora.launcher.desktop'"*|*"'_launch'"*"'org.kde.krunner.desktop'"*|\
      "(@a(ssssssaiai) [],)"|"([],)" ) ;;
    *) return 1 ;;
  esac

  backup_file "${XDG_CONFIG_HOME:-$HOME/.config}/kglobalshortcutsrc" || return 1
  kglobal_call doRegister "$launcher" >/dev/null || return 1

  keys="$(kglobal_call shortcutKeys "$runner")" || return 1
  keys="${keys#(}"
  keys="${keys%,)}"
  if [[ "$keys" == *"$entry"* ]]; then
    remaining="${keys//"$entry, "/}"
    remaining="${remaining//", $entry"/}"
    remaining="${remaining//"$entry"/}"
    kwin_set_shortcut "$runner" "$remaining" || return 1
  fi

  # SetPresent (2) ativa a ação na sessão. NoAutoloading (4) grava a tecla.
  result="$(kglobal_call setShortcutKeys "$launcher" "[$entry]" 6)" || result=""
  [[ "$result" == *"$entry"* ]] && return 0

  if [[ "$keys" == *"$entry"* ]]; then
    kwin_set_shortcut "$runner" "$keys" || warn "restaure o KRunner pelo backup de kglobalshortcutsrc."
  fi
  return 1
}

# install_launcher_files <repo> — arquivos do Farol e o atalho do menu.
# Só instala o que mudou (FILES_CHANGED=1 nesse caso).
install_launcher_files() {
  local here="$1" data desktop executable exec_value tmp
  data="${XDG_DATA_HOME:-$HOME/.local/share}"
  desktop="$data/applications/org.meufedora.launcher.desktop"
  executable="$HOME/.local/bin/meu-fedora-launcher"
  tmp="$(mktemp -d)" || return 1
  exec_value="${executable//\\/\\\\\\\\}"
  exec_value="${exec_value//\"/\\\"}"
  exec_value="${exec_value//%/%%}"
  cat > "$tmp/desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Farol
Exec="$exec_value"
Icon=system-search
OnlyShowIn=KDE;
Comment=Pesquisa de aplicativos, arquivos e comandos
StartupNotify=false
EOF
  if install_if_changed 0644 "$here/launcher/Main.qml" "$data/meu-fedora/launcher/Main.qml" &&
     install_if_changed 0755 "$here/launcher/web-search" "$data/meu-fedora/launcher/web-search" &&
     install_if_changed 0755 "$here/launcher/start" "$executable" &&
     install_if_changed 0644 "$tmp/desktop" "$desktop"; then
    rm -rf "$tmp"
  else
    rm -rf "$tmp"
    return 1
  fi
}

step_kde_launcher() {
  [ "${XDG_SESSION_TYPE:-}" = wayland ] || return 0
  if ! ask_yn "Usar o Farol no Meta+Espaço?" n; then return 0; fi
  step "Farol"

  local here data desktop executable exec_value path
  here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  data="${XDG_DATA_HOME:-$HOME/.local/share}"
  desktop="$data/applications/org.meufedora.launcher.desktop"
  executable="$HOME/.local/bin/meu-fedora-launcher"
  # Só o que falta: pedir ao dnf um pacote já instalado pode puxar a variante
  # i686 dele (visto no Fedora 45) e quebrar a transação.
  local launcher_deps=()
  have qml-qt6 || launcher_deps+=(qt6-qtdeclarative-devel)
  for path in plasma-milou layer-shell-qt plasma5support; do
    rpm_have "$path" || launcher_deps+=("$path")
  done
  if [ "${#launcher_deps[@]}" -gt 0 ]; then
    as_root dnf install -y "${launcher_deps[@]}" ||
      { warn "dependências do Farol indisponíveis."; return 0; }
  fi
  install_launcher_files "$here" || { warn "falha ao instalar o Farol."; return 0; }
  if have kbuildsycoca6; then kbuildsycoca6 >/dev/null 2>&1 || true; fi

  if have gdbus && [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ] && bind_launcher_shortcut; then
    info "Meta+Espaço abre e fecha o Farol."
  else
    warn "Farol instalado. Para definir Meta+Espaço, procure Farol em Configurações do Sistema › Atalhos."
  fi
}

# Executa um script JS no KWin da sessão atual (via D-Bus Scripting).
kwin_run_script() {  # kwin_run_script <arquivo.js>
  local id
  id="$(gdbus call --session --dest org.kde.KWin --object-path /Scripting \
        --method org.kde.kwin.Scripting.loadScript "$1" 2>/dev/null | tr -dc '0-9')"
  [ -n "$id" ] || return 1
  gdbus call --session --dest org.kde.KWin --object-path "/Scripting/Script$id" \
    --method org.kde.kwin.Script.run >/dev/null 2>&1
}

# Executa um script no plasmashell (a API imprime o resultado com print()).
# Prefere qdbus-qt6: o gdbus tenta parsear o argumento como GVariant e quebra
# scripts com aspas. O qdbus-qt6 passa a string como está.
plasma_eval() {  # plasma_eval '<script js>'
  if have qdbus-qt6; then
    qdbus-qt6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$1" 2>/dev/null
  else
    gdbus call --session --dest org.kde.plasmashell --object-path /PlasmaShell \
      --method org.kde.PlasmaShell.evaluateScript "$1" 2>/dev/null
  fi
}

# Espaço (padding) entre as janelas em tile, aplicado ao vivo e persistido pelo
# KWin. O tiling do KWin 6 é por área+saída e só é lido na inicialização; por
# isso usamos a API de script (rootTile.padding) e percorremos as áreas, o que
# também grava tudo no kwinrc.
apply_tiling_gap() {  # apply_tiling_gap <px>
  local js="$HOME/.cache/meu-fedora/tiling-gap.js"
  mkdir -p "$(dirname "$js")"
  cat > "$js" <<EOF
var orig = workspace.currentDesktop;
var desktops = workspace.desktops;
var screens = workspace.screens;
for (var j = 0; j < desktops.length; j++) {
    workspace.currentDesktop = desktops[j];
    for (var i = 0; i < screens.length; i++) {
        var tm = workspace.tilingForScreen(screens[i]);
        if (tm && tm.rootTile) { tm.rootTile.padding = $1; }
    }
}
workspace.currentDesktop = orig;
EOF
  kwin_run_script "$js"
}

# Altura do painel do Plasma (aplica na hora e persiste).
apply_panel_height() {  # apply_panel_height <px>
  local result
  result="$(plasma_eval "var ps = panels(); var p = ps.find(function (w) { return w.location === 'top'; }) || ps[0]; if (p) { p.height = $1; print('height ok'); }")" &&
    [[ "$result" == *"height ok"* ]]
}

# Troca de áreas de trabalho com Meta+Tab em ciclo infinito (dá a volta),
# liberando Alt+Tab só para o seletor de janelas. Opt-in (gosto do dono).
# Editar o kglobalshortcutsrc com a sessão rodando é sobrescrito pelo KWin em
# memória; por isso os atalhos vão via D-Bus (KGlobalAccel, flags=4), que aplica
# e persiste. O RollOverDesktops vai no kwinrc + KWin.reconfigure.
step_kwin_shortcuts() {
  step "KWin — troca de áreas de trabalho (Meta+Tab)"
  if ! ask_yn "Trocar de área com Meta+Tab em ciclo (volta no fim)? Alt+Tab fica só p/ janelas." s; then
    return 0
  fi

  local config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"
  if { [ -e "$config_dir/kglobalshortcutsrc" ] && ! backup_file "$config_dir/kglobalshortcutsrc"; } ||
     { [ -e "$config_dir/kwinrc" ] && ! backup_file "$config_dir/kwinrc"; }; then
    warn "falha ao guardar backup dos atalhos do KWin; etapa pulada."
    return 0
  fi

  # 1) RollOverDesktops=true — sem isso, "próxima/anterior área" trava na ponta.
  if have kwriteconfig6; then
    kwriteconfig6 --file kwinrc --group Windows --key RollOverDesktops true \
      || warn "kwriteconfig falhou (RollOverDesktops)"
  else
    warn "kwriteconfig6 ausente; RollOverDesktops não ligado."
  fi

  # 2) Atalhos via D-Bus. Códigos Qt: Alt+Tab=150994945, Meta+Tab=285212673,
  #    Alt+Shift+Tab=184549377, Meta+Shift+Tab=318767105.
  if have gdbus && [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
    kwin_set_shortcut "['kwin','Switch to Next Desktop','KWin','Switch to Next Desktop']" "[([285212673,0,0,0],)]" \
      || warn "D-Bus falhou (Switch to Next Desktop)"
    kwin_set_shortcut "['kwin','Switch to Previous Desktop','KWin','Switch to Previous Desktop']" "[([318767105,0,0,0],)]" \
      || warn "D-Bus falhou (Switch to Previous Desktop)"
    kwin_set_shortcut "['kwin','Walk Through Windows','KWin','Walk Through Windows']" "[([150994945,0,0,0],)]" \
      || warn "D-Bus falhou (Walk Through Windows)"
    kwin_set_shortcut "['kwin','Walk Through Windows (Reverse)','KWin','Walk Through Windows (Reverse)']" "[([184549377,0,0,0],)]" \
      || warn "D-Bus falhou (Walk Through Windows (Reverse))"
    gdbus call --session --dest org.kde.KWin --object-path /KWin --method org.kde.KWin.reconfigure >/dev/null 2>&1 \
      || warn "D-Bus falhou (KWin.reconfigure)"
    info "Meta+Tab / Meta+Shift+Tab trocam de área em ciclo; Alt+Tab = seletor de janelas."
  else
    warn "sem sessão D-Bus ativa (gdbus): atalhos não aplicados ao vivo."
    warn "rode dentro da sessão do Plasma; ou aplique à mão e relogue."
  fi
}

# hex (sem #) -> "R,G,B" decimal (formato dos .colors / AccentColor do KDE)
hex2rgb() { local h="${1#\#}"; printf '%d,%d,%d' "0x${h:0:2}" "0x${h:2:2}" "0x${h:4:2}"; }

# Gera um color-scheme do KDE a partir da paleta (self-contained, sem baixar nada).
# write_colorscheme <Id> <Nome> base mantle crust s0 s1 text sub accent red green yellow
write_colorscheme() {
  local id="$1" nome="$2" dir="${XDG_DATA_HOME:-$HOME/.local/share}/color-schemes" f
  local BASE MANTLE CRUST S0 S1 TEXT SUB ACCENT RED GREEN YELLOW
  BASE=$(hex2rgb "$3"); MANTLE=$(hex2rgb "$4"); CRUST=$(hex2rgb "$5")
  S0=$(hex2rgb "$6"); S1=$(hex2rgb "$7"); TEXT=$(hex2rgb "$8"); SUB=$(hex2rgb "$9")
  ACCENT=$(hex2rgb "${10}"); RED=$(hex2rgb "${11}"); GREEN=$(hex2rgb "${12}"); YELLOW=$(hex2rgb "${13}")
  mkdir -p "$dir"; f="$dir/${id}.colors"
  local new="$f.new-$$"
  cat > "$new" <<EOF
[ColorEffects:Disabled]
Color=56,56,56
ColorAmount=0
ColorEffect=0
ContrastAmount=0.65
ContrastEffect=1
IntensityAmount=0.1
IntensityEffect=2

[ColorEffects:Inactive]
ChangeSelectionColor=true
Color=112,111,110
ColorAmount=0.025
ColorEffect=2
ContrastAmount=0.1
ContrastEffect=2
Enable=false
IntensityAmount=0
IntensityEffect=0

[Colors:Button]
BackgroundAlternate=$S1
BackgroundNormal=$S0
DecorationFocus=$ACCENT
DecorationHover=$ACCENT
ForegroundActive=$ACCENT
ForegroundInactive=$SUB
ForegroundLink=$ACCENT
ForegroundNegative=$RED
ForegroundNeutral=$YELLOW
ForegroundNormal=$TEXT
ForegroundPositive=$GREEN
ForegroundVisited=$ACCENT

[Colors:Complementary]
BackgroundAlternate=$MANTLE
BackgroundNormal=$CRUST
DecorationFocus=$ACCENT
DecorationHover=$ACCENT
ForegroundActive=$ACCENT
ForegroundInactive=$SUB
ForegroundLink=$ACCENT
ForegroundNegative=$RED
ForegroundNeutral=$YELLOW
ForegroundNormal=$TEXT
ForegroundPositive=$GREEN
ForegroundVisited=$ACCENT

[Colors:Selection]
BackgroundAlternate=$ACCENT
BackgroundNormal=$ACCENT
DecorationFocus=$ACCENT
DecorationHover=$ACCENT
ForegroundActive=$CRUST
ForegroundInactive=$CRUST
ForegroundLink=$CRUST
ForegroundNegative=$RED
ForegroundNeutral=$YELLOW
ForegroundNormal=$CRUST
ForegroundPositive=$GREEN
ForegroundVisited=$CRUST

[Colors:Tooltip]
BackgroundAlternate=$MANTLE
BackgroundNormal=$MANTLE
DecorationFocus=$ACCENT
DecorationHover=$ACCENT
ForegroundActive=$ACCENT
ForegroundInactive=$SUB
ForegroundLink=$ACCENT
ForegroundNegative=$RED
ForegroundNeutral=$YELLOW
ForegroundNormal=$TEXT
ForegroundPositive=$GREEN
ForegroundVisited=$ACCENT

[Colors:View]
BackgroundAlternate=$MANTLE
BackgroundNormal=$CRUST
DecorationFocus=$ACCENT
DecorationHover=$ACCENT
ForegroundActive=$ACCENT
ForegroundInactive=$SUB
ForegroundLink=$ACCENT
ForegroundNegative=$RED
ForegroundNeutral=$YELLOW
ForegroundNormal=$TEXT
ForegroundPositive=$GREEN
ForegroundVisited=$ACCENT

[Colors:Window]
BackgroundAlternate=$MANTLE
BackgroundNormal=$BASE
DecorationFocus=$ACCENT
DecorationHover=$ACCENT
ForegroundActive=$ACCENT
ForegroundInactive=$SUB
ForegroundLink=$ACCENT
ForegroundNegative=$RED
ForegroundNeutral=$YELLOW
ForegroundNormal=$TEXT
ForegroundPositive=$GREEN
ForegroundVisited=$ACCENT

[General]
ColorScheme=$id
Name=$nome
shadeSortColumn=true

[KDE]
contrast=4

[WM]
activeBackground=$MANTLE
activeBlend=$TEXT
activeForeground=$TEXT
inactiveBackground=$BASE
inactiveBlend=$SUB
inactiveForeground=$SUB
EOF
  if [ -f "$f" ] && cmp -s "$new" "$f"; then
    rm -f "$new"
    return 0
  fi
  backup_file "$f" || true
  mv -f "$new" "$f" || return 1
  COLORSCHEME_CHANGED=1
  info "color-scheme gerado: $f"
}

COLORSCHEME_CHANGED=0
# write_known_colorscheme <Nome do esquema> — as paletas que o meu-fedora oferece.
write_known_colorscheme() {
  case "$1" in
    "Catppuccin Mocha")
      write_colorscheme CatppuccinMocha "$1" 1e1e2e 181825 11111b 313244 45475a cdd6f4 a6adc8 cba6f7 f38ba8 a6e3a1 f9e2af ;;
    "Tokyo Night")
      write_colorscheme TokyoNight "$1" 1a1b26 16161e 0e0e14 24283b 2a2e42 c0caf5 a9b1d6 7aa2f7 f7768e 9ece6a e0af68 ;;
    "Nord")
      write_colorscheme Nord "$1" 2e3440 272c36 1c2028 3b4252 434c5e eceff4 d8dee9 88c0d0 bf616a a3be8c ebcb8b ;;
    *) return 1 ;;
  esac
}

configure_plasma_colors() {
  local modo tema ativo scheme
  local paletas=("Catppuccin Mocha" "Tokyo Night" "Nord")
  local instalar=("${paletas[@]}")
  modo="$(ask_choice "Quantos esquemas de cores do Plasma instalar?" "Todos os três" "Só um")"
  if [ "$modo" = "Só um" ]; then
    ativo="$(ask_choice "Qual esquema instalar e ativar?" "${paletas[@]}")"
    instalar=("$ativo")
  fi

  for tema in "${instalar[@]}"; do
    write_known_colorscheme "$tema"
  done

  if [ "${#instalar[@]}" -gt 1 ]; then
    ativo="$(ask_choice "Qual esquema ativar agora?" "${paletas[@]}")"
  fi
  scheme="${ativo// /}"
  if have plasma-apply-colorscheme; then
    local kdeglobals="${XDG_CONFIG_HOME:-$HOME/.config}/kdeglobals"
    if [ -e "$kdeglobals" ]; then
      backup_file "$kdeglobals"
    fi
    if have kwriteconfig6; then
      # Usa o destaque do próprio esquema, inclusive nas próximas trocas pelo KDE.
      kwriteconfig6 --file kdeglobals --group General --key accentColorFromWallpaper --type bool false
      kwriteconfig6 --file kdeglobals --group General --key AccentColor --delete ''
    fi
    if plasma-apply-colorscheme "$scheme"; then
      info "esquema de cores ativo: $ativo"
    else
      warn "não consegui ativar $ativo."
    fi
  else
    warn "plasma-apply-colorscheme ausente; selecione $ativo nas configurações do KDE."
  fi
  info "Para trocar o esquema, abra Configurações do Sistema e procure por Cores."
}

# Visual do KWin/Plasma: tema de cores, gaps e painel.
step_kwin_vibe() {
  step "KWin/Plasma — visual (tema, gaps, painel)"

  local gap alt
  # 1) Esquemas de cores
  configure_plasma_colors
  REPORT_PLASMA=1

  # 2) Gaps do tiling — aplicado ao vivo pela API de script do KWin.
  gap="$(ask_choice "Espaço entre janelas em tile:" "8px (padrão do meu-fedora)" "4px (padrão do Plasma)" "12px (bem espaçado)")"
  case "$gap" in
    "4"*)  gap=4 ;;
    "12"*) gap=12 ;;
    *)     gap=8 ;;
  esac
  TILE_GAP="$gap"
  if have gdbus && [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ] && apply_tiling_gap "$gap"; then
    info "gaps do tiling: ${gap}px (janelas em tile reajustadas agora)."
  else
    warn "não apliquei os gaps; ajuste em Meta+T › padding ($gap px)."
  fi

  # 3) Guarda a altura para aplicar depois que o painel estiver montado.
  if have gdbus && [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ] \
     && ask_yn "Ajustar a altura do painel?" s; then
    alt="$(ask_choice "Altura do painel:" "34px (padrão do meu-fedora)" "32px" "26px (compacto)")"
    case "$alt" in
      "26"*) alt=26 ;;
      "32"*) alt=32 ;;
      *)     alt=34 ;;
    esac
    PANEL_HEIGHT="$alt"
  fi

  warn "o tema pode exigir relogar para aplicar 100%."
}

# Geocodifica uma cidade via Open-Meteo (sem chave). Imprime "lat lon tz place"
# numa linha; place pode ter espaço. Falha (nada na saída) se não achar.
geocode_city() {  # geocode_city <cidade>
  local json lat lon tz name admin1 cc place
  json="$(curl -fsS -G "https://geocoding-api.open-meteo.com/v1/search" \
    --data-urlencode "name=$1" --data-urlencode "count=1" \
    --data-urlencode "language=pt" --data-urlencode "format=json" 2>/dev/null)" \
    || return 1
  lat="$(printf '%s' "$json" | grep -oE '"latitude":-?[0-9.]+' | head -1 | cut -d: -f2)"
  lon="$(printf '%s' "$json" | grep -oE '"longitude":-?[0-9.]+' | head -1 | cut -d: -f2)"
  [ -n "$lat" ] && [ -n "$lon" ] || return 1
  tz="$(printf '%s' "$json" | grep -oE '"timezone":"[^"]*"' | head -1 | sed 's/^"timezone":"//; s/"$//')"
  name="$(printf '%s' "$json" | grep -oE '"name":"[^"]*"' | head -1 | sed 's/^"name":"//; s/"$//')"
  admin1="$(printf '%s' "$json" | grep -oE '"admin1":"[^"]*"' | head -1 | sed 's/^"admin1":"//; s/"$//')"
  cc="$(printf '%s' "$json" | grep -oE '"country_code":"[^"]*"' | head -1 | sed 's/^"country_code":"//; s/"$//')"
  place="$name"
  [ -n "$admin1" ] && place="$place, $admin1"
  [ -n "$cc" ] && place="$place ($cc)"
  printf '%s %s %s %s\n' "$lat" "$lon" "${tz:-auto}" "$place"
}

# Scripts do KWin versionados em kwin/ (do dono, genéricos):
#  - custom-tile-60-40: Meta+setas = tiling 60/40 (ultrawide) ou 50/50, com gap,
#    passando entre monitores; Meta+PgUp = maximizar com gap (de novo = volta).
#  - desktop-create-delete: Ctrl+Meta+Cima/Baixo cria/remove área de trabalho.
#  - quit-active-application: Ctrl+Meta+C fecha todas as janelas do app ativo.
# As ações nativas que usariam as mesmas teclas (Quick Tile e Maximizar) ficam
# SEM tecla, para não brigarem com os scripts.
# install_kwin_script_files <repo> <all|existing> — copia os scripts do KWin
# que diferem (com "existing", só os já instalados). Backup fora da pasta de
# scripts, senão o KWin carregaria a cópia. KWIN_CHANGED_IDS lista os copiados.
KWIN_CHANGED_IDS=()
install_kwin_script_files() {
  local here="$1" which="$2" dir id dest
  KWIN_CHANGED_IDS=()
  for dir in "$here"/kwin/*/; do
    [ -f "$dir/metadata.json" ] || continue
    id="$(basename "$dir")"
    dest="$HOME/.local/share/kwin/scripts/$id"
    if [ -d "$dest" ]; then
      diff -qr -- "$dir" "$dest" >/dev/null && continue
      mkdir -p "$HOME/.cache/meu-fedora"
      cp -a "$dest" "$HOME/.cache/meu-fedora/$id.bak-$(date +%Y%m%d-%H%M%S-%N)"
      rm -rf "$dest"
    elif [ "$which" = existing ]; then
      continue
    fi
    mkdir -p "$dest"
    if cp -a "$dir"/. "$dest"/; then
      KWIN_CHANGED_IDS+=("$id")
      info "script do KWin instalado: $id"
    else
      warn "falha ao instalar $id"
    fi
  done
}

step_kwin_scripts() {
  step "KWin — scripts (tiling com gap, áreas, fechar app)"
  local here dir id dest a
  here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  if [ ! -d "$here/kwin" ]; then
    warn "pasta kwin/ não encontrada ($here/kwin); etapa pulada"; return 0
  fi
  if ! ask_yn "Instalar os scripts do KWin (Meta+setas em tiling 60/40 com gap, Meta+PgUp maximiza com gap)?" s; then
    return 0
  fi

  backup_file "$HOME/.config/kwinrc" || true
  backup_file "$HOME/.config/kglobalshortcutsrc" || true
  install_kwin_script_files "$here" all
  for dir in "$here"/kwin/*/; do
    [ -f "$dir/metadata.json" ] || continue
    id="$(basename "$dir")"
    have kwriteconfig6 && kwriteconfig6 --file kwinrc --group Plugins --key "${id}Enabled" true
  done
  have kwriteconfig6 && kwriteconfig6 --file kwinrc --group Script-custom-tile-60-40 --key gap "${TILE_GAP:-8}"

  if have gdbus && [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
    for a in "Window Quick Tile Left" "Window Quick Tile Right" "Window Quick Tile Top" \
             "Window Quick Tile Bottom" "Window Maximize"; do
      kwin_set_shortcut "['kwin','$a','KWin','$a']" "@a(ai) []" || warn "D-Bus falhou ($a)"
    done
    # recarrega os scripts com o código novo
    for dir in "$here"/kwin/*/; do
      gdbus call --session --dest org.kde.KWin --object-path /Scripting \
        --method org.kde.kwin.Scripting.unloadScript "$(basename "$dir")" >/dev/null 2>&1 || true
    done
    gdbus call --session --dest org.kde.KWin --object-path /KWin --method org.kde.KWin.reconfigure >/dev/null 2>&1 \
      || warn "D-Bus falhou (KWin.reconfigure)"
    info "Meta+setas = tiling (gap ${TILE_GAP:-8}px); Meta+PgUp = maximizar com gap; Meta+PgDown = minimizar."
  else
    warn "sem sessão D-Bus: scripts instalados, mas só valem depois de relogar."
    warn "libere à mão Meta+setas e Meta+PgUp das ações nativas (Quick Tile / Maximizar)."
  fi
}

# Aspas de uma string passada ao JavaScript do Plasma.
plasma_js_string() {
  local value="$1"
  value="${value//\\/\\\\}"
  value="${value//\"/\\\"}"
  value="${value//$'\n'/\\n}"
  value="${value//$'\r'/\\r}"
  printf '"%s"' "$value"
}

# Guarda a versão anterior fora das pastas que o Plasma enumera.
backup_plasma_package() {
  local installed="$1" cache="${XDG_CACHE_HOME:-$HOME/.cache}/meu-fedora"
  mkdir -p "$cache" &&
    cp -a -- "$installed" "$cache/$(basename "$installed").bak-$(date +%Y%m%d-%H%M%S-%N)"
}

# copy_theme_files <repo> <data> — copia ícones e tema do Plasma, com backup
# do que difere. THEME_FILES_CHANGED=1 se algo foi copiado. Não ativa nada.
THEME_FILES_CHANGED=0
copy_theme_files() {
  local here="$1" data="$2" source_dir dest
  for source_dir in icons/meu-fedora-line plasma-theme/meu-fedora; do
    case "$source_dir" in
      icons/*) dest="$data/$source_dir" ;;
      *) dest="$data/plasma/desktoptheme/meu-fedora" ;;
    esac
    [ -d "$here/$source_dir" ] || return 1
    if [ -e "$dest" ]; then
      diff -qr -- "$here/$source_dir" "$dest" >/dev/null && continue
      backup_plasma_package "$dest" || return 1
      rm -rf -- "$dest" || return 1
    fi
    mkdir -p "$(dirname "$dest")" && cp -a -- "$here/$source_dir" "$dest" || return 1
    THEME_FILES_CHANGED=1
  done
}

install_bar_theme() {
  local here="$1" data="$2" config="$3"
  copy_theme_files "$here" "$data" || return 1
  if have kwriteconfig6; then
    if [ -e "$config/kdeglobals" ]; then backup_file "$config/kdeglobals" || return 1; fi
    kwriteconfig6 --file kdeglobals --group Icons --key Theme meu-fedora-line || return 1
  else
    warn "ative meu-fedora-line nas Configurações do Sistema › Ícones."
  fi
  if [ -e "$config/plasmarc" ]; then backup_file "$config/plasmarc" || return 1; fi
  if have plasma-apply-desktoptheme && plasma-apply-desktoptheme meu-fedora; then
    info "tema do Plasma ativado (meu-fedora)."
  elif have kwriteconfig6; then
    kwriteconfig6 --file plasmarc --group Theme --key name meu-fedora || return 1
  else
    warn "ative meu-fedora nas Configurações do Sistema › Tema do Plasma."
  fi
  REPORT_PLASMA=1
}

# Reconstrói o painel superior com os modos clock/stats/workspaces do plasmoid,
# widgets nativos, bandeja e Kickoff. Preserva a altura configurada no painel.
step_kde_bar() {
  step "Barra híbrida (widgets stock + relógio/clima e cpu/ram próprios)"
  if ! ask_yn "Instalar a barra híbrida? Ela substitui o painel atual: fica no topo e sem a lista de janelas abertas." s; then
    return 0
  fi

  local here pkgdir installed cfg font lat lon place city tz out js
  local data="${XDG_DATA_HOME:-$HOME/.local/share}" config="${XDG_CONFIG_HOME:-$HOME/.config}"
  here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  pkgdir="$here/plasmoid/org.meufedora.bar"
  installed="$data/plasma/plasmoids/org.meufedora.bar"
  if [ ! -f "$pkgdir/metadata.json" ] || ! have kpackagetool6; then
    warn "pacote da barra ou kpackagetool6 indisponível; etapa pulada."
    return 0
  fi

  # O pacote precisa estar disponível antes de mexer nos widgets existentes.
  if [ -d "$installed" ]; then
    if ! diff -qr -- "$pkgdir" "$installed" >/dev/null; then
      if ! backup_plasma_package "$installed" || ! kpackagetool6 -t Plasma/Applet -u "$pkgdir"; then
        warn "falha ao atualizar a barra; painel mantido."
        return 0
      fi
    fi
  elif ! kpackagetool6 -t Plasma/Applet -i "$pkgdir"; then
    warn "falha ao instalar a barra; painel mantido."
    return 0
  fi

  if ! install_bar_theme "$here" "$data" "$config"; then
    warn "falha ao instalar o tema da barra; etapas do painel puladas."
    return 0
  fi

  # 3) Clima: lê clima.env (do comando 'clima'); se não existir, pergunta a cidade.
  cfg="$config/meu-fedora/clima.env"
  lat=""; lon=""; place=""
  if [ -f "$cfg" ]; then
    lat="$(sed -n 's/^LAT=//p' "$cfg" | head -1)"
    lon="$(sed -n 's/^LON=//p' "$cfg" | head -1)"
    place="$(sed -n 's/^PLACE=//p' "$cfg" | head -1)"
  fi
  if [ -z "$lat" ] || [ -z "$lon" ]; then
    city="$(ask_text "Cidade para o clima (vazio = pular o módulo de clima)" "")"
    if [ -n "$city" ]; then
      tz=""
      if read -r lat lon tz place <<< "$(geocode_city "$city")" && [ -n "$lat" ]; then
        info "clima configurado: $place"
        mkdir -p "$(dirname "$cfg")"
        backup_file "$cfg" || true
        printf 'LAT=%s\nLON=%s\nTZ=%s\nPLACE=%s\n' "$lat" "$lon" "$tz" "$place" > "$cfg"
      else
        warn "não consegui geocodificar '$city'; o módulo de clima ficará desligado."
        lat=""; lon=""; place=""
      fi
    fi
  fi

  # 4) Reconstrói o painel do topo (com backup) via a API de script do plasmashell.
  cfg="$config/plasma-org.kde.plasma.desktop-appletsrc"
  if [ -e "$cfg" ] && ! backup_file "$cfg"; then
    warn "falha ao guardar backup do painel; painel mantido."
    return 0
  fi
  font="${BAR_FONT:-D2KodingLigature Nerd Font Mono}"
  js="${XDG_CACHE_HOME:-$HOME/.cache}/meu-fedora/kde-bar.js"
  mkdir -p "$(dirname "$js")"
  cat > "$js" <<EOF
var font = $(plasma_js_string "$font");
var lat = $(plasma_js_string "$lat");
var lon = $(plasma_js_string "$lon");
var place = $(plasma_js_string "$place");

var ps = panels();
var p = null;
for (var i = 0; i < ps.length; i++) { if (ps[i].location === "top") { p = ps[i]; break; } }
if (!p) p = ps[0];
if (!p) p = new Panel;
p.location = "top";
{
    var ws = p.widgets();
    var st = ws.find(function (w) { return w.type === "org.kde.plasma.systemtray"; });
    var kickoff = ws.find(function (w) { return w.type === "org.kde.plasma.kickoff"; });
    var toRemove = [];
    for (var i = 0; i < ws.length; i++) {
        if ((!st || ws[i].id !== st.id) && (!kickoff || ws[i].id !== kickoff.id))
            toRemove.push(ws[i]);
    }
    for (var i = 0; i < toRemove.length; i++) toRemove[i].remove();

    function addBar(mode) {
        var w = p.addWidget("org.meufedora.bar");
        w.currentConfigGroup = ["General"];
        w.writeConfig("mode", mode);
        w.writeConfig("fontFamily", font);
        if (mode === "clock") {
            w.writeConfig("lat", lat);
            w.writeConfig("lon", lon);
            w.writeConfig("place", place);
        }
        return w;
    }

    // Ordem: áreas (números) · mídia · espaço · barra(clock) · espaço · teclado ·
    // bluetooth · rede · barra(stats) · volume · bateria · bandeja · kickoff.
    var order = [];
    function add(w) { order.push(w.id); return w; }
    add(addBar("workspaces"));
    add(p.addWidget("org.kde.plasma.mediacontroller"));
    add(p.addWidget("org.kde.plasma.panelspacer"));
    add(addBar("clock"));
    add(p.addWidget("org.kde.plasma.panelspacer"));
    add(p.addWidget("org.kde.plasma.keyboardlayout"));
    add(p.addWidget("org.kde.plasma.bluetooth"));
    add(p.addWidget("org.kde.plasma.networkmanagement"));
    add(addBar("stats"));
    add(p.addWidget("org.kde.plasma.volume"));
    var bt = add(p.addWidget("org.kde.plasma.battery"));
    bt.currentConfigGroup = ["General"];
    bt.writeConfig("showPercentage", false);
    var newTray = !st;
    if (newTray) st = p.addWidget("org.kde.plasma.systemtray");
    if (!kickoff) kickoff = p.addWidget("org.kde.plasma.kickoff");
    add(st);
    add(kickoff);
    // A bandeja e o Kickoff preservados ficam na posição antiga (no painel
    // padrão do Fedora, a bandeja é o 1º item) e o 'index' do script não os
    // leva ao fim de forma confiável no Plasma 6. A ordem final volta para o
    // bash, que a grava no AppletOrder com o plasmashell parado (visto no
    // Fedora 45: o plasmashell salva a ordem em memória ao fechar).
    print("order " + order.join(";"));

    // Bandeja: os itens que viraram widgets do painel (rede, volume, bluetooth,
    // bateria, teclado, mídia) saem do extraItems, mas ficam em knownItems para o
    // Plasma não re-adicioná-los. Ficam visíveis só o Clipboard e o indicador do
    // FortiClient (fortitray/VPN); o resto vai para o dropdown.
    var moved = ["org.kde.plasma.networkmanagement", "org.kde.plasma.battery",
                 "org.kde.plasma.mediacontroller", "org.kde.plasma.keyboardlayout",
                 "org.kde.plasma.bluetooth", "org.kde.plasma.volume"];
    var full = "org.kde.kdeconnect,org.kde.plasma.vault,org.kde.plasma.networkmanagement,org.kde.plasma.battery,org.kde.plasma.brightness,org.kde.plasma.cameraindicator,org.kde.plasma.clipboard,org.kde.plasma.devicenotifier,org.kde.plasma.manage-inputmethod,org.kde.plasma.mediacontroller,org.kde.plasma.notifications,org.kde.plasma.dwellclicker,org.kde.plasma.keyboardlayout,org.kde.plasma.printmanager,org.kde.kscreen,org.kde.plasma.bluetooth,org.kde.plasma.keyboardindicator,org.kde.plasma.weather,org.kde.plasma.volume";
    st.currentConfigGroup = ["General"];
    var known = st.readConfig("knownItems", full).split(",");
    moved.forEach(function (id) { if (known.indexOf(id) < 0) known.push(id); });
    var extraArr = st.readConfig("extraItems", full).split(",").filter(function (x) {
        return x && moved.indexOf(x) < 0;
    });
    st.writeConfig("knownItems", known.join(","));
    st.writeConfig("extraItems", extraArr.join(","));
    if (newTray) {
        var hiddenArr = extraArr.filter(function (x) { return x !== "org.kde.plasma.clipboard"; });
        st.writeConfig("shownItems", "org.kde.plasma.clipboard,fortitray");
        st.writeConfig("hiddenItems", hiddenArr.concat("Xwayland Video Bridge").join(","));
        st.writeConfig("disabledStatusNotifiers", "plasmashell_microphone");
    }

    p.floating = true;
    print("bar ok " + p.id);
}
EOF

  if [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
    out="$(plasma_eval "$(cat "$js")" || true)"
    if printf '%s' "$out" | grep -q "bar ok"; then
      info "barra híbrida montada no painel do topo (áreas · mídia · relógio/clima · status · bandeja · kickoff)."
      # Painel opaco (fundo = cor do tema, sem o cinza translúcido do Breeze).
      local pid
      pid="$(printf '%s' "$out" | sed -n 's/.*bar ok \([0-9][0-9]*\).*/\1/p')"
      if [ -n "$pid" ] && have kwriteconfig6; then
        backup_file "$config/plasmashellrc" || true
        kwriteconfig6 --file plasmashellrc --group PlasmaViews --group "Panel $pid" --key panelOpacity 1 || true
      fi
      REPORT_PLASMA=1
      local order
      order="$(printf '%s' "$out" | sed -n 's/.*order \([0-9;]*\).*/\1/p')"
      if [ -n "$pid" ] && [ -n "$order" ]; then
        apply_panel_order "$pid" "$order" || true
      fi
    else
      warn "não consegui montar a barra (plasmashell fora da sessão?); rode dentro do Plasma."
    fi
  else
    warn "sem sessão D-Bus: barra não aplicada ao vivo; rode dentro do Plasma."
  fi
}
# Onde cada comando de bin/ fica: o snapshot do sistema roda como root.
command_dest() {
  if [ "$1" = fedora-system-snapshot ]; then
    printf '%s\n' "$SYSTEM_BIN/$1"
  else
    printf '%s\n' "$HOME/.local/bin/$1"
  fi
}

# install_command_file <arquivo de bin/> — instala se mudou, com backup.
# FILES_CHANGED=1 quando instala.
install_command_file() {
  local src="$1" dest
  dest="$(command_dest "$(basename "$src")")"
  if [ "$dest" = "$HOME/.local/bin/$(basename "$src")" ]; then
    install_if_changed 0755 "$src" "$dest"
    return
  fi
  if [ -e "$dest" ] && as_root cmp -s -- "$src" "$dest"; then return 0; fi
  if [ -e "$dest" ]; then
    as_root cp -a -- "$dest" "$dest.bak-$(date +%Y%m%d-%H%M%S-%N)" || return 1
  fi
  as_root install -m 0755 -- "$src" "$dest" || return 1
  FILES_CHANGED=1
}

# A cheatsheet pessoal vira ~/.config/meu-fedora/comandos.txt (lida pelo
# 'meu-fedora comandos'). Um comandos.txt existente nunca é sobrescrito.
migrate_cheatsheet() {
  local old="$HOME/.local/bin/cheatsheet"
  local new="${XDG_CONFIG_HOME:-$HOME/.config}/meu-fedora/comandos.txt"
  [ -f "$old" ] && [ ! -e "$new" ] || return 0
  mkdir -p "$(dirname "$new")" || return 0
  if ! bash "$old" > "$new.tmp-$$" 2>/dev/null; then
    rm -f "$new.tmp-$$"
    warn "não consegui copiar a saída da cheatsheet; ela continua em $old."
    return 0
  fi
  mv -f "$new.tmp-$$" "$new" && mv -f "$old" "$old.bak-$(date +%Y%m%d-%H%M%S-%N)" || return 0
  report_updated "cheatsheet migrada para $new"
  info "sua cheatsheet virou $new; veja com 'meu-fedora comandos'."
}

# Comando meu-fedora, manual, cópia do repositório para o 'atualizar' e a
# migração da cheatsheet. Usado pela instalação e pelo modo atualizar.
install_meu_fedora_command() {
  local here data clone url
  here="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  data="${XDG_DATA_HOME:-$HOME/.local/share}"
  clone="$data/meu-fedora/repo"
  if [ ! -d "$clone/.git" ] && [ "$here" != "$clone" ]; then
    url="$(git -C "$here" remote get-url origin 2>/dev/null || true)"
    if [ -z "$url" ]; then
      warn "esta pasta não é um clone git; sem a cópia em $clone, o 'meu-fedora atualizar' não funciona."
    elif git clone --quiet "$url" "$clone"; then
      info "cópia do meu-fedora em $clone (usada pelo 'meu-fedora atualizar')."
    else
      warn "não consegui clonar $url; o 'meu-fedora atualizar' não vai funcionar."
    fi
  fi
  FILES_CHANGED=0
  if install_if_changed 0755 "$here/bin/meu-fedora" "$HOME/.local/bin/meu-fedora" &&
     install_if_changed 0644 "$here/docs/guides/manual.md" "$data/meu-fedora/manual.md"; then
    if [ "$FILES_CHANGED" = 1 ]; then report_updated "comando meu-fedora e manual"; fi
  else
    warn "falha ao instalar o comando meu-fedora."
  fi
  migrate_cheatsheet
}

step_commands() {
  step "Comandos personalizados (~/.local/bin)"
  ensure_local_bin
  local here f base
  here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  if [ ! -d "$here/bin" ]; then
    warn "pasta bin/ não encontrada ($here/bin); etapa pulada"
    return 0
  fi
  for f in "$here"/bin/*; do
    [ -f "$f" ] || continue
    base="$(basename "$f")"
    [ "$base" = meu-fedora ] && continue
    if install_command_file "$f"; then
      info "instalado: $(command_dest "$base")"
    else
      warn "falha ao instalar $base"
    fi
  done
  install_meu_fedora_command
  info "Dica: rode 'clima' uma vez para configurar sua cidade."
  info "Seus comandos e o manual: 'meu-fedora comandos' e 'meu-fedora manual'."
}
step_snapshots() {
  step "Snapshots (snapper)"
  if ! have snapper; then
    if ask_yn "snapper não encontrado. Instalar?" s; then
      as_root dnf install -y snapper || { warn "falha ao instalar o snapper"; return 0; }
    else
      info "ok, pulando os snapshots."
      return 0
    fi
  fi
  # Garante o config 'root'
  if ! as_root snapper -c root get-config >/dev/null 2>&1; then
    info "criando o config 'root' do snapper"
    as_root snapper -c root create-config / \
      || { warn "falha ao criar o config root; snapshots pulados."; return 0; }
  fi
  if ask_yn "Aplicar as regras de snapshot (timeline off; retenção 7d/3m/2a)?" s; then
    as_root cp -a /etc/snapper/configs/root \
      "/etc/snapper/configs/root.bak-$(date +%Y%m%d-%H%M%S)" 2>/dev/null || true
    local kv
    for kv in \
      "TIMELINE_CREATE=no" \
      "TIMELINE_CLEANUP=yes" \
      "TIMELINE_LIMIT_HOURLY=0" \
      "TIMELINE_LIMIT_DAILY=7" \
      "TIMELINE_LIMIT_WEEKLY=0" \
      "TIMELINE_LIMIT_MONTHLY=3" \
      "TIMELINE_LIMIT_QUARTERLY=0" \
      "TIMELINE_LIMIT_YEARLY=2" \
      "NUMBER_CLEANUP=yes" \
      "NUMBER_LIMIT=50" \
      "NUMBER_LIMIT_IMPORTANT=10" \
      "SPACE_LIMIT=0.5" \
      "FREE_LIMIT=0.2"; do
      as_root snapper -c root set-config "$kv" || warn "falha ao definir $kv"
    done
    info "regras aplicadas ao config 'root' (igual à máquina de referência)."
    info "Snapshot manual quando quiser: sudo fedora-system-snapshot"
  fi
}
step_hostname() {
  step "Hostname"
  local atual novo
  atual="$(hostnamectl hostname 2>/dev/null || hostname 2>/dev/null || echo '?')"
  info "hostname atual: $atual"
  if ask_yn "Mudar o hostname?" n; then
    novo="$(ask_text "Novo hostname" "$atual")"
    if [ -n "$novo" ] && [ "$novo" != "$atual" ]; then
      as_root hostnamectl set-hostname "$novo" \
        && info "hostname definido: $novo" \
        || warn "falha ao definir o hostname"
    else
      info "hostname mantido."
    fi
  fi
}
print_report() {
  step "Concluído"
  info "meu-fedora terminou. Resumo dos próximos passos:"
  printf '\n'
  printf "  %s Próximos passos\n" "•"
  if [ "$REPORT_UPGRADE" = "1" ]; then
    printf "    - O sistema foi atualizado: reinicie o computador (aplica também tema e papel de parede).\n"
  elif [ "$REPORT_PLASMA" = "1" ]; then
    printf "    - Tema/papel de parede: reinicie o plasmashell para ver:\n"
    printf "        kquitapp6 plasmashell; kstart plasmashell\n"
  fi
  if [ "$REPORT_DOCKER" = "1" ]; then
    printf "    - Docker: relogue (ou reinicie) para o grupo 'docker' valer.\n"
  fi
  printf "    - OneDrive/FortiClient: se deixou o login pra depois, autentique quando quiser\n"
  printf "        (OneDrive: 'onedrive'; FortiClient: pela interface).\n"
  printf "    - Drivers de GPU/áudio/vídeo NÃO foram tocados — instale-os conforme sua máquina.\n"
  printf "    - 'clima': rode uma vez para configurar sua cidade.\n"
  printf "    - Snapshot manual: sudo fedora-system-snapshot\n"
  printf '\n'
  printf "  %s Arquivos sobrescritos foram salvos como *.bak-<timestamp>.\n" "•"
  printf "  %s Seus comandos: 'meu-fedora comandos'. Manual: 'meu-fedora manual'.\n" "•"
  printf '\n'
}

# ---------------------------------------------------------------------------
# Modo atualizar: reaplica, sem perguntas, só o que a máquina já tem.
# ---------------------------------------------------------------------------
UPDATED=()
NOT_INSTALLED=()
report_updated() { UPDATED+=("$1"); }
report_missing() { NOT_INSTALLED+=("$1"); }

# O KDE copia as cores do esquema para o kdeglobals ao aplicá-lo; reescrever o
# .colors não muda o esquema ativo, e aplicar o mesmo nome não faz nada. Passa
# por outro esquema e volta ao do usuário, que continua o escolhido.
reapply_colorscheme() {
  local id="$1" kdeglobals="${XDG_CONFIG_HOME:-$HOME/.config}/kdeglobals"
  have plasma-apply-colorscheme || return 0
  backup_file "$kdeglobals" || true
  if plasma-apply-colorscheme BreezeClassic >/dev/null 2>&1 &&
     plasma-apply-colorscheme "$id" >/dev/null 2>&1; then
    info "esquema $id reaplicado com as cores novas."
  else
    warn "não consegui reaplicar $id; selecione outro esquema e volte a ele em Configurações › Cores."
  fi
}

update_plasma() {
  local here data pkg installed id nome active
  here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  data="${XDG_DATA_HOME:-$HOME/.local/share}"

  if [ -d "$data/plasma/desktoptheme/meu-fedora" ]; then
    if copy_theme_files "$here" "$data"; then
      if [ "$THEME_FILES_CHANGED" = 1 ]; then report_updated "tema do Plasma e ícones"; REPORT_PLASMA=1; fi
    else
      warn "falha ao atualizar o tema do Plasma."
    fi
  else
    report_missing "tema do Plasma e ícones"
  fi

  active=""
  if have kreadconfig6; then
    active="$(kreadconfig6 --file kdeglobals --group General --key ColorScheme 2>/dev/null || true)"
  fi
  for nome in "Catppuccin Mocha" "Tokyo Night" "Nord"; do
    id="${nome// /}"
    [ -f "$data/color-schemes/$id.colors" ] || continue
    COLORSCHEME_CHANGED=0
    write_known_colorscheme "$nome" >/dev/null || warn "falha ao atualizar o esquema $nome."
    [ "$COLORSCHEME_CHANGED" = 1 ] || continue
    report_updated "esquema de cores $nome"
    REPORT_PLASMA=1
    if [ "$id" = "$active" ]; then reapply_colorscheme "$id"; fi
  done

  installed="$data/plasma/wallpapers/org.meufedora.ciclodia"
  if [ -d "$installed" ]; then
    if ! diff -qr -- "$here/wallpapers/org.meufedora.ciclodia" "$installed" >/dev/null; then
      if install_diurnal_wallpaper org.meufedora.ciclodia >/dev/null; then
        report_updated "papel de parede Ciclo do Dia"; REPORT_PLASMA=1
      else
        warn "falha ao atualizar o Ciclo do Dia."
      fi
    fi
  else
    report_missing "papel de parede Ciclo do Dia"
  fi

  pkg="$here/plasmoid/org.meufedora.bar"
  installed="$data/plasma/plasmoids/org.meufedora.bar"
  if [ -d "$installed" ]; then
    if ! diff -qr -- "$pkg" "$installed" >/dev/null; then
      if backup_plasma_package "$installed" && kpackagetool6 -t Plasma/Applet -u "$pkg" >/dev/null; then
        report_updated "barra híbrida"; REPORT_PLASMA=1
      else
        warn "falha ao atualizar a barra híbrida."
      fi
    fi
  else
    report_missing "barra híbrida"
  fi
}
update_launcher() {
  local here
  here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  if [ ! -e "$HOME/.local/bin/meu-fedora-launcher" ]; then
    report_missing "Farol"
    return 0
  fi
  FILES_CHANGED=0
  if ! install_launcher_files "$here"; then
    warn "falha ao atualizar o Farol."
    return 0
  fi
  if [ "$FILES_CHANGED" = 1 ]; then
    report_updated "Farol"
    if have kbuildsycoca6; then kbuildsycoca6 >/dev/null 2>&1 || true; fi
  fi
}

update_kwin_scripts() {
  local here dir id
  here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  for dir in "$here"/kwin/*/; do
    id="$(basename "$dir")"
    [ -d "$HOME/.local/share/kwin/scripts/$id" ] || report_missing "script do KWin $id"
  done
  install_kwin_script_files "$here" existing >/dev/null
  [ "${#KWIN_CHANGED_IDS[@]}" -gt 0 ] || return 0
  for id in "${KWIN_CHANGED_IDS[@]}"; do report_updated "script do KWin $id"; done
  if have gdbus && [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
    for id in "${KWIN_CHANGED_IDS[@]}"; do
      gdbus call --session --dest org.kde.KWin --object-path /Scripting \
        --method org.kde.kwin.Scripting.unloadScript "$id" >/dev/null 2>&1 || true
    done
    gdbus call --session --dest org.kde.KWin --object-path /KWin --method org.kde.KWin.reconfigure >/dev/null 2>&1 \
      || warn "D-Bus falhou (KWin.reconfigure)"
  else
    warn "sem sessão D-Bus: os scripts do KWin novos valem depois de relogar."
  fi
}
update_commands() {
  local here f base dest
  here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  for f in "$here"/bin/*; do
    [ -f "$f" ] || continue
    base="$(basename "$f")"
    [ "$base" = meu-fedora ] && continue
    dest="$(command_dest "$base")"
    if [ ! -e "$dest" ]; then
      report_missing "comando $base"
      continue
    fi
    FILES_CHANGED=0
    if install_command_file "$f"; then
      if [ "$FILES_CHANGED" = 1 ]; then report_updated "comando $base"; fi
    else
      warn "falha ao atualizar o comando $base."
    fi
  done
}

update_forticlient() {
  local data="${XDG_DATA_HOME:-$HOME/.local/share}"
  # Só mexe nos ícones que o instalador já trocou (deixou backup) e nunca
  # instala programa: sem o magick, avisa e segue.
  if rpm_have forticlient && [ -d "$data/plasma/desktoptheme/meu-fedora" ] &&
     compgen -G "$FCT_IMAGES/fct_*.ico.bak-*" >/dev/null; then
    if have magick; then
      FORTI_ICON_CHANGED=0
      apply_forticlient_icon
      if [ "$FORTI_ICON_CHANGED" = 1 ]; then report_updated "ícones do FortiClient"; fi
    else
      warn "ImageMagick ausente: ícones do FortiClient não atualizados (o atualizar não instala programas)."
    fi
  fi
  # Sem o link em dispatcher.d, o destrave foi desligado: não religar.
  if [ -L "$NM_DISPATCHER_DIR/90-meu-fedora-forticlient" ]; then
    FORTI_RECOVER_CHANGED=0
    if install_forticlient_recover; then
      if [ "$FORTI_RECOVER_CHANGED" = 1 ]; then report_updated "destrave do FortiClient"; fi
    else
      warn "falha ao atualizar o destrave do FortiClient."
    fi
  fi
}

print_update_report() {
  local item
  step "Atualização concluída"
  if [ "${#UPDATED[@]}" -eq 0 ]; then
    info "nada mudou: o que está instalado já é a versão atual."
  else
    for item in "${UPDATED[@]}"; do printf "  %s atualizado: %s\n" "•" "$item"; done
  fi
  if [ "$REPORT_PLASMA" = 1 ]; then
    printf "  %s Reinicie o plasmashell para ver: kquitapp6 plasmashell; kstart plasmashell\n" "•"
  fi
  if [ "${#NOT_INSTALLED[@]}" -gt 0 ]; then
    printf "  %s Não instalados nesta máquina (rode o instalador para adicionar):\n" "•"
    for item in "${NOT_INSTALLED[@]}"; do printf "    - %s\n" "$item"; done
  fi
}

main_update() {
  step "meu-fedora — atualizar"
  update_plasma
  update_launcher
  update_kwin_scripts
  update_commands
  update_forticlient
  update_lock_login
  install_meu_fedora_command
  print_update_report
}

# ---------------------------------------------------------------------------
# Orquestração
# ---------------------------------------------------------------------------
main() {
  if [ "${1:-}" = --atualizar ]; then
    MEU_FEDORA_MODE=update
    main_update
    return
  fi
  step "meu-fedora — setup do Fedora"
  detect_system
  preflight
  step_terminal
  step_dnf_apps
  step_flatpaks
  step_discord
  step_onedrive
  if [ "$APPLY_PLASMA_THEME" = 1 ]; then
    step_kwin_shortcuts
    step_kwin_vibe
    step_kwin_scripts
    step_kde_bar
    step_kde_launcher
    if [ -n "$PANEL_HEIGHT" ]; then
      if apply_panel_height "$PANEL_HEIGHT"; then
        info "altura do painel: ${PANEL_HEIGHT}px."
      else
        warn "não consegui ajustar a altura do painel; ajuste nas configurações do Plasma."
      fi
    fi
    configure_plasma_wallpaper
    step_lock_login
  fi
  step_commands
  step_snapshots
  step_hostname
  print_report
}

main "$@"
