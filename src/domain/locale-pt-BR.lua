-- Strings em português do Brasil (I18N-01). Mesmas chaves e %{placeholders}
-- de src/domain/locale-en.lua (tests/domain/locales_spec.lua). Termos do
-- cânone Star Wars como o fandom brasileiro usa (docs/glossary-pt-BR.md).
return {
  -- UI kit (src/adapters/ui/lotj-ui-kit.lua)
  ["kit.close"] = "Fechar",

  -- lotj-lang (src/application/language.lua)
  ["lang.show"] = "idioma: %{choice} → %{lang} (lotj-lang auto | en | pt)",
  ["lang.auto"] = "idioma: auto → %{lang}",
  ["lang.set"] = "idioma: %{lang}",
  ["lang.unsaved"] = "idioma: %{lang} · não salvo: vale até o MudForge fechar",
  ["lang.unknown"] = "idioma desconhecido: %{word} (lotj-lang auto | en | pt)",
  ["lang.help"] = "Idioma da interface: lotj-lang auto | en | pt",
}
