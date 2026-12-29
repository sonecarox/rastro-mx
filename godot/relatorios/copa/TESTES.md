# Rastro MX · Testes da Copa

**As nove suítes passaram nas 1.560 verificações.** O piloto de teste concluiu 17 provas e 204 setores, com 32,4 km percorridos em voltas válidas. Doze provas tinham cinco adversários. Os resultados incluem duas Copas completas e 48 capturas em 1920 × 1080. O [resumo da auditoria](01/audit.json) reúne os totais e as assinaturas dos nove relatórios.

Os testes foram executados em 29 de dezembro de 2026, em UTC, com Godot 4.7.2 no Windows e simulação física a 120 Hz. Os ensaios gráficos usaram Vulkan, Forward+ e uma NVIDIA GeForce RTX 4090 em área de trabalho oculta. Os recursos vieram do projeto local. Os testes não consumiram créditos do Tripo.

A rodada 02 repetiu as nove suítes depois da organização das quatro cenas de piso e da separação dos arquivos de progresso. O [segundo resumo](02/audit.json) também registra 1.560 verificações aprovadas, 17 provas e 48 capturas. Os arquivos de telemetria das corridas foram idênticos entre as duas rodadas. Os totais desta página são de uma única execução.

A [rodada 03](03/audit.json), na versão 2.1 com áudio ElevenLabs, repetiu as nove suítes. Passaram as 1.560 verificações em 17 provas, com 48 capturas. O [relatório de áudio](../eleven/ENTREGA.md) documenta a validação dos sons e dos vídeos.

## Provas completas

O piloto automático enviou comandos de aceleração, freio e direção à cena principal. A simulação determinou os tempos, a trajetória, os saltos e as ultrapassagens. Na Copa Profissional, o teste aguardou cerca de 0,67 s após cada largada para observar o pelotão. As voltas completas do piloto automático não acionam o freio assistido do jogador.

| Etapa | Distância | Rampas | Amador · #27 | Profissional · #27 | Posição profissional |
|---|---:|---:|---:|---:|---:|
| [Serra da Neblina](01/visual/etapa-1.json) | 2.000 m | 14 | 01:49.591 | 01:50.258 | 5º |
| [Vale do Barro](01/visual/etapa-2.json) | 1.800 m | 14 | 01:34.705 | 01:35.372 | 4º |
| [Dunas do Farol](01/visual/etapa-3.json) | 2.200 m | 14 | 01:34.326 | 01:34.992 | 6º |
| [Arena da Pedreira](01/visual/etapa-4.json) | 1.400 m | 19 | 01:29.034 | 01:29.701 | 5º |
| **Copa** | **7.400 m** | **61** | **06:27.657** | **06:30.323** | **6º** |

Os totais usam o tempo integral das quatro etapas antes do arredondamento. As 12 parciais positivas somaram o tempo de cada prova com tolerância de 0,1 ms no Godot. O piloto completou as quatro etapas da categoria Amador em primeiro. O maior pico registrado nessa Copa foi de 104,95 km/h nas Dunas.

**Classificação conferida na categoria Profissional**

| Pos. | Piloto | Serra | Vale | Dunas | Arena | Vitórias | Tempo | Pontos |
|---:|---|---:|---:|---:|---:|---:|---:|---:|
| 1 | #12 Bia Lopes | 25 | 16 | 13 | 20 | 1 | 06:16.813 | 74 |
| 2 | #7 Theo Cruz | 20 | 11 | 25 | 16 | 1 | 06:15.674 | 72 |
| 3 | #84 Davi Nunes | 16 | 25 | 16 | 13 | 1 | 06:16.398 | 70 |
| 4 | #39 Luna Reis | 13 | 20 | 11 | 25 | 1 | 06:17.158 | 69 |
| 5 | #61 Caio Lima | 10 | 10 | 20 | 10 | 0 | 06:29.373 | 50 |
| 6 | #27 Piloto de teste | 11 | 13 | 10 | 11 | 0 | 06:30.323 | 45 |

