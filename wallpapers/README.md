# Coleção de papéis de parede — Ciclo do Dia

O projeto já possui o plugin `org.meufedora.ciclodia`, instalado pelo `meu-fedora.sh` via `kpackagetool6`. Reaproveitar o pacote existente e manter a paisagem procedural como alternativa. Não criar novo serviço ou instalador.

## Direção artística aprovada

| ID | Tema | Composição | Estado neste pacote |
|---|---|---|---|
| sertao-vivo | Sertão Vivo | Ipê amarelo, casa branca, capela, serra e mandacarus. | Nova arte individual |
| sertao | Sertão | Silhuetas chapadas, camadas alaranjadas, sol e cactos. | Arte individual anterior, próxima à referência |
| sertao-cartoon | Sertão Cartoon | Varanda nordestina, telhas de barro, palma com frutos, traço cartoon. | Pendente |
| horizonte | Horizonte | Lago aberto, montanhas, reflexo do sol. | Pendente |
| horizonte-nord | Horizonte Nord | Coníferas, montanhas nevadas, rochas e neblina. | Pendente |
| refugio-penthouse | Refúgio Penthouse | Apartamento, poltrona, estantes e cidade ao entardecer. | Pendente |
| refugio-hacker | Refúgio Hacker | Oficina industrial aconchegante, servidores, ferramentas, ciano e âmbar, sem mascotes. | Pendente |
| refugio-pixel | Refúgio Pixel | Quarto retrô em pixel art, computador antigo, livros e janela para o sertão. | Pendente |

As artes individuais devem ser panorâmicas, sem títulos, marcas ou pessoas. A montagem aprovada é referência, não wallpaper definitivo. A pasta `referencias/` é material de trabalho, fora do plugin.

## Local proposto

```
wallpapers/
  README.md
  org.meufedora.ciclodia/
    metadata.json                       # existente
    contents/
      ui/main.qml                       # existente
      ui/config.qml                     # futuro
      config/main.xml                   # futuro
      images/<id>/base.webp              # recursos de cada cenário
```

Formato WebP escolhido para reduzir o peso dos recursos locais. As duas imagens individuais neste pacote têm resolução de 1672×941 (aproximadamente 16:9); não são 4K. As seis restantes ainda precisam ser geradas individualmente conforme a referência.

## Dinamismo (a implementar)

- Reutilizar relógio local, timer de 30 segundos e interpolação suave já existentes no QML.
- Selecionar cenário nas configurações do wallpaper do Plasma, sem exceder o limite de três opções por pergunta do instalador.
- Usar variantes de iluminação alinhadas ou camadas independentes, com transições contínuas, mantendo a composição.
- Clima opcional, desligado por padrão, podendo reaproveitar `~/.config/meu-fedora/clima.env`. Ciclo diário offline.
- Validar Plasma 6/Wayland antes de tornar a coleção padrão.

## Estado

Pacote parcial. Não altera o QML, o instalador ou a seleção atual do wallpaper. As imagens são recursos estáticos; a iluminação dinâmica não está implementada para elas. A referência aprovada está preservada no arquivo [`referencias/colecao-aprovada.png`](referencias/colecao-aprovada.png). O ZIP original está disponível em [`referencias/meu-fedora-wallpapers-parcial.zip`](referencias/meu-fedora-wallpapers-parcial.zip), para preservar o material de trabalho sem instalar o arquivo compactado no Plasma.
