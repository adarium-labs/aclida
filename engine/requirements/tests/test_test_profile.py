"""Tests for the configurable test-routine profile (Aclida extension, engine/ACLIDA-CHANGES.md)."""

from __future__ import annotations

from pathlib import Path
from typing import Any

from inventory_fixture import gnattest_routine, package, write_inventory

from reqs.ada_tests import TestSet
from reqs.checks.trace import Layer, _config_diagnostics, load_chain
from reqs.code_inventory import Inventory

FILE = "libs/cli/tests/src/aclida_exit_code_tests.adb"
AUNIT_PATTERN = r"^(AUnit\.Test_Cases\.Test_Case'Class|\w+_Test)$"


def _routine(name: str, type_: str, *, line: int, mode: str = "in out") -> dict[str, Any]:
    return gnattest_routine(
        name,
        FILE,
        line=line,
        covers=["llr_1_cli_commands.1"],
        parameters=[{"name": "T", "mode": mode, "type": type_}],
    )


def _load(tmp_path: Path, pattern: str | None, *routines: dict[str, Any]) -> TestSet:
    path = write_inventory(
        tmp_path / "test_inventory.json",
        packages=[package("Aclida_Exit_Code_Tests", subprograms=list(routines))],
    )
    inventory = Inventory.model_validate_json(path.read_text(encoding="utf-8"))
    tests, diags = TestSet.from_inventory(inventory, path, pattern)
    assert diags == []
    return tests


def test_default_profile_is_gnattest_test(tmp_path: Path) -> None:
    """Without a pattern only `in out Test` bodies are nodes, as upstream."""
    tests = _load(
        tmp_path,
        None,
        _routine("Test_A", "Test", line=10),
        _routine("Test_B", "AUnit.Test_Cases.Test_Case'Class", line=20),
    )
    assert set(tests.nodes) == {"aclida_exit_code_tests.Test_A"}


def test_pattern_admits_aunit_profiles(tmp_path: Path) -> None:
    """The chain's regex selects the AUnit class-wide and fixture profiles."""
    tests = _load(
        tmp_path,
        AUNIT_PATTERN,
        _routine("Test_A", "Test", line=10),
        _routine("Test_B", "AUnit.Test_Cases.Test_Case'Class", line=20),
        _routine("Test_C", "Lexer_Test", line=30),
        _routine("Test_D", "Integer", line=40),
    )
    assert set(tests.nodes) == {
        "aclida_exit_code_tests.Test_B",
        "aclida_exit_code_tests.Test_C",
    }


def test_mode_stays_in_out(tmp_path: Path) -> None:
    """The pattern governs the type only; the mode is fixed by the profile."""
    tests = _load(tmp_path, AUNIT_PATTERN, _routine("Test_A", "Lexer_Test", line=10, mode="in"))
    assert tests.nodes == {}


def test_config_rejects_pattern_on_other_kinds() -> None:
    """A pattern on a non-test layer would select nothing: E-TRACE-CONFIG."""
    layers = [
        Layer(name="HLR", kind="requirement-yaml", path=Path("hlr")),
        Layer(name="LLR", kind="requirement-yaml", path=Path("llr"), test_type_pattern="^Test$"),
    ]
    assert any("test_type_pattern" in d.message for d in _config_diagnostics(layers))


def test_config_rejects_invalid_regex() -> None:
    """An unparsable pattern is reported, not left to fail at load time."""
    layers = [
        Layer(name="LLR", kind="requirement-yaml", path=Path("llr")),
        Layer(
            name="TEST",
            kind="ada-tests",
            path=Path("t.json"),
            method="test",
            test_type_pattern="(",
        ),
    ]
    assert any("not a valid regex" in d.message for d in _config_diagnostics(layers))


def test_chain_key_is_known(tmp_path: Path) -> None:
    """`test_type_pattern` is a recognised chain key, not an unknown one."""
    chain = tmp_path / "chain.yaml"
    chain.write_text(
        "layers:\n"
        "  - name: LLR\n    kind: requirement-yaml\n    path: llr\n"
        "  - name: TEST\n    kind: ada-tests\n    path: t.json\n    method: test\n"
        "    test_type_pattern: '^Test$'\n",
        encoding="utf-8",
    )
    layers = load_chain(chain)
    assert layers[1].test_type_pattern == "^Test$"
    assert layers[1].unknown_keys == ()
    assert _config_diagnostics(layers) == []
