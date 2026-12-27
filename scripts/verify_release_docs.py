"""Check the installation guide and latest changelog entry against this release."""
import json
import re
from pathlib import Path


def verify(root):
    manifest = (root / "moon.mod").read_text(encoding="utf-8")
    readme = (root / "README.md").read_text(encoding="utf-8")
    module = re.search(r'^name\s*=\s*"([^"\n]+)"', manifest, re.M).group(1)
    version = re.search(r'^version\s*=\s*"([^"\n]+)"', manifest, re.M).group(1)
    installed = re.findall(r"^moon add " + re.escape(module) + r"@([^\s]+)$", readme, re.M)
    if installed != [version]:
        raise ValueError("README install version differs from module release")
    if "版本 `" + version + "`" not in readme:
        raise ValueError("README release description differs from manifest")
    changelog = (root / "CHANGELOG.md").read_text(encoding="utf-8")
    latest = re.search(r"^## (\S+)", changelog, re.M)
    if not latest or latest.group(1) != version:
        raise ValueError("Latest CHANGELOG version differs from manifest")
    example_package = (root / "tools/readme/moon.pkg").read_text(encoding="utf-8")
    snippets = re.findall(r"^```moonbit\n(.*?)^```", readme, re.M | re.S)
    if not snippets or snippets[0].strip() != example_package.strip():
        raise ValueError("README moon.pkg differs from the compiled quickstart")
    return {"module": module, "version": version, "readme_version_consistent": True}


if __name__ == "__main__":
    print(json.dumps(verify(Path(__file__).resolve().parents[1])))
