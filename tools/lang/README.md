# Languages

* `extract.py`, `units.py` collect every Russian text of the game and cut it into units (single lines, list items).
* `en.json` is the English text, written by hand: unit -> English. Everything else is translated from it.
  New texts: `python3 units.py --new` prints the units without English; write lines «Russian=English» into a file
  and run `python3 units.py --add file`.
* `core.txt`: the most visible words in all languages, by hand. `hints.txt`: what the machine reads instead of a short
  ambiguous text.
* `translate.py all` makes `game/lang/<lang>.json` (texts in the order of `keys.json`) with the Firefox Translations models (MPL 2.0, run offline).
  Only units that are new or whose English changed are translated again. `MT_HOME` points to the engine and the models.
* `fixes.json`: corrections by hand, language -> unit -> text. They always win.
