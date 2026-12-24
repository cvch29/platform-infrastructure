#!/usr/bin/env python3
"""Decide qué unidades (environments/<ambiente>/<stack>) planificar o aplicar y en qué capa, según Terragrunt.

  terragrunt find --json --dependencies --reading --working-dir . > units.json
  resolve.py units.json all                       todas
  resolve.py units.json select <ambiente> <stack> una (o "all")
  resolve.py units.json changed < archivos        las afectadas por los archivos (uno por línea, stdin) y las que
                                                  dependen de ellas, porque pueden cambiar sus outputs
Escribe en GITHUB_OUTPUT (o stdout): matrix = [{environment, stack}] y layers = {ambiente: {"1": [...], …}}.
"""
import json
import os
import pathlib
import sys

ENVIRONMENTS = ["shared", "dev", "qa", "prod", "tools"]
MAX_LAYERS = 3


def load(path):
    """{unidad: {dependencies, reading}} del JSON de terragrunt find."""
    units = {}
    for u in json.loads(pathlib.Path(path).read_text(encoding="utf-8")):
        parts = u["path"].split("/")
        if len(parts) != 3 or parts[0] != "environments" or parts[1] not in ENVIRONMENTS:
            raise SystemExit(f"::error::unidad fuera de environments/<ambiente>/<stack>: {u['path']}")
        units[u["path"]] = {k: set(u.get(k) or []) for k in ("dependencies", "reading")}
    return units


def touches(f, path, u):
    """El archivo f afecta a la unidad: lo lee, está en su carpeta, es el tfvars de su ambiente, el catálogo (stack tribus)
    o una política (se prueban en dev)."""
    env, stack = path.split("/")[1:]
    return (
        f in u["reading"]
        or f.startswith(path + "/")
        or f == f"environments/{env}/terraform.tfvars"
        or (f.startswith("catalog/") and stack == "tribus")
        or (f.startswith("policy/") and env == "dev")
    )


def changed(files, units):
    out = set()
    for path, u in units.items():
        if any(touches(f, path, u) for f in files):
            out.add(path)
    while True:
        more = {p for p, u in units.items() if p not in out and u["dependencies"] & out}
        if not more:
            return out
        out |= more


def select(env, stack, units):
    out = {p for p in units if p.split("/")[1] == env and stack in ("all", p.split("/")[2])}
    if not out:
        raise SystemExit(f"::error::No existe environments/{env}/{stack}")
    return out


def layer(path, units):
    """1 + la mayor capa de sus dependencias en el mismo ambiente (los ambientes van en serie)."""
    env = path.split("/")[1]
    return 1 + max((layer(d, units) for d in units[path]["dependencies"] if d.split("/")[1] == env), default=0)


def outputs(selected, units):
    layers = {e: {str(n): [] for n in range(1, MAX_LAYERS + 1)} for e in ENVIRONMENTS}
    items = []
    for path in selected:
        _, env, stack = path.split("/")
        n = layer(path, units)
        if n > MAX_LAYERS:
            raise SystemExit(f"::error::{path} está en la capa {n}: agregarla en environment.yml y MAX_LAYERS")
        items.append((ENVIRONMENTS.index(env), n, stack))
    for e, n, stack in sorted(items):
        layers[ENVIRONMENTS[e]][str(n)].append(stack)
    return {"matrix": [{"environment": ENVIRONMENTS[e], "stack": s} for e, _, s in sorted(items)], "layers": layers}


def main(argv):
    if len(argv) < 2:
        raise SystemExit(__doc__)
    units, mode = load(argv[0]), argv[1]
    if mode == "all":
        selected = set(units)
    elif mode == "select" and len(argv) == 4:
        selected = select(argv[2], argv[3], units)
    elif mode == "changed":
        selected = changed(sys.stdin.read().splitlines(), units)
    else:
        raise SystemExit(__doc__)
    lines = "".join(f"{k}={json.dumps(v, separators=(',', ':'))}\n" for k, v in outputs(selected, units).items())
    if "GITHUB_OUTPUT" in os.environ:
        with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as f:
            f.write(lines)
    print(lines, end="")


if __name__ == "__main__":
    main(sys.argv[1:])
