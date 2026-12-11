# utf8-b5 — questions (ajout seul)

## Q-B5-1 (2026-12-11) — forme des préconditions de longueur (API publique style/terminal/reflow)
Contexte : lot B5 d'Aclida. Le résultat de Style.Render/Hyperlink, Terminal.Concat/Indent et Reflow.Wrap/Fill peut
dépasser Natural'Last (2 147 483 647 octets) ; aucune Pre aujourd'hui. Décidé (B5 = A) : Pre en octets par opération,
LLR alignées, propagation jusqu'à preuve. Options :
- A (recommandée, consensus Astra) : Pre exacte par opération + Post de longueur ; constantes publiques
  (Max_Render_Overhead = 58, réserve lien 14/3/0 via fonction) ; Byte_Length (Terminal_Buffer) public O(1) ;
  Indent_Count/Nonblank_Count ; prédicats publics Wrap_Fits/Fill_Fits (+ Wrap_Bytes/Fill_Bytes exacts) ; périmètre
  étendu à Repeat_Plain, Append_Newline, Reflow.Indent. Style_Seam : Pre sur To_Text(Text)'Length.
- B : Pre par opération en formule fermée conservatrice (Wrap/Fill : borne pire cas sur Options, refuse des entrées
  légitimes ; ex. Preserve_Ansi facture ~4100 octets par ligne) ; Post en borne sup ; pas de prédicat Wrap_Fits.
- C : plafond uniforme public (ex. Max_Text_Bytes = 2**24 sur chaque entrée et sur indents/N) ; toutes les formules
  tiennent par construction ; limite arbitraire, rejette > 16 Mio.
Sans réponse : lot bloqué avant LLR/.ads (exploration finie).
A: A (humain, 2026-12-11, via parent ; consensus Astra 88594abe). Pre exacte par opération + Post de longueur ;
   symboles publics : Max_Render_Overhead, réserve de lien, Byte_Length O(1), Indent_Count/Nonblank_Count,
   Wrap_Fits/Fill_Fits (+ Wrap_Bytes/Fill_Bytes, cités dans la question) ; extension Repeat_Plain, Append_Newline,
   Reflow.Indent ; apports Astra inclus (Fill double LF, borne Style_Seam après conversion). Tout autre symbole
   public = nouvelle question.

## Q-B5-2 (2026-12-11) — défauts AoRTE du corps de Reflow.Wrap/Fill
Corps SPARK Off : tampons temporaires Init_Raw (1 .. 4n+4), n*(Tab_Width+1)+2, copies d'indent
(aclida-reflow.adb:543, 550, 600, 908, 1057) → Constraint_Error déjà sur texte 1 octet + indent 9 espaces ;
Tokens_Out plafonné à 65 536, Push ignore le surplus en silence (adb:251-281). Options : (1) corriger dans B5
(recommandé pour les tampons : même nature « capacité ») ; (2) reporter à U5 (registre de défauts) ;
Max_Tokens : reporter à U5 dans les deux cas (perte de contenu, autre nature).
Revue aveugle Terra 668d916b (2026-12-11, problème sans options) — CONSENSUS sur l'atteignabilité et la classe :
- tampons : CONFIRMÉ. Entrée minimale `Wrap ("x", Make_Wrap_Options (Initial_Indent => 9 espaces))` →
  Constraint_Error adb:600 (Init_Raw = String (1 .. 8)) ; Subsequent_Indent 9 espaces → adb:602 ; Fill idem.
  Débordement arithmétique : `Wrap ("x", Make_Wrap_Options (Tab_Width => Positive'Last - 2))` → adb:543.
  Classe : capacité/dimensionnement (relève de B5).
- Max_Tokens : CONFIRMÉ. 65 537 tabulations, Tab_Width => 1 → 65 536 octets rendus, 1 perdu sans erreur
  (adb:275, :691). Classe : perte silencieuse à plafond fixe (autre classe que la capacité).
- Test d'exécution : NON exécuté (agent sonde fermé avant le build, appels d'outils refusés) ; constat par lecture
  seule, deux lecteurs indépendants (Haiku explo A, Terra).
A:
