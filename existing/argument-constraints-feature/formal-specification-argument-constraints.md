# Formal Specification of Relational Constraints Between Command-Line Interface Arguments

---

## Abstract

This document presents a mathematical formalization of the problem of validating relational constraints between arguments in command-line interfaces (CLI). We define a theoretical framework for expressing, composing, and verifying dependency, exclusion, and conditionality relationships between arguments. This work establishes a complete taxonomy of constraint types, proposes a formal model based on extended propositional logic, analyzes the computational complexity of associated decision problems, and identifies evaluation criteria for designing an ergonomic API.

**Keywords**: Command-line interface, argument validation, relational constraints, propositional logic, type systems, domain-specific languages.

---

## 1. Introduction

### 1.1 Context and Motivation

Command-line interfaces (CLI) constitute a fundamental paradigm of human-computer interaction, particularly prevalent in software development environments, system administration, and data processing. A CLI accepts a set of **arguments** — boolean flags, parameterized options, positional arguments — that configure a program's behavior.

In non-trivial applications, these arguments are not independent: they maintain **semantic relationships** that constrain their valid combinations. For example:

- The `--verbose` and `--quiet` options are mutually exclusive
- The `--output-file` option is required if `--compress` is present
- The `--username` and `--password` options are mandatory if `--auth-method=basic`

Validating these relational constraints poses several challenges:

1. **Expressiveness**: How to represent arbitrarily complex constraints?
2. **Ergonomics**: How to offer an intuitive API for common cases?
3. **Verifiability**: How to guarantee the consistency of declared constraints?
4. **Performance**: What is the complexity of validation?

### 1.2 Document Objectives

This document aims to:

1. Establish a **formal model** of the problem, independent of any implementation language
2. Define an **exhaustive taxonomy** of constraint types
3. Analyze the **computational complexity** of associated decision problems
4. Identify **evaluation criteria** for designing a solution
5. Pose **open questions** to guide future work

### 1.3 Scope and Limitations

This work focuses on **post-parsing validation**: we assume that arguments have been correctly parsed syntactically and we are only interested in verifying semantic constraints between them. The following aspects are out of scope:

- Lexical and syntactic analysis of arguments
- Automatic help and documentation generation
- Auto-completion and suggestions

---

## 2. Preliminary Definitions

### 2.1 Argument Universe

**Definition 2.1 (Argument).** An *argument* is a triplet $a = (\text{name}, \text{type}, \text{arity})$ where:
- $\text{name} \in \Sigma^*$ is the unique identifier of the argument
- $\text{type} \in \mathcal{T}$ is the accepted value type
- $\text{arity} \in \mathbb{N} \times (\mathbb{N} \cup \{\infty\})$ defines the cardinality bounds

**Definition 2.2 (Type Set).** The type set $\mathcal{T}$ is inductively defined:
$$\mathcal{T} ::= \texttt{Unit} \mid \texttt{Bool} \mid \texttt{Int} \mid \texttt{Float} \mid \texttt{String} \mid \texttt{Enum}(E) \mid \texttt{List}(\mathcal{T})$$

where $\texttt{Unit}$ represents valueless flags, and $\texttt{Enum}(E)$ represents an enumerated type with $E = \{e_1, \ldots, e_n\}$ the set of literals.

**Definition 2.3 (Argument Schema).** An *argument schema* is a finite set $\mathcal{A} = \{a_1, \ldots, a_n\}$ of arguments with distinct names.

### 2.2 Execution State

**Definition 2.4 (Valuation).** Given a schema $\mathcal{A}$, a *valuation* is a partial function:
$$\nu : \mathcal{A} \rightharpoonup \mathcal{V}$$

where $\mathcal{V}$ is the universe of values, and $\nu(a) = \bot$ means that argument $a$ was not provided.

**Definition 2.5 (Domain of a Valuation).** The *domain* of a valuation $\nu$, denoted $\text{dom}(\nu)$, is the set of arguments for which a value is defined:
$$\text{dom}(\nu) = \{a \in \mathcal{A} \mid \nu(a) \neq \bot\}$$

