-- Strings em português do Brasil (I18N-01). Mesmas chaves e %{placeholders}
-- de src/domain/locale-en.lua (tests/domain/locales_spec.lua). Termos do
-- cânone Star Wars como o fandom brasileiro usa (docs/glossary-pt-BR.md).
return {
  -- UI kit (src/adapters/ui/lotj-ui-kit.lua)
  ["kit.close"] = "Fechar",
  ["kit.dock"] = "GUARDAR",
  ["kit.off"] = "DESL.",

  -- Tutorial (src/adapters/ui/lotj-tutorial.lua)
  ["tutorial.window"] = "LOTJ Tutorial",
  ["tutorial.label"] = "GUIA",
  ["tutorial.command"] = "Abre o tutorial do LOTJ (lotj-tutorial restart recomeça)",
  ["tutorial.head"] = "GUIA DO NOVATO",
  ["tutorial.step"] = "PASSO",
  ["tutorial.hint"] = "Os botões enviam o comando ao jogo; a resposta aparece na janela principal.",
  ["tutorial.prev"] = "← ANTERIOR",
  ["tutorial.skip"] = "PULAR TUTORIAL",
  ["tutorial.next"] = "PRÓXIMO →",
  ["tutorial.start"] = "COMEÇAR →",
  ["tutorial.finish"] = "CONCLUIR E FECHAR",
  ["tutorial.offline"] = "OFFLINE · nada enviado",
  -- Os passos (src/domain/tutorial.lua). Os comandos do jogo ficam em inglês:
  -- é o que o jogador digita.
  ["tutorial.welcome.title"] = "BEM-VINDO A LEGENDS OF THE JEDI",
  ["tutorial.welcome.body"] = "Um MUD é um jogo de texto: o jogo descreve o lugar e você responde digitando comandos. "
    .. "Este guia mostra o básico em poucos passos. Pule quando quiser; lotj-tutorial traz ele de volta.",
  ["tutorial.look.title"] = "OLHE EM VOLTA",
  ["tutorial.look.body"] = "Tudo acontece na linha de comando, embaixo da janela principal. "
    .. "LOOK descreve a sala; EXITS lista as saídas.",
  ["tutorial.look.1"] = "OLHAR",
  ["tutorial.look.2"] = "SAÍDAS",
  ["tutorial.move.title"] = "ANDE PELO MUNDO",
  ["tutorial.move.body"] = "Para andar, digite a direção em inglês: north, south, east, west, up, down, ou só a letra (n, s, e, w). "
    .. "Use uma saída que o LOOK ou o EXITS mostrou.",
  ["tutorial.move.1"] = "DIREÇÃO",
  ["tutorial.move.2"] = "AJUDA: ANDAR",
  ["tutorial.self.title"] = "CONHEÇA SEU PERSONAGEM",
  ["tutorial.self.body"] = "SCORE mostra sua ficha; INVENTORY o que você carrega; EQUIPMENT o que você veste. "
    .. "Vida, movimento e a Força também aparecem na barra de status.",
  ["tutorial.self.1"] = "FICHA",
  ["tutorial.self.2"] = "INVENTÁRIO",
  ["tutorial.self.3"] = "EQUIPAMENTO",
  ["tutorial.talk.title"] = "FALE COM AS PESSOAS",
  ["tutorial.talk.body"] = "SAY fala com todos na sala. Dúvidas de novato vão no canal NEWBIECHAT: "
    .. "jogadores experientes costumam responder. O Comms Hub junta os canais numa janela só.",
  ["tutorial.talk.1"] = "DIZER",
  ["tutorial.talk.2"] = "NEWBIECHAT",
  ["tutorial.help.title"] = "PEÇA AJUDA",
  ["tutorial.help.body"] = "HELP <assunto> abre a ajuda do jogo (em inglês). O Holocron organiza cada tópico por categoria "
    .. "e leva à página oficial.",
  ["tutorial.help.1"] = "AJUDA",
  ["tutorial.help.2"] = "HOLOCRON: NOVATOS",
  ["tutorial.plugin.title"] = "AS JANELAS DO PLUGIN",
  ["tutorial.plugin.body"] = "O console da estação tem uma tecla para cada comando da ajuda, com um formulário guiado. "
    .. "O Datapad guarda e envia arquivos. Use [_] para guardar uma janela e DESL. para fechá-la.",
  ["tutorial.plugin.1"] = "CONSOLE",
  ["tutorial.plugin.2"] = "DATAPAD",
  ["tutorial.plugin.3"] = "HOLOCRON",
  ["tutorial.farewell.title"] = "PRONTO PARA A GALÁXIA",
  ["tutorial.farewell.body"] = "Leia as regras antes de partir. Se se perder, pergunte no NEWBIECHAT. "
    .. "Para ver este guia de novo, digite lotj-tutorial.",
  ["tutorial.farewell.1"] = "REGRAS",

  -- lotj-lang (src/application/language.lua)
  ["lang.show"] = "idioma: %{choice} → %{lang} (lotj-lang auto | en | pt)",
  ["lang.auto"] = "idioma: auto → %{lang}",
  ["lang.set"] = "idioma: %{lang}",
  ["lang.unsaved"] = "idioma: %{lang} · não salvo: vale até o MudForge fechar",
  ["lang.unknown"] = "idioma desconhecido: %{word} (lotj-lang auto | en | pt)",
  ["lang.help"] = "Idioma da interface: lotj-lang auto | en | pt",

  -- Window dock (src/adapters/ui/lotj-window-dock.lua)
  ["dock.window"] = "LOTJ Dock",
  ["dock.head"] = "GUARDADAS",
  ["dock.aria"] = "Janelas guardadas",
  ["dock.restore"] = "Restaurar %{label}",

  -- Launcher (src/adapters/ui/lotj-launcher.lua): one key per window.
  ["launcher.window"] = "LOTJ Lançador",
  ["launcher.head"] = "LOTJ",
  ["launcher.aria"] = "Abrir uma janela do LOTJ",
  ["launcher.nav"] = "NAV",
  ["launcher.nav.title"] = "Navegação: radar, sistema e galáxia",
  ["launcher.map"] = "MAPA",
  ["launcher.map.title"] = "Holomapa (lotj-map native: o mapa do MudForge)",
  ["launcher.room"] = "SALA",
  ["launcher.room.title"] = "Painel da sala",
  ["launcher.comms"] = "COMMS",
  ["launcher.comms.title"] = "Comms Hub",
  ["launcher.console"] = "ESTAÇÃO",
  ["launcher.console.title"] = "Console da estação",
  ["launcher.datapad"] = "PAD",
  ["launcher.datapad.title"] = "Datapad",
  ["launcher.holocron"] = "HOLO",
  ["launcher.holocron.title"] = "Holocron",
  ["launcher.guide"] = "GUIA",
  ["launcher.guide.title"] = "Guia do novato",

  -- Barra de status
  ["status.shield"] = "ESC",
  ["status.hull"] = "CSC",
  ["status.energy"] = "ENE",
  ["status.pilot"] = "PILOTO",
  ["status.pilot.aria"] = "Assento do piloto",
  ["status.speed"] = "Vel: %{value}",
  ["status.hp"] = "HP",
  ["status.mv"] = "MV",
  ["status.force"] = "FORÇA",
  ["status.muted"] = "Mudo",

  -- Feed de eventos
  ["feed.hide"] = "Ocultar terminal",
  ["feed.show"] = "Mostrar terminal",
  ["feed.miss"] = "ERROU",
  ["feed.dodge"] = "ESQUIVA",
  ["feed.launch"] = "Decolagem",
  ["feed.hyperjump"] = "Salto concluído",
  ["feed.hyperReady"] = "Cálculo do hiperespaço concluído",
  ["feed.chaff"] = "Chaff lançado",
  ["feed.chaffClear"] = "Chaff dissipado",
  ["feed.leftShip"] = "Você saiu da nave",
  ["feed.connected"] = "Conectado",
  ["feed.lost"] = "Conexão perdida",

  -- Painel do oponente
  ["opponent.none"] = "Nenhum oponente",
  ["opponent.aria"] = "Vida do oponente",
  ["opponent.kick"] = "Chutar",
  ["opponent.bash"] = "Golpear",
  ["opponent.disarm"] = "Desarmar",
  ["opponent.gouge"] = "Cegar",
  ["opponent.flurry"] = "Rajada",
  ["opponent.flee"] = "Fugir",

  -- Mapa terrestre
  ["map.window"] = "LOTJ Mapa Terrestre",
}
