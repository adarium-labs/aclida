# Notes — proof-archive-retention

Mini-lot outillage. Worktree `/home/heziode/.paseo/worktrees/2sulhz1d/proof-archive-retention`, branche
`chore/proof-archive-retention`, base main = origin/main = 9c53ef20. Parent : orchestrateur Aclida
(27a76fac-e9f8-40f6-9e39-e73bfba5e71e), messages `notifyOnFinish: false`.

## Contexte
- `tools/prove_cold.sh` (étape `prove`) archive par `mv` `.proof-cache` + `libs/*/obj/gnatprove` (~2,5 Go) dans
  `$REMOTE_GATE_STATE/proof-archive/<UTC>/` ; rétention KEEP=2 (`REMOTE_GATE_PROOF_ARCHIVES_KEEP`) envoie les
  anciennes à `trash`, jamais vidée → VPS saturé 2026-12-17 et 2026-12-19.
- Décision humaine 2026-12-19 (A-Ret-1) : la rétention supprime vraiment au-delà des N plus récentes ; garde-fous.
- Backlog inclus : `tools/remote_gate.sh` ~l. 690 `$((end - start))` plante sur un `.meta` vide.

## Position de l'orchestrateur (écrite AVANT l'avis Astra)
1. KEEP : validation actuelle conservée (entier > 0, sans zéro initial, avant tout effet) ; ajout d'un plafond
   raisonnable inutile.
2. Cible de suppression, toutes conditions vraies sinon aucune suppression du run (préflight tout-ou-rien,
   message, RC de l'étape inchangé) :
   - `ARCHIVES` = `$STATE/proof-archive` physique (pas un lien), `STATE` hors worktree (déjà),
     `STATE` ≠ `/`/`$HOME` ;
   - candidat = enfant direct, répertoire non-lien, nom au motif `^[0-9]{8}T[0-9]{6}Z(-[0-9]+)?$`, ≠ archive du run ;
   - chemin physique du candidat == `$ARCHIVES/<nom>` ;
   - marqueur d'appartenance : `moves.txt` fichier régulier présent (sinon candidat ignoré + avertissement).
3. Suppression : `rm -rf --one-file-system -- <chemin absolu>` ; avant, renommage atomique en
   `.pruning-<nom>` pour qu'une archive à moitié supprimée ne compte jamais comme valide ; reprise des
   `.pruning-<motif>` laissés par un run tué (au prochain run). Message par archive (taille libérée via `du -sk`
   avant).
4. Ordre inchangé : préflight, mv, rétention, preuve. L'archive du run compte dans KEEP.
5. `trash` n'est plus utilisé ; rien d'autre n'est supprimé ; les archives déjà en corbeille restent (parent).
6. remote_gate : un `.meta` vide/incomplet (start/end non entiers) → l'étape est enregistrée en échec (RC non
   numérique → traité comme échec, durée `-`), sans planter ; test faux hôte. Même garde aux autres
   `$((…))` sur des champs lus de l'hôte.
7. Tests : `tools/tests/test_prove_cold.sh` étendu (suppression réelle, KEEP invalide, lien, nom hors motif,
   sans moves.txt, ARCHIVES lien, .pruning repris, autres slugs intacts) ; `test_remote_gate.sh` (.meta vide).
8. Doc : en-tête prove_cold.sh, AGENTS.md § Remote hosts (ligne Retention), runner.md si mention de `trash`.

## Avis
- Astra 8061ec1a (high, aveugle) : préflight tout-ou-rien ; slug vérifié (état == base/slug, passés par le
  pilote) ; motif de nom strict (suffixe -2..-100) ; marqueur de fin + manifeste moves.txt exact ; contrôle des
  montages (bind compris) ; intention dev/inode + renommage atomique + `rm -rf --one-file-system
  --preserve-root=all`, reprise par intention seulement (jamais par motif) ; RC inchangés ; KEEP comparé sans
  débordement ; ordre gardé ; concurrence : verrous existants suffisent sur un hôte, pas entre hôtes à stockage
  partagé ; liste de tests. Fichiers de test réels : `tools/test_prove_cold.sh`, `tools/test_remote_gate.sh`.

