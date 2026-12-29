# Traçados da copa

O projeto já contém todas as malhas. Para jogar, basta o executável. Para testar os circuitos, use o Godot 4.7.2 com o projeto importado. O Python e as bibliotecas científicas só são necessários para alterar o desenho dos três novos traçados.

| Índice | Extensão | Arcos | Rampas | Terreno |
|---|---:|---:|---:|---|
| 0 | 2.000 m | 12 | 14 | Serra com lama, água, terra e cascalho |
| 1 | 1.800 m | 12 | 14 | Vale com desníveis longos e curvas de raio variável |
| 2 | 2.200 m | 12 | 14 | Dunas com uma reta de alta velocidade junto à praia |
| 3 | 1.400 m | 12 | 19 | Arena com cotovelos, duplas e sequências de saltos |

## Testar sem abrir janela

No PowerShell, parta da pasta que contém `projeto` e `tools`. Se necessário, ajuste o caminho do Godot.

```powershell
$Godot = "$HOME/AppData/Local/Programs/Godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe"
$Projeto = (Resolve-Path -LiteralPath 'projeto').Path
$Malhas = (Resolve-Path -LiteralPath 'tools/tracados/verificar_malhas.gd').Path
$Voltas = (Resolve-Path -LiteralPath 'tools/tracados/testar.gd').Path
function NovoArquivoDeTeste {
    Join-Path $env:TEMP ("rastro_" + [Guid]::NewGuid().ToString("N") + ".log")
}
& $Godot --headless --audio-driver Dummy --path $Projeto --log-file (NovoArquivoDeTeste) --script $Malhas -- --qa
& $Godot --headless --audio-driver Dummy --path $Projeto --log-file (NovoArquivoDeTeste) --script $Voltas -- --qa 0 1 2 3 --stress --respawn
```

- `verificar_malhas.gd` lê os 108 setores das etapas 1 a 3. Verifica posições, normais, tangentes, UVs, cobertura das faces e continuidade da volta. Na faixa de 9 m para cada lado do eixo, mede também o desvio vertical entre o centro das diagonais das células e a superfície da simulação. O limite adotado nesse ensaio é 4 cm.
- `testar.gd` aplica acelerador, direção e freio à simulação de 120 Hz. Para uma volta simples, selecione um ou mais índices e remova `--stress --respawn`. Use `--full` para listar velocidades nas rampas e trechos no ar.
- `--stress` verifica oito voltas por circuito. Os cinco modos analógicos atualizam os comandos a cada 1, 4, 8, 12 ou 24 passos de física. Os três modos digitais mantêm cada comando por 100, 150 ou 200 ms.
- `--respawn` testa a partida em repouso e a condução por mais de 235 m a partir de cada arco. O teste usa o estado da moto e o perfil da pista. A classificação e as regras do campeonato têm testes separados.

## Alterar as pistas 1 a 3

Em [gerar.py](gerar.py), edite as tabelas `POINTS` (coordenadas X, Z e raio), `PROFILE` (distância e altura), `GATES`, `GRAVEL` e `JUMPS`. Cada salto informa a posição do topo, a altura, as extensões de subida e de descida em metros e a velocidade de aproximação sugerida em km/h para o piloto de testes. O eixo avança em direção a −Z na largada e o deslocamento lateral positivo fica à direita do piloto.

O gerador foi testado com Python 3.14.4, NumPy 2.4.4 e SciPy 1.17.1. `--preview` exibe coordenadas e raios sem gravar arquivos. As três linhas seguintes à prévia substituem os perfis, a malha do terreno e a sinalização das pistas novas. Elas usam as variáveis e a função do bloco anterior.

```powershell
python tools/tracados/gerar.py --preview
python tools/tracados/gerar.py
& $Godot --headless --audio-driver Dummy --path $Projeto --log-file (NovoArquivoDeTeste) --script res://track/bake_course.gd -- 1 2 3
& $Godot --headless --audio-driver Dummy --path $Projeto --log-file (NovoArquivoDeTeste) --script res://forest/bake_markers.gd
```

O perfil de 1 m fica em `projeto/data/course_N.json`, com largura, inclinação, peralte, aderência e alcance das margens. Os setores de terreno têm 50 m cada, com fileiras a cada 0,5 m. A malha de cada pista fica em `projeto/track/stageN`. O comando de terreno sem os números de etapa refaz a pista 0. Preserve os argumentos `-- 1 2 3` ao trabalhar na copa.

Depois de mudar o traçado, confira os objetos de cenário e refaça os testes acima. Mudanças de comprimento exigem rever o número de setores, posições de largada, arquibancadas, limites do mar e objetos de referência no cenário.
