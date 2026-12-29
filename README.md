# Rastro MX

**[Jogar no navegador](https://sonecarox.github.io/rastro-mx/)** · **[Baixar a Copa para Windows](https://github.com/sonecarox/rastro-mx/releases/download/v2.1.0/Rastro-MX-2.1-Windows.zip)** · [Comparar as motos em 3D](https://sonecarox.github.io/rastro-mx/?mode=compare) · [Vídeos e downloads](https://github.com/sonecarox/rastro-mx/releases/tag/v2.1.0)

[![Rastro MX. A moto 27 na largada da Serra da Neblina. Clique para pilotar no navegador.](web/public/serra.jpg)](https://sonecarox.github.io/rastro-mx/)

Pilote a **27** em primeira pessoa. Na descida da Serra, freie antes de entrar na lama, mantenha a moto em pé nas poças e procure os 12 arcos até a chegada.

| Edição | O que dá para jogar | Como começar |
| --- | --- | --- |
| [Navegador](https://sonecarox.github.io/rastro-mx/) | Contrarrelógio de 2 km na Serra da Neblina e oficina 3D | Em um computador com WebGL 2, clique em **Largar** ou pressione **Enter**. |
| [Windows x64](https://github.com/sonecarox/rastro-mx/releases/download/v2.1.0/Rastro-MX-2.1-Windows.zip) | Copa com cinco rivais, corrida rápida, contrarrelógio nas quatro pistas e oficina 3D | Extraia o ZIP, abra **Rastro MX.exe** e escolha **Campeonato → Iniciar Copa**. Requer Vulkan. |

As duas edições são para um jogador e dispensam cadastro. Os recordes ficam no dispositivo. A edição de Windows roda offline e foi compilada localmente, sem assinatura digital.

## Copa Rastro

A primeira largada é na chuva. Depois vêm a terra vermelha do **Vale do Barro**, a praia das **Dunas do Farol** e a final à noite na **Arena da Pedreira**. São 7,4 km e 61 rampas. Cada vitória vale 25 pontos. O jogo salva a classificação ao fim de cada corrida.

![Serra da Neblina, Vale do Barro, Dunas do Farol e Arena da Pedreira na edição para Windows](circuitos.jpg)

## Pilotagem

| Comando | Tecla |
| --- | --- |
| Acelerar e frear | W e S ou ↑ e ↓ |
| Virar | A e D ou ← e → |
| Derrapar com o freio traseiro | Espaço |
| Voltar ao último posto | R |
| Reiniciar a prova | T |
| Pausar ou retomar | P ou Esc |
| Silenciar ou reativar o som | M |
| Alternar o freio assistido na edição de Windows | F |

Também dá para usar controle. Veja os comandos no [manual da Copa](godot/LEIA-ME.md#controles) e no [guia do navegador](web/LEIA-ME.txt).

## Rodar a partir do código

```sh
git clone --single-branch https://github.com/sonecarox/rastro-mx.git
cd rastro-mx
```

**Godot 4.7.2** · Importe [godot/projeto/project.godot](godot/projeto/project.godot), aguarde a importação de modelos e texturas e pressione **F5**. O [guia do projeto](godot/LEIA-ME.md#editar-no-godot) explica como editar os circuitos e exportar o jogo.

**Web** · Com Node.js 22.12 ou mais recente, execute os comandos abaixo e abra o endereço local indicado pelo servidor.

```sh
cd web
npm ci
npm run build
npm start
```

A [documentação web](web/README.md) descreve a comparação 3D e os testes. O [pacote web pronto](https://github.com/sonecarox/rastro-mx/releases/download/v2.1.0/Rastro-MX-Web-Jogar.zip) já inclui a compilação e o servidor local.

## Créditos

O Rastro MX usa Godot na Copa e Three.js com Rapier no navegador. A moto de corrida e seis modelos de cenário e equipamento foram criados com Tripo. A trilha **Serra da Neblina** e os efeitos de motor, pista e ambiente são da ElevenLabs.

O jogo está disponível para jogar e baixar gratuitamente. Os componentes mantêm seus próprios termos de uso. Consulte os créditos da [Copa](godot/projeto/licenses/creditos.txt) e da [edição web](web/public/licenses/creditos.txt) antes de reutilizar os recursos.