**Definition 2.6 (Primitive Predicates).** On a valuation $\nu$, we define the following primitive predicates:

| Predicate | Notation | Semantics |
|-----------|----------|-----------|
| Presence | $\text{present}(a)$ | $a \in \text{dom}(\nu)$ |
| Absence | $\text{absent}(a)$ | $a \notin \text{dom}(\nu)$ |
| Equality | $\text{val}(a) = v$ | $\nu(a) = v$ |
| Membership | $\text{val}(a) \in S$ | $\nu(a) \in S$ |
| Comparison | $\text{val}(a) \prec v$ | $\nu(a) \prec v$ for $\prec \in \{<, \leq, >, \geq\}$ |

---

## 3. Formal Model of Constraints

### 3.1 Condition Language

**Definition 3.1 (Condition Grammar).** The condition language $\mathcal{L}_C$ is defined by the following BNF grammar:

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

The corresponding EBNF:

```
(* Condition Language L_C - EBNF *)
 
condition      = atomic
               | condition , "∧" , condition
               | condition , "∨" , condition
               | "¬" , condition
               | "⊤"
               | "⊥" ;
 
atomic         = "present" , "(" , arg_name , ")"
               | "absent" , "(" , arg_name , ")"
               | "val" , "(" , arg_name , ")" , "=" , value
               | "val" , "(" , arg_name , ")" , "≠" , value
               | "val" , "(" , arg_name , ")" , "∈" , value_set
               | "val" , "(" , arg_name , ")" , "∉" , value_set
               | "val" , "(" , arg_name , ")" , "<" , numeric_value
               | "val" , "(" , arg_name , ")" , "≤" , numeric_value
               | "val" , "(" , arg_name , ")" , ">" , numeric_value
               | "val" , "(" , arg_name , ")" , "≥" , numeric_value ;
 
arg_name       = identifier ;
 
value          = literal ;
 
value_set      = "{" , value , { "," , value } , "}" ;
 
numeric_value  = integer | float ;
 
(* Terminals *)
identifier     = letter , { letter | digit | "-" | "_" } ;
literal        = quoted_string | number ;
integer        = [ "-" ] , digit , { digit } ;
float          = [ "-" ] , digit , { digit } , "." , digit , { digit } ;
quoted_string  = '"' , { character } , '"' ;
letter         = "a" | "b" | "..." | "z" | "A" | "..." | "Z" ;
digit          = "0" | "1" | "..." | "9" ;
```

**Definition 3.2 (Condition Semantics).** The evaluation function $\llbracket \cdot \rrbracket : \mathcal{L}_C \times (\mathcal{A} \rightharpoonup \mathcal{V}) \to \{\text{true}, \text{false}\}$ is inductively defined:

$$
\begin{aligned}
\llbracket \text{present}(a) \rrbracket_\nu &= (a \in \text{dom}(\nu)) \\
\llbracket \text{absent}(a) \rrbracket_\nu &= (a \notin \text{dom}(\nu)) \\
\llbracket \text{val}(a) = v \rrbracket_\nu &= (\nu(a) = v) \\
\llbracket \text{val}(a) \in S \rrbracket_\nu &= (\nu(a) \in S) \\
\llbracket \text{val}(a) \prec v \rrbracket_\nu &= (\nu(a) \prec v) \text{ if } a \in \text{dom}(\nu), \text{ false otherwise} \\
\llbracket c_1 \land c_2 \rrbracket_\nu &= \llbracket c_1 \rrbracket_\nu \land \llbracket c_2 \rrbracket_\nu \\
\llbracket c_1 \lor c_2 \rrbracket_\nu &= \llbracket c_1 \rrbracket_\nu \lor \llbracket c_2 \rrbracket_\nu \\
\llbracket \neg c \rrbracket_\nu &= \neg \llbracket c \rrbracket_\nu \\
\llbracket \top \rrbracket_\nu &= \text{true} \\
\llbracket \bot \rrbracket_\nu &= \text{false}
\end{aligned}
$$

