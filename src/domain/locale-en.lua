-- English strings (I18N-01). The reference locale: every key here must exist
-- in src/domain/locale-pt-BR.lua with the same %{placeholders}
-- (tests/domain/locales_spec.lua). Keys are "area.name"; a plural entry is
-- { one = ..., other = ... } chosen by %{count}.
return {
  -- UI kit (src/adapters/ui/lotj-ui-kit.lua)
  ["kit.close"] = "Close",

  -- lotj-lang (src/application/language.lua)
  ["lang.show"] = "language: %{choice} → %{lang} (lotj-lang auto | en | pt)",
  ["lang.auto"] = "language: auto → %{lang}",
  ["lang.set"] = "language: %{lang}",
  ["lang.unsaved"] = "language: %{lang} · not saved: it lasts until MudForge closes",
  ["lang.unknown"] = "unknown language: %{word} (lotj-lang auto | en | pt)",
  ["lang.help"] = "Interface language: lotj-lang auto | en | pt",
}
