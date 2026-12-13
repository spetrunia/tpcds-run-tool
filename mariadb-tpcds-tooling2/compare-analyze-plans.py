#!/usr/bin/env python3
"""Compare ANALYZE FORMAT=JSON outputs of two runs.

Usage: compare-analyze-plans.py OLD_DIR NEW_DIR [--diff]

OLD_DIR and NEW_DIR hold queryNN.json files, or one subdirectory per
stream (stream_0, stream_1, ...) with queryNN.json files in each; then the
streams present in both are compared.

Plan structure = everything except runtime (r_*) fields and optimizer
estimates (cost, rows, loops, filtered).  Queries whose structure differs
have a different execution plan.
"""
import difflib
import json
import os
import re
import sys

ESTIMATE_KEYS = {"cost", "rows", "loops", "filtered", "selectivity_pct"}


def skeleton(node):
    if isinstance(node, dict):
        return {k: skeleton(v) for k, v in node.items()
                if not k.startswith("r_") and k not in ESTIMATE_KEYS}
    if isinstance(node, list):
        return [skeleton(v) for v in node]
    return node


def estimates(node, path="", out=None):
    """Collect (path, key, value) for estimate keys, keyed by table name path."""
    if out is None:
        out = []
    if isinstance(node, dict):
        name = node.get("table_name")
        here = f"{path}/{name}" if name else path
        for k, v in node.items():
            if k in ESTIMATE_KEYS and not isinstance(v, (dict, list)):
                out.append((here or "/", k, v))
            else:
                estimates(v, here, out)
    elif isinstance(node, list):
        for v in node:
            estimates(v, path, out)
    return out


def total_ms(doc):
    return doc.get("query_block", {}).get("r_total_time_ms")


def num_key(name):
    return [int(p) if p.isdigit() else p for p in re.split(r"(\d+)", name)]


def stream_dirs(d):
    return {e for e in os.listdir(d) if os.path.isdir(os.path.join(d, e))}


def pairs(old_dir, new_dir):
    """(label prefix, old dir, new dir) for each stream to compare."""
    so, sn = stream_dirs(old_dir), stream_dirs(new_dir)
    if not so and not sn:
        return [("", old_dir, new_dir)]
    if not so or not sn:
        sys.exit("One directory has per-stream subdirectories and the other "
                 "does not: pass a stream subdirectory, e.g. NEW_DIR/stream_0")
    for s in sorted(so ^ sn, key=num_key):
        print(f"MISSING: {s} is only in {old_dir if s in so else new_dir}")
    return [(s + "/", os.path.join(old_dir, s), os.path.join(new_dir, s))
            for s in sorted(so & sn, key=num_key)]


def main():
    args = [a for a in sys.argv[1:] if a != "--diff"]
    if len(args) != 2:
        sys.exit("Usage: compare-analyze-plans.py OLD_DIR NEW_DIR [--diff]")
    old_dir, new_dir = args
    for d in (old_dir, new_dir):
        if not os.path.isdir(d):
            sys.exit(f"Not a directory: {d}")
    show_diff = "--diff" in sys.argv
    plan_changed, est_only, missing, n_same, n_total = [], [], [], 0, 0
    for prefix, od, nd in pairs(old_dir, new_dir):
        on, nn = set(os.listdir(od)), set(os.listdir(nd))
        # A query that failed or never ran in one of the runs has no file
        for n in sorted(on ^ nn, key=num_key):
            missing.append((prefix + n, old_dir if n in on else new_dir))
        for n in sorted(on & nn, key=num_key):
            n_total += 1
            with open(os.path.join(od, n)) as f:
                old = json.load(f)
            with open(os.path.join(nd, n)) as f:
                new = json.load(f)
            so, sn = skeleton(old), skeleton(new)
            label = prefix + n
            if so != sn:
                plan_changed.append((label, old, new, so, sn))
            elif estimates(old) != estimates(new):
                est_only.append((label, old, new))
            else:
                n_same += 1

    def t(doc):
        v = total_ms(doc)
        return f"{v/1000:8.2f}s" if v is not None else "      ?"

    print(f"Compared {n_total} queries: {len(plan_changed)} plan changed, "
          f"{len(est_only)} only estimates changed, {n_same} identical "
          f"(ignoring runtime fields)")
    if missing:
        print(f"MISSING: {len(missing)} queries have output in only one run, "
              f"not compared:")
        for n, only_in in missing:
            print(f"  {n:26s} only in {only_in}")
    print()

    print("== Plan changed ==             old time   new time")
    for n, old, new, _, _ in plan_changed:
        print(f"  {n:26s} {t(old)} {t(new)}")
    print("\n== Same plan, different estimates ==   old time   new time")
    for n, old, new in est_only:
        print(f"  {n:26s} {t(old)} {t(new)}")

    if show_diff:
        for n, _, _, so, sn in plan_changed:
            print(f"\n\n######## {n} ########")
            a = json.dumps(so, indent=1).splitlines()
            b = json.dumps(sn, indent=1).splitlines()
            for line in difflib.unified_diff(a, b, "old", "new", lineterm="", n=4):
                print(line)


if __name__ == "__main__":
    main()
