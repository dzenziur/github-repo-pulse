---
title: Concentration
sql:
  conc: ./data/activity_concentration.parquet
---

# How concentrated the activity is

For each event type, the share of all its events that comes from the 10, 100 and 1000 busiest
repositories. A high share for a small group means a few repositories produce most of the activity.

```js
const rows = Array.from(await sql`
  select
    event_type,
    cast(top_n as double) as top_n,
    cast(events_in_top as double) as events_in_top,
    cast(total_events as double) as total_events,
    share_of_events
  from conc
  order by event_type, top_n
`).map((d) => ({...d, group: `Top ${d.top_n}`}));
```

<div class="card">
  ${resize((width) => Plot.plot({
    width,
    height: 360,
    marginLeft: 50,
    fx: {label: null},
    x: {label: null, domain: ["Top 10", "Top 100", "Top 1000"]},
    y: {label: "Share of the events of the type", tickFormat: "%", grid: true, domain: [0, 1]},
    color: {legend: true},
    marks: [
      Plot.barY(rows, {fx: "event_type", x: "group", y: "share_of_events", fill: "event_type", tip: true}),
      Plot.ruleY([0])
    ]
  }))}
</div>

<div class="card">
  ${Inputs.table(rows, {
    columns: ["event_type", "group", "events_in_top", "total_events", "share_of_events"],
    header: {event_type: "Event type", group: "Group", events_in_top: "Events in the group", total_events: "All events of the type", share_of_events: "Share"},
    format: {
      events_in_top: (d) => d.toLocaleString("en-US"),
      total_events: (d) => d.toLocaleString("en-US"),
      share_of_events: (d) => `${(d * 100).toFixed(1)}%`
    }
  })}
</div>
