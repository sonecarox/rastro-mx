# Rastro MX · Serra da Neblina para navegador

Esta edição mantém o contrarrelógio de 2 km e a comparação 3D. A Copa com as quatro etapas e os cinco rivais está no pacote de Windows do Godot.

## Jogar

Para jogar pelo navegador, abra [Serra da Neblina](https://sonecarox.github.io/rastro-mx/). Para rodar offline no Windows, extraia o [pacote web](https://github.com/sonecarox/rastro-mx/releases/download/v2.1.0/Rastro-MX-Web-Jogar.zip) e abra **Jogar.cmd** com Node.js 22.12 ou mais recente instalado. Em outros sistemas, execute `node tools/serve.mjs` nesta pasta e abra o endereço indicado. O servidor escuta apenas no computador local. O jogo usa WebGL 2. O comparador também abre pelo endereço `?mode=compare`.

## Som

Clique ou pressione uma tecla para liberar o áudio do navegador. Em **Ajustes**, leve **Música** a zero para ouvir os efeitos isoladamente. O menu e o comparador compartilham a mesma reprodução de **Serra da Neblina**, faixa do ElevenLabs Music v2.5 via Higgsfield. No comparador, o jogo silencia o canal de efeitos.

Esta edição usa 24 efeitos prontos da ElevenLabs Sound Effects v3. Eles incluem o motor em três regimes, escapamento, corrente, marchas, pneus, chuva, viseira, vento, cascalho, lama, poças, queda, aterrissagem, sinalização e navegação. O mixer automatiza o volume e a velocidade de reprodução das amostras conforme a pilotagem. A lista completa de fontes e hashes está no [manifesto de áudio](public/metrics/sound-assets.json). Consulte também os [créditos e condições de uso](public/licenses/creditos.txt). A adaptação utilizou o acervo do titular, sem novas cobranças.

## Edição e testes

A compilação gera `dist` usando o código em `src` e os recursos em `public`. Instale as dependências com `npm ci` e compile com `npm run build`. Para executar os testes de áudio, instale o Chromium de teste com `npx playwright install chromium` e rode `npm test`. O utilitário local de área de trabalho oculta é usado no Windows quando disponível. O navegador de testes roda em modo headless.

A medição de efeitos usa o Web Audio offline. O teste zera um WAV por rodada e mede a diferença. Os 24 arquivos devem produzir mudança audível. O segundo teste percorre o menu, a corrida, os ajustes, a pausa e a comparação, confere os níveis e detecta reinícios indevidos da música. Os relatórios ficam em `metrics/samples.json`, `metrics/audio-ui.json` e `metrics/videos-eleven.json` no pacote de fontes.

Os dois vídeos usam a nova execução do mixer da edição de navegador, comandada pela telemetria das gravações a 60 quadros por segundo. As imagens e a trilha instrumental foram preservadas. A gravação da Oficina na prévia é anterior aos controles de volume.
