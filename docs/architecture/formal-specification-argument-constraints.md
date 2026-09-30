# Spécification Formelle des Contraintes Relationnelles entre Arguments d'Interface en Ligne de Commande

---

## Résumé

Ce document présente une formalisation mathématique du problème de la validation des contraintes relationnelles entre arguments dans les interfaces en ligne de commande (CLI). Nous définissons un cadre théorique permettant d'exprimer, composer et vérifier des relations de dépendance, d'exclusion et de conditionnalité entre arguments. Ce travail établit une taxonomie complète des types de contraintes, propose un modèle formel basé sur la logique propositionnelle étendue, analyse la complexité computationnelle des problèmes de décision associés, et identifie les critères d'évaluation pour la conception d'une API ergonomique.

**Mots-clés** : Interface en ligne de commande, validation d'arguments, contraintes relationnelles, logique propositionnelle, systèmes de types, langages spécifiques au domaine.

---

## 1. Introduction

### 1.1 Contexte et Motivation

Les interfaces en ligne de commande (CLI) constituent un paradigme fondamental d'interaction homme-machine, particulièrement prévalent dans les environnements de développement logiciel, d'administration système et de traitement de données. Une CLI accepte un ensemble d'**arguments** — drapeaux booléens, options paramétrées, arguments positionnels — qui configurent le comportement d'un programme.

Dans les applications non triviales, ces arguments ne sont pas indépendants : ils entretiennent des **relations sémantiques** qui contraignent leurs combinaisons valides. Par exemple :

- L'option `--verbose` et `--quiet` sont mutuellement exclusives
- L'option `--output-file` est requise si `--compress` est présent
- Les options `--username` et `--password` sont obligatoires si `--auth-method=basic`

La validation de ces contraintes relationnelles pose plusieurs défis :

1. **Expressivité** : Comment représenter des contraintes arbitrairement complexes ?
2. **Ergonomie** : Comment offrir une API intuitive pour les cas courants ?
3. **Vérifiabilité** : Comment garantir la cohérence des contraintes déclarées ?
4. **Performance** : Quelle est la complexité de la validation ?

### 1.2 Objectifs du Document

Ce document vise à :

1. Établir un **modèle formel** du problème, indépendant de tout langage d'implémentation
2. Définir une **taxonomie exhaustive** des types de contraintes
3. Analyser la **complexité computationnelle** des problèmes de décision associés
4. Identifier les **critères d'évaluation** pour la conception d'une solution
5. Poser les **questions ouvertes** pour orienter les travaux futurs

### 1.3 Portée et Limitations

Ce travail se concentre sur la **validation post-parsing** : nous supposons que les arguments ont été correctement analysés syntaxiquement et nous nous intéressons uniquement à la vérification des contraintes sémantiques entre eux. Les aspects suivants sont hors portée :

- Analyse lexicale et syntaxique des arguments
- Génération automatique d'aide et de documentation
- Complétion automatique et suggestions

---

## 2. Définitions Préliminaires

### 2.1 Univers des Arguments

**Définition 2.1 (Argument).** Un *argument* est un triplet $a = (\text{name}, \text{type}, \text{arity})$ où :
- $\text{name} \in \Sigma^*$ est l'identifiant unique de l'argument
- $\text{type} \in \mathcal{T}$ est le type de valeur acceptée
- $\text{arity} \in \mathbb{N} \times (\mathbb{N} \cup \{\infty\})$ définit les bornes de cardinalité

**Définition 2.2 (Ensemble des types).** L'ensemble des types $\mathcal{T}$ est défini inductivement :
$$\mathcal{T} ::= \texttt{Unit} \mid \texttt{Bool} \mid \texttt{Int} \mid \texttt{Float} \mid \texttt{String} \mid \texttt{Enum}(E) \mid \texttt{List}(\mathcal{T})$$

où $\texttt{Unit}$ représente les drapeaux sans valeur (flags), et $\texttt{Enum}(E)$ représente un type énuméré avec $E = \{e_1, \ldots, e_n\}$ l'ensemble des littéraux.

