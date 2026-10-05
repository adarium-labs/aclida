"""Tests for the project-defined ``meta`` map (Aclida extension, engine/ACLIDA-CHANGES.md)."""

from __future__ import annotations

from typing import TYPE_CHECKING

from reqs.checks.schema import validate_paths

if TYPE_CHECKING:
    from pathlib import Path

HLR = """\
meta:
  legacy_file: docs/requirements/02-functional/cli/exit-codes.sdoc
description:
  1:
    text: The framework shall allow an application to declare named exit codes.
    source:
      - CONOPS §4.2
    meta:
      legacy: [REQ-EXIT-001]
      priority: must
      status: implemented
"""


def _write(tmp_path: Path, name: str, text: str) -> Path:
    path = tmp_path / name
    path.write_text(text, encoding="utf-8")
    return path


def _codes(path: Path) -> set[str]:
    return {d.code for d in validate_paths([path]) if d.level == "error"}


def test_meta_accepted_on_statement_and_container(tmp_path: Path) -> None:
    """A `meta` map of strings / string lists validates on both levels."""
    assert _codes(_write(tmp_path, "hlr_meta_ok.yaml", HLR)) == set()


def test_meta_null_value_rejected(tmp_path: Path) -> None:
    """An explicit null is not a value for any key of the format, `meta` included."""
    text = HLR.replace("status: implemented", "status: null")
    assert "E-SCHEMA" in _codes(_write(tmp_path, "hlr_meta_null.yaml", text))


def test_meta_non_string_value_rejected(tmp_path: Path) -> None:
    """Values are strings or string lists; strict mode coerces nothing."""
    text = HLR.replace("priority: must", "priority: 3")
    assert "E-SCHEMA" in _codes(_write(tmp_path, "hlr_meta_int.yaml", text))


def test_empty_meta_rejected(tmp_path: Path) -> None:
    """An empty map says nothing; omit the key instead."""
    text = HLR.replace(
        "meta:\n  legacy_file: docs/requirements/02-functional/cli/exit-codes.sdoc\n", "meta: {}\n"
    )
    assert "E-SCHEMA" in _codes(_write(tmp_path, "hlr_meta_empty.yaml", text))
