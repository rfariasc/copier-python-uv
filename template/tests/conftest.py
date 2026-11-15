"""Shared test setup.

`_isolate` runs for every test so that no test can read or write the real user
environment: the XDG config, data, cache and state folders point into the test's own
temporary directory. Add the project's own paths here (a data-dir environment
variable, a config file location) as soon as the code reads one. A test that once
writes real data is how this fixture usually gets added; better to have it first.
"""

from __future__ import annotations

from pathlib import Path

import pytest


@pytest.fixture(autouse=True)
def _isolate(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    for name in ("XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME", "XDG_STATE_HOME"):
        monkeypatch.setenv(name, str(tmp_path / name.lower()))
    # A moved XDG_CONFIG_HOME hides git's global identity; tests that commit need one.
    for name, value in (
        ("GIT_AUTHOR_NAME", "Test"),
        ("GIT_AUTHOR_EMAIL", "test@example.com"),
        ("GIT_COMMITTER_NAME", "Test"),
        ("GIT_COMMITTER_EMAIL", "test@example.com"),
    ):
        monkeypatch.setenv(name, value)
