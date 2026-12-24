# Manual do meu-fedora

O comando `meu-fedora` reúne o que você faz no dia a dia depois da instalação.

```
meu-fedora comandos            lista os comandos (do meu-fedora e os seus)
meu-fedora snapshot [--force]  cria um snapshot do sistema
meu-fedora atualizar           baixa a versão nova e reaplica o que está instalado
meu-fedora manual              abre este manual
```

## Comandos

`meu-fedora comandos` mostra duas listas:

- **Do meu-fedora**: os comandos que o instalador coloca na máquina.
- **Seus**: o conteúdo de `~/.config/meu-fedora/comandos.txt`, do jeito que
  está escrito.

O `comandos.txt` é seu. Escreva nele o que quiser lembrar (comandos, opções,
explicações) e edite com qualquer editor. O meu-fedora só lê esse arquivo:
nem o instalador nem o `atualizar` mexem nele.

Se você usava a `cheatsheet`, o instalador copiou o que ela mostrava para o
`comandos.txt` e guardou a original como `~/.local/bin/cheatsheet.bak-<data>`.

## Snapshots

### Criar

```bash
meu-fedora snapshot           # no máximo um por dia
meu-fedora snapshot --force   # outro no mesmo dia
```

Pede a senha do sudo. Cada snapshot faz duas coisas:

1. Copia as configurações do seu usuário (os arquivos e pastas que começam
   com ponto no `~`) para `/var/lib/system-config-backup/<usuário>/`.
2. Cria um snapshot do sistema com o snapper (config `root`).

O snapshot cobre só o sistema (`/`). Ele **não** inclui:

- o `/home`, que fica num subvolume separado; por isso o passo 1 copia as
  suas configurações para dentro do sistema;
- o `/boot`, que é uma partição ext4 à parte, com os kernels instalados.

### Antes de restaurar

- Feche os programas e salve o que estiver aberto.
- Veja o que existe: `sudo snapper -c root list`. A coluna `#` é o número de
  cada snapshot; a data e a descrição ajudam a achar o certo.
- Veja o que mudou desde um snapshot, por exemplo o 42:
  `sudo snapper -c root status 42..0` (o `0` é o sistema atual).

Escolha um dos dois caminhos abaixo.

### Restaurar pelo btrfs-assistant (sistema inteiro)

Use quando o sistema inteiro ficou ruim depois de uma atualização ou de uma
mudança grande, e você quer voltar tudo para como estava num snapshot.

1. Abra o **Btrfs Assistant** pelo menu (ele pede a senha).
2. Vá na aba **Snapper** e depois em **Browse/Restore** (os nomes podem
   aparecer traduzidos).
3. Escolha a config `root` e o snapshot pela data.
4. Clique em **Restore** e confirme.
5. Reinicie o computador.

O que acontece: o btrfs-assistant guarda uma cópia do sistema atual e coloca
o snapshot no lugar dele. Depois de reiniciar, o `/` é o do snapshot. O seu
`/home` não muda.

Cuidado com o kernel: o `/boot` não volta junto. Se o snapshot é de antes de
uma atualização de kernel e o sistema não iniciar, escolha no menu do GRUB um
kernel mais antigo da lista.

Como desfazer: abra o btrfs-assistant de novo e vá na aba **Subvolumes**. A
cópia que ele guardou antes da restauração aparece com `_backup_` e a data no
nome. Selecione essa cópia, clique em **Restore Backup** e reinicie. Ela não
aparece na aba Snapper, porque não é um snapshot do snapper.

### Restaurar pelo terminal (desfazer mudanças)

Use quando você sabe que o problema veio de mudanças feitas depois de um
snapshot e quer desfazer essas mudanças no sistema que está rodando, sem
reiniciar de outro lugar.

```bash
sudo snapper -c root list                  # ache o número, por exemplo 42
sudo snapper -c root status 42..0          # o que mudou desde o 42
sudo snapper -c root undochange 42..0      # volta esses arquivos para como estavam no 42
```

Para desfazer só alguns arquivos, coloque os caminhos no fim:
`sudo snapper -c root undochange 42..0 /etc/caminho/do/arquivo`.

Depois, reinicie se as mudanças desfeitas forem de pacotes, do kernel ou de
serviços do sistema.

O que acontece: o snapper compara o snapshot com o sistema atual e copia de
volta os arquivos que mudaram. Arquivos criados depois do snapshot são
apagados. O `/home` e o `/boot` não são tocados.

Como desfazer: antes do `undochange`, crie um snapshot novo com
`meu-fedora snapshot --force` e anote o número dele. Se o resultado não
agradar, rode o `undochange` de novo a partir desse número.

Não use `snapper rollback` nesta máquina. O Fedora monta o sistema pelo nome
do subvolume (`subvol=root`), e o `rollback` só troca o subvolume padrão, que
o Fedora não usa. O comando não dá erro, mas o sistema continua igual depois
de reiniciar.

### Recuperar as configurações do usuário

A pasta `/var/lib/system-config-backup/<usuário>/` guarda só a cópia mais
recente: cada snapshot novo a substitui. Para pegar a versão de um snapshot
específico, use a cópia que ficou dentro dele. Por exemplo, para trazer de
volta o `~/.config/kwinrc` do snapshot 42:

```bash
sudo snapper -c root list    # ache o número pela data
sudo cp /.snapshots/42/snapshot/var/lib/system-config-backup/$USER/.config/kwinrc ~/.config/kwinrc
sudo chown $USER: ~/.config/kwinrc
```

## Atualizar

`meu-fedora atualizar` verifica se há versão nova do meu-fedora no GitHub. Se
houver, mostra as mudanças, baixa e reaplica **só o que já está instalado
nesta máquina**:

- tema do Plasma, ícones e esquemas de cores;
- papel de parede Ciclo do Dia;
- barra híbrida;
- Farol;
- scripts do KWin;
- comandos (`clima`, `reset-forticlient`, `fedora-system-snapshot`);
- ícones e destrave do FortiClient;
- o próprio `meu-fedora` e este manual.

Ele não faz perguntas e não muda suas escolhas: painel, cidade do clima,
espaço entre janelas, altura do painel, papel de parede escolhido, esquema de
cores ativo e atalhos continuam como estão. Também não instala programas.
Itens que você não instalou aparecem no fim como "não instalados"; para
adicionar algum, rode o instalador (`bash meu-fedora.sh`).

Antes de trocar um arquivo, o `atualizar` guarda o anterior com a data no
nome (`*.bak-<data>`), ao lado do arquivo ou em `~/.cache/meu-fedora/`.

Se o tema ou o painel mudarem, reinicie o plasmashell:

```bash
kquitapp6 plasmashell; kstart plasmashell
```

A cópia do repositório usada pelo `atualizar` fica em
`~/.local/share/meu-fedora/repo`. Não edite nada lá: se ela tiver mudanças
locais, o `atualizar` para sem apagar nada e explica o que fazer.