Cada prova distribuiu 95 pontos nas parcelas de 25, 20, 16, 13, 11 e 10. A classificação usa pontos, vitórias, menor tempo acumulado e, em igualdade completa, identificador interno. Na categoria Amador, Davi Nunes e Luna Reis empataram com 57 pontos e nenhuma vitória. Davi ficou em quarto com 08:07.597, à frente de Luna com 08:09.342.

Na final profissional, Luna venceu a Arena e Bia venceu a Copa. A cerimônia mostrou Bia, Theo e Davi, com a campeã erguendo o troféu. O botão **Última corrida** mostrou a vitória de Luna e o quinto lugar do #27. Ao reabrir a Copa encerrada, **Ver pódio** recebeu o foco. A premiação, a classificação e o resultado da Arena puderam ser consultados novamente sem criar uma quinta etapa nem alterar os recordes.

## Cobertura da rodada 01

Algumas verificações se repetem entre os roteiros. Cada linha aponta para as verificações e os dados originais daquela execução.

| Roteiro | Aprovadas | Cobertura |
|---|---:|---|
| [Traçados](01/routes/report.json) | 52 | Quatro circuitos, largadas, postos, projeção lateral, altitude, largura, pisos e emendas |
| [Regras](01/rules/report.json) | 29 | Empates simulados, dados inválidos, migração da edição anterior e preferências |
| [Copa Amador](01/cup/report.json) | 287 | Quatro etapas, controles, pausa, reinício, perfil salvo e retorno ao pódio pelo teclado |
| [Modos](01/modes/report.json) | 231 | Copa parcial, corrida rápida, contrarrelógio nas quatro pistas e reinício com recordes preservados |
| [Volta solo](01/solo/report.json) | 120 | Direção, dois freios, queda, recuperação, áudio e volta válida na Serra |
| [Interface](01/ui/report.json) | 223 | Mouse, teclado e botões de controle na cena sem renderização |
| [Menus](01/menus/report.json) | 269 | 21 imagens de menus, Oficina, assistência, pista, pausa e classificação |
| [Transições](01/transitions/report.json) | 86 | Seis imagens do carregamento, da contagem e do retorno dos comandos na Serra e nas Dunas |
| [Copa Profissional](01/visual/report.json) | 263 | 21 imagens, quatro corridas, resultados, cerimônia e retorno ao pódio pelo mouse |

- **Traçado.** A soma dos segmentos horizontais foi de 1.999,978 m, 1.799,983 m, 2.199,990 m e 1.399,971 m. A diferença para a distância anunciada ficou abaixo de 3 cm por pista. Foram verificadas 2.472 projeções no centro e nas laterais. A comparação de direção em 96 amostras por circuito, com ajuste do ponto inicial, distinguiu os seis pares de pistas. A Serra tem 18 poças.
- **Adversários.** O teste conferiu cinco pilotos em movimento, com número, nome e cores estáveis. Houve 19.723 comparações de posição sem divergências nos trechos com os cinco ativos, longe da linha de chegada e sem empate próximo. No ensaio Profissional, as menores distâncias entre centros em coordenadas de pista foram de 1,22 m entre o #27 e outro piloto e de 1,03 m entre rivais. A amostragem não exclui todos os contatos visuais. Quando o jogador cruza a linha, a simulação local completa o trecho dos rivais restantes antes de exibir os resultados.
- **Salvamento.** Uma nova instância da cena recuperou a primeira etapa e depois as quatro etapas concluídas. O modo manual é o padrão. A assistência persistiu ligada na primeira leitura e desligada na segunda. Dois tempos mais lentos no contrarrelógio preservaram os melhores tempos. Os ensaios com gravação usaram exclusivamente `user://teste_copa.cfg` e restauraram o estado anterior desse arquivo de teste. O perfil pessoal ficou isolado por `--qa`.
- **Interação.** O botão de assistência, F e LB alteraram o modo nos ajustes e na pista. As transições começaram com um clique, cobriram toda a tela e desapareceram gradualmente. A contagem ficou parada em 3 durante o bloqueio. Depois, pausa, retomada e aceleração com W funcionaram. A Oficina manteve câmera e iluminação sincronizadas, alternou a malha e forneceu os sete arquivos com as assinaturas esperadas.
- **Queda e retorno.** O ensaio solo provocou uma colisão lateral aos 180,35 m e registrou 1,30 s de recuperação. A moto voltou ao posto de 166 m com velocidade zero. Após reiniciar, o piloto usou as cinco marchas e cruzou terra, lama, cascalho e água em uma volta válida.
- **Escopo.** Os eventos foram injetados no Godot sem movimentar o cursor físico. O driver Dummy permitiu conferir trilha, camadas e disparos de áudio. A rodada não inclui avaliação com um controle físico ou escuta nos alto-falantes. O passo de simulação foi fixo. Os tempos da tabela são de corrida e não medem a taxa de quadros da máquina.

