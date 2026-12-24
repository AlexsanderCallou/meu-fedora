# Comando `meu-fedora` — uso do dia a dia

Decidido com o dono em 2026-12-22.

## Intenção

Depois da instalação, o dono quer um lugar só para o que faz no dia a dia,
sem lembrar nome de script nem abrir a `cheatsheet` para copiar comando. O
comando `meu-fedora`, instalado em `~/.local/bin`, substitui a `cheatsheet`.

Sucesso: `meu-fedora atualizar` leva uma versão nova do repositório para a
máquina sem refazer perguntas; `meu-fedora comandos` mostra tudo que a
`cheatsheet` mostrava, inclusive a parte pessoal; `meu-fedora manual` ensina a
restaurar snapshot.

## Subcomandos

```
meu-fedora                 ajuda curta (lista os subcomandos)
meu-fedora comandos        lista os comandos (do meu-fedora + os seus)
meu-fedora snapshot [--force]  cria um snapshot do sistema
meu-fedora atualizar       baixa a versão nova e reaplica o que está instalado
meu-fedora manual          abre o manual
```

### comandos (só consulta)

- Mostra duas partes: "DO MEU-FEDORA" (texto dentro do próprio
  `bin/meu-fedora`, os comandos que o projeto instala) e "SEUS" (arquivo do
  usuário).
- Arquivo do usuário: `~/.config/meu-fedora/comandos.txt`, **texto livre**
  (cabem blocos explicativos, não só nome + descrição). O comando só lê e
  imprime. Nada no repositório nem no `atualizar` escreve nele depois da
  migração.
- Arquivo ausente: a parte "SEUS" diz onde criá-lo.
- Não cria nem edita comandos (decisão do dono: só visualizar).

### snapshot (só criar)

- Chama `sudo fedora-system-snapshot` repassando `--force` e mostra a saída.
  As regras atuais do script (um por dia, lock) não mudam.
- Sem listar nem restaurar. Ao terminar, imprime uma linha: para restaurar,
  `meu-fedora manual`, seção Snapshots.
- Sem `fedora-system-snapshot` instalado: avisa que a etapa de comandos do
  instalador o instala.

### manual

- Fonte: `docs/guides/manual.md` (pt-BR, para humanos), instalado junto com o
  comando.
- Exibe com `glow` se existir, senão com `less`. Sem dependência nova
  obrigatória; sem gerar página `man` (exigiria `pandoc`).
- Conteúdo mínimo:
  - Visão dos subcomandos.
  - **Snapshots — restaurar**: dois caminhos, cada um com quando usar, o que
    acontece com o sistema e como desfazer se der errado:
    - btrfs-assistant (interface);
    - `snapper` no terminal: `snapper list`, `snapper status <n>..0`,
      `snapper undochange <n>..0`. Correção de 2026-12-24, conferida na
      máquina: o Fedora monta `subvol=root` (fstab e `rootflags`), então
      `snapper rollback` não tem efeito ali; o manual explica isso.
  - Comandos: onde fica `comandos.txt` e como editá-lo.
  - Atualizar: o que reaplica, o que não instala, onde ficam os backups.
- O builder confere os passos de restauração na máquina real (Fedora, btrfs
  + LUKS, config `root`) antes de escrever; não copiar de memória.

### atualizar

- Repositório do comando: clone próprio em `~/.local/share/meu-fedora/repo`
  (o instalador cria). Nunca usa a pasta onde o dono desenvolve: ela pode ter
  alteração não publicada.
- Fluxo:
  0. Sem o clone: avisa para rodar `bash meu-fedora.sh --atualizar` uma vez
     a partir de um checkout do repositório e sai com erro.
  1. `git fetch` no clone (segue o upstream do ramo em uso, `main` por
     padrão). Sem commit novo no ramo seguido: "já está
     atualizado", sai com 0.
  2. Mostra os commits novos (`git log --oneline HEAD..@{u}`).
  3. Avança o clone (`git merge --ff-only`). Se não for fast-forward (clone
     alterado à mão), para com erro e explica; não descarta nada.
  4. Roda `bash meu-fedora.sh --atualizar` a partir do clone.
