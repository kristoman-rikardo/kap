# Soft launch

Everything in the repo is ready for a friend to play. Four steps need Kristoffer.

## 1. Put the API online

`Dockerfile` runs on any container host. Pick one, connect the repo, and set:

| Variable | Value |
|---|---|
| `SUPABASE_URL`, `SUPABASE_DB_URL` | from `.env` |
| `KAP_DB_PORT` | `6543` |
| `MOAT_WEB_ORIGINS` | the web address of the app, if there is a web version |

Check: `https://<api>/health` answers `{"status":"ok"}`. Do not set the service role key or
the FMP key; the API does not use them.

## 2. Keep Supabase awake

The free plan pauses a project after about a week without traffic. That has happened twice.
Daily players keep it awake; before that, open the dashboard weekly or move to the paid plan.

## 3. Publish the daily cases

Planned cases stay hidden until you approve them (04 §9).

    uv run python -m backend.curator.run_curator --plan-daily --days 14
    uv run python -m backend.curator.run_curator --daily-status
    uv run python -m backend.curator.run_curator --publish --date YYYY-MM-DD

A published case goes live on its own date, so a week can be published at once.

## 4. Build the app

    cd app
    flutter build web --release --dart-define=MOAT_API=https://<api>
    flutter build apk --release --dart-define=MOAT_API=https://<api>

iOS needs Xcode, which is not installed on the Mac now. Before the first store upload:
change the bundle id from `com.kristofferswik.kap` (it is fixed after the first upload), add
a signing key for Android, and check that the name M.O.A.T. is free.

## Never

`backend.devserver` accepts any login. It is for play tests on your own machine and is left
out of the Docker image.
