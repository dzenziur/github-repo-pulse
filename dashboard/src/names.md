---
title: Name history
sql:
  history: ./data/name_history.parquet
  summary: ./data/name_history_summary.parquet
---

# Repository name history

Repositories can be renamed. The snapshot `snap_repo_names` keeps every name a repository had and
the period it was valid. History grows between runs: a rename is recorded once an earlier run saw
the old name and a later run saw the new one.

```js
const s = Array.from(await sql`
  select
    cast(repositories as double) as repositories,
    cast(renamed_repositories as double) as renamed,
    cast(versions as double) as versions
  from summary
`)[0];
const fmt = (n) => n.toLocaleString("en-US");
```

<div class="grid grid-cols-3">
  <div class="card"><h2>Repositories in the snapshot</h2><span class="big">${fmt(s.repositories)}</span></div>
  <div class="card"><h2>Name versions stored</h2><span class="big">${fmt(s.versions)}</span></div>
  <div class="card"><h2>Renamed repositories</h2><span class="big">${fmt(s.renamed)}</span></div>
</div>

```js
const changes = Array.from(await sql`
  select
    repo_id,
    repo_name,
    strftime(dbt_valid_from, '%Y-%m-%d %H:%M') as valid_from,
    strftime(dbt_valid_to, '%Y-%m-%d %H:%M') as valid_to
  from history
  order by repo_id, dbt_valid_from
`);
```

${changes.length === 0
  ? html`<div class="note">No renames recorded yet: every repository has been seen under one name so far. Load a later window and run the build again to see the history grow.</div>`
  : html`<div class="card">${Inputs.table(changes, {
      columns: ["repo_id", "repo_name", "valid_from", "valid_to"],
      header: {repo_id: "Repository id", repo_name: "Name", valid_from: "Valid from (UTC)", valid_to: "Valid to (UTC)"},
      format: {repo_id: (d) => String(d), valid_to: (d) => d ?? "current"},
      rows: 15
    })}</div>`}
