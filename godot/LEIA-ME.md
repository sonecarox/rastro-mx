# Rastro MX · Copa Rastro

Motocross em primeira pessoa para Windows x64, feito no Godot 4.7.2. Você pilota a moto 27 contra cinco adversários em quatro circuitos. A Copa percorre 7,4 km, com 48 setores e 61 rampas.

## Largada

Extraia o pacote de Windows e abra **Rastro MX.exe**. O jogo roda offline com os dados embutidos. A versão 2.1.0 usa Forward+ e Vulkan. O executável é uma compilação local sem assinatura digital.

Entre em **Campeonato**, escolha Amador, Intermediário ou Profissional e selecione **Iniciar Copa**. Acelere com W e faça pequenos ajustes com A e D. Na Serra, solte o acelerador antes da primeira curva à direita. O número abaixo da seta sugere uma velocidade para a aproximação. Pressione **F** para ativar o freio assistido. Ele modula o acelerador e o freio na aproximação de curvas e rampas. Você continua controlando a direção.

| Ordem | Prova | Extensão | Rampas | Dica |
|---|---|---:|---:|---|
| 1 | Serra da Neblina | 2.000 m | 14 | Freie em linha reta antes da lama. Cruze as poças com a moto em pé. |
| 2 | Vale do Barro | 1.800 m | 14 | Aproveite a terra firme para ganhar velocidade antes das subidas. |
| 3 | Dunas do Farol | 2.200 m | 14 | A reta da praia é rápida. Alinhe a moto antes de saltar. |
| 4 | Arena da Pedreira | 1.400 m | 19 | Controle o ritmo nas rampas duplas e antecipe os cotovelos. |

Cada prova tem uma volta e 12 setores em ordem. A classificação distribui **25, 20, 16, 13, 11 e 10 pontos**. Empates são resolvidos pelo número de vitórias, menor tempo acumulado e, em último caso, a ordem de cadastro. Ao terminar, use **Próxima etapa** ou confira a **Classificação geral**. Depois da quarta prova, a cerimônia celebra os três primeiros da Copa. **Última corrida** mostra o resultado da Arena.

- **Continuar Copa** retoma a primeira etapa pendente na categoria escolhida. O jogo grava resultados na chegada. Se sair durante uma prova, a tentativa recomeça na largada.
- **Nova Copa** pede confirmação antes de substituir a classificação. Os recordes de cada circuito são preservados.
- **Corrida rápida** permite escolher qualquer pista e categoria contra os cinco pilotos. **Contrarrelógio** exibe as 12 parciais da volta solo. Nenhum dos modos altera os pontos da Copa.
- **Ver pódio** reapresenta a premiação do campeonato concluído. A classificação geral continua acessível pela tela da Copa.

## Controles

| Ação | Teclado | Controle Xbox |
|---|---|---|
| Escolher, confirmar, voltar | Setas, Enter, Esc | Direcional, A, B |
| Acelerar, frear | W, S ou ↑, ↓ | RT, LT |
| Virar | A, D ou ←, → | Analógico esquerdo |
| Freio traseiro para derrapar | Espaço | A |
| Alternar o freio assistido | F | LB |
| Voltar ao último posto | R | X |
| Reiniciar a prova | T | Back ou View |
| Pausar ou retomar | Esc ou P | Start ou Menu |
| Alternar visual detalhado e simplificado | B | Y |
| Percorrer os botões de pista | Tab | RB |
| Silenciar ou reativar o áudio | M | Botão de som na tela |
| Alternar tela cheia | F11 ou Alt + Enter | — |

Uma queda custa 1,3 s antes do retorno ao último posto. Voltar com R mantém o tempo decorrido. A pausa congela a prova e o cronômetro. Se a janela perder o foco durante uma prova, o jogo pausa automaticamente.

Em **Ajustes**, escolha a qualidade Baixa, Média ou Alta. A configuração muda a resolução interna do cenário, a vegetação, as sombras e os efeitos. O painel permanece em resolução integral. O limite é de 144 FPS. A assistência começa desligada.

### Progresso

A Copa guarda os recordes das quatro pistas, as chegadas dos seis pilotos, a categoria e as preferências em `%APPDATA%\Godot\app_userdata\Rastro MX\copa.cfg`. A gravação usa um arquivo temporário. A versão anterior fica em `copa.cfg.bak`. A edição 2.1 usa o mesmo perfil da 2.0. Na ausência desse perfil, importa o recorde da Serra e as preferências de `piloto.cfg` da versão 1.0. A 1.0 mantém o arquivo dela. O perfil da versão web é independente.

## Oficina

Arraste sobre uma das motos para girar as duas. Use a roda do mouse ou + e − para alterar a distância. Dê um clique duplo para restaurar a câmera. As setas controlam a órbita, Espaço pausa o giro, W alterna a malha, R restaura a vista, I abre a ficha e Esc volta.

As duas bancadas compartilham o enquadramento, a iluminação e a escala. À esquerda fica a referência original. **Salvar GLB** grava o modelo original da comparação. A ficha inclui os dados de medição, o registro do Tripo e os créditos. “Astra 6.3” é o rótulo da moto de controle, construída por código na edição web. O tempo local mede a execução desse código e o do Tripo mede as etapas remotas registradas.

## Editar no Godot

