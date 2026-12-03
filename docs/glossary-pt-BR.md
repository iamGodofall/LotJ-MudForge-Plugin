# Glossário pt-BR (I18N-02)

Termos da interface do LOTJ Companion em português do Brasil. Vale para
`src/domain/locale-pt-BR.lua` e para tudo que o plugin escreve na tela.

## Regras de tom

- **Console de nave:** rótulos curtos, em CAIXA ALTA nas teclas e títulos,
  sem artigo quando der (`SAIR`, `MAPA`, `ALVO`). Frases de ajuda em caixa
  normal, diretas, no imperativo ("clique numa sala para ir até lá").
- **Cabe na tecla:** uma tecla pequena tem ~6 caracteres visíveis no menor
  tamanho do deck. Se a tradução não cabe, use a abreviação da tabela abaixo
  (`INVENT.`, `EQUIP.`), nunca corte no meio da palavra.
- **Comandos do jogo não se traduzem.** O LotJ só entende inglês: `look`,
  `north`, `score`. Onde o botão mostra o rótulo em português, o comando em
  inglês aparece como dica pequena (I18N-03), para o jogador aprender o real.
- **Fala dos jogadores não se traduz** (say, tell, OOC, canais).
- **Nomes próprios ficam:** LotJ, MudForge, Holonet, Comms Hub não; mas
  nomes de lugares, facções e naves do jogo ficam como o jogo escreve.

## Cânone Star Wars (como o fandom brasileiro usa)

| Inglês | pt-BR | Nota |
|---|---|---|
| Jedi, Sith | Jedi, Sith | invariáveis ("os Jedi") |
| the Force | a Força | |
| Force (barra de vitais) | FORÇA | |
| lightsaber | sabre de luz | |
| blaster | blaster | não "pistola laser" |
| holonet | HoloNet / holonet | |
| datapad | datapad | |
| holocron | holocron | |
| comlink | comlink | |
| credits | créditos | símbolo: cr |
| hyperspace | hiperespaço | |
| hyperjump / jump | salto (ao hiperespaço) | |
| hyperdrive | hiperpropulsor | |
| droid | droide | |
| starfighter | caça estelar | |
| ship | nave | |
| shields | escudos | |
| tractor beam | raio trator | |
| bacta tank | tanque de bacta | |
| turbolift | turboelevador | |
| Empire, Imperial | Império, Imperial | |
| Republic, Rebels | República, Rebeldes | |
| bounty hunter | caçador de recompensas | |
| smuggler | contrabandista | |
| Wookiee, Hutt, Twi'lek | (inalterado) | nomes de espécie |
| Aurebesh, Basic | Aurebesh, Básico | o idioma comum é "Básico" |

## Interface

| Inglês | pt-BR | Abrev. (tecla pequena) |
|---|---|---|
| CLOSE | FECHAR | ✕ |
| OFF (fechar a janela) | DESL. | |
| DOCK (guardar a janela na doca) | GUARDAR | |
| NEXT / PREVIOUS | PRÓXIMO / ANTERIOR | PRÓX. / ANT. |
| SKIP | PULAR | |
| FINISH | CONCLUIR | |
| START | COMEÇAR | |
| SEND | ENVIAR | |
| CANCEL | CANCELAR | |
| REFRESH | ATUALIZAR | ATUAL. |
| SETTINGS / SWITCHES | AJUSTES / CHAVES | |
| LEGEND | LEGENDA | |
| RECENTER | CENTRALIZAR | CENTR. |
| OFFLINE | OFFLINE | |
| CONNECTED | CONECTADO | |
| RP LOG | REGISTRO RP | REG. RP |
| room | sala | |
| exits | saídas | |
| here (quem está aqui) | AQUI | |
| look at | olhando | |
| actions | ações | |
| map | mapa | |
| radar | radar | |
| contacts | contatos | |
| target | alvo | |
| fire | disparar | |
| flee | fugir | |
| speed | velocidade | VELOC. |
| autopilot | piloto automático | AUTOPIL. |
| crew | tripulação | TRIP. |
| pilot (estação) | PILOTO | |
| navigation | navegação | NAV. |
| weapons | armas | |
| engineering | engenharia | ENG. |
| shipyard | estaleiro | |
| inventory | inventário | INVENT. |
| equipment | equipamento | EQUIP. |
| score (ficha) | ficha | |
| health / HP | vida / HP | HP fica |
| movement / MV | movimento / MV | MV fica |
| channel | canal | |
| newbie | novato | |
| tutorial / guide | tutorial / guia | |
| help | ajuda | |
| skill | perícia | |
| bank | banco | |
| locker | armário | |
| library | biblioteca | |
| workshop | oficina | |
| hotel | hotel | |
| lift landing | patamar do elevador | |
| place | local | |
| stairs up/down | escada sobe/desce | |
| deck (andar da nave/estação) | convés | |
| file / slot (datapad) | arquivo / slot | |
| inbox | entrada | |
| eject | ejetar | |
| aboard | a bordo | |
| dark (sala) | escuro | |
| follow(ing) | seguindo | |
| passive | passivo | |
| ready | pronto | |
| sent / nothing sent | enviado / nada enviado | |
| press again | aperte de novo | |
| Target (verbo, tecla da navegação) | Mirar | o substantivo continua "alvo" |
| bearing | rumo | |
| elevation | elevação | |
| proximity | proximidade | |
| radar readout / scan | leitura do radar / varredura | |
| chaff | CHAFF | nome do comando, não se traduz |
| inventory / equipment / who | inventário / equipamento / quem | abas do PERSONAGEM |
| ponder / study / build | refletir / estudar / construir | loops de bot; o comando continua em inglês |
| idle / paused | parado / pausado | |
| layout | layout | termo comum em pt-BR |
| frame (console) | moldura | |
| gradient | degradê | |
| autorepair / autoflight / autocargo | conserto / voo / carga automática | |
| station (console) | estação | |
| SHIP / ROOM / CHARACTER / TRADES / WORLD / SYSTEM | NAVE / SALA / PERSONAGEM / OFÍCIOS / MUNDO / SISTEMA | grupos de estações |
| sheet | ficha | estação de personagem |
| botting / bot flag | em bot / marca de bot | |
| pad (landing) | plataforma | |
| leg (cargo route) | etapa | |
| profit / tax | lucro / imposto | |

