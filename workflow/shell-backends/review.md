VERDICT: SHIPS (blocking findings: 0)

{
  "reviewer": "pi/gpt-5.6-terra",
  "target": "e777999..523b46d",
  "verdict": "ships",
  "findings": [
    {
      "id": "F1",
      "priority": "P1",
      "confidence": "high",
      "category": "correctness",
      "file": "libs/cli/src/aclida-cli-commands-root_command.adb:7577",
      "statement": "`completion` without a positional does not dynamically list registered backends when shell detection succeeds, contrary to llr_20_shell.45.",
      "evidence": "The no-selector branch calls Detect_Shell and, for a detected shell, emits only that backend's script; Registered_Shell_Selectors is used only in the Not_Detected diagnostic. With SHELL=/bin/zsh, `examples/custom_shell/bin/custom_shell completion` exits 0 and writes the Zsh script (1165 stdout bytes), not the built-ins-plus-nu listing claimed by the example README. The only purported listing test clears every probe first (aclida_shell_backend_tests.adb:779) and then accepts names merely appearing in stdout+stderr (lines 782-794), so it covers only the failure diagnostic rather than this successful-detection branch.",
      "suggested_fix": "Make the no-positional completion path render the registry-derived listing as llr_20_shell.45 requires, or obtain a recorded human requirement decision that narrows .45 to the no-detection diagnostic and update the LLR and example accordingly."
    },
    {
      "id": "F2",
      "priority": "P2",
      "confidence": "high",
      "category": "tests",
      "file": "libs/cli/tests/src/aclida_shell_backend_tests.adb:928",
      "statement": "The registered-backend IR test does not assert the required dynamic `acceptedValues` array, so llr_20_shell.47's principal IR outcome can regress while the test stays green.",
      "evidence": "Test_IR_AcceptedValues_Includes_Registered checks only x-aclida-allowed (lines 943-946). The companion test also checks the generic description text (lines 963-971), while the default test only checks that an acceptedValues key exists. None verifies that `toy` and `t` occur in acceptedValues or that the registered value's description is associated with that array entry.",
      "suggested_fix": "Parse or precisely assert the completion positional's acceptedValues and descriptions for the default registry and for the toy/t registration."
    },
    {
      "id": "F3",
      "priority": "P3",
      "confidence": "high",
      "category": "style",
      "file": "libs/cli/src/aclida-cli-completion-shells-backend.ads:117",
      "statement": "The prove-task public API changes Nullable_Shell_Backend_Access from the A67-approved mutable `access all` shape to `access constant`, without recording that design change in ADR-0038 or the technical specification.",
      "evidence": "The approved API in docs/tech-specs/shell-backends.md §4.1 declares `access all Shell_Backend'Class`; the shipped declaration is `access constant Shell_Backend'Class`. The custom_shell example compiles using Nu'Access (custom_shell_handler.ads:124), so ordinary application registration is not broken. It does deliberately prevent an application from using a lookup/Element handle to mutate a backend, but all backend primitives are functions and the registry is specified as non-owning; this is therefore a sensible restriction rather than a demonstrated runtime incompatibility.",
      "suggested_fix": "Record the intentional access-constant public contract in the accepted ADR/technical specification (or restore the approved access mode if mutable handles were intended)."
    },
    {
      "id": "F4",
      "priority": "P3",
      "confidence": "high",
      "category": "spark",
      "file": "libs/cli/src/aclida-cli-completion-shells-registry.ads:169",
      "statement": "Element's prove-task Pre'Class change is an unrecorded deviation from the A67/API sketch, but it neither breaks valid application calls nor exposes a demonstrated AoRTE failure.",
      "evidence": "The approved sketch used `Pre => Index <= Length (Registry)`; the implementation uses `Pre'Class =>` the same predicate. For a caller respecting that predicate, Element indexes a private vector populated only by Register with the non-null Shell_Backend_Access subtype (registry.adb:100-139), so neither the vector Element precondition nor the null exclusion can fail at runtime. The remaining Register and Generate_Install_Instructions proof obligations are likewise bounded-string/container obligations: a normal contract-respecting caller has no path to a null handle or an invalid index. To prove them rather than merely rely on encapsulation, SPARK needs a model/type invariant tying every vector handle to non-null plus preservation by Append, and explicit maximum-length/preconditions (or lemmas) for Name, aliases, Display_Name, Usage_Example and App_Name before each String_Type concatenation.",
      "suggested_fix": "Document the Pre'Class necessity in the API decision and add the stated representation/length contracts or proof lemmas if full discharge of these AoRTE obligations is required."
    }
  ]
}
