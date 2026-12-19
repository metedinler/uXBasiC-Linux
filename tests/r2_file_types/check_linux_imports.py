"""Exercise Linux IMPORT tool roles separately from runtime language cases."""
import csv
import hashlib
import json
import os
from pathlib import Path
import shlex
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
COMPILER = ROOT / "linux/run_uxb.sh"
ENGINES = {"AST": ["run", "-e", "ast"], "MIR": ["run", "-e", "mir"],
           "JS": ["jsw"], "WASM": ["wat"], "ELF64": ["elf64"]}


def verify(out):
    out.mkdir(parents=True)
    stages = []

    def run(folder, *args, error=None):
        log = folder / "elf64.log"
        cmd = list(map(str, args))
        proc = subprocess.run(cmd, cwd=folder, timeout=30, text=True, capture_output=True,
                              env=dict(os.environ, UXB_ELF64_LOG=str(log)))
        text = proc.stdout + proc.stderr
        if "elf64" in cmd and log.exists():
            text += log.read_text()
        stages.append(dict(args=cmd, exitCode=proc.returncode, output=text))
        (out / "stages.json").write_text(json.dumps(stages, indent=2))
        if (proc.returncode != 0 if error is None else proc.returncode <= 0 or error not in text):
            raise ValueError(stages[-1])
        return proc.stdout

    checks = []
    for ext in ("asm", "nasm", "h", "cpp"):
        folder = out / ("test 'space " + ext)
        folder.mkdir()
        asm = ext in ("asm", "nasm")
        lang = "ASM" if asm else ("CPP" if ext == "cpp" else "C")
        unit = "value." + ("c" if ext == "h" else ext)
        if asm:
            body = ("section .text\nglobal plus\nplus:\n lea eax, [rdi+rsi]\n ret\n"
                    "section .note.GNU-stack noalloc noexec nowrite progbits\n")
        else:
            (folder / "value.h").write_text("#define OFFSET 1\n")
            body = '#include "value.h"\n' + ('extern "C" ' if lang == "CPP" else "")
            body += 'int plus(int a,int b){return a+b+OFFSET;}\n'
        (folder / unit).write_text(body)
        (folder / "plan.uxb").write_text(f'IMPORT({lang}, "{unit}")\nPRINT 1\n')
        run(folder, COMPILER, "ffi", "plan.uxb", "--out-root", "plan")
        manifest, = (folder / "plan").rglob("import_build_manifest.csv")
        with manifest.open(encoding="utf-8-sig") as stream:
            row, = [r for r in csv.DictReader(stream) if r["kind"] == "IMPORT"]
        if row["language"] != lang or Path(row["resolved_path"]) != folder / unit:
            raise ValueError(row)
        command = shlex.split(row["compile_cmd"])
        if command[:3] != (["nasm", "-f", "elf64"] if asm else
                           ["c++" if lang == "CPP" else "cc", "-m64", "-fPIC"]):
            raise ValueError(command)
        run(folder, "sh", manifest.parent / "build_import.sh")
        obj = folder / row["object_path"]
        if obj.read_bytes()[:5] != b"\x7fELF\x02":
            raise ValueError(obj)
        (folder / "probe.c").write_text('#include <stdio.h>\nextern int plus(int,int);\n'
                                        'int main(void){printf("%d\\n",plus(51,-9));return 0;}\n')
        run(folder, "cc", "probe.c", "@" + str(manifest.parent / "import_link_args.rsp"), "-o", "probe")
        if run(folder, "./probe") != ("42\n" if asm else "43\n"):
            raise ValueError(ext)
        if ext == "cpp":
            continue
        for engine, route in ENGINES.items():
            extra = ["-o", "unexpected"] if engine == "ELF64" else ["--out-root", "reject_" + engine]
            run(folder, COMPILER, *route, "value." + ext, *extra, error="Unsupported source file extension")
            if (folder / "unexpected").exists():
                raise ValueError("Unexpected executable")
            checks.append(dict(name="tool_" + ext + "/" + engine, passed=True))
    for name, error in (("absent.asm", "IMPORT file not found"), ("bad.txt", "invalid extension for language")):
        (out / "invalid.uxb").write_text(f'IMPORT(ASM, "{name}")\n')
        run(out, COMPILER, "ffi", "invalid.uxb", "--out-root", "invalid", error=error)
        if list((out / "invalid").rglob("import_build_manifest.csv")):
            raise ValueError("Unexpected manifest")
    binary = Path(os.getenv("UXB") or ROOT / "linux/out/uxbasic")
    report = dict(compiler=str(COMPILER), compilerSha256=hashlib.sha256(COMPILER.read_bytes()).hexdigest(),
                  linuxCompilerSha256=hashlib.sha256(binary.read_bytes()).hexdigest(), checks=checks)
    (out / "results.json").write_text(json.dumps(report, indent=2))
    print("Linux imports: 4 linked probes, 15 entry rejections, 2 invalid imports passed")


if __name__ == "__main__":
    verify(Path(sys.argv[1]).resolve())
