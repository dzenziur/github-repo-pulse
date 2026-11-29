---
title: Attention
sql:
  attention: ./data/repo_attention.parquet
---

# Which repositories got the most stars

For each hour, the top repositories by stars received. A positive rank change means the repository
moved up since the previous hour; empty means it had no stars in the previous hour. Ties share a rank.

```js
const hours = Array.from(await sql`
  select distinct cast(epoch_ms(event_hour) as double) as hour_ms from attention order by hour_ms
`, (d) => d.hour_ms);
const hourLabel = (ms) => new Date(ms).toISOString().slice(0, 16).replace("T", " ");
```

```js
const hour = view(Inputs.select(hours, {label: "Hour (UTC)", format: hourLabel}));
```

```js
const top = Array.from(await sql`
  select
    cast(star_rank as double) as star_rank,
    repo_name,
    is_tracked,
    cast(star_events as double) as stars,
    cast(rank_change as double) as rank_change
  from attention
  where cast(epoch_ms(event_hour) as double) = ${hour}
  order by star_rank, repo_name
`);
```

<div class="card">
    <h2>Top ${Math.min(top.length, 15)} in ${hourLabel(hour)}</h2>
    ${resize((width) => Plot.plot({
      width,
      height: 420,
      marginLeft: 220,
      x: {label: "Stars", grid: true},
      y: {label: null, domain: top.slice(0, 15).map((d) => d.repo_name)},
      marks: [
        Plot.barX(top.slice(0, 15), {x: "stars", y: "repo_name", fill: (d) => (d.is_tracked ? "tracked" : "other"), tip: true}),
        Plot.ruleX([0])
      ],
      color: {legend: true, domain: ["tracked", "other"], range: ["#4269d0", "#9498a0"]}
    }))}
</div>

<div class="card">
    <h2>Ranking</h2>
    ${Inputs.table(top, {
      columns: ["star_rank", "repo_name", "stars", "rank_change"],
      header: {star_rank: "Rank", repo_name: "Repository", stars: "Stars", rank_change: "Change"},
      format: {rank_change: (d) => (d == null ? "" : d > 0 ? `+${d}` : `${d}`)},
      rows: 16
    })}
</div>
