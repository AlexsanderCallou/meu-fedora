# Comando `meu-fedora` — plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** comando `meu-fedora` (comandos, snapshot, manual, atualizar) e o modo `meu-fedora.sh --atualizar`, que reaplica sem perguntas só o que a máquina já tem.

**Architecture:** `bin/meu-fedora` é um script pequeno; o `atualizar` dele avança um clone próprio em `~/.local/share/meu-fedora/repo` e roda `meu-fedora.sh --atualizar` dali. No `meu-fedora.sh`, cada etapa que hoje pergunta e instala ganha uma função que só instala os arquivos; a instalação e o modo atualizar chamam a mesma função.

**Tech Stack:** Bash; testes com `node --test` (stubs em `PATH`, `HOME` temporário).

**Spec:** `ai/specifications/2026-12-22-comando-meu-fedora.md`

## Global Constraints

- Bash puro, idempotente, sem dependência nova obrigatória; `glow` só se já existir.
- `--atualizar` não faz nenhuma pergunta e não instala programa, Flatpak, hostname, snapshots, atalhos nem muda escolhas (painel, cidade, gap, altura, papel de parede ativo, esquema ativo, tema ativo).
- Backup com timestamp só quando o conteúdo muda; sem mudança, nada é copiado.
- Sem segredos nem dado pessoal no repositório; `comandos.txt` nunca é sobrescrito.
- `bash -n meu-fedora.sh bin/meu-fedora` e `node --test 'tests/**/*.test.mjs'` passam ao fim de cada tarefa.
- Commit só com aprovação do dono, sem linhas de atribuição a Claude/Anthropic.

## Review Focus

1. `--atualizar` sem sessão D-Bus (TTY, SSH): termina com 0, pula recarregar KWin/Plasma e avisa — teste na Tarefa 3.
2. Rodar `--atualizar` duas vezes: a segunda não cria nenhum `.bak-*` novo — teste nas Tarefas 2, 3 e 4.
3. Clone com alteração local ou divergente: `atualizar` para sem descartar nada — teste na Tarefa 5.
4. Instalador rodando de pasta sem git (zip baixado): avisa e pula o clone, sem falhar — teste na Tarefa 4.
5. `comandos.txt` com `$`, crases e `%`: impresso literalmente — teste na Tarefa 5.

---

### Task 1: Modo `--atualizar` e caminhos de sistema configuráveis

**Files:**
- Modify: `meu-fedora.sh`
- Create: `tests/meu-fedora/sandbox.mjs`, `tests/meu-fedora/update-mode.test.mjs`

**Interfaces:**
- Produces:
  - `MEU_FEDORA_MODE` global: `install` (padrão) ou `update` (com `--atualizar` em `$1`).
  - `SYSTEM_BIN="${MEU_FEDORA_SYSTEM_BIN:-/usr/local/bin}"`, `NM_DISPATCHER_DIR="${MEU_FEDORA_NM_DISPATCHER_DIR:-/etc/NetworkManager/dispatcher.d}"`, `FCT_IMAGES="${MEU_FEDORA_FCT_IMAGES:-/opt/forticlient/images}"`; todo uso desses três caminhos no script passa a usar as variáveis.
  - `ask_yn`/`ask_choice`/`ask_text`: em modo `update`, `die "pergunta no modo atualizar: <texto da pergunta>"`.
  - `report_updated <texto>` e `report_missing <texto>` acumulam em `UPDATED=()` e `NOT_INSTALLED=()`.
  - `main_update`: chama, nesta ordem, `update_plasma`, `update_launcher`, `update_kwin_scripts`, `update_commands`, `update_forticlient`, `install_meu_fedora_command`, `print_update_report` (funções ausentes nesta tarefa entram como stubs que retornam 0). Não chama `detect_system` nem `preflight`.
  - `print_update_report`: título "Atualização concluída"; lista `UPDATED` ou "nada mudou"; se `REPORT_PLASMA=1`, a linha de reiniciar o plasmashell; lista `NOT_INSTALLED` com "rode o instalador para adicionar".
  - `tests/meu-fedora/sandbox.mjs`: `makeSandbox({ stubs = {}, rpm = [] })` cria `HOME` temporário, `bin/` com stubs que registram `"<nome> <args>"` em `calls` (stub `sudo` executa `"$@"`; `rpm -q X` sai 0 só para X em `rpm`), e diretórios para os três caminhos de sistema; `runScript(sb, args)` roda `bash meu-fedora.sh ...args` com stdin `/dev/null`, `PATH` com os stubs e as variáveis `MEU_FEDORA_*`, e devolve `{ status, stdout, stderr, calls }`.

