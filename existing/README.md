# Existing Resources for Aclida Framework Development

This directory contains symlinks to historical resources, implementations, and research materials that document the evolution of the Aclida CLI framework project. These resources are essential for understanding the project's development journey, design decisions, and current state.

## Directory Overview

### 📁 `aclida-ai-tests/` - Most Advanced Implementation
**Status**: Most recent and advanced implementation (several months old)  
**SPARK Compliance**: Not fully SPARK-compliant, but functional  
**Purpose**: Working prototype with real code to study

This is the **most advanced implementation** of the Aclida framework achieved using LLM assistance. While not fully SPARK-compliant, it represents the most complete working version and provides:

- **Working source code** (`src/`) - 25 Ada files with actual implementations
- **Comprehensive examples** (`examples/`) - 22 example applications demonstrating usage
- **Test suite** (`tests/`) - 22 test files
- **Project documentation** - README, project plan, TODO list
- **Development tools** (`tools/`) - Git hooks, scripts, utilities
- **AI prompts** (`prompts/`) - 13 prompt files documenting LLM interactions (YOU SHALL NEVER READ THIS)
- **Build configuration** - Alire integration (`alire.toml`, `aclida.gpr`)

**Key files to review**:
- `README.md` - Project structure and usage
- `project-plan.md` - Development roadmap and planning
- `TODO.md` - Outstanding tasks
- `PROMPT.md` - Initial project prompt
- `src/` - Actual Ada implementation to understand current state

### 📁 `aclida-spark/` - SPARK-Focused Specifications
**Status**: Older boilerplate (Nov 2024), may not align with current requirements  
**SPARK Compliance**: Designed for SPARK formal verification  
**Purpose**: Comprehensive specifications and architectural documentation

Contains detailed specifications and architectural documents for a SPARK-compliant version:

**Core specification documents** (read in order):
1. `00_product_requirements_document.md` (2025-11-21) - Product requirements
2. `01_analyse_comparative.md` (2025-11-17) - Comparative analysis of 5 CLI frameworks
3. `02_architecture_globale.md` (2025-11-19) - Global architecture and package hierarchy
4. `03_specifications_modules.md` (2025-11-18) - Detailed module specifications with Ada code
5. `04_api_utilisateur.md` (2025-11-18) - User API and usage guide
6. `05_plan_implementation.md` (2025-11-19) - Implementation plan in 7 phases
7. `06_addendum_ameliorations.md` (2025-11-04) - Improvements and modernization proposals
8. `06_addendum_features.md` (2025-11-21) - Additional feature proposals

**Additional documents**:
- `ACTIONS_REQUISES.md` (2025-11-04) - Action plan for modernization
- `README.md` (2025-11-18) - Overview of specifications

**Note**: Check document dates and frontmatter to understand the thinking process evolution. Earlier documents (Nov 4) represent initial thinking, while later documents (Nov 21) show refined specifications.

### 📁 `chat-history/` - Historical Conversations
**Purpose**: LLM conversation exports documenting design discussions

Contains exported chat conversations from Claude and Gemini that document the thinking process and design decisions:

**Claude conversations**:
- `Claude-Architecture d'un framework de gestion de ligne de commande.md` (Created: 2025-12-03) - Framework architecture discussion
- `Claude-Building a CLI Library for a Programming Language.md` (Created: 2025-04-13) - General CLI library design
- `Claude-CLI Help Command in Cobra and Clap.md` (Created: 2025-06-30) - Help command analysis
- `Claude-Comparison of CLI Frameworks.md` (Created: 2025-03-25) - Framework comparison
- `Claude-Documentation et spécifications pour développer une librairie.md` (Created: 2025-12-03) - Documentation and specifications
- `Claude-Variadic Command Line Arguments.md` (Created: 2025-06-25) - Variadic arguments discussion
- `Claude-Product Requirements Document_ AdaCLI Framework.pdf` (Created: 2025-12-03) - PRD document

**Gemini conversations**:
- `gemini - CLI Framework Features.md` - Feature analysis
- `gemini CLI Framework.md` - General framework discussion

**Usage**: Look for `**Created:**` timestamps in markdown files to understand chronological order. These conversations show the evolution of ideas and design decisions over time.

### 📁 `frameworks/` - Reference Framework Source Code
**Purpose**: Source code from established CLI frameworks for reference

Contains actual source code from 5 major CLI frameworks analyzed for Aclida:

- **`clap/`** (Rust) - 587 files - Builder + Derive API
- **`click/`** (Python) - 139 files - Decorator API  
- **`cobra/`** (Go) - 64 files - Builder API
- **`optparse-applicative/`** (Haskell) - 62 files - Applicative API
- **`picocli/`** (Java) - 1440 files - Annotation API

**Analysis documents**:
- `clap_analysis.md` - Clap framework analysis
- `click_analysis.md` - Click framework analysis
- `cobra_analysis.md` - Cobra framework analysis
- `optparse_applicative_analysis.md` - Optparse-applicative analysis
- `picocli_analysis.md` - Picocli framework analysis

**Usage**: Reference these when implementing specific features or understanding design patterns from established frameworks.

### 📁 `frameworks-analysis/` - Comprehensive Feature Analysis
**Purpose**: Deep analysis of 192 features across 5 frameworks

Contains the most comprehensive analysis of CLI framework features:

