# Data limitations

What to keep in mind when reading results built on this data. The source is
[GH Archive](https://www.gharchive.org/): hourly dumps of public GitHub events, one JSON object per
line, timestamps in UTC.

## Coverage

- **Public events only.** Private repositories are not in the dump.
- **A window, not the full history.** The loader takes a few consecutive hours (default: 6 hours
  from 2026-01-15 12:00 UTC). Anything that needs a longer view, such as a pull request opened before
  the window and merged after it, is incomplete.
- **Three event types.** Only `PushEvent`, `PullRequestEvent` and `WatchEvent` are loaded into
  `raw.gh_events`. Other event types in the files are dropped at load time.
- **Event volume is not constant.** Hourly file sizes for the same hour of the day differ by a
  factor of several between months, and the share of event types changes with them. Counts from
  different windows are not comparable without checking the window first.

## Payloads are slim

In the 2026 files the payloads carry little detail:

- `PushEvent`: `repository_id`, `push_id`, `ref`, `head`, `before`. There is no commit list, so
  commit counts and authors are not available.
- `PullRequestEvent`: `action`, `number` and a small `pull_request` object (`url`, `id`, `number`,
  `head`, `base`). There is no `merged_at`, `created_at` or author. The lifecycle of a pull request
  has to be derived from the timestamps of its events.
- `WatchEvent`: `action` is always `started` (a star).

Observed pull request actions: `opened`, `closed`, `merged` (its own action, not a flag on
`closed`), `reopened`, `labeled`, `unlabeled`, `assigned`.

## Identity

- Event ids are strings; within the loaded window they are unique per event.
- Repository and user names can change. The numeric ids in `repo.id` and `actor.id` are the stable
  keys; names are attributes.
- A bot account is an actor like any other; nothing in the data separates bots from people.

## Licensing

The dataset has no license, and its contents may include third-party rights. For that reason the
data is downloaded at run time and never committed to this repository.
