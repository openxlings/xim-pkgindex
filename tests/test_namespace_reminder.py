"""The reminder that a new community or third-party package carries `namespace`
(docs/specs/distribution-policy.md, X1). It warns and never fails a change."""
import importlib.util
import pathlib

import pytest

SCRIPT = pathlib.Path(__file__).resolve().parents[1] / ".github" / "scripts" / "check-namespace-reminder.py"
spec = importlib.util.spec_from_file_location("check_namespace_reminder", SCRIPT)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)

OWNERS = module.official_owners()


def recipe(repo, namespace=None):
    head = f'    namespace = "{namespace}",\n' if namespace else ""
    return f'package = {{\n{head}    name = "demo",\n    repo = "{repo}",\n}}\n\nfunction install() end\n'


@pytest.mark.static
def test_the_owner_list_is_read_without_case():
    assert {"openxlings", "sunrisepeak", "meng-engine", "luban-os"} <= OWNERS
    assert module.reminder(recipe("https://github.com/Sunrisepeak/demo"), OWNERS) is None


@pytest.mark.static
def test_a_third_party_package_without_namespace_is_reminded():
    text = module.reminder(recipe("https://github.com/acme/demo"), OWNERS)
    assert text and "acme" in text


@pytest.mark.static
def test_a_namespaced_package_is_not():
    assert module.reminder(recipe("https://github.com/acme/demo", "acme"), OWNERS) is None


@pytest.mark.static
def test_a_namespace_inside_a_hook_is_not_the_packages():
    text = recipe("https://github.com/acme/demo") + 'local x = {\n    namespace = "config",\n}\n'
    assert module.reminder(text, OWNERS)