- [ ] **Step 1: Testes que falham** em `update-mode.test.mjs`:
  - `"--atualizar numa máquina sem nada do meu-fedora: termina com 0 e diz que nada mudou"` — status 0, stdout contém `Atualização concluída` e `nada mudou`, stderr não contém `[erro]`.
  - `"--atualizar não faz pergunta"` — stdout/stderr não contêm `pergunta no modo atualizar`.
  - `"--atualizar não chama dnf, flatpak nem hostnamectl"` — `calls` sem entradas que comecem por `dnf`, `flatpak`, `hostnamectl`.
- [ ] **Step 2:** `node --test tests/meu-fedora/update-mode.test.mjs` → FAIL (o script roda o fluxo de instalação).
- [ ] **Step 3:** implementar as interfaces acima; `main` despacha para `main_update` quando `MEU_FEDORA_MODE=update`.
- [ ] **Step 4:** testes passam; `bash -n meu-fedora.sh`; suíte inteira passa.
- [ ] **Step 5:** commit (com aprovação): `feat: modo --atualizar no meu-fedora.sh`.

### Task 2: Atualizar tema, ícones, cores, papel de parede e barra

**Files:**
- Modify: `meu-fedora.sh`
- Test: `tests/meu-fedora/update-plasma.test.mjs`

**Interfaces:**
- Consumes: `report_updated`, `report_missing`, `REPORT_PLASMA`, sandbox.
- Produces:
  - `copy_theme_files <here> <data>` → 0/1: a parte de cópia de `install_bar_theme` (ícones `meu-fedora-line` e `plasma/desktoptheme/meu-fedora`, backup via `backup_plasma_package` só se diferente). Imprime em stdout o nome de cada item copiado. `install_bar_theme` passa a chamá-la e mantém a ativação.
  - `write_known_colorscheme <Nome do esquema>` → 0/1: tabela das três paletas hoje em `configure_plasma_colors` ("Catppuccin Mocha", "Tokyo Night", "Nord") chamando `write_colorscheme`; `configure_plasma_colors` passa a usá-la. `write_colorscheme` só faz backup e reescreve quando o conteúdo gerado difere do arquivo.
  - `update_plasma`: para cada item, detecta e atualiza sem ativar nada:
    - tema/ícones se existe `$data/plasma/desktoptheme/meu-fedora` → `copy_theme_files`;
    - cada `<Id>.colors` existente entre `CatppuccinMocha`, `TokyoNight`, `Nord` → `write_known_colorscheme`; não chama `plasma-apply-colorscheme`;
    - Ciclo do Dia se existe `$data/plasma/wallpapers/org.meufedora.ciclodia` → `install_diurnal_wallpaper org.meufedora.ciclodia` (já pula sem diferença);
    - barra se existe `$data/plasma/plasmoids/org.meufedora.bar` → só `backup_plasma_package` + `kpackagetool6 -t Plasma/Applet -u`, quando diferente; nunca roda o script do painel.
    - Ausente → `report_missing`; mudou → `report_updated` e `REPORT_PLASMA=1`.

- [ ] **Step 1: Testes que falham:**
  - `"tema instalado e desatualizado: copia os arquivos novos, guarda backup e não reativa o tema"` — sandbox com `desktoptheme/meu-fedora` contendo arquivo antigo; depois de `--atualizar`, o arquivo bate com o do repositório, há um `meu-fedora.bak-*` em `~/.cache/meu-fedora`, `calls` sem `plasma-apply-desktoptheme` e sem `kwriteconfig6 --file kdeglobals --group Icons`.
  - `"só o Nord instalado: reescreve o Nord, não cria os outros e não troca o esquema ativo"` — existe só `Nord.colors` antigo; depois, `Nord.colors` atualizado, `CatppuccinMocha.colors` inexistente, `calls` sem `plasma-apply-colorscheme`.
  - `"barra instalada: atualiza o pacote sem mexer no painel"` — `calls` contém `kpackagetool6 -t Plasma/Applet -u`, sem `gdbus` de script do Plasma (`evaluateScript`).
  - `"nada do Plasma instalado: lista os itens como não instalados"` — stdout contém `rode o instalador para adicionar` e o nome do tema.
  - `"segunda execução não cria backup novo"` — rodar duas vezes; o número de `*.bak-*` em `HOME` não muda na segunda.