**Définition 2.3 (Schéma d'arguments).** Un *schéma d'arguments* est un ensemble fini $\mathcal{A} = \{a_1, \ldots, a_n\}$ d'arguments avec des noms distincts.

### 2.2 État d'Exécution

**Définition 2.4 (Valuation).** Étant donné un schéma $\mathcal{A}$, une *valuation* est une fonction partielle :
$$\nu : \mathcal{A} \rightharpoonup \mathcal{V}$$

où $\mathcal{V}$ est l'univers des valeurs, et $\nu(a) = \bot$ signifie que l'argument $a$ n'a pas été fourni.

**Définition 2.5 (Domaine d'une valuation).** Le *domaine* d'une valuation $\nu$, noté $\text{dom}(\nu)$, est l'ensemble des arguments pour lesquels une valeur est définie :
$$\text{dom}(\nu) = \{a \in \mathcal{A} \mid \nu(a) \neq \bot\}$$

**Définition 2.6 (Prédicats primitifs).** Sur une valuation $\nu$, nous définissons les prédicats primitifs suivants :

| Prédicat | Notation | Sémantique |
|----------|----------|------------|
| Présence | $\text{present}(a)$ | $a \in \text{dom}(\nu)$ |
| Absence | $\text{absent}(a)$ | $a \notin \text{dom}(\nu)$ |
| Égalité | $\text{val}(a) = v$ | $\nu(a) = v$ |
| Appartenance | $\text{val}(a) \in S$ | $\nu(a) \in S$ |
| Comparaison | $\text{val}(a) \prec v$ | $\nu(a) \prec v$ pour $\prec \in \{<, \leq, >, \geq\}$ |

---

## 3. Modèle Formel des Contraintes

### 3.1 Langage des Conditions

**Définition 3.1 (Grammaire des conditions).** Le langage des conditions $\mathcal{L}_C$ est défini par la grammaire suivante en forme BNF :

```
⟨condition⟩ ::= ⟨atomic⟩
              | ⟨condition⟩ ∧ ⟨condition⟩
              | ⟨condition⟩ ∨ ⟨condition⟩
              | ¬ ⟨condition⟩
              | ⊤
              | ⊥

⟨atomic⟩ ::= present(⟨arg-name⟩)
           | absent(⟨arg-name⟩)
           | val(⟨arg-name⟩) = ⟨value⟩
           | val(⟨arg-name⟩) ≠ ⟨value⟩
           | val(⟨arg-name⟩) ∈ ⟨value-set⟩
           | val(⟨arg-name⟩) ∉ ⟨value-set⟩
           | val(⟨arg-name⟩) < ⟨numeric-value⟩
           | val(⟨arg-name⟩) ≤ ⟨numeric-value⟩
           | val(⟨arg-name⟩) > ⟨numeric-value⟩
           | val(⟨arg-name⟩) ≥ ⟨numeric-value⟩

⟨arg-name⟩ ::= ⟨identifier⟩

⟨value⟩ ::= ⟨literal⟩

⟨value-set⟩ ::= { ⟨value⟩ (, ⟨value⟩)* }

⟨numeric-value⟩ ::= ⟨integer⟩ | ⟨float⟩
```

**Définition 3.2 (Sémantique des conditions).** La fonction d'évaluation $\llbracket \cdot \rrbracket : \mathcal{L}_C \times (\mathcal{A} \rightharpoonup \mathcal{V}) \to \{\text{true}, \text{false}\}$ est définie inductivement :

$$
\begin{aligned}
\llbracket \text{present}(a) \rrbracket_\nu &= (a \in \text{dom}(\nu)) \\
\llbracket \text{absent}(a) \rrbracket_\nu &= (a \notin \text{dom}(\nu)) \\
\llbracket \text{val}(a) = v \rrbracket_\nu &= (\nu(a) = v) \\
\llbracket \text{val}(a) \in S \rrbracket_\nu &= (\nu(a) \in S) \\
\llbracket \text{val}(a) \prec v \rrbracket_\nu &= (\nu(a) \prec v) \text{ si } a \in \text{dom}(\nu), \text{ false sinon} \\
\llbracket c_1 \land c_2 \rrbracket_\nu &= \llbracket c_1 \rrbracket_\nu \land \llbracket c_2 \rrbracket_\nu \\
\llbracket c_1 \lor c_2 \rrbracket_\nu &= \llbracket c_1 \rrbracket_\nu \lor \llbracket c_2 \rrbracket_\nu \\
\llbracket \neg c \rrbracket_\nu &= \neg \llbracket c \rrbracket_\nu \\
\llbracket \top \rrbracket_\nu &= \text{true} \\
\llbracket \bot \rrbracket_\nu &= \text{false}
\end{aligned}
$$

### 3.2 Langage des Effets

**Définition 3.3 (Grammaire des effets).** Le langage des effets $\mathcal{L}_E$ est défini par :

```
⟨effect⟩ ::= require(⟨arg-list⟩)
           | require_all(⟨arg-list⟩)
           | require_any(⟨arg-list⟩)
           | forbid(⟨arg-list⟩)
           | forbid_all(⟨arg-list⟩)
           | ⟨effect⟩ ∧ ⟨effect⟩

⟨arg-list⟩ ::= ⟨arg-name⟩ (, ⟨arg-name⟩)*
```

**Définition 3.4 (Sémantique des effets).** La fonction de vérification $\text{check} : \mathcal{L}_E \times (\mathcal{A} \rightharpoonup \mathcal{V}) \to \{\text{satisfied}, \text{violated}(m)\}$ où $m$ est un message d'erreur :

$$
\begin{aligned}
\text{check}(\text{require}(\{a_1, \ldots, a_n\}), \nu) &=
  \begin{cases}
    \text{satisfied} & \text{si } \forall i : a_i \in \text{dom}(\nu) \\
    \text{violated}(m) & \text{sinon}
  \end{cases} \\[1em]
\text{check}(\text{require\_any}(\{a_1, \ldots, a_n\}), \nu) &=
  \begin{cases}
    \text{satisfied} & \text{si } \exists i : a_i \in \text{dom}(\nu) \\
    \text{violated}(m) & \text{sinon}
  \end{cases} \\[1em]
\text{check}(\text{forbid}(\{a_1, \ldots, a_n\}), \nu) &=
  \begin{cases}
    \text{satisfied} & \text{si } \forall i : a_i \notin \text{dom}(\nu) \\
    \text{violated}(m) & \text{sinon}
  \end{cases} \\[1em]
\text{check}(e_1 \land e_2, \nu) &= \text{check}(e_1, \nu) \land \text{check}(e_2, \nu)
\end{aligned}
$$

### 3.3 Règles de Contrainte

**Définition 3.5 (Règle de contrainte).** Une *règle de contrainte* est un quadruplet :
$$r = (\text{id}, c, e, m)$$
où :
- $\text{id} \in \Sigma^*$ est un identifiant unique
- $c \in \mathcal{L}_C$ est la condition de déclenchement
- $e \in \mathcal{L}_E$ est l'effet à vérifier
- $m \in \Sigma^*$ est le message d'erreur personnalisé (optionnel)

**Définition 3.6 (Sémantique d'une règle).** Une règle $r = (\text{id}, c, e, m)$ est *satisfaite* par une valuation $\nu$, noté $\nu \models r$, si et seulement si :
$$\llbracket c \rrbracket_\nu = \text{true} \implies \text{check}(e, \nu) = \text{satisfied}$$

Équivalemment :
$$\nu \models r \iff \llbracket c \rrbracket_\nu = \text{false} \lor \text{check}(e, \nu) = \text{satisfied}$$

**Définition 3.7 (Système de contraintes).** Un *système de contraintes* est un couple $\mathcal{S} = (\mathcal{A}, \mathcal{R})$ où :
- $\mathcal{A}$ est un schéma d'arguments
- $\mathcal{R} = \{r_1, \ldots, r_k\}$ est un ensemble fini de règles

**Définition 3.8 (Validité d'une valuation).** Une valuation $\nu$ est *valide* pour un système $\mathcal{S} = (\mathcal{A}, \mathcal{R})$, noté $\nu \models \mathcal{S}$, si et seulement si :
$$\forall r \in \mathcal{R} : \nu \models r$$

---

## 4. Taxonomie des Contraintes

### 4.1 Classification par Structure

Nous proposons une classification hiérarchique des contraintes selon leur structure logique :

```
                            Contraintes
                                 │
              ┌──────────────────┼──────────────────┐
              │                  │                  │
         Atomiques          Composées          Hybrides
              │                  │                  │
    ┌─────────┼─────────┐       │          ┌───────┼───────┐
    │         │         │       │          │       │       │
 Présence  Valeur  Cardinalité  │     Conditionnelles  Contextuelles
    │         │         │       │          │               │
 ┌──┴──┐   ┌──┴──┐     │    ┌──┴──┐    ┌──┴──┐        ┌──┴──┐
 │     │   │     │     │    │     │    │     │        │     │
Req  Forb  =    ∈   Min/Max AND   OR  If-Then  Chaînées  Multi-cond
```

### 4.2 Contraintes Atomiques

#### 4.2.1 Contraintes de Présence

| Nom | Notation Formelle | Description |
|-----|-------------------|-------------|
| Requis | $\top \to \text{require}(a)$ | L'argument $a$ doit toujours être présent |
| Interdit | $\top \to \text{forbid}(a)$ | L'argument $a$ ne doit jamais être présent |

#### 4.2.2 Contraintes de Valeur

| Nom | Notation Formelle | Description |
|-----|-------------------|-------------|
| Valeur fixe | $\text{present}(a) \to \text{val}(a) = v$ | Si présent, $a$ doit avoir la valeur $v$ |
| Valeur dans ensemble | $\text{present}(a) \to \text{val}(a) \in S$ | Si présent, $a$ doit être dans $S$ |
| Valeur bornée | $\text{present}(a) \to \text{val}(a) \in [l, u]$ | Si présent, $a$ doit être dans l'intervalle |

#### 4.2.3 Contraintes de Cardinalité

| Nom | Notation Formelle | Description |
|-----|-------------------|-------------|
| Au moins $k$ | $|\text{dom}(\nu) \cap G| \geq k$ | Au moins $k$ arguments du groupe $G$ |
| Au plus $k$ | $|\text{dom}(\nu) \cap G| \leq k$ | Au plus $k$ arguments du groupe $G$ |
| Exactement $k$ | $|\text{dom}(\nu) \cap G| = k$ | Exactement $k$ arguments du groupe $G$ |

### 4.3 Contraintes Composées

#### 4.3.1 Groupes Classiques

Ces contraintes sont des cas particuliers de contraintes de cardinalité sur un groupe $G = \{a_1, \ldots, a_n\}$ :

| Nom | Cardinalité | Formule Équivalente |
|-----|-------------|---------------------|
| Exclusion mutuelle | $\leq 1$ | $\bigwedge_{i \neq j} \neg(\text{present}(a_i) \land \text{present}(a_j))$ |
| Au moins un | $\geq 1$ | $\bigvee_i \text{present}(a_i)$ |
| Co-occurrence | $= 0 \lor = n$ | $\bigwedge_i \text{present}(a_i) \lor \bigwedge_i \text{absent}(a_i)$ |
| Exactement un | $= 1$ | Exclusion mutuelle $\land$ Au moins un |

#### 4.3.2 Dépendances Binaires

| Nom | Notation | Formule |
|-----|----------|---------|
| Requiert | $a \to b$ | $\text{present}(a) \to \text{require}(b)$ |
| Conflit | $a \perp b$ | $\text{present}(a) \to \text{forbid}(b)$ |
| Conflit symétrique | $a \bot b$ | $(a \perp b) \land (b \perp a)$ |
| Implique | $a \Rightarrow b$ | $\text{present}(a) \to \text{present}(b)$ |

**Proposition 4.1.** Le conflit symétrique est équivalent à l'exclusion mutuelle pour deux arguments :
$$a \bot b \iff \{a, b\} \text{ est mutuellement exclusif}$$

### 4.4 Contraintes Conditionnelles (Hybrides)

Ces contraintes combinent des conditions sur les valeurs avec des effets sur la présence :

| Nom | Notation | Formule |
|-----|----------|---------|
| Requiert si valeur | $a{=}v \to b$ | $\text{val}(a) = v \to \text{require}(b)$ |
| Conflit si valeur | $a{=}v \perp b$ | $\text{val}(a) = v \to \text{forbid}(b)$ |
| Requiert si ensemble | $a{\in}S \to b$ | $\text{val}(a) \in S \to \text{require}(b)$ |
| Requiert si comparaison | $a{<}n \to b$ | $\text{val}(a) < n \to \text{require}(b)$ |

#### 4.4.1 Généralisation : Contraintes Multi-Conditionnelles

**Définition 4.1 (Contrainte multi-conditionnelle).** Une contrainte multi-conditionnelle a la forme :
$$\bigwedge_i \phi_i(a_i) \to \psi(B)$$
où $\phi_i$ sont des prédicats sur les arguments sources $a_i$ et $\psi$ est un effet sur l'ensemble cible $B$.

**Exemples :**
- $(a{=}v_1 \land b{=}v_2) \to \text{require}(c)$ : Si $a=v_1$ ET $b=v_2$, alors $c$ requis
- $(\text{present}(a) \land \text{val}(b) > 0) \to \text{forbid}(c)$ : Si $a$ présent ET $b > 0$, alors $c$ interdit

### 4.5 Diagramme de Classe UML des Contraintes

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              «abstract»                                     │
│                              Constraint                                     │
├─────────────────────────────────────────────────────────────────────────────┤
│ + id: String                                                                │
│ + message: Optional<String>                                                 │
├─────────────────────────────────────────────────────────────────────────────┤
│ + isSatisfied(valuation: Valuation): Boolean                                │
│ + getViolationMessage(valuation: Valuation): String                         │
└───────────────────────────────────┬─────────────────────────────────────────┘
                                    │
          ┌─────────────────────────┼─────────────────────────────┐
          │                         │                             │
          ▼                         ▼                             ▼
┌─────────────────────┐  ┌─────────────────────┐  ┌─────────────────────────┐
│    GroupConstraint  │  │   BinaryConstraint  │  │  ConditionalConstraint  │
├─────────────────────┤  ├─────────────────────┤  ├─────────────────────────┤
│ + members: Set<Arg> │  │ + source: Arg       │  │ + condition: Condition  │
│ + kind: GroupKind   │  │ + target: Arg       │  │ + effect: Effect        │
├─────────────────────┤  │ + kind: BinaryKind  │  └─────────────────────────┘
│ «enum» GroupKind    │  ├─────────────────────┤
│  - MutuallyExcl     │  │ «enum» BinaryKind   │
│  - AtLeastOne       │  │  - Requires         │
│  - CoOccurring      │  │  - Conflicts        │
│  - ExactlyOne       │  │  - Implies          │
└─────────────────────┘  └─────────────────────┘
```

---

## 5. Problèmes de Décision et Complexité

### 5.1 Problèmes de Décision

Nous identifions les problèmes de décision fondamentaux associés aux systèmes de contraintes :

**Problème 5.1 (VALIDATION).**
- *Entrée* : Un système $\mathcal{S} = (\mathcal{A}, \mathcal{R})$ et une valuation $\nu$
- *Question* : Est-ce que $\nu \models \mathcal{S}$ ?

**Problème 5.2 (SATISFIABILITÉ).**
- *Entrée* : Un système $\mathcal{S} = (\mathcal{A}, \mathcal{R})$
- *Question* : Existe-t-il une valuation $\nu$ telle que $\nu \models \mathcal{S}$ ?

**Problème 5.3 (COHÉRENCE).**
- *Entrée* : Un système $\mathcal{S} = (\mathcal{A}, \mathcal{R})$
- *Question* : Les règles de $\mathcal{R}$ sont-elles mutuellement cohérentes ? (Pas de contradiction logique)

**Problème 5.4 (COUVERTURE).**
- *Entrée* : Un système $\mathcal{S} = (\mathcal{A}, \mathcal{R})$
- *Question* : Pour tout argument $a \in \mathcal{A}$, existe-t-il une valuation valide $\nu$ avec $a \in \text{dom}(\nu)$ ?

**Problème 5.5 (REDONDANCE).**
- *Entrée* : Un système $\mathcal{S} = (\mathcal{A}, \mathcal{R})$ et une règle $r \in \mathcal{R}$
- *Question* : Est-ce que $\mathcal{R} \setminus \{r\}$ est logiquement équivalent à $\mathcal{R}$ ?

### 5.2 Analyse de Complexité

**Théorème 5.1 (Complexité de VALIDATION).**
Le problème VALIDATION est dans $\mathbf{P}$.

*Preuve.* Pour une valuation $\nu$ fixée et un système $\mathcal{S} = (\mathcal{A}, \mathcal{R})$ :
1. L'évaluation d'une condition $c \in \mathcal{L}_C$ se fait en $O(|c|)$
2. La vérification d'un effet $e \in \mathcal{L}_E$ se fait en $O(|e|)$
3. Pour chaque règle $r = (c, e)$, vérifier $\nu \models r$ prend $O(|c| + |e|)$
4. Total : $O(|\mathcal{R}| \cdot \max_r(|r|))$, polynomial en la taille de l'entrée. ∎

**Théorème 5.2 (Complexité de SATISFIABILITÉ - cas général).**
Le problème SATISFIABILITÉ est $\mathbf{NP}$-complet dans le cas général.

*Preuve (esquisse).*
- *Appartenance à NP* : Une valuation $\nu$ candidate peut être vérifiée en temps polynomial (Théorème 5.1).
- *NP-difficulté* : Par réduction de SAT. Étant donnée une formule propositionnelle $\phi = \bigwedge_i C_i$ sur les variables $\{x_1, \ldots, x_n\}$, construire :
  - Arguments : $\{a_1, \ldots, a_n\}$ de type $\texttt{Bool}$
  - Pour chaque clause $C_i = (l_1 \lor l_2 \lor l_3)$, créer une règle $\top \to \text{require\_any}(\{a_j : x_j \in C_i\} \cup \{a_k : \neg x_k \in C_i\})$ avec la condition appropriée sur les valeurs.

Cette réduction préserve la satisfiabilité. ∎

**Théorème 5.3 (Complexité de SATISFIABILITÉ - fragments tractables).**
Pour les fragments suivants, SATISFIABILITÉ est dans $\mathbf{P}$ :
1. *Fragment Horn* : Règles de la forme $\bigwedge_i \text{present}(a_i) \to \text{require}(b)$
2. *Fragment 2-SAT* : Exclusions mutuelles binaires et implications binaires uniquement
3. *Fragment acyclique* : Graphe de dépendances sans cycle

**Corollaire 5.1.** Pour les cas d'usage typiques des CLI (exclusions mutuelles, dépendances simples), la satisfiabilité est vérifiable en temps polynomial.

### 5.3 Tableau Récapitulatif

| Problème | Complexité (général) | Complexité (fragments courants) |
|----------|---------------------|--------------------------------|
| VALIDATION | $O(n \cdot m)$ | $O(n \cdot m)$ |
| SATISFIABILITÉ | NP-complet | P (Horn, 2-SAT, acyclique) |
| COHÉRENCE | coNP-complet | P (fragments ci-dessus) |
| COUVERTURE | $\Pi_2^P$-complet | NP (général), P (acyclique) |
| REDONDANCE | coNP-complet | P (certains fragments) |

où $n = |\mathcal{A}|$ et $m = |\mathcal{R}|$.

---

## 6. Propriétés Souhaitables d'un Système de Contraintes

### 6.1 Propriétés Logiques

**Définition 6.1 (Cohérence).** Un système $\mathcal{S}$ est *cohérent* s'il admet au moins une valuation valide :
$$\text{Coherent}(\mathcal{S}) \iff \exists \nu : \nu \models \mathcal{S}$$

**Définition 6.2 (Non-trivialité).** Un système $\mathcal{S}$ est *non-trivial* si la valuation vide n'est pas la seule valuation valide :
$$\text{NonTrivial}(\mathcal{S}) \iff \exists \nu : \nu \models \mathcal{S} \land \text{dom}(\nu) \neq \emptyset$$

**Définition 6.3 (Minimalité).** Un système $\mathcal{S} = (\mathcal{A}, \mathcal{R})$ est *minimal* si aucune règle n'est redondante :
$$\text{Minimal}(\mathcal{S}) \iff \forall r \in \mathcal{R} : \mathcal{R} \not\equiv \mathcal{R} \setminus \{r\}$$

**Définition 6.4 (Monotonie).** Une règle $r$ est *monotone* si l'ajout d'arguments ne peut que satisfaire (et non violer) la règle :
$$\nu \models r \land \nu \subseteq \nu' \implies \nu' \models r$$

**Proposition 6.1.** Les règles de type `require` ne sont pas monotones, tandis que les règles de type `forbid` le sont.

### 6.2 Propriétés Structurelles

**Définition 6.5 (Graphe de dépendances).** Le *graphe de dépendances* d'un système $\mathcal{S}$ est le graphe orienté $G = (\mathcal{A}, E)$ où :
$$(a, b) \in E \iff \exists r \in \mathcal{R} : a \text{ apparaît dans la condition de } r \text{ et } b \text{ apparaît dans l'effet}$$

**Définition 6.6 (Acyclicité).** Un système est *acyclique* si son graphe de dépendances est un DAG.

**Proposition 6.2.** Pour les systèmes acycliques, il existe un ordre d'évaluation des arguments garantissant une validation en une seule passe.

### 6.3 Propriétés de Complétude

**Définition 6.7 (Complétude des messages).** Un système est *complet en messages* si chaque violation peut être expliquée à l'utilisateur de manière actionnable :
$$\forall r \in \mathcal{R}, \forall \nu : \nu \not\models r \implies \text{message}(r, \nu) \text{ indique comment corriger}$$

---

## 7. État de l'Art : Approches Existantes

### 7.1 Analyse Comparative des Frameworks CLI

| Framework | Langage | Approche | Expressivité | Limitations |
|-----------|---------|----------|--------------|-------------|
| **clap** | Rust | Attributs + Builder | Moyenne | Pas de conditions sur valeurs |
| **argparse** | Python | Groupes mutually_exclusive | Faible | Groupes seulement |
| **cobra** | Go | Hooks personnalisés | Haute (via code) | Pas déclaratif |
| **click** | Python | Décorateurs | Moyenne | Callbacks manuels |
| **commander.js** | JS | Conflits/implications | Faible | Binaire seulement |
| **System.CommandLine** | C# | Validateurs | Haute | Verbeux |

### 7.2 Modèles Formels Apparentés

#### 7.2.1 Feature Models (Lignes de Produits Logiciels)

Les *feature models* en Software Product Line Engineering partagent des similarités structurelles :

| Concept FM | Équivalent CLI |
|------------|----------------|
| Feature obligatoire | Argument requis |
| Feature optionnelle | Argument optionnel |
| Alternative (XOR) | Exclusion mutuelle |
| Or-group | Au moins un |
| Requires | Dépendance |
| Excludes | Conflit |

**Différence clé** : Les feature models supportent la hiérarchie (parent-enfant), absente dans les schémas CLI plats.

#### 7.2.2 Constraint Satisfaction Problems (CSP)

Un système de contraintes CLI peut être vu comme un CSP où :
- Variables = Arguments
- Domaines = $\{\bot\} \cup \text{Type}(a)$
- Contraintes = Règles $\mathcal{R}$

Les solveurs CSP (propagation de contraintes, backtracking) pourraient être utilisés pour SATISFIABILITÉ.

#### 7.2.3 Answer Set Programming (ASP)

Les règles de contraintes CLI correspondent naturellement aux règles ASP :
```prolog
% Exclusion mutuelle
:- present(verbose), present(quiet).

% Dépendance
required(output_file) :- present(compress).

% Conditionnelle
required(username) :- value(auth_method, basic).
required(password) :- value(auth_method, basic).
```

---

## 8. Critères d'Évaluation pour la Conception d'API

### 8.1 Critères d'Expressivité

| Critère | Description | Métrique |
|---------|-------------|----------|
| **E1. Couverture** | Pourcentage de cas d'usage exprimables | % de la taxonomie §4 supporté |
| **E2. Composabilité** | Capacité à combiner des conditions | Support AND/OR/NOT |
| **E3. Conditionnalité** | Règles basées sur les valeurs | Opérateurs supportés ($=$, $\in$, $<$, etc.) |
| **E4. Extensibilité** | Ajout de nouvelles conditions/effets | Points d'extension disponibles |

### 8.2 Critères d'Ergonomie

| Critère | Description | Métrique |
|---------|-------------|----------|
| **U1. Concision** | Nombre de caractères/lignes pour exprimer une règle | LOC moyen par règle |
| **U2. Lisibilité** | Compréhensibilité du code | Échelle subjective 1-5 |
| **U3. Découvrabilité** | Facilité à trouver les fonctionnalités | Couverture IDE/docs |
| **U4. Cohérence** | Uniformité de l'API | Nombre de concepts distincts |
| **U5. Localité** | Proximité définition argument / contraintes | Lignes de séparation |

### 8.3 Critères Techniques

| Critère | Description | Métrique |
|---------|-------------|----------|
| **T1. Type-safety** | Erreurs détectées à la compilation | % d'erreurs compile-time |
| **T2. Performance** | Temps de validation | O(?) |
| **T3. Messages d'erreur** | Qualité des diagnostics | Actionnabilité |
| **T4. Introspection** | Accès programmatique aux règles | API de réflexion |
| **T5. Vérifiabilité** | Détection de contradictions | Analyse statique possible |

### 8.4 Matrice de Compromis

```
                    Expressivité ◄───────────────────► Simplicité
                          │                                │
                          │    ┌─────────────────────┐     │
                          │    │                     │     │
                          │    │   Zone Optimale     │     │
                          │    │                     │     │
                          │    └─────────────────────┘     │
                          │                                │
    Type-safety ◄─────────┼────────────────────────────────┼─────► Flexibilité
                          │                                │
                          │                                │
                          │                                │
                          ▼                                ▼
                    Performance                      Ergonomie
```

---

## 9. Questions Ouvertes

### 9.1 Questions Théoriques

**Q1.** Existe-t-il une caractérisation précise du fragment maximal garantissant SATISFIABILITÉ en temps polynomial ?

**Q2.** Peut-on définir une notion de "normalisation" des systèmes de contraintes préservant la sémantique et minimisant la taille ?

**Q3.** Quelle est la complexité de la génération automatique de cas de test couvrant toutes les règles ?

### 9.2 Questions de Conception

**Q4.** Comment équilibrer la déclaration locale (au niveau de l'argument) vs globale (au niveau du système) des contraintes ?

**Q5.** Faut-il supporter les contraintes "soft" (warnings) en plus des contraintes "hard" (erreurs) ?

**Q6.** Comment intégrer la validation des contraintes avec la génération d'aide (documentation automatique des relations) ?

**Q7.** Quel niveau de vérification statique est réalisable et souhaitable (détection de contradictions à la compilation) ?

### 9.3 Questions d'Implémentation

**Q8.** Comment représenter efficacement les contraintes pour minimiser l'empreinte mémoire ?

**Q9.** Est-il pertinent d'utiliser un solveur SAT/SMT pour la vérification de cohérence ?

**Q10.** Comment gérer l'ordre d'évaluation des règles pour des messages d'erreur optimaux ?

---

## 10. Conclusion

Ce document a établi un cadre formel pour le problème de la validation des contraintes relationnelles entre arguments CLI. Les contributions principales sont :

1. **Un modèle mathématique** basé sur la logique propositionnelle étendue, permettant d'exprimer conditions et effets de manière compositionnelle.

2. **Une taxonomie exhaustive** classifiant les contraintes en atomiques, composées et hybrides, avec des équivalences formelles entre les constructions courantes.

3. **Une analyse de complexité** montrant que la validation est polynomiale, tandis que la satisfiabilité générale est NP-complète (mais tractable pour les fragments courants).

4. **Des critères d'évaluation** multidimensionnels pour guider la conception d'une API équilibrant expressivité, ergonomie et sûreté.

Ce travail pose les fondations pour la conception d'un système de contraintes qui soit à la fois théoriquement fondé et pratiquement utilisable.

---

## Références

[1] D. Batory, "Feature Models, Grammars, and Propositional Formulas," *SPLC 2005*.

[2] K. Czarnecki, U. Eisenecker, "Generative Programming: Methods, Tools, and Applications," Addison-Wesley, 2000.

[3] A. Van Gelder, "The Alternating Fixpoint of Logic Programs with Negation," *PODS 1989*.

[4] M. Gelfond, V. Lifschitz, "The Stable Model Semantics for Logic Programming," *ICLP 1988*.

[5] POSIX.1-2017, "Shell Command Language," IEEE Std 1003.1-2017.

---

## Annexe A : Notation

| Symbole | Signification |
|---------|---------------|
| $\mathcal{A}$ | Schéma d'arguments |
| $\mathcal{R}$ | Ensemble de règles |
| $\nu$ | Valuation |
| $\text{dom}(\nu)$ | Domaine de la valuation |
| $\llbracket c \rrbracket_\nu$ | Évaluation de la condition $c$ sous $\nu$ |
| $\nu \models r$ | La valuation $\nu$ satisfait la règle $r$ |
| $\mathcal{L}_C$ | Langage des conditions |
| $\mathcal{L}_E$ | Langage des effets |
| $\top$ / $\bot$ | Vrai / Faux |
| $\land$ / $\lor$ / $\neg$ | Conjonction / Disjonction / Négation |

---

## Annexe B : Exemples Formalisés

### B.1 Exclusion Mutuelle `--verbose` / `--quiet`

$$r_1 = (\text{"mutex-vq"}, \top, \text{forbid\_if\_both}(\text{verbose}, \text{quiet}), \text{"Cannot use both"})$$

Équivalent développé :
$$r_1 = (\text{"mutex-vq"}, \text{present(verbose)} \land \text{present(quiet)}, \bot, \text{"Cannot use both"})$$

### B.2 Authentification Basic

$$r_2 = (\text{"basic-auth"}, \text{val(auth-method)} = \text{"basic"}, \text{require}(\{\text{username}, \text{password}\}), \text{"Basic auth needs credentials"})$$

### B.3 Restriction d'Âge

$$r_3 = (\text{"age-nightclub"}, \text{val(age)} < 18 \land \text{present(nightclub)}, \bot, \text{"Must be 18+"})$$

---

*Document version 1.0 — Janvier 2026*
