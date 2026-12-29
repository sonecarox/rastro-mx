# Cenários e sinalização do Rastro MX no Godot

Para jogar, editar e exportar a versão Godot, basta a pasta `projeto`. Os modelos, materiais, posições e malhas já estão nela. Os comandos abaixo são para verificar o cenário ou atualizar seus recursos a partir da raiz de `godot`. Use o executável do Godot 4.7.2 no lugar de `godot` se ele não estiver no PATH.

## Verificar a Serra da Neblina

Depois da primeira importação do projeto, execute no PowerShell

```powershell
$relatorio = Join-Path (Get-Location) 'relatorios/forest.json'
godot --headless --path projeto --script ../tools/forest/check.gd -- --output="$relatorio"
```

## Etapas do campeonato

O índice 0 mantém a Serra da Neblina. As outras etapas são o Vale do Barro (1), as Dunas do Farol (2) e a Arena da Pedreira (3). Cada percurso tem 12 arcos e um recurso de sinalização composto de setores de 40 m. Os arquivos `course_1.res`, `course_2.res` e `course_3.res` ficam em `projeto/forest`.

Os recursos `landscape_1.res` e `landscape_2.res` contêm os demais elementos do Vale e da praia. Os arquivos podem ser abertos no inspetor do Godot. A arena usa `projeto/arena/arena.gd`. Todos os cenários seguem o mesmo relógio da corrida, incluindo a pausa.

- Em `scatter_cup.gd`, altere as posições das construções, árvores e afloramentos. As coordenadas de `_point(s,d)` representam distância percorrida e afastamento lateral em metros. O sentido positivo de d aponta à direita do piloto. O gerador busca a altura nos triângulos de `res://track/stage1` e `res://track/stage2`.
- Em `crafts.gd` e `buildings.gd`, ajuste a geometria dos celeiros, silos, cata-ventos, casas, fardos, farol e veleiros. O relevo de fundo vem dos perfis de `ridges.gd`. Os coqueiros e árvores do cerrado são modelos locais de `canopy.gd`, com versões simplificadas para as vistas distantes.
- `landscape.gd` monta os lotes em `MultiMeshInstance3D`. Cada família registra a malha, o material, a distância de visualização e a opção Combo, Blocos ou ambas. Os modelos de samambaia, pedra e tronco recebem a malha e as texturas do catálogo GLB de `forest.gd`. A montagem evita copiar texturas incorporadas em arquivos gerados com um renderizador sem GPU.
- Em `ocean.gd`, o perfil da espuma segue a curva de altitude zero da praia. O arquivo `ocean.gdshader` combina quatro ondas com um mapa de pequenas ondulações. Ao mudar as ondas em mar aberto, ajuste também a função `_tide` de `landscape.gd`, que anima os veleiros.

### Atualizar depois de mudar um circuito

Regere os setores do terreno a partir dos dados do circuito, depois a sinalização e os lotes de objetos. O último comando permite escolher só o Vale ou só a praia com `-- 1` ou `-- 2`.

```powershell
godot --headless --path projeto --script res://track/bake_course.gd -- 1 2 3
godot --headless --path projeto --script res://forest/bake_markers.gd
godot --headless --path projeto --script res://forest/bake_landscape.gd
```

### Verificar as três pistas adicionais

```powershell
$relatorio = Join-Path (Get-Location) 'relatorios/forest_cup.json'
godot --headless --path projeto --script ../tools/forest/check_cup.gd -- --output="$relatorio"
```

O relatório é opcional. O teste verifica o assentamento dos modelos GLB, as bases dos piquetes, a altura das fitas, o quadriculado, as bandeiras e os vãos dos arcos. Percorre as etapas em passos de 2 m nas seis combinações de qualidade e modo de exibição. No Vale e nas Dunas, verifica o espaço do piloto até 8 m acima dos vértices da pista contra os objetos fixos do cenário. Para as árvores próximas à pista, sonda os vértices das copas em repouso nas duas versões de detalhe. O parâmetro `--fast` omite os testes de cenário e dos modelos menores e preserva a auditoria dos arcos e do balizamento.

O parâmetro `--output` é opcional. O comando lê os dados da pista, as malhas do terreno, os cinco modelos de cenário e a distribuição de vegetação. Também alterna os dois modos do jogo nas três qualidades ao longo de uma volta em passos de 2 m.

- A distância vertical usa as faces do terreno que aparecem no jogo. O teste de assentamento verifica o ponto inferior do objeto e os dois pés de cada arco.
- A margem lateral considera os vértices de 19 cm a 2,25 m do chão, ou até 6,5 m nas zonas de salto. A verificação das copas usa a posição estática anterior à animação pelo vento.
- Os vãos são medidos com 29 colunas entre as bordas da pista. Há 21 raios por coluna, separados por 15 cm ao longo da pista. O limite é de 6,5 m na largada e no marco de 655 m, após os saltos, e de 4,5 m nos demais postos.
- As fitas são verificadas em sete pontos da borda inferior de cada segmento. O teste também confere bandeiras e assentamento da faixa quadriculada.

Os valores são amostras geométricas. O controle de colisões durante a corrida é responsabilidade do simulador.

## Editar a vegetação

O arquivo `projeto/forest/forest.gd` monta os lotes de cada setor em `MultiMeshInstance3D`. O vetor de distâncias de cada grupo define os limites em metros para qualidade baixa, média e alta. `needles.gd` cria ramos complementares nas extremidades do pinheiro. Os cinco modelos GLB preservam as malhas e materiais importados.

O recurso `grove.res` reúne 13 modelos de geometria procedural e 50 setores de 40 m. O campo `sectors` é uma lista de dicionários. Cada chave de espécie contém um `PackedFloat32Array` para a GPU. Cada instância ocupa três linhas de quatro números de uma transformação 3D. Nas plantas nativas há quatro números adicionais de cor. As matrizes dos GLBs já incluem escala, rotação e assentamento no solo. `contacts.res` guarda o sombreamento das raízes e pedras em uma textura R8 de 8192 × 192, indexada pela distância e pelo deslocamento lateral.

Nas travessas dos arcos, o nó `Decal` aplica as setas e a bandeira quadriculada sobre a lona. A camada visual 19 restringe a projeção aos portais. O renderizador Forward+ realiza essa projeção e conserva a textura original do GLB.

## Recriar a sinalização em GDScript

Edite `projeto/forest/trail.gd` para mudar os piquetes, as proteções, os arcos, as placas ou a largada. O arquivo `course.webp` reúne as artes. Para gerar novamente o recurso `course.res` sem precisar de outros programas, execute

```powershell
godot --headless --path projeto --script res://forest/rebuild.gd
```

Se mudar a pista, atualize também as malhas do terreno e a distribuição da floresta para o novo traçado. Repita a verificação depois das mudanças.

## Refazer a transferência da versão web

Esta etapa só é útil se a distribuição original das plantas ou a geometria procedural tiver mudado no projeto web. Ela usa o diretório irmão `../Rastro-MX` com as dependências locais, Node.js e os modelos originais. O conversor lê a distribuição determinística daquela pista, ajusta as copas próximas aos saltos, converte a ordem dos índices e as coordenadas UV e grava dados intermediários em `.work/floresta`. O segundo comando grava os recursos Godot `contacts.res` e `grove.res`. Os arquivos de origem e os modelos GLB permanecem intactos.

```powershell
node --import ../web/node_modules/tsx/dist/loader.mjs tools/forest/prepare.mjs
godot --headless --path projeto --script ../tools/forest/bake.gd
```
