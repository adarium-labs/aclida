# ki-051-k3 — questions (ajout seul)

## Q-K3-1 (2027-01-01, relayée au parent)
Store de bindings (Abstract_Binding, Invoke Off) différé en K4 ? Recommandé (a) différer (O-2). Sans réponse : (a).

## Q-K3-2 (2027-01-01, relayée au parent)
Destroy sur racine legacy : (a) total, libère le possédé, détache les objets appelant (O-5). Sans réponse : (a).

Réponse parent (2027-01-01) : Q-K3-1 et Q-K3-2 relèvent du consensus (pas humain) → (a) pour les deux, tracé O-2 et O-5 ; signalées à l humain, réversibles avant merge.

## Q-S5-1 (2027-01-01, relayée au parent pour l humain)
DIC sur type tagué non supporté par GNATprove 16.1 (6 findings root_command.ads:140). (A) non tagué recommandé (consensus orchestrateur + Astra 069f41ab) ; (B) tagué sans DIC + amender ADR ; (C) baseline. Sous-questions divergentes : A1 aliased (orch.) vs surcharge Has_Shortcut_Command_Capacity (Astra) ; A2 invariant différé K4 (orch.) vs Count (Arena) = 0 privé dès K3 (Astra). Sans réponse : bloqué avant closing 2.

Réponse humaine (2027-01-01, via parent) : A-K3-3 (A, non tagué), A-K3-4 (amendement ADR-0044 § 1.1 bis, texte exact à soumettre), A-K3-5 (A1-b, surcharge objet Has_Shortcut_Command_Capacity ; Self → Root), A-K3-6 (A2-a, invariant retiré, consigne K4). Pièces : q-s5-1-vision-opus.md, q-s5-1-vision-astra.md.
