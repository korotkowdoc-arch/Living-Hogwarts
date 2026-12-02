return {
  house='gryffindor', -- only used for domain model; does not change the in-game house
  notifications=true,
  diagnostics=true,
  interval_ms=2000,
  -- No experimental hooks modify game state. Spell/meal hooks only log candidates.
  observe_spell_start=false,
  observe_meals=false
}