1. Extraia o pacote do projeto. No gerenciador do **Godot 4.7.2**, importe [projeto/project.godot](projeto/project.godot). Aguarde a primeira importação de texturas, sons e modelos.
2. Abra [scenes/main.tscn](projeto/scenes/main.tscn). Em **PreviaNoEditor**, mude **Etapa**, **Metro da Pista**, **Qualidade da Prévia** e **Mostrar Cenário**. A amostra reposiciona a moto, a paisagem e a iluminação. Os dados de corrida permanecem intactos.
3. Para modificar o piso, abra uma das quatro cenas de pista. Os trechos de 50 m compartilham o material do respectivo circuito. Para alterar a forma do percurso, edite o perfil em metros e refaça as malhas e a sinalização conforme os guias de [traçados](tools/tracados/README.md) e [cenários](tools/forest/README.md).
4. No nó **RastroMX**, ajuste o campo de visão, a abertura em velocidade e o movimento da câmera do menu. Em **Simulacao**, ajuste altura, recuo e inclinação do capacete. Pressione **F5** para jogar.
5. Para gerar um novo EXE, instale os modelos oficiais de exportação da mesma versão do Godot. Use o preset **Windows Desktop** e escolha uma pasta de destino. O pacote de dados é incorporado ao executável.

| Cena de piso | Dados do circuito | Material | Malhas |
|---|---|---|---|
| [Serra](projeto/scenes/serra.tscn) | `data/course.json` | `track/mud.tres` | 40 em `track/sectors` |
| [Vale](projeto/scenes/vale.tscn) | `data/course_1.json` | `track/vale.tres` | 36 em `track/stage1` |
| [Dunas](projeto/scenes/dunas.tscn) | `data/course_2.json` | `track/dunas.tres` | 44 em `track/stage2` |
| [Arena](projeto/scenes/arena.tscn) | `data/course_3.json` | `track/arena.tres` | 28 em `track/stage3` |

### Código e recursos

| Caminho em `projeto` | Função |
|---|---|
| `core` | Estados da prova, simulação a 120 Hz, entradas, perfil, câmera e cerimônia |
| `rivals` | Linha e frenagem dos cinco rivais, pilotos articulados, classificação e pódio |
| `track`, `forest` e `arena` | Malhas, texturas, aderência, vegetação, sinalização, litoral e estádio |
| `bike` e `assets` | Moto, luvas, rodas, suspensão, instrumento digital e modelos GLB |
| `weather` | Céus, iluminação, névoa, chuva, poeira e viseira |
| `ui` e `studio` | Menus, instrumentos, mapa, comparação e exportação de arquivos |
| `audio` | Trilha, efeitos, ambientes, motores dos adversários e mixagem |
| `tests` | Piloto de teste e verificações |

O projeto usa Jolt. A dinâmica da moto em GDScript calcula contato e suspensão de cada roda sobre o perfil métrico da pista. O curso visual da balança traseira é limitado no modelo Tripo porque a corrente e o quadro compartilham parte da malha. A simulação usa todo o curso. Os raios irregulares da moto Tripo foram mantidos para a comparação.

Os adversários seguem o traçado com variação individual de ritmo, desvio lateral e saltos balísticos. A posição do jogador não ajusta a velocidade dos rivais. Quando o jogador cruza a linha, a simulação completa o percurso dos pilotos ainda em prova para calcular a classificação. O jogo é local, para um jogador.

Os conversores opcionais `tools/importar_*.mjs` e `tools/forest/prepare.mjs` transferem recursos da edição web vizinha. Os arquivos convertidos estão incluídos. As ferramentas de geração e teste são dispensáveis para editar ou executar o jogo.

## Testes

No PowerShell, a partir da pasta que contém `projeto` e `tools`, ajuste o caminho do Godot caso necessário.

```powershell
$Godot = "$HOME/AppData/Local/Programs/Godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe"
& $Godot --headless --path projeto --import
foreach ($Nome in 'testar_copa','testar_perfil','testar_entrega','testar_previa','testar_eleven') {
    $Teste = (Resolve-Path "tools/$Nome.gd").Path
    & $Godot --headless --path projeto --max-fps 60 --quit-after 1200 --script $Teste -- --qa
    if ($LASTEXITCODE -ne 0) { throw "Falha em $Nome" }
}
python -X utf8 tools/qa_copa/auditar.py --rodada 03 --sem-imagens
```

A opção `--qa` isola os perfis de teste. O [relatório da Copa](relatorios/copa/TESTES.md) descreve as provas e as validações da interface. A [verificação da versão 2.1](relatorios/eleven/ENTREGA.md) documenta o executável, o áudio e os vídeos. O piloto de teste usa os controles da simulação e não define tempos ou posições de chegada. Os guias de [gravação e montagem](tools/video_copa/README.md) e [edição dos sons](tools/ambientes/README.md) explicam como reproduzir esses recursos localmente.

## Som e créditos

A trilha **Serra da Neblina**, criada com ElevenLabs Music v2.5 via Higgsfield, toca no menu, na Oficina e nas quatro etapas. Os 27 efeitos usam exclusivamente recortes de 37 sons da biblioteca do titular gerados por ElevenLabs Sound Effects v3. A montagem do motor combina as três faixas de rotação com o escapamento e a corrente. Os cinco adversários têm posicionamento sonoro em 3D. Há vento e pássaros no Vale, arrebentação nas Dunas e torcida na Arena.

Em **Ajustes**, os volumes iniciais são 65% de música e 100% de efeitos. Reduza a música a zero para ouvir a moto e o ambiente. Os arquivos já estão prontos para jogar. O [manifesto de áudio](projeto/data/sound-assets.json) registra origens e hashes individuais.

A versão 2.1 não gastou créditos. O histórico do projeto soma 755 créditos do Tripo nos sete modelos e 46,84 do Higgsfield, sendo 17,44 da música e 29,40 dos efeitos substituídos. As condições de uso estão nos [créditos e licenças](projeto/licenses/creditos.txt).
