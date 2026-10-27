# Étude — Doc par-crate vs globale & intégration site statique (VitePress vs Nuxt UI docs)

Étude de design documentaire pour `aclida-next` — lecture seule, rien n'a été modifié.
Date : 2026-10-14. Contexte d'entrée : docs réécrites par la W5 depuis le code réel (quadrants Diátaxis vérifiés, 43 blocs Mermaid comptés dans `docs/`).

---

## 0. État des lieux constaté (base factuelle)

### Inventaire `docs/` (121 fichiers `.md`)

| Zone | Fichiers | Rôle | Exemples consultés |
|---|---|---|---|
| `docs/guide/` | 20 | Diátaxis utilisateur : 1 tutorial, 7 how-tos, 6 pages reference, 1 explanation + READMEs | `docs/guide/README.md`, `docs/guide/reference/api-command.md`, `docs/guide/tutorials/01-getting-started.md` |
| `docs/architecture/` | 8 | arc42 : contexte, contraintes, building blocks, runtime, déploiement, complétion + spec formelle | `docs/architecture/01-context.md`, `03-building-blocks.md`, `05-deployment-view.md` |
| `docs/adr/` | 40 | MADR, ADR-0001 → 0038 | `docs/adr/0005-mono-repo-structure.md`, `0025-multi-format-doc-tool-crate.md` |
| `docs/tech-specs/` | 43 | Specs par feature | `text-reflow.md`, `styled-output-v2.md`, `help-styles-defaults.md`, `terminal-layout.md` |
| Racine `docs/` | ~5 | `features.md`, `known-issues.md`, `improvement-backlog.md`, `contributing/diagnostic-messages.md`, `AGENTS.md`, `LLM_WORKFLOW.md` | — |

### Contenu par crate — chiffres clés

