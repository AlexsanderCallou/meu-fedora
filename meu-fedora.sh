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

# ---------------------------------------------------------------------------
# Detecção / pré-requisitos (etapa 0)
# ---------------------------------------------------------------------------
IS_FEDORA=0
IS_KDE=0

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
# Etapas (stubs — preenchidas nas próximas tarefas do plano)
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
step_dnf_apps()  { step "Programas — dnf (repos de terceiros)"; info "(em construção)"; }
step_flatpaks()  { step "Programas — Flatpak";                  info "(em construção)"; }
step_onedrive()  { step "OneDrive";                             info "(em construção)"; }
step_kde()       { step "KDE / Plasma";                         info "(em construção)"; }
step_commands()  { step "Comandos personalizados";              info "(em construção)"; }
step_snapshots() { step "Snapshots (snapper)";                  info "(em construção)"; }
step_hostname()  { step "Hostname";                             info "(em construção)"; }
print_report()   { step "Concluído";                            info "(em construção)"; }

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
  step_onedrive
  step_kde
  step_commands
  step_snapshots
  step_hostname
  print_report
}

main "$@"
