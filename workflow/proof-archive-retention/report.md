# Rapport — proof-archive-retention

Statut : **prêt à merger** (ff sur main 9c53ef20 ; ni merge ni push faits). Branche `chore/proof-archive-retention`.

## Ce que fait le lot
- `tools/prove_cold.sh` (étape `prove`) : la rétention SUPPRIME réellement les archives de preuve au-delà des
  `REMOTE_GATE_PROOF_ARCHIVES_KEEP` (défaut 2) plus récentes, au lieu de `trash` (A-Ret-1, humain 2026-12-19).
  Garde-fous O-Ret-1..8 (notes.md) : préflight tout-ou-rien (un doute → aucune suppression, WARNING, preuve
  lancée, RC = RC de prove.sh) ; slug vérifié (`REMOTE_GATE_SLUG` exporté par les deux pilotes, basename physique
  de l'état == slug, sinon refus 2 avant mv) ; candidats = enfants directs non-liens au nom d'archive, ≠ archive
  courante, manifeste `moves.txt` exact (+ marqueur `complete`) ; aucun point de montage sous `proof-archive/` ;
  état/proof-archive non inscriptibles par groupe/autres ; intention dev/inode + renommage atomique puis
  `rm -rf --one-file-system --preserve-root=all` (BSD : `rm -rfx`), reprise par intention seulement ; KEEP
  comparé sans débordement. `proof-archive/.pruning/` (700) reste en place, vide hors suppression en cours.
- `tools/remote_gate.sh` : un `.meta`/`.rc` d'étape incomplet ne plante plus le pilote : rc non entier →
  `lost` (échec, sortie 1) ; start/end non entiers → durée `-`.
- Interface des gates inchangée (étapes, .rc, options) ; seule nouveauté : variable interne `REMOTE_GATE_SLUG`.
  Nouveau cas de sortie 1 de prove_cold : écriture du marqueur `complete` impossible (preuve non lancée, comme mv).

## Commits
8bcadeb5 fix(tools) .meta incomplet · c08c564e docs(workflow) · 97059f3d feat(tools) suppression réelle ·
468411f6 docs(agents) · 5a49e794 docs(workflow) · 67f55709 docs(tools) aide remote_gate · + commit de ce rapport.

## Preuves
- Codeurs (Haiku) : test_prove_cold 169, test_remote_gate 272, test_local_gate 220 checks RC 0 ; shellcheck 0 ;
  aucune ligne ajoutée > 120.
- Revue Terra r1 (aveugle) : **SHIPS** ; P2 aide remote_gate « trash » → corrigé 67f55709 ; P3 débordement
  d'entier bash sur start/end ≥ 2^63 → backlog (irréaliste).
- Ligne rapide VPS, run a25f678c7f43498baa9a118b677470c0, HEAD 67f55709 : pre-review BASE=main 0 (574 s),
  dco 0, ci-local-fast 0 (4555 s), `state=ok gate_rc=0`.
- Démo réelle VPS, faux slug `~/remote-gate/demo-proof-retention`, prove.sh factice, archives 300 Mio : run 3 →
  `deleted old proof archive 20261219T154420Z (307216 KiB freed)`, RC 0, 2 archives restantes (runs 2 et 3) ;
  autres slugs inchangés (comparaison des listings, mtime identiques). df : la démo avait son faux worktree sur
  /tmp (tmpfs), le mv a donc copié 300 Mio sur / et la suppression en a libéré 300 (solde net 0 sur /, +300 Mio
  /tmp) ; en gate réelle worktree et état sont sur le même fs (mv sans coût), la suppression libère net.

## À décider par le parent / l'humain
- Résidu démo sur le VPS (non supprimé, règle hôtes partagés) : `~/remote-gate/demo-proof-retention` 601 Mio,
  `/tmp/demo-proof-retention-root` 32 Kio.
- Corbeille VPS : les archives envoyées à `trash` avant ce lot y restent (le parent peut la vider, accord
  2026-12-19 si disque > 85 %).
- Backlog : P3 Terra (champs numériques géants dans .meta) ; branches BSD/macOS de la purge non exécutées
  (Linux seul).