- **`Aclida.Terminal`** : 8 mentions dans guide + architecture (4 fichiers) ; `Aclida.Style` : 2 mentions (`docs/guide/reference/api-help.md`).
- **`Aclida.Reflow`, `Aclida.Layout`, `Aclida.Common`** : **zéro mention dans le guide Diátaxis**. `reflow`/`style`/`terminal` ne vivent que dans les tech-specs (conception interne) et l'architecture.
- Le guide post-W5 est donc **déjà de facto mono-produit : le CLI**. Les pages reference citent les packages `Aclida.CLI.*` (ex. `api-command.md` : 18 blocs de code Ada sur la surface publique du CLI) ; le crate support n'y apparaît que comme détail d'implémentation.
- 43 blocs Mermaid : 22 dans `architecture/`, ~18 dans `tech-specs/`, 3 dans les ADR, 1 dans le guide (`how-to/use-aclida-in-a-crate.md`). **Les diagrammes sont des artefacts de conception, pas des artefacts utilisateur.**
- 330 blocs de code Ada (309 fences ```` ```ada ````), fences secondaires : text/bash/sh/toml/json.
- Front-matter : **absent** partout sauf `docs/architecture/formal-specification-argument-constraints.md`.
- Tables GFM : 16 fichiers dans guide+architecture ; liens internes en relatif `.md` partout.
- Licence : la doc est couverte par `LICENSE-CC-BY-4.0` séparé du code (Apache-2.0) — la doc est traitée comme un corpus unique.

### Qui consomme la doc aujourd'hui (usage réel)

1. **Utilisateurs finaux du CLI généré** → `docs/guide/` (tutorials/how-tos/reference/explanation). C'est le produit (`STATUS.md` : « the CLI library (`cli`) » = cœur ; docgen = outil externe, ADR-0024/0025).
2. **Maintaineurs/contributeurs** → ADR, tech-specs, architecture, requirements EARS (`requirements/`, tracé EARS→tests).
3. **Embarqueurs de crates** → une seule page aujourd'hui : `docs/guide/how-to/use-aclida-in-a-crate.md`. Aucun consumer indépendant de style/reflow/layout n'existe : **pre-release, aucune version publiée, aucun utilisateur externe** (`STATUS.md`, `AGENTS.md`).

---

## 1. Doc par-crate vs doc globale

### Option A — espace Diátaxis global unique (état actuel)

**Pour :**
- **C'est déjà la réalité du contenu.** Le guide est à ~95 % mono-CLI ; les 5 crates support n'ont pas de surface doc-utilisateur distincte. Découper maintenant reviendrait à créer 5 sites quasi vides.
- **Narratif unifié justifié par l'architecture produit** : le CLI est le point d'entrée ; style/reflow/layout/terminal sont des *implementation details* exposés via le CLI (ADR-0019 terminal abstraction, ADR-0006 strings via `anystrings`). Le parcours utilisateur traverse les crates sans jamais avoir besoin de les voir séparément — `customize-help.md` parle de `Aclida.Terminal` comme mécanisme, pas comme produit.
- **Cross-référencement sain** : les ADR et tech-specs citent les crates transversalement (ADR-0010 Result types = `common`, utilisé par tous) ; un découpage casserait ces liens (`api-command.md` → « Related pages » → `api-help.md`, `api-i18n.md`).
- **ADR-0005 l'a choisi explicitement** : « Shared documentation and tooling » est une conséquence positive listée de la structure mono-repo ; le meta-package `meta/aclida` (« batteries included ») renforce la lecture "un produit".
- **Coût de maintenance minimal** pour l'équipe actuelle (1 session doc = 1 arborescence ; les gates W5 — quadrants vérifiés — portent sur un seul espace).

**Contre :**
- Un crate publié seul sur l'index Alire n'aura pas de doc dédiée trouvable (le reader d'`alr` voit le README du crate, pas `docs/guide/`).
- Le README des crates support est aujourd'hui inexistant/minimal (pas de `README.md` dans `libs/style`, `libs/reflow`, `libs/aclida_terminal` — seuls `libs/docgen/README.md` et les exemples existent).

### Option B — mini-Diátaxis par crate

**Pour :**
- Aligné avec l'ambition Alire d'ADR-0005 (« Each library is independently usable via Alire ») : chaque crate publié emmène sa doc.
- Découplage des releases : la doc de `style` peut évoluer sans gate sur le guide CLI.
- Si des tiers embarquent `aclida_terminal` seul (l'abstraction est volontairement standalone, ADR-0019), ils ont un point d'entrée propre.

**Contre (décisifs dans la situation actuelle) :**
- **Duplication massive** : getting-started, conventions `String_Type`/Result types, philosophie (ADR-0002 applicative, ADR-0003 SPARK) seraient répétés ×6 ou déréférencés.
- **Navigation éclatée** : 6 mini-sites ≈ 6 sidebar configs, 6 jeux de README d'index, recherche morcelée.
- **Coût immédiat sur une doc fraîche** : la W5 vient de vérifier la cohérence quadrants↔code sur l'espace global ; l'éclater rouvre le risque de drift pour un bénéfice théorique (pas encore d'utilisateurs externes).
- **Incohérent avec la pratique des frameworks de référence** (cf. §1.3).

### Option C — hybride (recommandée) : globale + per-crate limité au README et à la référence

Concrètement :
1. **Garder l'espace Diátaxis global unique** comme source de vérité (le CLI = produit ; tutorial/how-to/explanation ne se dupliquent jamais).
2. **Ajouter un README.md d'usage par crate support** (`libs/style`, `libs/reflow`, `libs/layout`, `aclida_terminal`, `common`) : pitch en 10 lignes, exemple copié des `examples/` existants (`libs/style/examples/*`, `libs/reflow/examples/paragraph_demo`), lien « full docs » vers le site. C'est exactement la convention Rust : `clap_builder`, `clap_lex`, `clap_complete` n'ont qu'un README (consommé par crates.io/docs.rs) — la vraie doc utilisateur vit dans le book workspace-level (`docs.rs`/`clap.rs`).
3. **Référence API par crate générée, pas écrite** : Ada a l'équivalent docs.rs natif via `gnatdoc`/`aldoc` ; et le projet possède déjà un générateur de doc — `libs/docgen` (ADR-0025 : « Adding a format is an additive renderer module »). Si un jour une référence HTML par crate est voulue, c'est un renderer docgen, pas une rédaction manuelle.

Cette option capte les bénéfices de B (publiable par crate, README autonome sur l'index Alire) sans ses coûts (pas de duplication Diátaxis, pas de navigation éclatée).

### 1.3 Ce que font les frameworks de référence (vérifié dans `existing/frameworks/`)

| Projet | Structure repo | Doc utilisateur | Doc par module ? |
|---|---|---|---|
| **clap** (workspace Cargo : `clap_builder`, `clap_lex`, `clap_complete`, `clap_derive`, …) | mono-repo multi-crates | **Un seul book/site** + docs.rs auto-généré par crate. Les sous-crates n'ont **aucune doc utilisateur propre**, juste un README | Non — séparation uniquement dans l'API reference auto-générée |
| **cobra** (Go, module unique) | mono-module | `cobra/site/` = **un seul site** (Hugo) | Sans objet (1 module) |
| **picocli** (Java, multi-modules Maven : codegen, shell-jline3, spring-boot…) | mono-repo multi-modules | `picocli/docs/` = **un seul arbre** (GitHub Pages, AsciiDoc/Jekyll, `_config.yml` à la racine) | Non — modules secondaires documentés dans des pages du site unique |

**Convention des monorepos** : Rust workspace et Go modules appliquent le même pattern — *une* doc narrative au niveau workspace, *une* référence API générée par artefact, des READMEs par package pour le registre. Aucun des trois projets de référence n'éclate sa doc narrative par crate/module. C'est un signal fort : l'option B irait à contresens de l'écosystème cible.

**Verdict Q1 : Option C (hybride)** — espace Diátaxis global conservé tel quel + README d'usage par crate support (+ référence générée si besoin plus tard). Réévaluer un mini-Diátaxis dédié uniquement si un crate acquiert des utilisateurs standalone réels (ex. `aclida_terminal` adopté hors du framework).

---

## 2. Intégration VitePress vs Nuxt UI Pro docs template

### 2.1 Compatibilité du Markdown actuel

| Besoin | VitePress | Nuxt UI docs template (Nuxt 4 + Nuxt Content v3) |
|---|---|---|
| Front-matter | Optionnel ; utilisé pour `title`/`description` (et nécessaire à un bon llms.txt) | Optionnel aussi ; front-matter utilisé pour nav/SEO (`navigation`, `description`) |
| **Mermaid** | Pas de support first-party. Plugin communautaire `vitepress-plugin-mermaid` (emersonbottero, ~40 k dl/sem., wrapper `withMermaid()`, VitePress ^1) ou `vitepress-mermaid-renderer` (actif 2026, themes light/dark, zoom) | Pas de support first-party non plus. Module communautaire `@barzhsieh/nuxt-content-mermaid` (jeune : créé 2025-11, ~16 ⭐, exige Node ≥ 22.19, Nuxt ^4.1, Nuxt Content ≥ 3.5 < 4) ou composant custom `ProseCode` |
| **Ada** | ✅ **Zéro config** : VitePress = Shiki, et Shiki bundle la grammaire `ada` (`@shikijs/langs` expose `./ada`) → les 330 blocs ```` ```ada ```` sont colorés d'office | ✅ Idem : Nuxt Content utilise Shiki → `ada` inclus |
| Tables GFM, blocs `text/bash/toml/json` | ✅ | ✅ |
| Syntaxe non standard (callouts `> [!NOTE]`, composants) | Aucune dans le corpus actuel — Markdown pur → migration triviale | Markdown pur aussi, mais l'écosystème pousse vers du MDC (`::callout`, composants Vue inline) — non bloquant mais tentation de vendor lock-in |

Les 43 diagrammes Mermaid et la coloration Ada passent **dans les deux**, au prix d'un plugin communautaire à chaque fois. Aucun des deux n'a de support Mermaid natif — point neutre.

### 2.2 llms.txt

- **Nuxt UI docs template : natif.** Le template embarque `nuxt-llms` dans son `nuxt.config.ts` (`modules: ['@nuxt/ui', '@nuxt/content', 'nuxt-og-image', 'nuxt-llms']`) → `/llms.txt` et `/llms-full.txt` générés et prérendus automatiquement, avec les contenus Nuxt Content injectés via hooks.
- **VitePress : plugin communautaire mature.** `vitepress-plugin-llms` (okineadev, MIT, ~403 ⭐, très actif) : 3 lignes de config (`vite.plugins: [llmstxt()]`), génère `llms.txt`, `llms-full.txt` **et un `.md` par page** (utile : les agents peuvent fetch la version markdown de n'importe quelle page). Effort total : ~5 min + l'ajout de `description` en front-matter pour des entrées lisibles.

Écart réel : quasi nul. Le path VitePress demande un plugin de plus mais fournit aussi les pages `.md` individuelles.

### 2.3 MCP built-in

- **Nuxt UI docs template : oui, serveur MCP embarqué** (confirmé sur `docs-template.nuxt.dev/ai/mcp`) : endpoint `https://<site>/mcp` (HTTP transport, désactivable via `nuxt.config.ts`), deux tools : `list-pages` (titres/paths/descriptions) et `get-page` (contenu markdown d'une page). Extensible via `@nuxtjs/mcp-toolkit`. Nuxt lui-même et Nuxt UI exposent le même pattern (`nuxt.com/mcp`).
- **Utilité pour ce projet : faible en l'état.** Les deux tools font ce que font déjà (a) les fichiers `.md` du repo (les agents de l'équipe lisent `docs/` directement — voir `docs/LLM_WORKFLOW.md` et `docs/AGENTS.md` qui encadrent déjà ce flux) et (b) `llms.txt` + pages `.md` générées. Le MCP apporte une valeur incrémentale seulement si des agents tiers doivent interroger le site **déployé** sans accès au repo — hypothèse non pertinente aujourd'hui (pre-release, pas de site public).
- **VitePress : pas de MCP natif** ; des plugins communautaires existent mais ne sont pas nécessaires pour les mêmes raisons.

### 2.4 Multi-espaces (si l'option par-crate était retenue)

- **VitePress** : `themeConfig.sidebar` en objet mappé par préfixe d'URL — une section par crate est une config déclarative simple ; ou `locales` pour des espaces totalement séparés. Standard, documenté, stable.
- **Nuxt UI docs template** : Nuxt Content v3 `collections` (`content.config.ts` avec schémas Zod par collection) + `ContentNavigation` — plus puissant (nav générée depuis la DB de contenu) mais plus de surface de config et un modèle mental « base de données » plutôt que « fichiers ».

Les deux savent faire ; VitePress reste plus proche du modèle « arborescence de fichiers = navigation » que le corpus actuel utilise déjà.

### 2.5 Verdict pratique : **VitePress**

Raisons, pondérées par l'usage réel de ce repo :

1. **Corpus déjà optimal pour VitePress** : Markdown pur, liens relatifs `.md`, pas de front-matter, Ada = Shiki natif, Mermaid = un plugin wrapper. Migration quasi mécanique.
2. **Chaîne outillage minimale et statique** : VitePress = build statique zéro-runtime-JS, hébergeable tel quel sur GitHub Pages/Cloudflare Pages ; cohérent avec une équipe Ada/SPARK qui ne veut pas maintenir un runtime Node applicatif (Nuxt = Node ≥ 22, Tailwind, content DB, hydratation). Le mermaid-module Nuxt exige Node ≥ 22.19 et est 6× plus jeune que le plugin VitePress.
3. **llms.txt : équivalent** via `vitepress-plugin-llms` (et bonus pages `.md` par route).
4. **MCP : facteur non décisif** (§2.3) — on n'achète pas un runtime Nuxt pour deux tools redondants avec `llms.txt` + repo.
5. **Multi-section** : la structure actuelle (guide/architecture/adr/tech-specs) se mappe 1:1 sur 4 entrées de sidebar VitePress.

**Cas où Nuxt UI docs template gagnerait** : si le projet voulait un site marketing + docs + éditions Nuxt Studio + recherche full-text serveur. Rien dans `STATUS.md`/`docs/` ne va dans ce sens.

#### Structure de config recommandée

```
docs/site/
  .vitepress/config.mts     # srcDir: '..'  (sert docs/ directement)
  theme/index.ts            # + mermaid renderer si variante renderer retenue
  public/…
```

`config.mts` :
- `withMermaid({ mermaid: { theme: 'dark' … } })` (plugin emersonbottero) **ou** `vitepress-mermaid-renderer` (plus récent, dark/light réactif) — à trancher à l'essai sur les 22 diagrammes de `architecture/` ;
- `vite: { plugins: [llmstxt()] }` ;
- sidebar à 4 sections : *Guide* (tutorials → how-to → reference → explanation, ordre du `docs/guide/README.md`), *Architecture* (arc42 01→06 + spec formelle), *ADRs* (index `docs/adr/README.md` + liste), *Tech Specs* (liste) ; + liens racine `features.md`, `known-issues.md` ;
- `markdown: { languages: ['ada', …] }` implicite (ada déjà bundled) ;
- `appearance: true` (les diagrammes Mermaid ont besoin du switch dark/light).

#### Étapes de migration

1. Scaffold `docs/site/` avec `srcDir: '..'` — zéro déplacement de fichier, les liens GitHub sur `docs/**` restent valides.
2. **Script de front-matter** : ajouter `title` (dérivé du H1) + `description` (1 phrase) aux ~121 pages — automatisable, requis pour un llms.txt de qualité.
3. Ajouter les deux plugins (mermaid, llms), vérifier le build : 43 diagrammes rendus, 330 blocs Ada colorés.
4. Vérificateur de liens internes (`vitepress` casse le build sur lien mort) — balayage des liens relatifs `../` entre tech-specs/ADR/architecture.
5. CI : job `docs: build` + déploiement Pages ; branch preview.
6. (Option C, hors site) : READMEs d'usage par crate support.

#### Risques

| Risque | Mitigation |
|---|---|
| Plugin Mermaid communautaire vs version VitePress 2.x (le plugin emersonbottero déclare peer `vitepress ^1.0.0`) | Tester tôt ; fallback `vitepress-mermaid-renderer` (maintenu 2026) ou pin VitePress 1.x |
| Rendu Mermaid des 22 diagrammes d'architecture (grappes denses `03-building-blocks.md`) : lisibilité, thèmes dark | QA visuelle des 43 diagrammes ; `themeVariables` dark ; si un diagramme casse, correctif local du diagramme (W5 les a déjà convertis d'ASCII) |
| Front-matter ajouté en masse → diffs bruités sur une doc fraîchement relu (W5) | PR unique mécanique, séparée des PR de contenu ; relecture par script (titres inchangés) |
| Grammaire Shiki `ada` basique (keywords/commentaires — pas de sémantique SPARK) | Acceptable ; identique sous les deux options |
| Double rendering GitHub vs VitePress des Mermaid (GitHub les rend nativement) | Sans action : le même Markdown sert les deux cibles |
| Dérive front-matter `description` vs contenu | Optionnel : gate CI « description non vide » légère |

---

## 3. Synthèse

| Question | Décision recommandée |
|---|---|
| **Structure doc** | **Hybride (Option C)** : espace Diátaxis global unique conservé (déjà mono-CLI en pratique, aligné clap/cobra/picocli et ADR-0005) + README d'usage par crate support pour la publication Alire + référence API générée (docgen/gnatdoc) plutôt qu'écrite. Pas de mini-Diátaxis par crate tant qu'aucun consumer standalone n'existe. |
| **Site statique** | **VitePress** : Ada natif (Shiki), Mermaid via plugin communautaire mature, llms.txt via `vitepress-plugin-llms` (effort ~minutes), sidebar 4 sections, build statique hébergeable partout. Le MCP du template Nuxt UI est réel mais redondant avec llms.txt + accès repo ; il ne justifie pas le runtime Nuxt. |
| **Migration** | `docs/site/` avec `srcDir: '..'` (aucun fichier déplacé), front-matter title/description scripté sur ~121 pages, 2 plugins, link-check CI. Risque principal : compat plugin Mermaid/VitePress 2.x et QA visuelle des 43 diagrammes. |

## Fichiers consultés

- `docs/guide/README.md`, `docs/guide/reference/api-command.md`, `docs/guide/tutorials/01-getting-started.md`, `docs/guide/how-to/use-aclida-in-a-crate.md`, `docs/guide/how-to/customize-help.md`
- `docs/architecture/01-context.md`, `03-building-blocks.md`, `05-deployment-view.md`, `formal-specification-argument-constraints.md`
- `docs/adr/0005-mono-repo-structure.md`, `docs/adr/README.md` (index), ADR-0024/0025 via building blocks
- `docs/tech-specs/` (inventaire ; `text-reflow.md`, `styled-output-v2.md`, `help-styles-defaults.md`, `terminal-layout.md` identifiés comme docs-conception des crates support)
- `docs/features.md`, `docs/AGENTS.md`, `docs/requirements-migration-map.preamble.md`
- `STATUS.md`, `libs/` (7 crates + exemples `libs/style/examples/`, `libs/reflow/examples/`), `meta/aclida/alire.toml`
- `existing/frameworks/clap/` (workspace, README, sous-crates), `existing/frameworks/cobra/site/`, `existing/frameworks/picocli/docs/` + `_config.yml`
- Web : Shiki `@shikijs/langs` (Ada bundled), `vitepress-plugin-mermaid`, `vitepress-mermaid-renderer`, `vitepress-plugin-llms` (okineadev), template Nuxt UI docs (`docs-template.nuxt.dev` : MCP `/mcp` avec `list-pages`/`get-page`, `nuxt-llms` en module), `@barzhsieh/nuxt-content-mermaid`, `nuxt-content/nuxt-llms`.
