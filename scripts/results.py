"""Prints facts about the current build as Markdown: row counts per relation and a lineage diagram.

Reads the DuckDB file and dbt's target/manifest.json (run `dbt docs generate` or `dbt build`
first), so the numbers in the README come from a real run instead of being typed by hand.
Run it with `make results`.
"""
import json
import os
from pathlib import Path

import duckdb

DATA_DIR = Path(os.environ.get("DATA_DIR", "/data"))
MANIFEST = Path(os.environ.get("DBT_ENGINE_PROJECT_DIR", "/app/dbt")) / "target" / "manifest.json"

LAYERS = ["raw", "seeds", "staging", "intermediate", "snapshots", "marts"]


def load_nodes():
    """Sources, seeds, snapshots and models from the manifest as {unique_id: (schema, name, parents)}."""
    manifest = json.loads(MANIFEST.read_text())
    nodes = {}
    for uid, node in manifest["sources"].items():
        nodes[uid] = (node["schema"], node["identifier"], [])
    for uid, node in manifest["nodes"].items():
        if node["resource_type"] in ("model", "seed", "snapshot"):
            parents = node.get("depends_on", {}).get("nodes", [])
            nodes[uid] = (node["schema"], node["name"], parents)
    return nodes


def row_counts(nodes):
    con = duckdb.connect(str(DATA_DIR / "warehouse.duckdb"), read_only=True)
    rows = []
    for schema, name, _ in nodes.values():
        count = con.execute(f'select count(*) from "{schema}"."{name}"').fetchone()[0]
        rows.append((schema, name, count))
    order = {layer: i for i, layer in enumerate(LAYERS)}
    return sorted(rows, key=lambda r: (order.get(r[0], 99), r[1]))


def lineage(nodes):
    """Mermaid flowchart: one subgraph per schema, one edge per dependency between relations."""
    ids = {uid: f"n{i}" for i, uid in enumerate(nodes)}
    lines = ["```mermaid", "flowchart LR"]
    for layer in LAYERS:
        members = [uid for uid, (schema, _, _) in nodes.items() if schema == layer]
        if not members:
            continue
        lines.append(f"  subgraph {layer}")
        for uid in members:
            lines.append(f'    {ids[uid]}["{nodes[uid][1]}"]')
        lines.append("  end")
    for uid, (_, _, parents) in nodes.items():
        for parent in parents:
            if parent in ids:
                lines.append(f"  {ids[parent]} --> {ids[uid]}")
    lines.append("```")
    return "\n".join(lines)


def main():
    nodes = load_nodes()
    print("## Row counts\n")
    print("| Schema | Relation | Rows |\n|---|---|---:|")
    for schema, name, count in row_counts(nodes):
        print(f"| `{schema}` | `{name}` | {count:,} |")
    print("\n## Lineage\n")
    print(lineage(nodes))


if __name__ == "__main__":
    main()