- `--atualizar` (modo novo do `meu-fedora.sh`):
  - **Nenhuma pergunta.** Não instala programa, Flatpak, nem muda hostname,
    snapshots, atalhos ou escolhas já feitas.
  - Detecta pela máquina o que o meu-fedora instalou e reaplica só isso, com
    os arquivos novos, chamando as mesmas funções da instalação. Nada de
    arquivo guardando as respostas do instalador.
  - Backup com timestamp antes de sobrescrever, como na instalação.
  - Itens e marcadores de detecção (o builder confirma cada marcador na
    máquina real):
    - tema do Plasma `meu-fedora` e ícones `meu-fedora-line`;
    - esquemas de cores instalados (atualiza os que existem, mantém o ativo);
    - papel de parede Ciclo do Dia (pacote em
      `~/.local/share/plasma/wallpapers/`);
    - barra híbrida (pacote Plasma/Applet instalado);
    - Farol (`~/.local/bin/meu-fedora-launcher`);
    - scripts do KWin (`~/.local/share/kwin/scripts/<id>`);
    - comandos de `bin/` (os que existem em `~/.local/bin` ou
      `/usr/local/bin`);
    - ícones da bandeja do FortiClient. (O destrave automático saiu do
      projeto em 2026-12-24, a pedido do dono; o `reset-forticlient` manual
      continua.)
  - O que pede root usa `sudo` como hoje.
  - Relatório final: o que foi atualizado, se precisa reiniciar o plasmashell,
    e o que existe no repositório mas não está instalado ("rode o instalador
    para adicionar").
  - Atualiza **arquivos e pacotes**, não refaz arranjo nem ajustes: não
    remonta o painel, não muda cidade do clima, gap, altura do painel,
    papel de parede escolhido nem atalhos.
  - O próprio comando `meu-fedora`, o manual e o clone também são
    instalados/atualizados (a mesma rotina da etapa de comandos, inclusive a
    migração da `cheatsheet`). Assim, numa máquina instalada antes deste
    comando existir, rodar uma vez `bash meu-fedora.sh --atualizar` a partir
    de um checkout limpo deixa tudo no lugar.

## Instalação e migração

- A etapa de comandos do instalador passa a:
  - criar ou atualizar o clone em `~/.local/share/meu-fedora/repo` a partir
    do `origin` da pasta de onde o instalador roda;
  - instalar `~/.local/bin/meu-fedora` e o manual;
  - **migrar a `cheatsheet`**: se `~/.local/bin/cheatsheet` existe e
    `comandos.txt` não, copia o texto que a `cheatsheet` imprime para
    `comandos.txt`; depois move a `cheatsheet` para
    `cheatsheet.bak-<timestamp>`. Nunca sobrescreve um `comandos.txt`
    existente.
- `bin/cheatsheet` sai do repositório. `print_report`, README e inventário
  passam a citar `meu-fedora comandos` e `meu-fedora manual`.

## Objetivos, não objetivos, anti-objetivos

- Objetivos: atualizar sem perguntas; consultar comandos; criar snapshot;
  manual com restauração.
- Não objetivos: criar/editar comandos; listar/restaurar snapshot; TUI com
  `gum`/`dialog`; instalar componente novo no `atualizar`; quebrar o
  `meu-fedora.sh` em módulos (pode vir depois).
- Anti-objetivos (falha mesmo funcionando):
  - `atualizar` fazer qualquer pergunta ou instalar algo que o dono recusou;
  - perder o conteúdo da `cheatsheet` pessoal;
  - dado pessoal (hosts, IPs, caminhos) entrar no repositório;
  - `atualizar` puxar da pasta de desenvolvimento.

## Restrições

- Bash puro, idempotente, sem dependência nova obrigatória.
- Regras do AGENTS.md: backups com timestamp, sem forçar reboot/logout,
  sem segredos.
- Rodar `atualizar` duas vezes seguidas: a segunda diz "já está atualizado".

## Abordagens consideradas

1. **Modo `--atualizar` dentro do `meu-fedora.sh`** (escolhida pelo dono).
   O comando é um script pequeno em `bin/`; o que instalar continua num lugar
   só; o instalador validado em VM muda pouco.
2. Quebrar o `meu-fedora.sh` em módulos (`lib/*.sh`). Mais limpo, mas
   reestrutura 1.660 linhas recém-validadas e obriga nova validação.
   Adiado.
3. O comando copiar os arquivos sozinho. Descartada: duas descrições do que
   instalar, que divergem com o tempo.

Sobre "atualizar", o dono escolheu reaplicar só o que está instalado, sem
perguntas, em vez de rodar o instalador inteiro de novo.

## Decisões do builder já tomadas (conferir)

- Texto "DO MEU-FEDORA" fica dentro do `bin/meu-fedora`.
- `--atualizar` também instala o comando, o manual e o clone (serve de
  primeira instalação numa máquina antiga).
- Sem clone, `atualizar` para e explica; não clona sozinho.
- A migração copia a saída da `cheatsheet` como está, inclusive linhas que
  repetem comandos do meu-fedora; o dono limpa se quiser.

## Deixado ao builder

- Como separar, em cada etapa, a parte que pergunta da que aplica (funções
  `apply_*` chamadas pelas duas rotas).
- Marcadores exatos de detecção, conferidos na máquina real.
- Testes: `node --test` com stubs para o comando (`comandos`, `snapshot`,
  roteamento de subcomandos, migração da `cheatsheet`, fluxo de `git` do
  `atualizar`) e para a detecção do `--atualizar` com `HOME` temporário.
- Validação: na máquina real e na VM (instalar, depois `atualizar` sem
  commit novo e com commit novo).