## Décisions (consensus orchestrateur + Astra ; Astra plus strict, ralliement)
- O-Ret-1 : suppression réelle, préflight tout-ou-rien : un candidat douteux → aucune purge du run, message,
  preuve lancée, RC de l'étape = RC de prove.sh (retention jamais fatale). Refus de destination avant mv = 2.
- O-Ret-2 : appartenance : les pilotes exportent `REMOTE_GATE_SLUG` (interne) ; prove_cold exige slug non vide
  à un composant et basename physique de STATE == slug, sinon refus 2 avant mv ; aucun lien entre STATE et
  proof-archive ; STATE et proof-archive non inscriptibles par groupe/autres (sinon pas de purge).
- O-Ret-3 : candidat = enfant direct, répertoire physique non-lien, nom
  `^[0-9]{8}T[0-9]{6}Z(-([2-9]|[1-9][0-9]|100))?$`,
  ≠ archive courante ; marqueur de fin `complete` écrit après le dernier mv ; manifeste `moves.txt` régulier
  dont les destinations sont exactement les autres entrées de l'archive. Archive antérieure sans marqueur
  (format actuel) : acceptée si le manifeste est exact (sinon doute → aucune purge).
- O-Ret-4 : montages : aucun point de montage sous proof-archive (Linux /proc/self/mountinfo, macOS `mount`) ;
  table illisible → pas de purge.
- O-Ret-5 : suppression : intention `proof-archive/.pruning/<nom>.intent` (nom, dev, inode, destination
  `.pruning-<nom>`) écrite atomiquement, renommage atomique, revérification dev/inode, puis GNU
  `rm -rf --one-file-system --preserve-root=all --` (BSD/macOS : `rm -rfx --`) ; reprise au prochain prove des
  seules intentions dont dev/inode correspondent ; jamais de balayage par motif ; intention discordante →
  aucune purge.
- O-Ret-6 : KEEP : syntaxe actuelle ; comparaison sans arithmétique sur grand nombre (longueur puis lexical).
- O-Ret-7 : ordre préflight → mv journalisés → marqueur → reprise/rétention → cache vide → preuve ; mv
  incomplet → aucune purge.
- O-Ret-8 : pas de verrou inter-hôtes (hôtes sans stockage partagé ; le verrou lourd et la réservation de slug
  excluent deux prove du même slug sur un hôte).
- `trash` n'est plus utilisé par la rétention.

## Agents
- Astra avis garde-fous : 8061ec1a-3f8b-4390-a456-d9cbc0decbf9 (lecture seule).
- T2 codeur Haiku (remote_gate .meta vide) : 04953fc9-536d-4d9f-84d2-6e9e1a4e421b → 8bcadeb5 (272 checks).
  Constat : un .meta vide donnait `0s` faux ; le plantage vient d'un champ non numérique ou d'un .rc vide qui
  décalait les champs. rc non entier → `lost` (échec) ; start/end non entiers → durée `-`, rc gardé.
  Refus T2 : 0. Les 13 lignes > 120 de remote_gate.sh existent déjà sur main (hors périmètre).
- T1 codeur Haiku : 5940c227 → 97059f3d + 468411f6 (prove_cold 169, remote 272, local 220 checks). Échec
  d'écriture du marqueur `complete` → sortie 1 (preuve non lancée, comme mv).
  Branches BSD non exécutées. Refus T1 : 0.
- Terra r1 52e14819 : SHIPS (P2 corrigé 67f55709, P3 backlog). Runner 00ab6422 : VPS run a25f678c ok,
  démo DÉMONTRÉE. Lot prêt à merger (report.md).
