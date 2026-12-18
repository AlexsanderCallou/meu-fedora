# Coleção de papéis de parede — Ciclo do Dia

No **KDE Plasma 6**, escolha **Configurar área de trabalho e papel de parede ›
Tipo de papel de parede › Ciclo do Dia**. Em **Cenário**, selecione uma das oito
artes ou a paisagem procedural e clique em **Aplicar**. O instalador oferece
Ciclo do Dia, Wallhaven ou manter o papel de parede atual.

Ao atualizar o plugin com ele já em uso, recarregue o Plasma Shell para
carregar a versão nova. No Fedora KDE, use `systemctl --user restart plasma-plasmashell.service`.

| Cenário | Arte individual |
|---|---|
| [Sertão Vivo](org.meufedora.ciclodia/contents/images/sertao-vivo/base.webp) | Ipê amarelo, casa branca, capela, serra e mandacarus. |
| [Sertão](org.meufedora.ciclodia/contents/images/sertao/base.webp) | Silhuetas chapadas, camadas alaranjadas, sol e cactos. |
| [Sertão Cartoon](org.meufedora.ciclodia/contents/images/sertao-cartoon/base.webp) | Varanda nordestina, telhas de barro e palma frutífera em traço cartoon. |
| [Horizonte](org.meufedora.ciclodia/contents/images/horizonte/base.webp) | Lago aberto, montanhas e reflexo do sol. |
| [Horizonte Nord](org.meufedora.ciclodia/contents/images/horizonte-nord/base.webp) | Coníferas, montanhas nevadas, rochas e neblina. |
| [Refúgio Penthouse](org.meufedora.ciclodia/contents/images/refugio-penthouse/base.webp) | Apartamento, poltrona, estantes e cidade ao entardecer. |
| [Refúgio Hacker](org.meufedora.ciclodia/contents/images/refugio-hacker/base.webp) | Oficina aconchegante, servidores, ferramentas e luz em ciano e âmbar. |
| [Refúgio Pixel](org.meufedora.ciclodia/contents/images/refugio-pixel/base.webp) | Quarto retrô em pixel art, computador antigo, livros e janela para o sertão. |

As imagens ficam em `org.meufedora.ciclodia/contents/images/<id>/base.webp`
e têm 1672×941 px. O Plasma enquadra a arte em cada tela. A
[prévia da coleção](colecao.webp) mostra o Refúgio Pixel atualizado.
O [painel de referência original](referencias/colecao-aprovada.webp) e o
[pacote inicial](referencias/meu-fedora-wallpapers-parcial.zip) ficam em
`referencias/`.

## Horário e clima

Cada um dos oito cenários tem uma pintura para cada combinação de horário e clima:
aurora, manhã, meio-dia, tarde, crepúsculo e noite, com céu limpo, nublado
ou chuvoso. São 18 imagens por cenário com a mesma composição, em
`images/<cenário>/<horario>-<clima>.webp`. O plugin confere o relógio a
cada 10 segundos. Perto de cada virada de horário, a pintura anterior e a
seguinte se misturam aos poucos numa janela de 60 minutos. Quando o clima
muda, a pintura do clima novo aparece por cima da atual em 20 segundos. As regras estão em
[`ai/specifications/2026-12-17-ciclo-do-dia-v1.md`](../ai/specifications/2026-12-17-ciclo-do-dia-v1.md).

Nos três Refúgios, que são interiores, o horário e o clima aparecem pela
janela e pela luz do ambiente. O Refúgio Hacker não tem janela na cena: o
horário aparece pela luz que entra de fora do quadro, e o clima nublado ou
chuvoso fica mais sutil. A paisagem procedural não tem pinturas; nela, o
plugin varia as cores pelo horário e escurece com a cobertura de nuvens.

**Usar o clima e o sol da cidade** vem desligado. Desligado, o
clima fica como céu limpo e o dia segue horários fixos: nascer às 06:00 e
pôr do sol às 18:00. Ligado, o Open-Meteo informa o tempo atual e o nascer
e o pôr do sol de hoje na sua cidade. Busque pelo nome da cidade e
selecione o resultado com o estado e o país corretos. Você também pode
digitar **Recife - PE - Brasil** para restringir a busca. O instalador pode
preencher a localidade a partir do arquivo `~/.config/meu-fedora/clima.env`.

## Artes

Sertão Vivo e Sertão vêm do pacote inicial. As seis artes restantes foram
geradas com ImageGen a partir da composição de cada cena na referência
aprovada. A instrução comum foi produzir um wallpaper panorâmico individual
em 16:9, estendendo a cena até as bordas e sem títulos, marcas, pessoas ou
elementos de interface. A descrição de cada cena na tabela resume o restante
da instrução usada para ela.