**Core analysis documents** (read in order):
1. `00_ARCHITECTURE_NOTE.md` - **Read this first** - Explains Aclida's modular structure
2. `01_feature_matrix.md` - Comparison matrix of all 192 features
3. `02_feature_catalog.md` - Detailed descriptions (5,400+ lines, 135KB)
4. `03_unique_innovations.md` - Framework-specific innovations
5. `04_formal_proof_candidates.md` - SPARK verification opportunities
6. `05_implementation_priority.md` - Phased roadmap for `aclida_cli`
7. `06_api_design_patterns.md` - API design recommendations

**Data files**:
- `deep_analysis.json` (1.2MB) - Complete analysis data
- `frameworks_data.json` (5.7KB) - Framework metadata
- `raw_features.json` (2.5MB) - Raw feature extraction
- `raw_*/` directories - Raw documentation from each framework

**Statistics**:
- 5 frameworks analyzed
- 156 documentation files processed
- 1,746 code examples extracted
- 192 distinct features cataloged
- ~6,000 lines of analysis

**Usage**: This is the **foundation for requirements and architecture**. Use for PRD, technical specifications, and implementation planning.

### 📄 `old-aclida-prd.md` - Historical PRD
**Date**: December 23, 2025  
**Purpose**: Earlier version of Product Requirements Document

Symlink to an older PRD version. Compare with current requirements to understand evolution.

### 📊 `genstring/` - Generic Strings Library

Contains the generic string library implementation, that Aclida will use as inspiration to abstract string handling in its core components.

**Files**:
- `generic_strings.ads` - Core generic string definitions
- `generic_string_utils.ads/adb` - Utility functions for string operations
- `string_instance.ads` - String instantiation
- `wide_string_instance.ads` - Wide_Unbounded_String instantiation  
- `wide_wide_string_instance.ads` - Wide_Wide_Unbounded_String instantiation
- `vss_string_instance.ads` - VSS Virtual_String instantiation
- `uxstring_instance.ads` - UXString instantiation

---

## How to Use These Resources

### For Understanding Project History
1. Start with `chat-history/` - Read conversations chronologically (check `**Created:**` dates)
2. Review `aclida-spark/` documents in order (00 → 06) - Note the dates to see thinking evolution
3. Check `old-aclida-prd.md` vs current requirements

### For Implementation Reference
1. **Current state**: Explore `aclida-ai-tests/src/` for working code
2. **Architecture**: Read `frameworks-analysis/00_ARCHITECTURE_NOTE.md` first
3. **Features**: Use `frameworks-analysis/02_feature_catalog.md` for detailed feature descriptions
4. **Reference implementations**: Check `frameworks/` for specific framework patterns

### For Design Decisions
1. **Feature comparison**: `frameworks-analysis/01_feature_matrix.md`
2. **Unique patterns**: `frameworks-analysis/03_unique_innovations.md`
3. **SPARK considerations**: `frameworks-analysis/04_formal_proof_candidates.md`
4. **API design**: `frameworks-analysis/06_api_design_patterns.md`

### For Requirements and Planning
1. **Comprehensive analysis**: `frameworks-analysis/` (start with README.md)
2. **SPARK specifications**: `aclida-spark/` documents (check dates for evolution)
3. **Implementation phases**: `frameworks-analysis/05_implementation_priority.md`
4. **Working prototype**: `aclida-ai-tests/` for practical reference

---

## Important Notes

### About `aclida-ai-tests`
- **Most complete working implementation** available
- Not fully SPARK-compliant but demonstrates practical patterns
- Use as reference for "what works" vs "what's theoretically ideal"
- Contains valuable examples and test cases

### About `aclida-spark`
- **Older specifications** (Nov 2024) - may not reflect current requirements
- Highly detailed SPARK-focused design
- Check document dates to understand evolution of thinking
- Some concepts may be superseded by newer analysis

### About Document Dates
- **Earlier dates** (Nov 4, 2024) = initial exploration
- **Mid dates** (Nov 17-19, 2024) = refined specifications  
- **Later dates** (Nov 21, 2024) = final specifications
- **Recent dates** (Dec 2025) = latest discussions

Use dates to understand which documents represent current thinking vs historical exploration.

### About Framework Analysis
The `frameworks-analysis/` directory represents the **most comprehensive and recent** analysis (6,000+ lines, 192 features). This should be the **primary reference** for:
- Feature requirements
- API design patterns
- Implementation priorities
- SPARK verification strategies

---

## Quick Reference

| Resource | Best For | Status |
|----------|----------|--------|
| `aclida-ai-tests/` | Working code, examples, practical patterns | Most advanced, not SPARK-compliant |
| `aclida-spark/` | SPARK specifications, formal architecture | Older, may not align with current requirements |
| `frameworks-analysis/` | Comprehensive feature analysis, requirements | Most complete and recent analysis |
| `frameworks/` | Reference implementations, specific patterns | Source code from 5 major frameworks |
| `chat-history/` | Design discussions, decision rationale | Historical conversations (Dec 2025) |
| `old-aclida-prd.md` | Historical requirements | Superseded by newer documents |

---

## Related Documentation

For current project documentation, see the parent directory:
- `../README.md` - Current Aclida project overview
- `../docs/` - Current requirements and architecture
- `../STATUS.md` - Current project status
- `../ROADMAP.md` - Development roadmap

---

**Last Updated**: December 24, 2025
