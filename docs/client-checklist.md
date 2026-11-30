# Roteiro de teste no cliente (Mac) — LOTJ Companion 1.0.x

Um roteiro só para conferir tudo no MudForge. Os testes offline já passaram;
aqui o que importa é o cliente e o jogo de verdade. Em cada seção, mande um
print (ou mais) e anote o que estiver errado. As correções saem em um lote só.

## 0. Instalação e DEV

1. Baixe o ZIP da release mais nova (`LOTJ-Companion-1.0.1.zip`) da release (ou gere com `python3 scripts/release.py build dist`).
2. **Plugin Manager → importar ZIP** por cima da versão antiga. As configurações (`lotj-set`) e os marcadores (`gmap list`) precisam continuar lá.
3. Opcional: instale o plugin DEV (`python3 scripts/dev/install_dev_plugin.py`), rode `lotjdev` e mande a linha `LOTJDEV SUMMARY`.
4. Print: Plugin Manager com a versão e a tela inicial. Nada deve abrir sozinho além da barra de status, Comms, painel da sala e a **barra LOTJ** (NAV, MAPA, SALA, COMMS, POSTO, PAD, HOLO, GUIA).
5. Rode `lotj-theme`: o cliente inteiro deve ficar no estilo console (casco cinza, telas verde-fósforo, terminal verde) e não só mudar de cor. Print.
6. Passe o mouse nas teclas: o tamanho não muda e a tradução aparece em negrito.

## 1. Barra de status (HUD-01, SHIP-01)

- Vida, movimento e o tick do wimpy; Force só aparece para quem tem.
- Em combate: a barra do oponente aparece com o nome sem códigos de cor e some quando a luta acaba.
- Na nave: SH/HL/EN com valor/máximo, `Sp: v/máx` e a luz PILOT ciano no assento do piloto.
- Sair do assento: confira se a PILOT apaga. Se ficar acesa, o jogo não manda `piloting=false`.
- Sair da nave esconde a linha da nave; reconectar esconde até chegar o próximo pacote.

## 2. Voo e espaço (NAV-03..07, NAV-10, GAL-01..03)

- `launch`: o radar roda sozinho, a aba vai para System, as teclas de voo acompanham o estado da nave.
- Radar e Proximity pelo painel; "You fail to work the controls properly." aparece no painel.
- HYPER pronto vira botão; chaff acende e apaga.
- Mapa galáctico: sistemas com as cores de governo; clique direito → Calculate route / showplanet.
- `gmap add "Teste" 10 20`, `gmap list`, "Delete marker" no menu do marcador; recarregar o plugin mantém os marcadores.
- Pousar e sair da nave: a aba volta para Map.

## 3. Sala e mapa (ROOM-01..05, FND-05)

- Janela "LOTJ Room": nome, planeta e saídas como botões. A descrição some do terminal só com o painel aberto; `lotj-set room_panel_gag off` devolve.
- Confira onde a descrição termina no texto real (linha vazia, `Exits:` com autoexit, objetos e mobs).
- Com `CONFIG +AUTOEXIT`: as entidades aparecem em HERE; clique direito abre o menu e a escolha preenche o comando.
- Chips SHIP/ABOARD/FOLLOW/TAXI/DARK e o tremor vermelho num movimento inválido; nenhuma linha nova no terminal.
- Mapa: ande algumas salas num planeta e numa nave. Salas ligadas nas posições certas, portas, símbolos Hotel/Bank. Clique numa sala anda até ela uma vez só (senão: `lotj-set map_click_walk off`).
- Numpad move e Ctrl+numpad faz scan.

## 4. Combate (HUD-02..04)

- Feed de eventos: flash de dano, números e toasts sobre o terminal; confira posição e transparência.
- Estatísticas de combate contam acertos, erros e esquivas com linhas reais.
- Painel do oponente abre e fecha com `Char.Enemy`; os botões enviam os comandos certos.

## 5. Comms (COMMS-02, COMMS-03, ONB-04)

- Canais no Comms Hub, badge e pulso; Alt+1..0 troca de aba.
- `tune` e `encrypt` um comlink; a aba Comlinks lista. Reconectar recarrega; trocar de personagem troca a lista. Teste `comlinks note`, `delete` e `reset`.
- Linhas de datanet, changes, mail e note viram links; o clique envia o comando e o botão direito mostra os vários endereços.

## 6. Datapad, Holocron, tutorial e ferramentas (DATA-01, ONB-01, ONB-03, UTIL-07..09, UI-02..04)

- Datapad abre e navega; Holocron por categoria abre o help oficial no navegador.
- Tutorial: pular, sair no meio e retomar do mesmo passo.
- Consoles por posto com as leituras ao vivo; paleta de comandos.
- `gradient "texto" #ff0000 #0000ff`; as linhas vazias somem do terminal.
- `lotj-set session_log on`, jogue um pouco, `lotj-log` e abra o arquivo do dia.

## 7. Layout (UI-01, QA-04)

- Janela grande e janela estreita: nada cortado, foco volta para o prompt depois de cada clique.
- Configurações salvas continuam depois de fechar e abrir o MudForge.