### 3.2 Effect Language

**Definition 3.3 (Effect Grammar).** The effect language $\mathcal{L}_E$ is defined by:

```
⟨effect⟩ ::= require(⟨arg-list⟩)
           | require_all(⟨arg-list⟩)
           | require_any(⟨arg-list⟩)
           | forbid(⟨arg-list⟩)
           | forbid_all(⟨arg-list⟩)
           | ⟨effect⟩ ∧ ⟨effect⟩

⟨arg-list⟩ ::= ⟨arg-name⟩ (, ⟨arg-name⟩)*
```

**Definition 3.4 (Effect Semantics).** The verification function $\text{check} : \mathcal{L}_E \times (\mathcal{A} \rightharpoonup \mathcal{V}) \to \{\text{satisfied}, \text{violated}(m)\}$ where $m$ is an error message:

$$
\begin{aligned}
\text{check}(\text{require}(\{a_1, \ldots, a_n\}), \nu) &=
  \begin{cases}
    \text{satisfied} & \text{if } \forall i : a_i \in \text{dom}(\nu) \\
    \text{violated}(m) & \text{otherwise}
  \end{cases} \\[1em]
\text{check}(\text{require\_any}(\{a_1, \ldots, a_n\}), \nu) &=
  \begin{cases}
    \text{satisfied} & \text{if } \exists i : a_i \in \text{dom}(\nu) \\
    \text{violated}(m) & \text{otherwise}
  \end{cases} \\[1em]
\text{check}(\text{forbid}(\{a_1, \ldots, a_n\}), \nu) &=
  \begin{cases}
    \text{satisfied} & \text{if } \forall i : a_i \notin \text{dom}(\nu) \\
    \text{violated}(m) & \text{otherwise}
  \end{cases} \\[1em]
\text{check}(e_1 \land e_2, \nu) &= \text{check}(e_1, \nu) \land \text{check}(e_2, \nu)
\end{aligned}
$$

### 3.3 Constraint Rules

**Definition 3.5 (Constraint Rule).** A *constraint rule* is a quadruple:
$$r = (\text{id}, c, e, m)$$
where:
- $\text{id} \in \Sigma^*$ is a unique identifier
- $c \in \mathcal{L}_C$ is the triggering condition
- $e \in \mathcal{L}_E$ is the effect to verify
- $m \in \Sigma^*$ is the custom error message (optional)

**Definition 3.6 (Rule Semantics).** A rule $r = (\text{id}, c, e, m)$ is *satisfied* by a valuation $\nu$, denoted $\nu \models r$, if and only if:
$$\llbracket c \rrbracket_\nu = \text{true} \implies \text{check}(e, \nu) = \text{satisfied}$$

Equivalently:
$$\nu \models r \iff \llbracket c \rrbracket_\nu = \text{false} \lor \text{check}(e, \nu) = \text{satisfied}$$

**Definition 3.7 (Constraint System).** A *constraint system* is a pair $\mathcal{S} = (\mathcal{A}, \mathcal{R})$ where:
- $\mathcal{A}$ is an argument schema
- $\mathcal{R} = \{r_1, \ldots, r_k\}$ is a finite set of rules

**Definition 3.8 (Valuation Validity).** A valuation $\nu$ is *valid* for a system $\mathcal{S} = (\mathcal{A}, \mathcal{R})$, denoted $\nu \models \mathcal{S}$, if and only if:
$$\forall r \in \mathcal{R} : \nu \models r$$

---

## 4. Constraint Taxonomy

### 4.1 Classification by Structure

We propose a hierarchical classification of constraints according to their logical structure:

