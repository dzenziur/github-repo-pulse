---
title: Compare repositories
sql:
  tracked: ./data/tracked_repo_activity.parquet
---

# Compare repositories

Hourly activity of the tracked repositories: a small list of well-known repositories chosen up front.
Pick several and a metric to see them side by side.

```js
const all = Array.from(await sql`
  select
    repo_name,
    category,
    cast(epoch_ms(event_hour) as double) as hour_ms,
    cast(total_events as double) as total_events,
    cast(push_events as double) as push_events,
    cast(pull_request_events as double) as pull_request_events,
    cast(star_events as double) as star_events,
    cast(distinct_actors as double) as distinct_actors
  from tracked
  order by repo_name, hour_ms
`, (d) => ({...d, hour: new Date(d.hour_ms)}));
const names = [...new Set(all.map((d) => d.repo_name))].sort();
```

```js
const chosen = view(Inputs.select(names, {label: "Repositories", multiple: true, value: names.slice(0, 4)}));
const metric = view(Inputs.select(
  new Map([
    ["All events", "total_events"],
    ["Pushes", "push_events"],
    ["Pull request events", "pull_request_events"],
    ["Stars", "star_events"],
    ["Distinct actors", "distinct_actors"]
  ]),
  {label: "Metric", value: "total_events"}
));
```

```js
const selected = all.filter((d) => chosen.includes(d.repo_name));
const totalsByRepo = [...selected.reduce((map, d) => map.set(d.repo_name, (map.get(d.repo_name) ?? 0) + d[metric]), new Map())]
  .map(([repo_name, total]) => ({repo_name, total}))
  .sort((a, b) => b.total - a.total);
```

<div class="card">
  ${selected.length === 0
    ? html`<p>Select at least one repository.</p>`
    : resize((width) => Plot.plot({
        width,
        height: 340,
        x: {label: "Hour (UTC)"},
        y: {label: "Value per hour", grid: true},
        color: {legend: true},
        marks: [
          Plot.lineY(selected, {x: "hour", y: metric, stroke: "repo_name", marker: "circle", tip: true}),
          Plot.ruleY([0])
        ]
      }))}
</div>

<div class="card">
  <h2>Total over the window</h2>
  ${Inputs.table(totalsByRepo, {columns: ["repo_name", "total"], header: {repo_name: "Repository", total: "Total"}, format: {total: (d) => d.toLocaleString("en-US")}})}
</div>
