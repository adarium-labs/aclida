# proof-cache-key — questions (ajout seul)

## Q1 (2026-12-20) — mécanisme d'admission du cache VC — ouverte, relayée au parent
Voir message parent ; options A (scrub avant/après) et B (adaptateur memcached loopback).

A-Cache-Q1 (humain via parent, 2026-12-20) : option A — scrub du vc/ de la crate et des dépendances avant et
après chaque invocation, sous verrou ; risque résiduel (faux rouge transitoire intra-exécution) accepté et
documenté. O-Cache-1..4 acceptés.
