# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

F2-1-I-DOJO — a Raspberry Pi whose only job is to **receive an HTTP signal and drive a GPIO pin**. Copied from `D:\SCRIPT\IOT\F1-I-DOJO` with the database removed (config is a JSON file) and an external trigger endpoint added. The F1 GPIO page is kept for monitoring/testing pins.

- `backend/` — Express (CommonJS): `index.js` (static build, `/gpio` signal endpoint, `/api/trigger`, mounts the GPIO router) + `gpio.js` (from F1; router takes a `store` instead of a SQL `query` — port bug fixes between F1/F4/F2-1 by hand) + `configStore.js` (JSON file, atomic write)
- `frontend/` — React 18 + Vite 6 + TypeScript + Tailwind v4, `react-router` v7; only `GpioPage.tsx`
- `deploy/` — `setup-pi.sh` (first-time Pi install, no DB) + `apache-f2_1_idojo.conf` (an Apache conf snippet, not a vhost)

`DEPLOYMENT.md` documents the production layout — update it in the same change when any of those move.

## Commands

No test suite, no linter. `tsc` is clean — keep it that way.

```bash
cd backend && npm install && npm run dev      # nodemon, http://localhost:5000
cd frontend && npm install && npm run dev     # http://localhost:5173/I-DOJO/  (proxies /I-DOJO/api → :5000)
cd frontend && npm run build                  # → ../backend/build (emptied first)
cd frontend && npx tsc --noEmit -p .          # type-check (run from frontend/)
```

Isolated backend test: `CONFIG_FILE=<scratchpad>/cfg.json PORT=5077 GPIO_MOCK=1 node index.js` (run it as a background task and stop it by task id — don't kill all `node.exe`), then curl `/api/health`, `/gpio?status=high&pulse=300`, `/I-DOJO/api/gpio`.

## Signal endpoint (the point of this repo)

`GET /gpio?status=high|low[&pulse=ms][&pin=n]` (alias `/api/signal`, so also `/I-DOJO/api/signal`). No `pulse` → hold the level (`setLevel`); with `pulse` → `pulse()` then restore the pin's startup state, responding immediately. A new signal cancels an unfinished pulse on that pin. No `pin` → `inspect.triggerPin` from the saved config. The query is parsed loosely from `req.originalUrl` (split on `?` or `&`) because callers may write `?status=high?pulse=500` — don't switch to `req.query`. Apache proxies `/gpio` with `nocanon` to keep the raw query. GET with side effects is deliberate (callers are simple devices); no auth.

`POST /api/trigger` = the page's "สั่ง trigger" button (pulse with the saved trigger pin/level/width, responds after the pulse).

## Hard constraints

- Base path fixed at `/I-DOJO/` (`vite.config.ts` `base` + `build.outDir: '../backend/build'`, `routes.tsx` `basename`, Apache `Alias`). Frontend API URLs are built from `import.meta.env.BASE_URL` — never hardcode host/port.
- The signal path `/gpio` lives at the root (outside `/I-DOJO/`) — keep the Apache `ProxyPass /gpio` line in step.
- Bundle all fonts/assets (`@fontsource/*`) — station Pis are assumed offline.

## GPIO (`backend/gpio.js`, mounted at `/api/gpio`)

Same as F1: spawns `raspi-gpio` per read/write (PM2 user must be in group `gpio`), never claims pins, snapshots every pin at startup and restores touched pins on release / pulse end / SIGINT/SIGTERM. No `raspi-gpio` or `GPIO_MOCK=1` → `MockGpio` **silently** — verify `"driver":"raspi-gpio"` after deploy. Config (labels + trigger pin) lives in `backend/data/gpio_config.json` (gitignored, override with `CONFIG_FILE`), sanitised by `normalizeConfig`.

## Production Pi

- `192.168.1.41`, user `pi`. **Not installed yet** — SSH key auth not set up as of 2026-12-09 (`Permission denied (publickey,password)`).
- Planned layout: git clone at `/var/www/f2_1_idojo`, PM2 app `f2_1_idojo` as user `pi`, Apache conf snippet `f2_1_idojo.conf`. See `DEPLOYMENT.md`.

## Conventions

- Code comments and UI strings in Thai.
- `CHANGELOG.md` entries under `## [Unreleased]` in Thai.
- Korn does all commits and pushes — don't run `git add/commit/push`.
