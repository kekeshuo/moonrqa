"""Exercise the public package boundary, including expected compile failures.

Creates only an isolated temporary module snapshot, with no registry/token use.
A nonzero exit alone is NOT sufficient: each negative probe must contain the
specific field-access or read-only-type diagnostic, after a positive control.
Python 3.8+, standard library only. All production source is copied unchanged.
"""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile


def verify(root, target):
    with tempfile.TemporaryDirectory(prefix="moonrqa-ownership-") as directory:
        sandbox = Path(directory)
        for name in ("moon.mod", "moon.pkg"):
            shutil.copyfile(str(root / name), str(sandbox / name))
        for source in root.glob("*.mbt"):
            if not source.name.endswith(("_test.mbt", "_wbtest.mbt")):
                shutil.copyfile(str(source), str(sandbox / source.name))
        consumer = sandbox / "consumer"
        consumer.mkdir()
        for name in ("moon.pkg", "main.mbt"):
            shutil.copyfile(str(root / "tools" / "ownership" / name), str(consumer / name))
        env = os.environ.copy()
        env["MOON_HOME"] = str(sandbox / "empty-home")
        if not env.get("MOON_TOOLCHAIN_ROOT"):
            env["MOON_TOOLCHAIN_ROOT"] = str(Path(shutil.which("moon")).resolve().parents[1])

        def run(args):
            result = subprocess.run(["moon"] + args, cwd=str(sandbox), env=env,
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                    encoding="utf-8", errors="replace", timeout=180)
            return result.returncode, result.stdout

        # Compile/build/run working imports first: toolchain/import errors cannot pass negatives.
        for command in ("check", "build", "run"):
            code, output = run([command, "consumer", "--target", target, "--deny-warn"])
            if code != 0:
                raise AssertionError("positive control " + command + ": " + output)
        t = "let t = @rqa.trajectory([[0.0]]).unwrap(); "
        r = "let r = @rqa.recurrence_from_rows([[1]]).unwrap(); "
        cases = {
            "values-read": (t + "ignore(t.values)", "values"),
            "bits-read": (r + "ignore(r.bits)", "bits"),
            "mask-read": (r + "ignore(r.mask)", "mask"),
            "values-mutate": (t + "t.values[0] = 99.0", "values"),
            "bits-resize": (r + "r.bits.clear()", "bits"),
            "mask-resize": (r + "r.mask.clear()", "mask"),
            "values-pattern": (t + "let { values, .. } = t; ignore(values)", "values"),
            "bits-pattern": (r + "let { bits, .. } = r; ignore(bits)", "bits"),
            "mask-pattern": (r + "let { mask, .. } = r; ignore(mask)", "mask"),
            "nested-mask": ("let c = @rqa.recurrence_at_rate(@rqa.trajectory([[0.0],[1.0]]).unwrap(), 0.5, Chebyshev, 0, 4).unwrap(); c.matrix.mask.clear()", "mask"),
        }
        (consumer / "moon.pkg").write_text('import { "kekeshuo/moonrqa" @rqa, }\npkgtype(kind: "executable")\n', encoding="utf-8")
        results = []
        for name, (body, field) in cases.items():
            (consumer / "main.mbt").write_text("fn main { " + body + " }\n", encoding="utf-8")
            code, output = run(["check", "consumer", "--target", target, "--deny-warn"])
            if code == 0 or "[4091]" not in output or not ("has no field " + field in output or "fields " + field + " is not defined" in output):
                raise AssertionError(name + " did not reject private field: " + output)
            results.append({"probe": name, "diagnostic": "4091", "field": field})
        # Scalars remain readable, but construction/record update cannot bypass validation.
        for name, body, typename in (
            ("trajectory-record-update", t + "let forged = { ..t, samples: 0 }; ignore(forged)", "Trajectory"),
            ("recurrence-record-update", r + "let forged = { ..r, height: 0 }; ignore(forged)", "Recurrence"),
        ):
            (consumer / "main.mbt").write_text("fn main { " + body + " }\n", encoding="utf-8")
            code, output = run(["check", "consumer", "--target", target, "--deny-warn"])
            if code == 0 or typename not in output or "read-only" not in output:
                raise AssertionError(name + " did not reject read-only type construction: " + output)
            results.append({"probe": name, "diagnostic": "read-only type"})
        return {"target": target, "positive": "check/build/run passed", "negative_probes": results}


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--target", choices=("wasm-gc", "wasm", "js", "native"), default="wasm-gc")
    args = parser.parse_args()
    print(json.dumps(verify(Path(__file__).resolve().parents[1], args.target), indent=2))
