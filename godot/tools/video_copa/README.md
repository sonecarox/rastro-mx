# Vídeos da Copa Rastro

Os filmes mostram o mesmo campeonato, no nível Intermediário. A rotina de teste usa acelerador, freios e direção. Em cada largada ela espera 0,62 s e limita o acelerador para manter o pelotão à vista. Os tempos e as posições são calculados pela simulação. A gravadora registra uma tomada contínua por etapa e passa à próxima os tempos dos seis participantes e os recordes.

O Movie Maker do Godot captura o jogo a 1920 × 1080 e 60 quadros por segundo. Os efeitos estéreo são gravados com a música desligada. A edição recoloca a trilha local em uma sequência contínua, ajusta o volume durante as corridas e usa 800 amostras de áudio por quadro. Os tempos de corrida permanecem em velocidade normal. Os MP4 usam H.264, cor BT.709 e AAC estéreo a 48 kHz.

## Reproduzir a montagem

No Windows, use o Godot 4.7.2, o utilitário local `$HOME/.codex/sem_janela.py`, Python 3 com NumPy e SoundFile, FFmpeg com libx264 e FFprobe. Os utilitários de captura usam uma área de trabalho oculta. Para uma gravação nova, use uma cópia do projeto sem tomadas anteriores. Reserve cerca de 20 GB temporários.

Na raiz do projeto extraído, execute primeiro a gravação. A saída inclui quatro AVIs MJPEG, quatro JSONs com tempos e telemetria e uma cópia isolada do projeto com as opções de Movie Maker. Para prosseguir de uma etapa específica, use os índices de 0 a 3 em `-De` e `-Ate`.

```powershell
& ./tools/video_copa/Gravar.ps1
$FF = (Get-Command ffmpeg.exe -CommandType Application | Select-Object -First 1).Source
$Probe = (Get-Command ffprobe.exe -CommandType Application | Select-Object -First 1).Source
python -X utf8 tools/video_copa/produzir.py $FF 0 1 2 3 Previa Completa
python -X utf8 tools/video_copa/validar.py $FF $Probe
```

As tomadas e os intermediários ficam em `.work/eleven/filme`. A edição grava os dois filmes em `entregas/ElevenLabs` e o resultado da auditoria em `relatorios/eleven/videos-copa.json`. Para mudar os cortes da prévia, edite `previa.json`. Cada linha tem o índice da pista, o primeiro quadro, contado a partir de zero, e a quantidade de quadros. Depois de alterar física, piloto ou interface, revise os cortes com a telemetria da nova gravação. O auditor examina a decodificação integral, os capítulos, a cadência de quadros e a correlação entre o áudio final e o master.

Na edição de áudio 2.1, as imagens dos filmes já estavam disponíveis em Full HD. A nova captação de efeitos usou uma cópia a 320 × 180, mantendo a simulação a 120 Hz e a gravação a 60 FPS. A montagem aproveitou apenas o PCM dessas tomadas, após comparar os registros quadro a quadro. A repetição dos passos deste guia grava novamente as imagens em Full HD.
