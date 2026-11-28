VERDICT: SOUND

findings JSON []

Synthèse 1/10 — R4-001 est corrigé : `K2.Roots.Prepare_Run` est le cœur On, `Global => null`, sans appel utilisateur (`spikes/ki-051-ownership-2/src/k2-roots.ads:164-174`), et `Run_Status` ne fait que totaliser l’action et l’issue.
Synthèse 2/10 — Le seul appel utilisateur est derrière B-CB-1 : la spécification de `Invoke_Handler` déclare `Global => (In_Out => K2.User_Code.World)` (`k2-roots.ads:176-186`), son corps Off appelle le binding et convertit `when E : others` en `Handler_Raised` (`k2-roots.adb:111-125`).
Synthèse 3/10 — B-CB-2 est bien minimal et séparé : `K2.Run_Driver.Run` est Off, prépare l’action, appelle B-CB-1 seulement pour `Call_Handler`, puis rend l’issue au cœur (`k2-run_driver.adb:1-20`); les appelants On propagent `World` (`k2-scenario.ads:20-24`, `k2-report.ads:16-20`).
Synthèse 4/10 — Cette forme satisfait l’E-pull d’ADR-0042 §4 : le cœur ne porte ni l’effet ni l’incertitude de terminaison du callback, alors que les frontières déclarées sont explicites; il n’y a plus d’appel On → corps Off non déclaré observé.
Synthèse 5/10 — Les archives de preuve r5 sont cohérentes avec les sources : zéro `error`/`medium` dans les journaux level 2 standard, wide_wide_string et vss, et le README consigne 368 checks, zéro non prouvé; la relance locale n’a pas été exécutable car son lanceur a ignoré le répertoire du crate.
Synthèse 6/10 — Les acquis T1–T4 restent étayés : classe fermée toujours insuffisante (quatre checks de terminaison dans `t1-closed-hierarchy.txt`), identité sans réutilisation et table croissante dans le scénario, et sondes négatives conservées (`gnatprove-negative-standard.txt`).
Synthèse 7/10 — K1a demeure restauré et correctement limité au probe : le diff archivé retrouve exactement trois obligations nouvelles de `Commands_Equal`, sans déplacement de baseline; le plan prévoit explicitement de les fermer (`SYNTHESIS.md:471-489`).
Synthèse 8/10 — Q1, Q2/Q2-bis et Q4–Q6 restent de vrais arbitrages, avec options exhaustives et recommandations proportionnées; Q3(a) décrit désormais exactement la forme r5, y compris le comportement sous et sans assertions (`SYNTHESIS.md:663-685`).
Synthèse 9/10 — L’option Q3(b) est correctement présentée comme une modification explicite d’ADR-0042, non comme une exception implicite; Q3(c) et (d) couvrent les deux alternatives techniques écartées.
Synthèse 10/10 — K4 est plausible sur les frontières existantes : `Execution.Execute_Command` est déjà le driver Off B-CB-2 (`libs/cli/src/aclida-cli-execution.adb:404-413`), l’appel handler est déjà effectué sous ce driver (`aclida-cli-middleware_chain-callbacks.adb:256-284`), et K4 prévoit bien l’amendement B-CB-1, les tests d’issue/captures/environnement et la conservation de B-CB-2 (`SYNTHESIS.md:403-413`).