## Inspeção visual

Foram examinadas as 48 capturas. A tela de largada identificou os comandos e mostrou a opção de freio selecionada. Na Arena, o fundo escuro sob a parcial do setor 6 permitiu distinguir o tempo mesmo em frente ao telão. A revisão do campeonato concluído exibiu o mesmo pódio e os mesmos pontos. Os PNGs integrais ficam na cópia local. O pacote de código pode ser conferido apenas pelos JSONs.

| Exemplo local | Cena |
|---|---|
| `01/menus/menu.png` e `01/menus/copa.png` | Menu inicial e seleção do campeonato |
| `01/menus/07-comparador.png` | Referência e duas motos na Oficina |
| `01/menus/assistido.png` e `01/menus/largada-assistida.png` | Opção habilitada e controles nas Dunas |
| `01/visual/01-pista.png` | Pelotão sobre a poça na Serra |
| `01/visual/02-pelotao.png` | Terra vermelha, poeira e competidores no Vale |
| `01/visual/03-pista.png` | Salto nas Dunas ao entardecer |
| `01/visual/04-pista.png` | Setor 6 da Arena iluminada |
| `01/visual/04-resultado.png` e `01/visual/podio-reaberto.png` | Premiação e revisão pelo menu |

## Como conferir e reproduzir

Na pasta que contém `projeto`, `tools` e `relatorios`, o [auditor em Python](../../tools/qa_copa/auditar.py) recalcula distâncias, parciais, recordes, posições e classificação. Ele também valida as assinaturas SHA-256 dos arquivos de telemetria. No pacote sem imagens, o comando abaixo compara os resultados com o resumo da execução completa e informa que zero PNGs foram verificados.

```powershell
python -X utf8 tools/qa_copa/auditar.py --rodada 01 --sem-imagens
python -X utf8 tools/qa_copa/auditar.py --rodada 02 --sem-imagens
```

Com os PNGs locais, omita `--sem-imagens` para conferir a assinatura, a resolução e os blocos internos de cada arquivo.

O [executor para PowerShell](../../tools/qa_copa/Executar.ps1) usa Python 3, o Godot 4.7.2 de console e o projeto previamente importado. A primeira linha repete as seis suítes sem renderização. A segunda repete todas as nove e requer o utilitário local `$HOME/.codex/sem_janela.py` para executar a parte gráfica em área oculta no Windows. Cada execução cria uma nova rodada.

```powershell
& ./tools/qa_copa/Executar.ps1
& ./tools/qa_copa/Executar.ps1 -ComImagem
```

O [roteiro de integração](../../projeto/tests/qa_cup.gd), a [leitura de telemetria](../../projeto/tests/qa_cup_ride.gd), a [conferência dos pontos](../../projeto/tests/qa_cup_rules.gd) e os [ensaios de traçado](../../projeto/tests/qa_routes.gd) ficam separados do código de produção.