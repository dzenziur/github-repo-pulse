// Static dashboard over the Parquet files written by `make export`.
// The browser reads them with its own DuckDB (DuckDB-Wasm); no server or database is involved.
export default {
  root: "src",
  title: "github-repo-pulse",
  // "dashboard" adds the dashboard layout; light and dark follow the operating system.
  theme: "dashboard",
  pages: [
    {name: "Overview", path: "/index"},
    {name: "Compare repositories", path: "/compare"},
    {name: "Attention", path: "/attention"},
    {name: "Pull requests", path: "/pull-requests"},
    {name: "Concentration", path: "/concentration"},
    {name: "Name history", path: "/names"}
  ],
  footer: "Source: GH Archive, public GitHub events in a short window (push, pull request and star events)."
};