## Comandos em português (I18N-03)

Com o idioma pt-BR, a primeira palavra digitada vira o comando do LotJ (o resto da linha segue como foi digitado). Sem acento também vale. Fonte: `src/domain/pt-commands.lua`.

| Digite | Vai como |
|---|---|
| abrir | open |
| acordar | wake |
| ajuda | help |
| atacar | kill |
| beber | drink |
| calcular | calculate |
| comer | eat |
| comprar | buy |
| consertar | repair |
| curso | course |
| dar | give |
| decolar | launch |
| depositar | deposit |
| descansar | rest |
| descer | down |
| desembarcar | leaveship |
| destrancar | unlock |
| disparar | fire |
| dizer | say |
| dormir | sleep |
| embarcar | board |
| empunhar | wield |
| encarar | face |
| entrar | enter |
| equipamento | equipment |
| estudar | study |
| examinar | examine |
| falar | say |
| fechar | close |
| ficha | score |
| fugir | flee |
| gritar | yell |
| hiperespaco | hyperspace |
| inventario | inventory |
| largar | drop |
| leste | east |
| levantar | stand |
| listar | list |
| matar | kill |
| meditar | meditate |
| mirar | target |
| msg | tell |
| nordeste | northeast |
| noroeste | northwest |
| norte | north |
| oeste | west |
| olhar | look |
| pegar | get |
| pesquisar | research |
| pilotar | pilot |
| pousar | land |
| praticar | practice |
| procurar | search |
| quem | who |
| refletir | ponder |
| sacar | withdraw |
| sair | leave |
| salvar | save |
| seguir | follow |
| sentar | sit |
| subir | up |
| sudeste | southeast |
| sudoeste | southwest |
| sul | south |
| sussurrar | whisper |
| trancar | lock |
| velocidade | speed |
| vender | sell |
| vestir | wear |

## Tradução nos dois sentidos (I18N-04)

**Termos protegidos (I18N-05):** o tradutor nunca toca nos nomes (palavras com
maiúscula no meio da frase: jogadores, naves, planetas) nem nos termos de
`src/domain/protected-terms.lua` (Jedi, Wookiee, comlink, blaster, hyperspace,
Coruscant…). Se o tradutor perder um deles, a linha é traduzida de novo sem a proteção.

Com o idioma pt-BR, o texto livre de `say`, `sayto`, `tell`, `whisper`, `reply`,
`yell`, `ooc`, `emote` e `clantalk` (ou das palavras em português que levam a eles)
vai ao jogo em inglês. O nome do comando e o alvo de um tell não são traduzidos.
Cada envio aparece no REG. RP como `→ say Hello there`. Se a tradução falhar,
nada é enviado e o REG. RP diz por quê. Um `\` antes da linha envia como digitado.
As linhas do jogo aparecem em português no REG. RP; o original fica no hover e num
clique. A tradução roda no aparelho (Translator API do Chrome no computador).
Sem tradutor, o texto vai como escrito, com um aviso.

**Tradutor offline (Bergamot):** onde o navegador não tem tradutor próprio (app de
desktop do MudForge, Safari, painel do Claude), `lotj-set offline_translator on`
liga o Bergamot da Mozilla, que roda no aparelho em WASM. Baixa cerca de 73 MB uma
vez só (motor do jsDelivr, modelos pt↔en v2 do CDN da Mozilla), guardados no cache
do navegador. Desligado, nada é baixado. No Chrome, ele só entra se o tradutor do
Chrome responder que não existe ou travar. O REG. RP avisa "baixando", "pronto" ou
"não carregou".

| Inglês (jogo) | Português (REG. RP) |
| --- | --- |
| Huh? | Hã? (comando desconhecido) |
| Alas, you cannot go that way. | Infelizmente, você não pode ir por ali. |
| They aren't here. | Não está aqui. |
| You are too exhausted. | Você está exausto demais. |