```mermaid
graph TD
    Constraints --> Atomic
    Constraints --> Compound
    Constraints --> Hybrid
    
    Atomic --> Presence
    Atomic --> Value
    Atomic --> Cardinality
    
    Presence --> Req
    Presence --> Forb
    
    Value --> Equals["="]
    Value --> In["∈"]
    
    Cardinality --> MinMax["Min/Max"]
    
    Compound --> AND
    Compound --> OR
    
    Hybrid --> Conditional
    Hybrid --> Contextual
    
    Conditional --> IfThen["If-Then"]
    Conditional --> Chained
    
    Contextual --> MultiCond["Multi-cond"]
```

### 4.2 Atomic Constraints

#### 4.2.1 Presence Constraints

| Name | Formal Notation | Description |
|------|-----------------|-------------|
| Required | $\top \to \text{require}(a)$ | Argument $a$ must always be present |
| Forbidden | $\top \to \text{forbid}(a)$ | Argument $a$ must never be present |

#### 4.2.2 Value Constraints

| Name | Formal Notation | Description |
|------|-----------------|-------------|
| Fixed value | $\text{present}(a) \to \text{val}(a) = v$ | If present, $a$ must have value $v$ |
| Value in set | $\text{present}(a) \to \text{val}(a) \in S$ | If present, $a$ must be in $S$ |
| Bounded value | $\text{present}(a) \to \text{val}(a) \in [l, u]$ | If present, $a$ must be in the interval |

#### 4.2.3 Cardinality Constraints

| Name | Formal Notation | Description |
|------|-----------------|-------------|
| At least $k$ | $\text{dom}(\nu) \cap G \geq k$ | At least $k$ arguments from group $G$ |
| At most $k$ | $\text{dom}(\nu) \cap G \leq k$ | At most $k$ arguments from group $G$ |
| Exactly $k$ | $\text{dom}(\nu) \cap G = k$ | Exactly $k$ arguments from group $G$ |

### 4.3 Compound Constraints

#### 4.3.1 Classical Groups

These constraints are special cases of cardinality constraints on a group $G = \{a_1, \ldots, a_n\}$:

| Name | Cardinality | Equivalent Formula |
|------|-------------|--------------------|
| Mutual exclusion | $\leq 1$ | $\bigwedge_{i \neq j} \neg(\text{present}(a_i) \land \text{present}(a_j))$ |
| At least one | $\geq 1$ | $\bigvee_i \text{present}(a_i)$ |
| Co-occurrence | $= 0 \lor = n$ | $\bigwedge_i \text{present}(a_i) \lor \bigwedge_i \text{absent}(a_i)$ |
| Exactly one | $= 1$ | Mutual exclusion $\land$ At least one |

#### 4.3.2 Binary Dependencies

| Name | Notation | Formula |
|------|----------|--------|
| Requires | $a \to b$ | $\text{present}(a) \to \text{require}(b)$ |
| Conflict | $a \perp b$ | $\text{present}(a) \to \text{forbid}(b)$ |
| Symmetric conflict | $a \bot b$ | $(a \perp b) \land (b \perp a)$ |
| Implies | $a \Rightarrow b$ | $\text{present}(a) \to \text{present}(b)$ |

**Proposition 4.1.** Symmetric conflict is equivalent to mutual exclusion for two arguments:
$$a \bot b \iff \{a, b\} \text{ is mutually exclusive}$$

### 4.4 Conditional Constraints (Hybrid)

These constraints combine conditions on values with effects on presence:

| Name | Notation | Formula |
|------|----------|--------|
| Requires if value | $a{=}v \to b$ | $\text{val}(a) = v \to \text{require}(b)$ |
| Conflict if value | $a{=}v \perp b$ | $\text{val}(a) = v \to \text{forbid}(b)$ |
| Requires if in set | $a{\in}S \to b$ | $\text{val}(a) \in S \to \text{require}(b)$ |
| Requires if comparison | $a{<}n \to b$ | $\text{val}(a) < n \to \text{require}(b)$ |

#### 4.4.1 Generalization: Multi-Conditional Constraints

