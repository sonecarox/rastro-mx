# Rastro MX 2.1.0 · Copa Rastro

A trilha e os efeitos do jogo, da Oficina e dos dois filmes usam somente áudio de origem ElevenLabs. A atualização não usou créditos nem exigiu acesso a uma conta. As gravações vieram do acervo local do titular. A música **Serra da Neblina** mantém os 68 compassos da versão 2.0.

## Fonte e reprodução

A [lista de 27 efeitos](../../projeto/data/sound-assets.json) indica quais das 37 fontes entraram em cada montagem. Os hashes das 37 fontes foram conferidos. Para 23 delas, os registros do acervo incluem também identificadores de geração. Nas demais, a documentação de origem e os hashes identificam os arquivos. A montagem da moto combina recortes de efeitos de propulsão, fluxo de ar, pressão e impactos. Ela usa três faixas e as camadas de escapamento e transmissão. Os cinco rivais compartilham a faixa média, com distância, panorama e rotação próprios.

O primeiro carregamento do menu apresenta a moto, chuva e música. A Oficina mantém apenas a música. Durante a prova, o motor responde ao acelerador e ao câmbio. As camadas de rodagem desaparecem no ar. O Vale tem vento e pássaros, as Dunas têm arrebentação e a Arena tem torcida. Cada estágio silencia os ambientes dos outros três.

| Verificação | Resultado |
|---|---|
| [Arquivos de áudio](arquivos.json) | 28 WAV e 28 conteúdos PCM conferidos, com 17 ciclos completos |
| [Fontes](fonte-eleven.json) e [dados do executável](exe-eleven.json) | 391 verificações em cada um, 33 leitores e 28 amostras distintas |
| [Corridas na fonte](fonte-copa.json) e [no pacote](exe-copa.json) | 612 verificações em cada um, com e sem assistência |
| [Integração na fonte](fonte-entrega.json) e [no pacote](exe-entrega.json) | 1.065 verificações em cada um, inclusive motor audível, silêncio, Oficina e virada do ciclo musical |
| [Perfil na fonte](fonte-perfil.json) e [no pacote](exe-perfil.json) | 14 verificações em cada um, com perfil isolado |
| [Auditoria da Copa](../copa/03/audit.json) | 1.560 verificações, 17 provas, 204 setores, 48 imagens |
| Recursos e barramentos | 281 arquivos sem erros ou avisos, sem referências a canais desconhecidos |

O executável extraído do ZIP iniciou no Windows x64 com Godot 4.7.2, Forward+ e Vulkan em uma área de trabalho oculta. O teste utilizou o driver de áudio Dummy. O controle dos níveis usou a saída digital do mixer, independente dos dispositivos físicos de reprodução. O executável local não tem assinatura digital. O perfil da edição 2.0 continua compatível.

## Vídeos

As [quatro tomadas](tomadas.json) usaram o mixer do jogo em tempo simulado, com a música desligada. A simulação repetiu a mesma telemetria de cada gravação da edição 2.0, incluindo quadros, tempos, pisos, posições, saltos, setores e eventos. A montagem usou 800 amostras por quadro e uma trilha contínua. A imagem H.264 foi copiada dos vídeos originais. Os hashes do fluxo de imagem coincidem, os fluxos de áudio mudaram e os cinco capítulos foram mantidos em cada arquivo.

| Filme | Duração | Quadros | RMS | Pico | Menor correlação com a mixagem |
|---|---:|---:|---:|---:|---:|
| Prévia | 75 s | 4.500 | −17,17 dBFS | −1,52 dBFS | 0,9994 |
| Copa completa | 469,6 s | 28.176 | −17,71 dBFS | −1,46 dBFS | 0,9992 |

A [auditoria audiovisual](videos-copa.json) conferiu a decodificação integral, o sincronismo, os capítulos e cada instante de apresentação de vídeo. Nenhum trecho interno de 100 ms ficou mudo. As duas versões têm 1.920 × 1.080 a 60 FPS e AAC estéreo a 48 kHz. A [amostra sem música](amostra.json) reúne 23 segundos contínuos da primeira largada, incluindo a primeira passagem pela água.

## Como conferir

O [guia do áudio](../../tools/ambientes/README.md) explica a montagem e o ensaio no Godot. Na raiz do projeto, `python tools/eleven/verificar.py` confere o manifesto, os WAV e as amostras de reprodução. A opção `--biblioteca` compara os 37 originais no computador que possui esse acervo. As versões do jogo e do projeto contêm todos os arquivos de reprodução e dispensam o acervo original.

Os [créditos](../../projeto/licenses/creditos.txt) registram os gastos históricos do projeto e as condições de uso. Para distribuição comercial, a autorização das saídas depende dos termos dos planos de origem.
