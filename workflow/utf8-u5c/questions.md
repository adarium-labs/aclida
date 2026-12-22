# utf8-u5c — questions (ajout seul)

## Q-U5c-1 (2026-12-22) — emplacement du générateur de la table des catégories des noms courts
Le nom court devient un code point Lu Ll Lt Lm Lo Nd (UCD 18.0.0) testé par une table d'intervalles générée ;
tools/ interdit au lot ; tools/ucd (générateur Ada des tables de casse de libs/common) existe.
Options : (A) étendre tools/ucd ; (B) script sous libs/cli/scripts lisant tools/ucd/data ; (C) table manuelle.
Recommandation orchestrateur : (A) ; avis Astra eb73e16f : (B).

A-U5c-1 (humain via parent, 2026-12-23) : (A). Dérogation LIMITÉE à tools/ucd/src et tools/ucd/regenerate.sh (aucun
.gpr, aucun alire.toml ; s'il en faut un → nouvelle question). Une seule version UCD ; régénération vérifiable : le
packet du codeur rejoue regenerate.sh et vérifie que les tables de casse de libs/common restent identiques.