**Definition 4.1 (Multi-conditional constraint).** A multi-conditional constraint has the form:
$$\bigwedge_i \phi_i(a_i) \to \psi(B)$$
where $\phi_i$ are predicates on source arguments $a_i$ and $\psi$ is an effect on target set $B$.

**Examples:**
- $(a{=}v_1 \land b{=}v_2) \to \text{require}(c)$: If $a=v_1$ AND $b=v_2$, then $c$ required
- $(\text{present}(a) \land \text{val}(b) > 0) \to \text{forbid}(c)$: If $a$ present AND $b > 0$, then $c$ forbidden

### 4.5 UML Class Diagram of Constraints

```mermaid
classDiagram
    class Constraint {
        <<abstract>>
        +id: String
        +message: Optional~String~
        +isSatisfied(valuation: Valuation) Boolean
        +getViolationMessage(valuation: Valuation) String
    }
    
    class GroupConstraint {
        +members: Set~Arg~
        +kind: GroupKind
    }
    
    class BinaryConstraint {
        +source: Arg
        +target: Arg
        +kind: BinaryKind
    }
    
    class ConditionalConstraint {
        +condition: Condition
        +effect: Effect
    }
    
    class GroupKind {
        <<enumeration>>
        MutuallyExcl
        AtLeastOne
        CoOccurring
        ExactlyOne
    }
    
    class BinaryKind {
        <<enumeration>>
        Requires
        Conflicts
        Implies
    }
    
    Constraint <|-- GroupConstraint
    Constraint <|-- BinaryConstraint
    Constraint <|-- ConditionalConstraint
    GroupConstraint --> GroupKind
    BinaryConstraint --> BinaryKind
```

---

## 5. Decision Problems and Complexity

### 5.1 Decision Problems

We identify the fundamental decision problems associated with constraint systems:

**Problem 5.1 (VALIDATION).**
- *Input*: A system $\mathcal{S} = (\mathcal{A}, \mathcal{R})$ and a valuation $\nu$
- *Question*: Does $\nu \models \mathcal{S}$?

**Problem 5.2 (SATISFIABILITY).**
- *Input*: A system $\mathcal{S} = (\mathcal{A}, \mathcal{R})$
- *Question*: Does there exist a valuation $\nu$ such that $\nu \models \mathcal{S}$?

**Problem 5.3 (CONSISTENCY).**
- *Input*: A system $\mathcal{S} = (\mathcal{A}, \mathcal{R})$
- *Question*: Are the rules in $\mathcal{R}$ mutually consistent? (No logical contradiction)

**Problem 5.4 (COVERAGE).**
- *Input*: A system $\mathcal{S} = (\mathcal{A}, \mathcal{R})$
- *Question*: For every argument $a \in \mathcal{A}$, does there exist a valid valuation $\nu$ with $a \in \text{dom}(\nu)$?

**Problem 5.5 (REDUNDANCY).**
- *Input*: A system $\mathcal{S} = (\mathcal{A}, \mathcal{R})$ and a rule $r \in \mathcal{R}$
- *Question*: Is $\mathcal{R} \setminus \{r\}$ logically equivalent to $\mathcal{R}$?

### 5.2 Complexity Analysis

**Theorem 5.1 (VALIDATION Complexity).**
The VALIDATION problem is in $\mathbf{P}$.

*Proof.* For a fixed valuation $\nu$ and a system $\mathcal{S} = (\mathcal{A}, \mathcal{R})$:
1. Evaluating a condition $c \in \mathcal{L}_C$ takes $O(|c|)$
2. Verifying an effect $e \in \mathcal{L}_E$ takes $O(|e|)$
3. For each rule $r = (c, e)$, verifying $\nu \models r$ takes $O(|c| + |e|)$
4. Total: $O(|\mathcal{R}| \cdot \max_r(|r|))$, polynomial in input size. ∎

**Theorem 5.2 (SATISFIABILITY Complexity - general case).**
The SATISFIABILITY problem is $\mathbf{NP}$-complete in the general case.

