# moodiary_router: go_router conventions

Routes carry no path or query parameters, because the app never targets the web. A route class in `moodiary_router` holds `location` (its `static const path`) and a `params` map with snake_case keys; `push`/`go`/`replace` send it as `extra`, and each page exposes `factory X.fromRoute(GoRouterState)` reading `state.params`. Feature packages define their `xxxRoutes()` list in the package barrel; there is no `routes.dart`. Keep `params` to JSON scalars (ids, bools).
