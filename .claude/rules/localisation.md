# Localisation
- English is the source language; Turkish (tr), Spanish (es) and European Portuguese (pt, owner 2026-12-19) ship in the MVP.
- All strings go in `game/locale/translations.csv` (columns `keys,en,tr,es,pt`). A key missing in any language fails `test_localisation.gd`.
- Species carry the scientific name plus local common names per language.
- Source strings, code and comments stay English even when the chat is Turkish.
