# Teste do LOTJ Companion no MudForge — passo a passo

Este roteiro é para quem nunca viu o plugin. Siga os passos na ordem. Cada
passo diz **o que fazer**, **o que deve acontecer** e **o que mandar** (um print
ou um texto). Se algo não acontecer como descrito, mande o print mesmo assim e
escreva uma linha dizendo o que viu.

Tempo: uns 30 minutos. Você precisa do MudForge (desktop) e de um personagem
no Legends of the Jedi (dá para criar um na hora, digitando `NEW`).

---

## Parte A — Instalar

**A1. Baixar o plugin**
1. Abra a página da [última release](https://github.com/maxjonata/LotJ-MudForge-Plugin/releases/latest).
2. Em *Assets*, clique em `LOTJ-Companion-X.Y.Z.zip` para baixar. **Não descompacte.**

**A2. Importar no MudForge**
1. No MudForge, abra o mundo do Legends of the Jedi (ainda não precisa entrar no jogo).
2. Abra o **Plugin Manager** (ícone de cubo na barra de baixo).
3. Clique em **Import** e escolha o ZIP que você baixou.
4. Se já existia um "LOTJ Companion" instalado, aceite substituir.
5. Confira se ele aparece ligado e com a versão do ZIP.

✅ Sem você abrir nada, devem aparecer na tela: a **barra LOTJ** (uma régua
cinza com 8 teclas coloridas), o **painel ROOM** e as janelas do próprio MudForge.
❌ Não devem abrir sozinhos: o Guia do Novato, o Datapad e o Holocron.

📸 **Mande:** um print da tela inteira e um print do Plugin Manager mostrando a versão.

**A3. Avisos no terminal**
Olhe o terminal. Se aparecer algum quadro **PLUGIN WARNING** do "LOTJ Companion",
📸 **mande** o quadro inteiro (o botão *copy details* copia o texto).

---

## Parte B — Visual

**B1. Tema de console**
1. Digite `lotj-theme` e aperte Enter.

✅ O terminal fica verde-fósforo, com fonte retrô.
✅ As janelas do MudForge (o terminal, o Chat e as outras que o plugin achar) ganham moldura de console: faixa de título cinza, borda grossa escura e fundo escuro esverdeado.
✅ O terminal mostra três linhas `LOTJ tema · ...`. A segunda lista em quais janelas a moldura foi aplicada.

📸 **Mande:** um print da tela inteira e o texto das três linhas.

**B2. Janelas que ficaram sem moldura**
1. Se alguma janela do MudForge (por exemplo **Party**, **Status** ou **Map**) ficou sem moldura,
   passe o mouse sobre ela até aparecer o nome técnico (algo como `HTML Widget ...`),
   ou abra o ⚙️ dela e procure o identificador.
2. Digite `lotj-theme widget <identificador>`, trocando `<identificador>` pelo nome que você achou.

✅ Essa janela ganha a moldura.
📸 **Mande:** quais nomes você achou e se a moldura apareceu.

**B3. Desfazer e refazer**
1. Digite `lotj-theme off`: tudo volta ao visual padrão do MudForge.
2. Digite `lotj-theme` de novo: o console volta.

📸 **Mande:** só se algo não voltar.

**B4. Teclas**
1. Passe o mouse devagar sobre as teclas da **barra LOTJ**.

✅ O rótulo troca do alfabeto Aurebesh para o português (NAV, MAPA, SALA...) em
**negrito**, e a tecla **não muda de tamanho** nem empurra as vizinhas.
📸 **Mande:** um print com o mouse sobre uma tecla.

**B5. Arrastar janelas**
1. Arraste a **barra LOTJ** e o **painel ROOM** pela faixa de título de cima.

✅ A janela acompanha o mouse sem atraso.
📸 **Mande:** só se travar ou atrasar, dizendo qual janela.

---

## Parte C — Barra LOTJ (abrir cada interface)

Clique em cada tecla, na ordem. Depois de olhar, feche a janela (com a tecla vermelha
OFF ou com o X) antes de passar para a próxima.

| Tecla | O que deve abrir |
|---|---|
| **NAV** (laranja) | Navegação: radar, sistema e galáxia |
| **MAPA** (azul) | Holomapa azul (o mapa do MudForge abre com `lotj-map native`) |
| **SALA** (verde) | Painel ROOM (se estava fechado, ele volta) |
| **COMMS** (azul) | Comms Hub, com as abas de canais |
| **POSTO** (laranja) | Console por posto, com as teclas de comandos |
| **PAD** (verde) | Datapad |
| **HOLO** (azul) | Holocron, com os tópicos de ajuda |
| **GUIA** (branca) | Guia do Novato |
| **TERM** (verde) | Troca o terminal LOTJ pelo terminal do MudForge (aperte de novo para voltar) |

📸 **Mande:** um print de cada janela aberta (9 prints) e diga se alguma não abriu.

---

## Parte D — Entrar no jogo e testar a sala

**D1. Entrar**
1. Conecte e entre com seu personagem (ou digite `NEW` para criar um).

✅ A **barra de status** do LOTJ mostra HP e MV com números.

**D2. Painel ROOM**
1. Digite `look`.

✅ O painel ROOM mostra:
- o nome da sala, o planeta e o número (#...);
- a **descrição**;
- os botões de **saída**, com o destino (ex.: `E · Enter The Game World`);
- em **HERE**, as coisas e as pessoas da sala.

✅ A descrição **some do terminal** e fica só no painel.

2. Digite `lotj-debug room`.

📸 **Mande:** um print do painel ROOM e um print do terminal com o `look` e as 4 linhas
`LOTJ debug · ...` (copie o texto, se puder).

**D2b. Terminal LOTJ**
1. Olhe a janela **TERMINAL** (abre sozinha; o terminal do MudForge fica escondido).
2. Digite `look` na linha de comando dela e aperte Enter. Depois aperte ↑.
3. Ande para outra sala (ex.: `north`).

✅ As linhas do jogo aparecem **com as cores** do jogo.
✅ O `look` aparece em cinza-verde (eco) e o ↑ traz o `look` de volta.
✅ Ao andar, a descrição da nova sala **some do TERMINAL** (pode piscar um instante) e fica só no painel ROOM. O nome da sala continua no terminal.
✅ Clicar num botão de saída do painel ROOM devolve o cursor para a linha de comando do TERMINAL.
✅ Digite `lotj-set` no TERMINAL: a lista de ajustes aparece no terminal do MudForge (escondido) — aperte **TERM** para ver, e **TERM** de novo para voltar.

📸 **Mande:** um print do TERMINAL depois de andar duas salas, e diga se apareceu algum código estranho (`[0m`, `←[`) no texto.

**D3. Andar pelo painel**
1. Clique num botão de saída do painel ROOM.

✅ Seu personagem anda naquela direção e o painel troca para a nova sala.

**D4. Menu das coisas da sala**
1. Clique com o botão direito numa linha de **HERE**.

✅ Abre um menu com look, glance, consider, follow, get e kill. Escolher um item
escreve o comando na linha de digitação, sem enviar.

📸 **Mande:** um print do menu aberto.

**D5. Mapa**
1. Ande umas 5 salas.
2. Clique na tecla **MAPA**.

✅ As salas aparecem ligadas, na posição certa. Clicar numa sala visitada leva você até ela.
📸 **Mande:** um print do mapa.

**D6. Holomapa e mapa inicial**
1. Num mundo novo (mapa vazio), carregue o plugin.

✅ O terminal mostra um aviso do MudForge de importação e `LOTJ map · starter map: N rooms added`.

2. Digite `lotj-map native` e escolha a área **Ring of Kafrene**.

✅ As salas do mapa inicial aparecem **no mesmo desenho do Mudlet** (não empilhadas nem reorganizadas).

3. Vá até o Ring of Kafrene (porto de chegada dos novatos) e clique na tecla **MAPA**.

✅ Abre o holomapa azul, com as salas do andar atual ligadas por linhas e a sua sala pulsando.
✅ Ande 3 salas: um rastro pontilhado, mais apagado nas mais antigas, segue você.
✅ Passe o mouse numa sala: aparece o nome e o número.
✅ As teclas de andar (+1, 0, -1) trocam o andar mostrado.
✅ Passe o mouse no botão **LEGEND**: a legenda dos símbolos aparece; tire o mouse e ela some.
✅ Clique numa sala: o personagem anda até ela, **com o holomapa aberto e o mapa do MudForge fechado**.
✅ Arraste o holomapa pela faixa de cima (HOLOMAP) e solte perto da borda de outra janela: ele **não encaixa** no layout. A borda redimensiona a janela.

📸 **Mande:** um print do holomapa e diga se o clique andou (ou a mensagem que apareceu).

---

## Parte E — Guia do Novato

1. Clique na tecla **GUIA**.
2. Avance com **PRÓXIMO →** até o fim, clicando também nos botões verdes de cada passo.
3. No último passo, clique em **CONCLUIR E FECHAR**.

✅ A janela fecha e **não** abre sozinha quando você conectar de novo.
✅ Clicar em **GUIA** de novo reabre onde você parou; `lotj-tutorial restart` recomeça do início.

📸 **Mande:** um print do último passo, antes de concluir.

---

## Parte F — Comunicação

1. Mande uma mensagem num canal (ex.: `ooc oi`) e use `say oi`.
2. Clique na tecla **COMMS**.

✅ As mensagens aparecem nas abas certas (OOC, Local...).
✅ Uma aba que recebe mensagem enquanto você está em outra mostra um número e pisca.
✅ Alt+1..0 troca de aba.

📸 **Mande:** um print do Comms Hub.

---

## Parte G — Se você tiver nave (opcional)

1. Embarque, sente no assento do piloto e lance (`launch`).

✅ A barra de status ganha a linha da nave: SH/HL/EN com números, `Sp:` e a luz
**PILOT** em ciano. A Navegação abre o radar sozinha depois do lançamento.

2. Levante do assento do piloto.

✅ A luz PILOT apaga.

3. Pouse e saia da nave.

✅ A linha da nave some.

📸 **Mande:** um print em voo e diga se a luz PILOT apagou quando você levantou.

---

## Parte H — Combate (opcional)

1. Ataque um alvo fraco.

✅ Aparece a barra do oponente, com nome e porcentagem.
✅ Os danos aparecem como números e flashes sobre o terminal.
✅ Quando a luta acaba, a barra do oponente some.

2. Digite `combatstats print`.

📸 **Mande:** um print durante a luta e o texto do `combatstats print`.

---

## Parte I — Testes automáticos (opcional, só para quem desenvolve)

1. Baixe o ZIP do **LotJ Plugin DEV** que o desenvolvedor mandou.
2. **Desligue** o LOTJ Companion no Plugin Manager e importe o DEV.
3. O terminal mostra `LOTJDEV SUMMARY passed=N failed=M`.
4. Desligue o DEV e religue o LOTJ Companion.

📸 **Mande:** a linha `LOTJDEV SUMMARY` e qualquer linha `FAIL`.

---

## Ao terminar

Mande também:
- a versão do MudForge, que aparece no topo (ex.: `v2.0.6762`);
- o seu sistema (Mac ou Windows);
- o tamanho da janela (tela cheia ou não).