*Proof (sketch).*
- *Membership in NP*: A candidate valuation $\nu$ can be verified in polynomial time (Theorem 5.1).
- *NP-hardness*: By reduction from SAT. Given a propositional formula $\phi = \bigwedge_i C_i$ over variables $\{x_1, \ldots, x_n\}$, construct:
  - Arguments: $\{a_1, \ldots, a_n\}$ of type $\texttt{Bool}$
  - For each clause $C_i = (l_1 \lor l_2 \lor l_3)$, create a rule $\top \to \text{require\_any}(\{a_j : x_j \in C_i\} \cup \{a_k : \neg x_k \in C_i\})$ with the appropriate condition on values.

This reduction preserves satisfiability. ∎

**Theorem 5.3 (SATISFIABILITY Complexity - tractable fragments).**
For the following fragments, SATISFIABILITY is in $\mathbf{P}$:
1. *Horn fragment*: Rules of the form $\bigwedge_i \text{present}(a_i) \to \text{require}(b)$
2. *2-SAT fragment*: Binary mutual exclusions and binary implications only
3. *Acyclic fragment*: Dependency graph without cycles

**Corollary 5.1.** For typical CLI use cases (mutual exclusions, simple dependencies), satisfiability is verifiable in polynomial time.

### 5.3 Summary Table

| Problem | Complexity (general) | Complexity (common fragments) |
|---------|---------------------|------------------------------|
| VALIDATION | $O(n \cdot m)$ | $O(n \cdot m)$ |
| SATISFIABILITY | NP-complete | P (Horn, 2-SAT, acyclic) |
| CONSISTENCY | coNP-complete | P (above fragments) |
| COVERAGE | $\Pi_2^P$-complete | NP (general), P (acyclic) |
| REDUNDANCY | coNP-complete | P (some fragments) |

where $n = |\mathcal{A}|$ and $m = |\mathcal{R}|$.

---

## 6. Desirable Properties of a Constraint System

### 6.1 Logical Properties

**Definition 6.1 (Consistency).** A system $\mathcal{S}$ is *consistent* if it admits at least one valid valuation:
$$\text{Coherent}(\mathcal{S}) \iff \exists \nu : \nu \models \mathcal{S}$$

**Definition 6.2 (Non-triviality).** A system $\mathcal{S}$ is *non-trivial* if the empty valuation is not the only valid valuation:
$$\text{NonTrivial}(\mathcal{S}) \iff \exists \nu : \nu \models \mathcal{S} \land \text{dom}(\nu) \neq \emptyset$$

**Definition 6.3 (Minimality).** A system $\mathcal{S} = (\mathcal{A}, \mathcal{R})$ is *minimal* if no rule is redundant:
$$\text{Minimal}(\mathcal{S}) \iff \forall r \in \mathcal{R} : \mathcal{R} \not\equiv \mathcal{R} \setminus \{r\}$$

**Definition 6.4 (Monotonicity).** A rule $r$ is *monotone* if adding arguments can only satisfy (and not violate) the rule:
$$\nu \models r \land \nu \subseteq \nu' \implies \nu' \models r$$

**Proposition 6.1.** Rules of type `require` are not monotone, while rules of type `forbid` are.

### 6.2 Structural Properties

**Definition 6.5 (Dependency Graph).** The *dependency graph* of a system $\mathcal{S}$ is the directed graph $G = (\mathcal{A}, E)$ where:
$$(a, b) \in E \iff \exists r \in \mathcal{R} : a \text{ appears in the condition of } r \text{ and } b \text{ appears in the effect}$$

**Definition 6.6 (Acyclicity).** A system is *acyclic* if its dependency graph is a DAG.

**Proposition 6.2.** For acyclic systems, there exists an argument evaluation order guaranteeing single-pass validation.

### 6.3 Completeness Properties

