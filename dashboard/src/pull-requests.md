---
title: Pull requests
sql:
  pr: ./data/pr_health.parquet
---

# Pull request health

How the pull requests of each repository ended inside the loaded window. The merge rate is merged
divided by merged plus closed without merging; pull requests still open are not counted in it.
Only repositories with at least five pull requests are in the data.

```js
const minPr = view(Inputs.range([5, 60], {label: "Minimum pull requests", value: 5, step: 1}));
```

```js
const prs = Array.from(await sql`
  select
    repo_name,
    is_tracked,
    cast(pull_requests as double) as pull_requests,
    cast(merged as double) as merged,
    cast(closed_unmerged as double) as closed_unmerged,
    cast(still_open as double) as still_open,
    merge_rate,
    median_hours_to_merge
  from pr
  where pull_requests >= ${minPr}
  order by pull_requests desc, repo_name
`);
const outcomes = prs.slice(0, 15).flatMap((d) => [
  {repo_name: d.repo_name, outcome: "merged", count: d.merged},
  {repo_name: d.repo_name, outcome: "closed without merge", count: d.closed_unmerged},
  {repo_name: d.repo_name, outcome: "still open", count: d.still_open}
]);
```

<div class="grid grid-cols-2">
  <div class="card">
    <h2>Outcomes of the busiest ${Math.min(prs.length, 15)} repositories</h2>
    ${resize((width) => Plot.plot({
      width,
      height: 420,
      marginLeft: 220,
      x: {label: "Pull requests", grid: true},
      y: {label: null, domain: prs.slice(0, 15).map((d) => d.repo_name)},
      color: {legend: true, domain: ["merged", "closed without merge", "still open"], range: ["#3ca951", "#ff725c", "#9498a0"]},
      marks: [Plot.barX(outcomes, {x: "count", y: "repo_name", fill: "outcome", tip: true}), Plot.ruleX([0])]
    }))}
  </div>
  <div class="card">
    <h2>Merge rate against volume</h2>
    ${resize((width) => Plot.plot({
      width,
      height: 420,
      x: {label: "Pull requests", grid: true},
      y: {label: "Merge rate", tickFormat: "%", grid: true, domain: [0, 1]},
      marks: [Plot.dot(prs.filter((d) => d.merge_rate != null), {x: "pull_requests", y: "merge_rate", r: 4, fill: "#4269d0", fillOpacity: 0.6, tip: true, title: "repo_name"})]
    }))}
  </div>
</div>

<div class="card">
  <h2>${prs.length} repositories</h2>
  ${Inputs.table(prs, {
    columns: ["repo_name", "pull_requests", "merged", "closed_unmerged", "still_open", "merge_rate", "median_hours_to_merge"],
    header: {repo_name: "Repository", pull_requests: "Pull requests", merged: "Merged", closed_unmerged: "Closed", still_open: "Open", merge_rate: "Merge rate", median_hours_to_merge: "Median hours to merge"},
    format: {
      merge_rate: (d) => (d == null ? "" : `${(d * 100).toFixed(0)}%`),
      median_hours_to_merge: (d) => (d == null ? "" : d.toFixed(1))
    },
    rows: 12
  })}
</div>

Median hours to merge counts only pull requests that were opened and merged inside the window.
