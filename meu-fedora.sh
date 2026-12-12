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

as_root() {
  if [ "$(id -u)" -eq 0 ]; then "$@"; else sudo "$@"; fi
}

backup_file() {  # backup_file <arquivo> — copia com timestamp se já existir
  [ -e "$1" ] && cp -a "$1" "$1.bak-$(date +%Y%m%d-%H%M%S)"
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
IS_FEDORA=0
IS_KDE=0
REPORT_PLASMA=0   # 1 se mexemos no tema/wallpaper (precisa reiniciar o plasmashell)
REPORT_DOCKER=0   # 1 se adicionamos ao grupo docker (precisa relogar)

detect_system() {
  # shellcheck disable=SC1091
  . /etc/os-release 2>/dev/null || true
  if [ "${ID:-}" != "fedora" ] && ! printf '%s' "${ID_LIKE:-}" | grep -qw fedora; then
    die "Este script é só para Fedora. Detectado: ${PRETTY_NAME:-desconhecido}."
  fi
  IS_FEDORA=1
  case "${XDG_CURRENT_DESKTOP:-}" in
    *KDE*) IS_KDE=1 ;;
    *)     IS_KDE=0
           warn "Ambiente não-KDE (${XDG_CURRENT_DESKTOP:-?}); etapas do Plasma serão limitadas/puladas." ;;
  esac
  info "Sistema: ${PRETTY_NAME:-Fedora} | Desktop: ${XDG_CURRENT_DESKTOP:-?}"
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
      as_root dnf install -y docker-ce docker-ce-cli containerd.io \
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
      fc_url="https://repo.fortinet.com/repo/forticlient/${fc_ver}/fedora/os/x86_64/fortinet.repo"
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

# Discord — Phoenix (RPM nativo em Rust, novidade de 2026) OU Flatpak (Flathub,
# cliente clássico em Electron). O endpoint stable oficial de .rpm já aponta pro
# Phoenix; override por DISCORD_RPM_URL se precisar. Enter = Phoenix.
DISCORD_RPM_URL="${DISCORD_RPM_URL:-https://discord.com/api/download?platform=linux&format=rpm}"