**Definition 6.7 (Message Completeness).** A system is *message-complete* if every violation can be explained to the user in an actionable manner:
$$\forall r \in \mathcal{R}, \forall \nu : \nu \not\models r \implies \text{message}(r, \nu) \text{ indicates how to fix}$$

---

## 7. State of the Art: Existing Approaches

### 7.1 Comparative Analysis of CLI Frameworks

| Framework | Language | Approach | Expressiveness | Limitations |
|-----------|----------|----------|----------------|-------------|
| **clap** | Rust | Attributes + Builder | Medium | No value conditions |
| **argparse** | Python | mutually_exclusive groups | Low | Groups only |
| **cobra** | Go | Custom hooks | High (via code) | Not declarative |
| **click** | Python | Decorators | Medium | Manual callbacks |
| **commander.js** | JS | Conflicts/implications | Low | Binary only |
| **System.CommandLine** | C# | Validators | High | Verbose |

### 7.2 Related Formal Models

#### 7.2.1 Feature Models (Software Product Lines)

*Feature models* in Software Product Line Engineering share structural similarities:

| FM Concept | CLI Equivalent |
|------------|----------------|
| Mandatory feature | Required argument |
| Optional feature | Optional argument |
| Alternative (XOR) | Mutual exclusion |
| Or-group | At least one |
| Requires | Dependency |
| Excludes | Conflict |

**Key difference**: Feature models support hierarchy (parent-child), absent in flat CLI schemas.

#### 7.2.2 Constraint Satisfaction Problems (CSP)

A CLI constraint system can be viewed as a CSP where:
- Variables = Arguments
- Domains = $\{\bot\} \cup \text{Type}(a)$
- Constraints = Rules $\mathcal{R}$

CSP solvers (constraint propagation, backtracking) could be used for SATISFIABILITY.

#### 7.2.3 Answer Set Programming (ASP)

CLI constraint rules correspond naturally to ASP rules:
```prolog
% Mutual exclusion
:- present(verbose), present(quiet).

% Dependency
required(output_file) :- present(compress).

% Conditional
required(username) :- value(auth_method, basic).
required(password) :- value(auth_method, basic).
```

---

## 8. Evaluation Criteria for API Design

### 8.1 Expressiveness Criteria

| Criterion | Description | Metric |
|-----------|-------------|--------|
| **E1. Coverage** | Percentage of expressible use cases | % of taxonomy §4 supported |
| **E2. Composability** | Ability to combine conditions | AND/OR/NOT support |
| **E3. Conditionality** | Value-based rules | Supported operators ($=$, $\in$, $<$, etc.) |
| **E4. Extensibility** | Adding new conditions/effects | Available extension points |

### 8.2 Ergonomics Criteria

| Criterion | Description | Metric |
|-----------|-------------|--------|
| **U1. Conciseness** | Characters/lines to express a rule | Average LOC per rule |
| **U2. Readability** | Code comprehensibility | Subjective scale 1-5 |
| **U3. Discoverability** | Ease of finding features | IDE/docs coverage |
| **U4. Consistency** | API uniformity | Number of distinct concepts |
| **U5. Locality** | Proximity of argument definition / constraints | Lines of separation |

### 8.3 Technical Criteria

| Criterion | Description | Metric |
|-----------|-------------|--------|
| **T1. Type-safety** | Errors detected at compile time | % compile-time errors |
| **T2. Performance** | Validation time | O(?) |
| **T3. Error messages** | Diagnostic quality | Actionability |
| **T4. Introspection** | Programmatic access to rules | Reflection API |
| **T5. Verifiability** | Contradiction detection | Static analysis possible |

### 8.4 Trade-off Matrix

```mermaid
quadrantChart
    title Trade-off Matrix
    x-axis Expressiveness --> Simplicity
    y-axis Type-safety --> Flexibility
    quadrant-1 High Simplicity, High Flexibility
    quadrant-2 High Expressiveness, High Flexibility
    quadrant-3 High Expressiveness, High Type-safety
    quadrant-4 High Simplicity, High Type-safety
    Optimal Zone: [0.5, 0.5]
```

