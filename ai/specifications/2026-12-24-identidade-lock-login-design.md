# Identidade de bloqueio e login por tema — design

> Data: 2026-12-24. Branch: `identidade-lock-login`.
> Status: aguardando aceite do dono antes de implementar.

## Intenção e porquê

Fechar o meu-fedora com um visual coeso de ponta a ponta: a **tela de bloqueio**
(descanso) e a **tela de login** passam a mostrar uma **identidade estática por
tema**, derivada do papel de parede escolhido. Hoje ambas estão no padrão do
Plasma/Fedora, destoando do desktop. O objetivo é o mesmo clima visual do login
→ desktop → bloqueio, dando cara de "pronto" ao projeto.

## Objetivos

- Cada cenário do Ciclo do Dia tem **uma imagem estática** de bloqueio/login = o
  still **`crepúsculo-limpo`** daquele cenário (entardecer, uniforme entre temas).
- Bloqueio e login seguem o **cenário ativo** (`Scene`); ao trocar de cenário, um
  reaplicar re-sincroniza (sem automação ao vivo).
- Para **Wallhaven** ou "manter atual", bloqueio/login usam a própria imagem.
- Proteção real contra retenção/burn-in: **desligar a tela após ~8 min** (DPMS),
  não animação.
- Integra no instalador (passo novo) e no `--atualizar` (reaplica só o que já há).

## Não-objetivos

- Sem ciclo/animação no bloqueio ou login (decisão do dono).
- Sem gerar arte nova (reusa os stills que já existem no plugin).
- Não tematizar o greeter com plugin dinâmico, mesmo o plasmalogin aceitando.

## Anti-objetivos (fracasso mesmo "funcionando")

- Deixar a tela estática acesa indefinidamente (risco de burn-in) — por isso o
  desligar-tela é parte do escopo, não opcional.
- Login quebrado/sem fundo por imagem em caminho que o greeter não lê.

## Restrições

- **Bloqueio** = sessão do usuário, **sem root** (`kscreenlockerrc`).
- **Login (plasmalogin)** = precisa de **root**; a imagem tem de estar em caminho
  de sistema legível pelo usuário do greeter (não no `$HOME`).
- Bash puro, idempotente, backups com timestamp, sem segredos (regras do projeto).
- Mudança de aparência do KDE → aplicada **com aceite** e avisando o efeito.
- `--atualizar` **nunca pergunta**: reaplica só se o passo já foi feito antes.

## Abordagens consideradas

1. **Espelhar o papel de parede dinâmico no lock/login** (Ciclo do Dia animando
   também no bloqueio/login). Descartada: o dono pediu **sem ciclo**, e manter a
   tela animada acesa é pior pra burn-in.
2. **Compor identidades novas em SVG/procedural por tema.** Descartada: fica
   abstrato e inferior às ilustrações que já existem.
3. **Reusar um still por cenário (escolhida).** Imagem estática, por tema, já
   casando com o desktop, risco zero, imediata.

## Decisões do dono

- Estático, uma identidade por tema, **sem ciclo**.
- Lock/login **seguem o cenário ativo** (reaplicar ao trocar).
- Still padrão: **`crepúsculo-limpo`**.
- Desligar a tela em **~8 min** como proteção de burn-in.
  Correção de 2026-12-24: o `--atualizar` não regrava esse tempo. Ele é
  gravado só no instalador; depois vale o que o usuário escolher nas
  configurações de energia.

## Descobertas técnicas (confirmadas na máquina)

- **Login = plasma-login-manager** (`plasmalogin.service`, 6.8.4), **não SDDM**.
  Usa o sistema de wallpaper do Plasma. Schema (de
  `/usr/lib/plasmalogin/defaults.conf`):
  ```
  [Greeter]
  WallpaperPlugin=org.kde.image
  [Greeter][Wallpaper][org.kde.image][General]
  Image=file:///caminho/para/imagem
  ```
  Override de admin em `/etc/plasmalogin.conf.d/*.conf` (merge sobre o default);
  há KCM (`kcm_plasmalogin`) que grava via KAuth. A confirmar no plano: nome do
  drop-in e se `Image=` aponta para arquivo ou diretório.
- **Bloqueio** = `kscreenlockerrc`, mesma estrutura `[Greeter][Wallpaper]
  [org.kde.image][General] Image=` + `[Greeter] WallpaperPlugin=org.kde.image`.
- **Cenário ativo**: chave `Scene` na config do plugin
  (`...[Wallpaper][org.meufedora.ciclodia][General] Scene=sertao-vivo`).
- **Stills**: `…/plasma/wallpapers/org.meufedora.ciclodia/contents/images/
  <Scene>/crepusculo-limpo.webp` (8 cenários). Para o login, copiar para caminho
  de sistema (ex.: `/usr/share/wallpapers/meu-fedora-login/` ou
  `/usr/share/plasmalogin/`), legível pelo greeter.
- **Desligar a tela**: powerdevil (`powermanagementprofilesrc`,
  `[AC][DPMSControl] idleTime`), ~480 s. A confirmar: chave/perfil exatos no
  Plasma 6.

## O que fica para o plano/builder

- Função nova (ex.: `configure_lock_login_identity`): detecta plugin + `Scene`,
  resolve a imagem, grava bloqueio (sessão) e login (root, com `as_root`/KAuth),
  copia o still para caminho de sistema, e configura o desligar-tela.
- Casos: Ciclo do Dia (por `Scene`), Wallhaven/estático (imagem escolhida),
  "manter atual" (imagem atual do desktop, se houver).
- Flag de "feito" para o `--atualizar` reaplicar sem perguntar.
- Backups com timestamp de `kscreenlockerrc` e do drop-in do plasmalogin.
- **Testes** (`node --test`, lógica pura): mapeamento `Scene` → caminho do still;
  escolha da imagem por tipo de papel de parede.
- Validar em VM Fedora KDE limpa (instalar, reiniciar, conferir login/lock).
```