- [ ] **Step 2:** rodar → FAIL.
- [ ] **Step 3:** implementar as interfaces.
- [ ] **Step 4:** testes passam; suíte inteira passa.
- [ ] **Step 5:** commit (com aprovação): `feat(atualizar): tema, cores, papel de parede e barra`.

### Task 3: Atualizar o Farol e os scripts do KWin

**Files:**
- Modify: `meu-fedora.sh`
- Test: `tests/meu-fedora/update-launcher-kwin.test.mjs`

**Interfaces:**
- Produces:
  - `install_launcher_files <here>` → 0/1: a cópia de `Main.qml`, `web-search`, `start` → `~/.local/bin/meu-fedora-launcher` e o `.desktop`, hoje em `step_kde_launcher`; backup só do que difere. `step_kde_launcher` passa a chamá-la (deps e atalho continuam só na instalação).
  - `update_launcher`: se `~/.local/bin/meu-fedora-launcher` existe → `install_launcher_files`; senão `report_missing "Farol"`. Não instala dependências nem mexe no atalho.
  - `install_kwin_script_files <here>` → 0/1: a cópia de cada `kwin/<id>/` para `~/.local/share/kwin/scripts/<id>` com backup em `~/.cache/meu-fedora` só se diferente, hoje em `step_kwin_scripts`. `step_kwin_scripts` passa a chamá-la (kwinrc, gap e atalhos continuam só na instalação).
  - `update_kwin_scripts`: atualiza só os `<id>` já presentes; se algum mudou e há `gdbus` + `DBUS_SESSION_BUS_ADDRESS`, `unloadScript` desses ids e `KWin.reconfigure`; sem D-Bus, `warn` "vale depois de relogar". Não toca `kwinrc` nem `kglobalshortcutsrc`.

- [ ] **Step 1: Testes que falham:**
  - `"Farol instalado: atualiza os arquivos sem instalar dependências nem mexer no atalho"` — `calls` sem `dnf`, sem `kglobalaccel`/`setShortcut`; `meu-fedora-launcher` igual a `launcher/start`.
  - `"só um script do KWin instalado: atualiza esse e não instala os outros"`.
  - `"scripts do KWin sem D-Bus: atualiza, avisa e termina com 0"` — sem `DBUS_SESSION_BUS_ADDRESS`; status 0; stderr contém `relogar`.
  - `"atualizar não toca kwinrc nem atalhos"` — `calls` sem `kwriteconfig6 --file kwinrc` e sem `kwin_set_shortcut`/`setShortcut`.
  - `"segunda execução não cria backup novo"`.
- [ ] **Step 2:** rodar → FAIL.
- [ ] **Step 3:** implementar.
- [ ] **Step 4:** testes passam; suíte inteira passa.
- [ ] **Step 5:** commit (com aprovação): `feat(atualizar): Farol e scripts do KWin`.

### Task 4: Comandos, FortiClient, clone e migração da `cheatsheet`

**Files:**
- Modify: `meu-fedora.sh` (`step_commands`, `step_dnf_apps` na parte do FortiClient, `print_report`)
- Delete: `bin/cheatsheet`
- Test: `tests/meu-fedora/update-commands.test.mjs`

