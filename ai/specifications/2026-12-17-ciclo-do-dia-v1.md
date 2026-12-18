# Ciclo do Dia v1 — imagem por horário × clima

Decidido com o dono em 2026-12-17.

## Escopo

- Papéis de parede **estáticos**, sem efeitos animados. As únicas animações
  são as transições entre imagens (ver "Transições").
- Piloto no **Sertão Vivo** (2026-12-17); os outros sete cenários ganharam
  as 18 variações em 2026-12-18. A paisagem procedural segue só com cores.
- Refúgio Hacker não tem janela na cena: horário e clima aparecem pela luz
  de uma janela fora do quadro (decisão do dono).

## Matriz

6 horários × 3 climas = 18 imagens por cenário, em
`contents/images/<cenário>/<horario>-<clima>.webp`.

- Horários: `aurora`, `manha`, `meio-dia`, `tarde`, `crepusculo`, `noite`.
- Climas: `limpo`, `nublado`, `chuvoso`.

## Horário (minutos do dia, hora local)

`nascer`/`por` vêm do Open-Meteo (`daily=sunrise,sunset`) quando o clima está
ligado; senão, 06:00 e 18:00. `meio = (nascer + por) / 2`.

| Horário | Início (inclusive) | Fim (exclusive) |
|---|---|---|
| aurora | nascer − 60 | nascer + 30 |
| manha | nascer + 30 | meio − 90 |
| meio-dia | meio − 90 | meio + 90 |
| tarde | meio + 90 | por − 60 |
| crepusculo | por − 60 | por + 40 |
| noite | por + 40 | nascer − 60 (do dia seguinte) |

Fora de escopo na v1: dias com menos de 5 h entre nascer e pôr (latitudes
extremas); a ordem dos horários não é garantida nesse caso. Dia ou noite
polar (Open-Meteo sem nascer/pôr) usa 06:00 e 18:00.

Se uma consulta ao Open-Meteo falhar, o plugin mantém o último nascer/pôr
válido (mudam poucos minutos por semana) e volta o clima para `limpo`.

## Transições (decidido com o dono em 2026-12-18)

- **Horário:** mistura contínua numa janela de **60 min centrada em cada
  virada**. Entre `início − 30` e `início + 30`, a imagem do horário anterior
  e a do seguinte aparecem juntas; o peso do seguinte é
  `t = s·s·(3 − 2s)`, com `s = (minuto − (início − 30)) / 60`. Fora das
  janelas, só a imagem do horário atual. O peso é recalculado a cada 10 s.
- Se o horário mais curto do dia tiver menos de 60 min, a janela encolhe para
  a duração dele, para duas janelas nunca se sobreporem.
- **Clima:** a nova combinação aparece por cima da atual num fade de
  **20 s**, depois que as imagens novas carregam. A atual fica 100% visível
  por baixo até o fim; nunca aparece fundo preto.
- Trocar de cenário nas configurações usa fade de 1,5 s. A primeira imagem,
  ao iniciar o Plasma, aparece direto, sem fade.
- Limitação aceita: se o relógio pular para o meio de uma janela (por exemplo,
  ao voltar da suspensão), a pintura do horário seguinte aparece de uma vez
  com o peso daquele minuto, sem fade.
- Se a variação e a `base.webp` falharem, o grupo conta como pronto e a troca
  segue (não trava).
- Protótipo aprovado: HTML com o Sertão Vivo, relógio acelerado e botões de
  clima.

## Clima (código WMO de `current=weather_code`)

| Clima | Códigos |
|---|---|
| limpo | 0, 1 |
| nublado | 2, 3, 45, 48, neve (71–77, 85, 86) |
| chuvoso | 51–67, 80–82, 95–99 |

Clima desligado, sem internet ou código desconhecido: `limpo`.

## Fontes de localização

A configuração do papel de parede (busca de cidade) ou o
`~/.config/meu-fedora/clima.env` preenchido pelo instalador.

## Falhas

Se a variação não carregar, o plugin mostra `base.webp`.