step_discord() {
  step "Discord"
  local escolha tmp
  escolha="$(ask_choice "Como instalar o Discord?" \
    "Phoenix (RPM nativo em Rust, novidade)" \
    "Flatpak (Flathub, cliente clássico)" \
    "Pular (não instalar)")"
  case "$escolha" in
    Phoenix*)
      if rpm_have discord; then
        info "Discord (RPM) já instalado"
      elif flatpak info com.discordapp.Discord >/dev/null 2>&1; then
        info "Discord já instalado via Flatpak; pulando o RPM"
      else
        tmp="$(mktemp -d)"
        info "baixando o Discord Phoenix (RPM)"
        if curl -fSL --retry 2 -o "$tmp/Discord.rpm" "$DISCORD_RPM_URL"; then
          as_root dnf install -y "$tmp/Discord.rpm" || warn "falha ao instalar o Discord Phoenix"
        else
          warn "falha ao baixar o Discord Phoenix"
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
build_onedrive_tray() {
  local deps src qmake bin
  deps="gcc-c++ make qt5-qtbase-devel"
  info "instalando dependências de build do tray (Qt5): $deps"
  as_root dnf install -y $deps || { warn "falha ao instalar deps do tray"; return 1; }
  src="$HOME/.cache/meu-fedora/onedrive_tray"
  mkdir -p "$(dirname "$src")"
  if [ -d "$src/.git" ]; then
    git -C "$src" pull --ff-only || warn "git pull do onedrive_tray falhou; usando cópia atual"
  else
    git clone --depth 1 "$ONEDRIVE_TRAY_URL" "$src" \
      || { warn "falha ao clonar o onedrive_tray"; return 1; }
  fi
  qmake="qmake"
  have qmake-qt5 && qmake="qmake-qt5"
  mkdir -p "$src/build"
  ( cd "$src/build" && "$qmake" ../systray.pro && make -j"$(nproc 2>/dev/null || echo 2)" ) \
    || { warn "falha ao compilar o onedrive_tray"; return 1; }
  bin="$(find "$src/build" -maxdepth 1 -type f -perm -u+x \
        \( -name onedrive_tray -o -name systray \) 2>/dev/null | head -1)"
  [ -n "$bin" ] || { warn "binário do tray não encontrado após o build"; return 1; }
  ensure_local_bin
  install -m 0755 "$bin" "$HOME/.local/bin/onedrive_tray"
  info "onedrive_tray instalado em ~/.local/bin/onedrive_tray"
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
  local when
  when="$(ask_choice "Autenticar no OneDrive agora?" \
    "depois — eu faço quando quiser" \
    "agora — abre o fluxo de login no navegador")"
  case "$when" in
    agora*)
      info "Autenticação interativa: vai mostrar uma URL; faça login no navegador"
      info "e cole a resposta. (Depois do login ele começa a sincronizar.)"
      onedrive || warn "autenticação não concluída; rode 'onedrive' quando quiser."
      if ask_yn "Ativar a sincronização automática (serviço de usuário)?" s; then
        systemctl --user enable --now onedrive \
          || warn "ative depois com: systemctl --user enable --now onedrive"
      fi
      ;;
    *)
      info "Ok — login depois. Quando quiser: 'onedrive' para autenticar e"
      info "'systemctl --user enable --now onedrive' para sincronizar."
      ;;
  esac
  # Bandeja onedrive_tray (opcional) — compila do upstream GPLv3
  if ask_yn "Compilar e instalar a bandeja onedrive_tray (upstream GPLv3, precisa de Qt5)?" n; then
    build_onedrive_tray || warn "bandeja não instalada; dá pra tentar de novo depois."
  else
    info "Bandeja onedrive_tray pulada (opcional)."
  fi
}
# Imprime os números dos containments de desktop (formfactor=0 e com papel de
# parede) — cobre Folder View e Desktop, em qualquer tela/atividade, e ignora
# painéis (formfactor != 0).
desktop_containments() {
  local cfg="$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"
  [ -f "$cfg" ] || return 0
  awk '
    function flush() { if (cur != "" && ff0 && wp) print cur }
    /^\[Containments\]\[[0-9]+\]$/ { flush(); n = $0; gsub(/[^0-9]/, "", n); cur = n; ff0 = 0; wp = 0; ingrp = 1; next }
    /^\[/ { ingrp = 0 }
    ingrp && /^formfactor=0$/    { ff0 = 1 }
    ingrp && /^wallpaperplugin=/ { wp = 1 }
    END { flush() }
  ' "$cfg"
}

step_kde() {
  step "KDE / Plasma"
  if [ "${IS_KDE:-0}" != "1" ]; then
    warn "ambiente não-KDE; etapa do Plasma pulada"
    return 0
  fi

  # Tema global Breeze Dark
  if ask_yn "Aplicar o tema global Breeze Dark?" s; then
    REPORT_PLASMA=1
    if have plasma-apply-lookandfeel; then
      plasma-apply-lookandfeel -a org.kde.breezedark.desktop \
        || warn "falha ao aplicar o Breeze Dark"
    elif have kwriteconfig6; then
      kwriteconfig6 --file kdeglobals --group KDE \
        --key LookAndFeelPackage org.kde.breezedark.desktop \
        || warn "falha ao definir o LookAndFeel"
      warn "tema definido; reinicie a sessão para aplicar."
    else
      warn "sem plasma-apply-lookandfeel/kwriteconfig6; tema pulado."
    fi
  fi

  # Papel de parede via plugin Wallhaven (busca por texto, aberta/customizável)
  local cfg plugindir query cns n k
  cfg="plasma-org.kde.plasma.desktop-appletsrc"
  plugindir="com.plasma.wallpaper.wallhaven"
  if [ ! -d "$HOME/.local/share/plasma/wallpapers/$plugindir" ] \
     && [ ! -d "/usr/share/plasma/wallpapers/$plugindir" ]; then
    warn "plugin Wallhaven não instalado — instale pela loja (Obter novos plugins de"
    warn "papel de parede) e rode de novo. Papel de parede pulado."
    return 0
  fi
  if ! have kwriteconfig6; then
    warn "kwriteconfig6 ausente; papel de parede pulado."
    return 0
  fi
  if ask_yn "Definir o papel de parede pelo Wallhaven (busca por texto)?" s; then
    REPORT_PLASMA=1
    query="$(ask_text "Termo de busca do Wallhaven" "nature")"
    backup_file "$HOME/.config/$cfg"
    cns="$(desktop_containments)"
    if [ -z "$cns" ]; then
      warn "não achei containments de desktop; papel de parede não aplicado."
    else
      for n in $cns; do
        kwriteconfig6 --file "$cfg" --group Containments --group "$n" \
          --key wallpaperplugin com.plasma.wallpaper.wallhaven \
          || warn "kwriteconfig falhou (containment $n)"
        for k in "Query=$query" "Sorting=relevance" "PuritySFW=true" \
                 "PurityNSFW=false" "FillMode=2"; do
          kwriteconfig6 --file "$cfg" --group Containments --group "$n" \
            --group Wallpaper --group com.plasma.wallpaper.wallhaven --group General \
            --key "${k%%=*}" "${k#*=}" || warn "kwriteconfig falhou (${k%%=*})"
        done
        info "Wallhaven aplicado no containment $n (busca: $query)"
      done
      warn "reinicie o plasmashell para ver: 'kquitapp6 plasmashell; kstart plasmashell'"
    fi
  fi
}

# Aplica o atalho de uma ação do KWin via KGlobalAccel. flags=4 = aplica e
# persiste. Flags literais (não usar variável com word-splitting: o gdbus
# reparte errado e cai no "usage"). Uso: kwin_set_shortcut '<actionId>' '<keys>'.
kwin_set_shortcut() {
  gdbus call --session --dest org.kde.kglobalaccel --object-path /kglobalaccel \
    --method org.kde.KGlobalAccel.setShortcutKeys "$1" "$2" 4 >/dev/null 2>&1
}

# Troca de áreas de trabalho com Meta+Tab em ciclo infinito (dá a volta),
# liberando Alt+Tab só para o seletor de janelas. Opt-in (gosto do dono).
# Editar o kglobalshortcutsrc com a sessão rodando é sobrescrito pelo KWin em
# memória; por isso os atalhos vão via D-Bus (KGlobalAccel, flags=4), que aplica
# e persiste. O RollOverDesktops vai no kwinrc + KWin.reconfigure.
step_kwin_shortcuts() {
  step "KWin — troca de áreas de trabalho (Meta+Tab)"
  if [ "${IS_KDE:-0}" != "1" ]; then
    warn "ambiente não-KDE; etapa do KWin pulada"
    return 0
  fi
  if ! ask_yn "Trocar de área com Meta+Tab em ciclo (volta no fim)? Alt+Tab fica só p/ janelas." s; then
    return 0
  fi

  backup_file "$HOME/.config/kglobalshortcutsrc"
  backup_file "$HOME/.config/kwinrc"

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
    if [ "$base" = "fedora-system-snapshot" ]; then
      # Snapshot do sistema roda via snapper (root) — vai pra /usr/local/bin.
      as_root cp -a "/usr/local/bin/$base" "/usr/local/bin/$base.bak-$(date +%Y%m%d-%H%M%S)" 2>/dev/null || true
      as_root install -m 0755 "$f" "/usr/local/bin/$base" \
        && info "instalado (root): /usr/local/bin/$base" \
        || warn "falha ao instalar $base em /usr/local/bin"
      continue
    fi
    backup_file "$HOME/.local/bin/$base"
    install -m 0755 "$f" "$HOME/.local/bin/$base" \
      && info "instalado: ~/.local/bin/$base" \
      || warn "falha ao instalar $base"
  done
  info "Dica: rode 'clima' uma vez para configurar sua cidade."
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
  if [ "$REPORT_PLASMA" = "1" ]; then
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
  printf "  %s Dúvidas de comandos: rode 'cheatsheet'.\n" "•"
  printf '\n'
}

# ---------------------------------------------------------------------------
# Orquestração
# ---------------------------------------------------------------------------
main() {
  step "meu-fedora — setup do Fedora KDE desktop"
  detect_system
  preflight
  step_terminal
  step_dnf_apps
  step_flatpaks
  step_discord
  step_onedrive
  step_kde
  step_kwin_shortcuts
  step_commands
  step_snapshots
  step_hostname
  print_report
}

main "$@"