**Interfaces:**
- Consumes: `SYSTEM_BIN`, `NM_DISPATCHER_DIR`, `FCT_IMAGES`, `install_forticlient_recover`, `apply_forticlient_icon`.
- Produces:
  - `install_command_file <arquivo de bin/>` → 0/1: instala em `~/.local/bin`, ou em `$SYSTEM_BIN` via `as_root` para `fedora-system-snapshot`; backup só se diferente. `step_commands` passa a usá-la para todos os `bin/*` exceto `meu-fedora`.
  - `update_commands`: para cada `bin/*` exceto `meu-fedora`, atualiza só se já existe no destino; senão `report_missing`.
  - `update_forticlient`: se `rpm -q forticlient` e existe `$data/plasma/desktoptheme/meu-fedora` → `apply_forticlient_icon`; se existe `$NM_DISPATCHER_DIR/no-wait.d/90-meu-fedora-forticlient` → `install_forticlient_recover` (só reinstala se diferente). `install_forticlient_recover` usa `NM_DISPATCHER_DIR`.
  - `install_meu_fedora_command`: chamada por `step_commands` e `main_update`. Faz:
    1. clone: se `~/.local/share/meu-fedora/repo` não existe e `git -C "$here" remote get-url origin` funciona → `git clone <url> ~/.local/share/meu-fedora/repo`; sem git/origin → `warn` e segue. Rodando do próprio clone, não clona.
    2. instala `bin/meu-fedora` em `~/.local/bin/meu-fedora` e `docs/guides/manual.md` em `~/.local/share/meu-fedora/manual.md` (backup só se diferente).
    3. migração: se `~/.local/bin/cheatsheet` existe e `~/.config/meu-fedora/comandos.txt` não, grava nele a saída de `bash ~/.local/bin/cheatsheet` e move a `cheatsheet` para `cheatsheet.bak-<timestamp>`. Existindo `comandos.txt`, não toca em nada.
  - `print_report`: troca a linha da `cheatsheet` por `meu-fedora comandos` e `meu-fedora manual`.

- [ ] **Step 1: Testes que falham:**
  - `"cheatsheet pessoal vira comandos.txt e a original fica em backup"` — `~/.local/bin/cheatsheet` que imprime `MEU-COMANDO   faz algo`; depois, `comandos.txt` contém essa linha, `cheatsheet` não existe, existe `cheatsheet.bak-*`.
  - `"comandos.txt existente nunca é sobrescrito"` — conteúdo idêntico antes e depois, `cheatsheet` intacta.
  - `"instala o comando e o manual"` — `~/.local/bin/meu-fedora` igual a `bin/meu-fedora`; `~/.local/share/meu-fedora/manual.md` igual a `docs/guides/manual.md`.
  - `"sem git na pasta do instalador: avisa, pula o clone e termina com 0"` — rodar uma cópia do repositório sem `.git` (copiar para pasta temporária); status 0; stderr contém aviso do clone.
  - `"comando de bin/ ausente não é instalado no atualizar"` — `clima` ausente continua ausente; aparece em "não instalados".
  - `"destrave do FortiClient instalado e desatualizado: reinstala"` — arquivo antigo em `$NM_DISPATCHER_DIR/no-wait.d/90-meu-fedora-forticlient`; depois igual a `forticlient/recover-vpn`.
  - `"segunda execução não cria backup novo"`.
- [ ] **Step 2:** rodar → FAIL.
- [ ] **Step 3:** implementar; apagar `bin/cheatsheet` (`git rm`).
- [ ] **Step 4:** testes passam; suíte inteira passa.
- [ ] **Step 5:** commit (com aprovação): `feat(atualizar): comandos, FortiClient e migração da cheatsheet`.

### Task 5: O comando `bin/meu-fedora`

**Files:**
- Create: `bin/meu-fedora`, `tests/meu-fedora/command.test.mjs`

**Interfaces:**
- Consumes: clone em `~/.local/share/meu-fedora/repo`, manual em `~/.local/share/meu-fedora/manual.md`, `meu-fedora.sh --atualizar`.
- Produces (subcomandos; saída 0 salvo indicado):
  - sem argumento ou `ajuda`: lista os cinco subcomandos com uma linha cada. Subcomando desconhecido: mesma lista em stderr, saída 2.
  - `comandos`: bloco `DO MEU-FEDORA` (texto fixo no script: `reset-forticlient`, `clima`, `fedora-system-snapshot`, `onedrive_tray`, `meu-fedora`, cada um com uma linha) e bloco `SEUS (~/.config/meu-fedora/comandos.txt)` com `cat` literal do arquivo; ausente → linha dizendo para criar o arquivo.
  - `snapshot [--force]`: `sudo fedora-system-snapshot [--force]`, devolve a saída do snapshot; depois imprime `Para restaurar: meu-fedora manual (seção Snapshots).` Sem `fedora-system-snapshot` no `PATH`: erro dizendo que a etapa de comandos do instalador o instala, saída 1.
  - `manual`: `glow -p` se existir, senão `less`; manual ausente → erro, saída 1.
  - `atualizar`: clone ausente → erro com a instrução `bash meu-fedora.sh --atualizar` a partir de um checkout, saída 1. Senão `git -C <clone> fetch --quiet`; sem `@{u}` novo → `já está atualizado`, saída 0; com novos → imprime `git log --oneline HEAD..@{u}`, `git merge --ff-only @{u}` (falha → erro "o clone tem alterações locais; nada foi descartado", saída 1) e `exec bash <clone>/meu-fedora.sh --atualizar`.
  - Variáveis de teste: `MEU_FEDORA_REPO` (clone) e `MEU_FEDORA_MANUAL` (manual), com os padrões acima.

