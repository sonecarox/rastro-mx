# Áudio da Copa Rastro 2.1

O jogo usa uma trilha e 27 efeitos em PCM de 16 bits a 48 kHz. A música toca sem interrupção do menu até a Oficina. Ajuste **Música** e **Efeitos** separadamente. Com a música em zero, é mais fácil ouvir o contato dos pneus com o piso e o corte de potência na troca de marcha.

## O que muda durante a pilotagem

- Os três regimes do motor usam recortes de tração, pressão e impactos do acervo ElevenLabs Sound Effects v3. A montagem reproduz 16, 32 ou 80 pulsos por segundo. O mixer ajusta a velocidade das amostras à rotação de um monocilíndrico de quatro tempos. O escapamento e a transmissão têm camadas próprias.
- Os cinco adversários usam o regime médio em cinco leitores 3D independentes. Distância, velocidade relativa e direção da câmera afetam o que chega aos ouvidos do piloto.
- A perda de contato com o chão silencia a rodagem. Os impactos usam a força da aterrissagem. A água combina arrasto de lama, respingos e partículas. As gotas na viseira só tocam na Serra.
- O Vale traz rajadas e pássaros. O mar varia conforme a distância à praia nas Dunas. A torcida da Arena reage a saltos, passagens de setor e bandeiradas.
- Navegar e confirmar têm amostras diferentes. Na Oficina permanece a música, com o canal da pista silenciado.

## Verificar a origem

O [manifesto](../../projeto/data/sound-assets.json) relaciona cada arquivo aos recortes de origem, aos identificadores disponíveis e aos hashes do WAV e do PCM. O [catálogo de edição](../eleven/acervo.json) registra os hashes das fontes. O jogo e o editor funcionam offline com os arquivos já prontos. Os originais de outras produções do titular permanecem no acervo dele.

Execute o teste a partir da raiz do projeto depois da importação no Godot.

```powershell
$Godot = "$HOME/AppData/Local/Programs/Godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe"
$Teste = (Resolve-Path 'tools/testar_eleven.gd').Path
& $Godot --headless --path projeto --max-fps 60 --quit-after 1600 --script $Teste -- --qa
```

O teste confere os 33 leitores, os 28 conteúdos PCM distintos, as transições de ambiente, a cadência das três faixas do motor, a navegação e os principais eventos da pilotagem. Ele também aceita um pacote exportado com `--main-pack`.

## Reeditar os efeitos

O script [preparar_audio.py](../preparar_audio.py) usa NumPy, SciPy e SoundFile. A opção `--acervo` aponta para uma pasta com os arquivos de origem do titular, identificados por nome e SHA-256. O programa valida as fontes antes de publicar os efeitos. Para testar uma edição sem alterar o jogo original, use uma cópia do projeto.

```powershell
python -X utf8 tools/preparar_audio.py --acervo 'D:/Audio/ElevenLabs'
& $Godot --headless --path projeto --import
```

O processamento usa recortes, sobreposição, velocidade, filtros, panorama, compressão e emendas circulares. A música permanece igual à edição anterior. A ferramenta não faz pedidos a serviços externos e não exige nenhuma chave.
