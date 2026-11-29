---
title: Overview
toc: false
sql:
  overview: ./data/overview.parquet
  hourly: ./data/hourly_activity.parquet
---

# GitHub activity at a glance

```sql id=totals_rows
select
  cast(events as double) as events,
  cast(repositories as double) as repositories,
  cast(actors as double) as actors,
  cast(pull_requests as double) as pull_requests,
  strftime(first_event_at, '%Y-%m-%d %H:%M') as first_event,
  strftime(last_event_at, '%Y-%m-%d %H:%M') as last_event
from overview
```

```js
const totals = Array.from(totals_rows)[0];
const fmt = (n) => n.toLocaleString("en-US");
```

<div class="grid grid-cols-4">
  <div class="card"><h2>Events</h2><span class="big">${fmt(totals.events)}</span></div>
  <div class="card"><h2>Repositories</h2><span class="big">${fmt(totals.repositories)}</span></div>
  <div class="card"><h2>Actors</h2><span class="big">${fmt(totals.actors)}</span></div>
  <div class="card"><h2>Pull requests</h2><span class="big">${fmt(totals.pull_requests)}</span></div>
</div>

Window: ${totals.first_event} to ${totals.last_event} UTC.

```sql id=hourly_rows
select
  cast(epoch_ms(event_hour) as double) as hour_ms,
  event_type,
  cast(events as double) as events,
  cast(distinct_repos as double) as distinct_repos,
  cast(distinct_actors as double) as distinct_actors,
  cast(bot_events as double) as bot_events
from hourly
order by hour_ms, event_type
```

```js
const hourly = Array.from(hourly_rows, (d) => ({...d, hour: new Date(d.hour_ms)}));
```

<div class="grid grid-cols-2">
  <div class="card">
    <h2>Events per hour</h2>
    ${resize((width) => Plot.plot({
      width,
      height: 300,
      x: {label: "Hour (UTC)"},
      y: {label: "Events", grid: true},
      color: {legend: true},
      marks: [
        Plot.lineY(hourly, {x: "hour", y: "events", stroke: "event_type", marker: "circle", tip: true}),
        Plot.ruleY([0])
      ]
    }))}
  </div>
  <div class="card">
    <h2>Events from bots</h2>
    ${resize((width) => Plot.plot({
      width,
      height: 300,
      x: {label: "Hour (UTC)"},
      y: {label: "Bot events", grid: true},
      color: {legend: true},
      marks: [
        Plot.lineY(hourly, {x: "hour", y: "bot_events", stroke: "event_type", marker: "circle", tip: true}),
        Plot.ruleY([0])
      ]
    }))}
  </div>
</div>

Bots are accounts whose login ends with \[bot\]; other automation is not detected.