- [ ] **Step 1: Testes que falham** (stubs `sudo`, `glow`, `less`; repositório git de verdade criado em pasta temporária como "origin" + clone):
  - `"comandos mostra a parte do meu-fedora e o arquivo do usuário literalmente"` — `comandos.txt` com `` $HOME `date` 100% ``; saída contém essa linha intacta e `DO MEU-FEDORA`.
  - `"comandos sem arquivo do usuário diz onde criar"`.
  - `"snapshot repassa --force ao sudo e aponta o manual"` — `calls` contém `sudo fedora-system-snapshot --force`; stdout contém `meu-fedora manual`.
  - `"manual usa glow quando existe e less quando não"`.
  - `"atualizar sem commit novo: já está atualizado, sem rodar o instalador"`.
  - `"atualizar com commit novo: mostra o commit e roda o --atualizar do clone"` — o `meu-fedora.sh` do origin é um stub que escreve `RODOU --atualizar`; saída contém o assunto do commit e `RODOU --atualizar`.
  - `"atualizar com clone alterado: para sem descartar nada"` — commit local no clone divergente do origin; saída 1; o commit local continua no clone.
  - `"subcomando desconhecido: lista a ajuda e sai com 2"`.
- [ ] **Step 2:** rodar → FAIL.
- [ ] **Step 3:** implementar `bin/meu-fedora`.
- [ ] **Step 4:** testes passam; `bash -n bin/meu-fedora`; suíte inteira passa.
- [ ] **Step 5:** commit (com aprovação): `feat: comando meu-fedora`.

### Task 6: Manual, documentação e validação na máquina

**Files:**
- Create: `docs/guides/manual.md`
- Modify: `README.md`, `AGENTS.md`, `docs/inventario.md`

- [ ] **Step 1:** conferir na máquina real os passos de restauração (`snapper list-configs`, `snapper -c root list`, `man snapper` na seção rollback, versão do btrfs-assistant instalada e onde fica a restauração na interface). Não rodar rollback.
- [ ] **Step 2:** escrever `docs/guides/manual.md` (pt-BR): subcomandos; Snapshots — criar, restaurar pelo btrfs-assistant, restaurar pelo `snapper` (`snapper list`, `snapper rollback <n>`, reiniciar), quando usar cada um, o que acontece com o sistema, como desfazer; Comandos — `comandos.txt`; Atualizar — o que reaplica, o que não instala, onde ficam os backups (`*.bak-*`, `~/.cache/meu-fedora`).
- [ ] **Step 3:** README (uso do dia a dia: `meu-fedora`), inventário (trocar `cheatsheet` por `meu-fedora`), AGENTS (convenção: comando `meu-fedora`; `--atualizar` nunca pergunta).
- [ ] **Step 4:** `bash -n meu-fedora.sh bin/meu-fedora`; `node --test 'tests/**/*.test.mjs'` → tudo passa.
- [ ] **Step 5:** validação na máquina real, com o dono: a partir de um checkout limpo, `bash meu-fedora.sh --atualizar`; conferir migração da `cheatsheet`, `meu-fedora comandos`, `meu-fedora manual`, `meu-fedora atualizar` → "já está atualizado"; plasmashell, Farol, Meta+setas e papel de parede sem mudança de escolha.
- [ ] **Step 6:** validação em VM (quickemu, snapshot "limpo"): instalar; `meu-fedora atualizar` sem commit novo; com um commit novo no origin.
- [ ] **Step 7:** commit (com aprovação): `docs: manual do comando meu-fedora`.
