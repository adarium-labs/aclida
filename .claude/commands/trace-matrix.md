---
description: Generate the bidirectional traceability matrix (requirements ↔ code ↔ tests)
allowed-tools: Bash, Read
---

# Traceability Matrix Generator

Generate the traceability matrix showing coverage of StrictDoc requirements by Ada specs, implementations, and tests.

## Steps

1. **Run the matrix script**:
   ```bash
   cd /Volumes/Data/programmation/Ada/Ada_CLI_Framework/project/aclida && ./tools/generate_trace_matrix.sh
   ```

2. **Display the results**:
   Read and present `output/traceability-matrix.md` to the user. Highlight:
   - Requirements with **No coverage** (missing `@relation()` tags)
   - Requirements with **Spec only** (tests needed)
   - Requirements with **Test only** (orphan tests — spec annotation missing)
   - Any requirements still in **Draft** status

3. If the user asks for details, read the CSV at `output/traceability-matrix.csv` for machine-parseable data.
