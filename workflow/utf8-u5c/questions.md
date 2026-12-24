# utf8-u5c — questions (ajout seul)

## Q-U5c-1 (2026-12-22) — emplacement du générateur de la table des catégories des noms courts
Le nom court devient un code point Lu Ll Lt Lm Lo Nd (UCD 18.0.0) testé par une table d'intervalles générée ;
tools/ interdit au lot ; tools/ucd (générateur Ada des tables de casse de libs/common) existe.
Options : (A) étendre tools/ucd ; (B) script sous libs/cli/scripts lisant tools/ucd/data ; (C) table manuelle.
Recommandation orchestrateur : (A) ; avis Astra eb73e16f : (B).

A-U5c-1 (humain via parent, 2026-12-23) : (A). Dérogation LIMITÉE à tools/ucd/src et tools/ucd/regenerate.sh (aucun
.gpr, aucun alire.toml ; s'il en faut un → nouvelle question). Une seule version UCD ; régénération vérifiable : le
packet du codeur rejoue regenerate.sh et vérifie que les tables de casse de libs/common restent identiques.

## Q-U5c-4 (2026-12-23) — traçabilité du test de Get_Error_Name (divergence orchestrateur / Terra r1)
Options : (A) nouvelle LLR llr_1_cmd (Terra, recommandée) ; (B) clause sous llr_8_parse.27 (position initiale).
Sans réponse : (A) appliquée dans l'amend S2a, réversible. Envoyée au parent le 2026-12-23.
A-Q-U5c-4 (parent, 2026-12-23) : pas de question humaine (ralliement = consensus) ; (A) appliquée, O-U5c-7.

## Q-U5c-5 (2026-12-23) — texte transmis à l'observateur d'échec du traducteur (coupe à 200 octets)
Fait (Terra f59af2bd) : Contain (i18n-call_sites.adb:31-45) transmet à l'observateur `Whole (1 .. 200)` (octets,
sans marqueur) ; en UTF-8, la coupe peut tomber dans un caractère (`a`×199 + `é` → `a`×199 + C3). L'observateur est
installé par Root_Command (diagnostic `callback-error`), pas par l'application. Divergence : orchestrateur
(précédent A-U5b-2 applicable) / Terra (décision humaine : A-U5b-2 visait Bounded_Failure_Text).
Options : (A) plus long préfixe UTF-8 complet, sans marqueur (recommandée) ; (B) Failure_Cut + « [truncated] » ;
(C) U+FFFD ; (D) borne en scalaires. Sans réponse : S3a avance sur les autres commits ; l'observateur attend.
A-U5c-5 (humain via parent, 2026-12-23) : (A) plus long préfixe UTF-8 complet dans 200 octets, sans marqueur ; coupes
ASCII inchangées ; test multi-octet ajouté (199 « a » + « é » + « z » → 199 « a »).

## Q-U5c-6 (2026-12-24) — précondition d'indice sur Translation_Request.Param / Set_Param
Avant (main i18n.ads:136-153) : champs publics Params (1 .. 8) et Param_Count (0 .. 8) ; lire Params (k) pour
Param_Count < k <= 8 permis (valeur conservée). Après b25c1b8f : collection privée, `Param (R, Index)` et `Set_Param`
avec Pre `Index <= Param_Count`. Options : (A) garder la Pre (recommandée) ; (B) Param total sur 1 .. 8, rend "" au-delà
du compte, Set_Param au-delà interdit par capacité seule. Sans réponse : S3a continue sur (A), réversible avant merge.