---

## 9. Open Questions

### 9.1 Theoretical Questions

**Q1.** Is there a precise characterization of the maximal fragment guaranteeing polynomial-time SATISFIABILITY?

**Q2.** Can we define a notion of "normalization" for constraint systems that preserves semantics while minimizing size?

**Q3.** What is the complexity of automatic test case generation covering all rules?

### 9.2 Design Questions

**Q4.** How to balance local (argument-level) vs global (system-level) constraint declaration?

**Q5.** Should we support "soft" constraints (warnings) in addition to "hard" constraints (errors)?

**Q6.** How to integrate constraint validation with help generation (automatic documentation of relationships)?

**Q7.** What level of static verification is achievable and desirable (compile-time contradiction detection)?

### 9.3 Implementation Questions

**Q8.** How to efficiently represent constraints to minimize memory footprint?

**Q9.** Is it relevant to use a SAT/SMT solver for consistency verification?

**Q10.** How to manage rule evaluation order for optimal error messages?

---

## 10. Conclusion

This document has established a formal framework for the problem of validating relational constraints between CLI arguments. The main contributions are:

1. **A mathematical model** based on extended propositional logic, enabling compositional expression of conditions and effects.

2. **An exhaustive taxonomy** classifying constraints into atomic, compound, and hybrid, with formal equivalences between common constructs.

3. **A complexity analysis** showing that validation is polynomial, while general satisfiability is NP-complete (but tractable for common fragments).

4. **Multidimensional evaluation criteria** to guide the design of an API balancing expressiveness, ergonomics, and safety.

This work lays the foundations for designing a constraint system that is both theoretically grounded and practically usable.

---

## References

[1] D. Batory, "Feature Models, Grammars, and Propositional Formulas," *SPLC 2005*.

[2] K. Czarnecki, U. Eisenecker, "Generative Programming: Methods, Tools, and Applications," Addison-Wesley, 2000.

[3] A. Van Gelder, "The Alternating Fixpoint of Logic Programs with Negation," *PODS 1989*.

[4] M. Gelfond, V. Lifschitz, "The Stable Model Semantics for Logic Programming," *ICLP 1988*.

[5] POSIX.1-2017, "Shell Command Language," IEEE Std 1003.1-2017.

---

## Appendix A: Notation

| Symbol | Meaning |
|--------|----------|
| $\mathcal{A}$ | Argument schema |
| $\mathcal{R}$ | Rule set |
| $\nu$ | Valuation |
| $\text{dom}(\nu)$ | Domain of valuation |
| $\llbracket c \rrbracket_\nu$ | Evaluation of condition $c$ under $\nu$ |
| $\nu \models r$ | Valuation $\nu$ satisfies rule $r$ |
| $\mathcal{L}_C$ | Condition language |
| $\mathcal{L}_E$ | Effect language |
| $\top$ / $\bot$ | True / False |
| $\land$ / $\lor$ / $\neg$ | Conjunction / Disjunction / Negation |

---

## Appendix B: Formalized Examples

### B.1 Mutual Exclusion `--verbose` / `--quiet`

$$r_1 = (\text{"mutex-vq"}, \top, \text{forbid\_if\_both}(\text{verbose}, \text{quiet}), \text{"Cannot use both"})$$

Expanded equivalent:
$$r_1 = (\text{"mutex-vq"}, \text{present(verbose)} \land \text{present(quiet)}, \bot, \text{"Cannot use both"})$$

### B.2 Basic Authentication

$$r_2 = (\text{"basic-auth"}, \text{val(auth-method)} = \text{"basic"}, \text{require}(\{\text{username}, \text{password}\}), \text{"Basic auth needs credentials"})$$

### B.3 Age Restriction

$$r_3 = (\text{"age-nightclub"}, \text{val(age)} < 18 \land \text{present(nightclub)}, \bot, \text{"Must be 18+"})$$

---

*Document version 1.0 — January 2026*
