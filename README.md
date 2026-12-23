# trmnl

A grubbery desk that draws a household e-ink screen. It reads the calendar desk and the orrery desk on the same ship, builds an 800 × 480 black and white view, and sends it to a [TRMNL](https://usetrmnl.com) webhook plugin. The screen is read-only. It shows what the day holds and who is covering what, so nobody has to ask.

## What it does

Every quarter hour, and once when it starts, the desk's tick:

1. Reads `settings.json`. With the webhook, the calendar or her ref empty, it stops there and posts nothing.
2. Reads the calendar desk's file of the chosen calendar's next 8 days (`next/<calendar>.json`, which the calendar keeps for the calendars its `next.json` lists). A file it cannot read, or one that is not today's, stops the tick: the screen's footer then goes stale, which beats a screen that draws yesterday as today.
3. Reads orrery's people, activities and situations, its map pins, its geocache and its weather. Bodies it cannot read stop the tick; missing weather or pins leave their parts out.
4. Draws each event with who drives each leg, which child it is for and where it is, picks the view for the hour (today, the next trip, tomorrow, or the week), and fits the payload under TRMNL's 5 KB.
5. Asks Mapbox how long the drive to her next trip takes, when it starts within three hours, a Mapbox token is set and both ends have a point. With no answer the banner says "NEXT" with no time to leave.
6. Posts the payload to the webhook when it differs from the last one sent. The footer's time changes each tick, so a working desk posts four times an hour, under TRMNL's limit of 12.

The household's time zone is orrery's `person/me` `timezone`, else the calendar's.

Home Assistant (or anything else) can send a grocery count, which the next tick draws.

## Settings

`settings.json` in the instance (`<shell>/desks/trmnl.desk/desk/data/trmnl.trmnl_app/`), filled in through grubbery's file explorer. Nothing serves it, and the desk never prints or returns the webhook, the token or the key.

| field | what it holds |
|---|---|
| `webhook` | the TRMNL plugin's webhook URL (a secret) |
| `mapbox` | a Mapbox token for drive times; empty for none |
| `key` | the key a grocery count must carry; empty shuts the route |
| `calendar` | the id of the calendar to draw, which the calendar's `next.json` must list |
| `her` | the orrery ref of the person whose trips the screen follows, `person/<slug>` |
| `names` | screen names by orrery ref, `{"person/<slug>": "Name"}`; others use the first word of the body's name |
| `hidden` | event titles never drawn, matched without case or outer spaces |

`state.json` holds the payload last sent (`last`) and the faults that stand (`faults`). `GET /apps/trmnl` shows `last` to the ship's owner.

## The grocery count

```
POST /apps/trmnl/grocery
x-trmnl-key: <settings.json key>
content-type: application/json

{"count": 7}
```

The count is a whole number. The answer is 204, or 403 for a wrong or missing key (or no key set), 413 for a body over 1 KB, and 400 for anything that is not `{"count": n}`.

## Console lines

A healthy desk prints nothing. A fault prints once when it starts, `>> "trmnl: <key>: <what>; <remedy>"`, and once when it clears, `> "trmnl: <key> cleared"`. The keys are `settings`, `calendar`, `orrery`, `mapbox` and `webhook`. A refused timer or clock road parks the tick, and the kernel says so on its permits page and console. The main fiber says once per start when the web road alone is refused.

## Installing

The desk installs on a ship that runs grubbery and already has the calendar desk (a version with the next-days files) and orrery. It comes from this repo through the ship's forge, in three steps (`jar` holds a login cookie for the ship):

1. Put the repo on the forge, following `main`, and wait for its first pull (until `/apps/forge.git_forge/repos/trmnl.git_repo/data/tree/code/version.json` reads):

   ```bash
   curl -s -b jar -H 'content-type: application/json' -X POST $SHIP/grubbery/forge/api/add \
     -d '{"name": "trmnl", "repo": "nisfeb/trmnl", "ref": "main"}'
   ```

2. Add the desk, built from the forge's tree of the repo's `code/`:

   ```bash
   curl -s -b jar -H 'content-type: application/json' -X POST $SHIP/apps/grubbery/desks/add \
     -d '{"name": "trmnl", "code": "/apps/forge.git_forge/repos/trmnl.git_repo/data/tree/code"}'
   ```

3. On `/apps/grubbery/permits`, approve the weir trmnl asks for, then reload trmnl there.

Then add the calendar's id to the calendar instance's `next.json` (`{"calendars": ["<id>"]}`), fill in `settings.json`, and reload trmnl from the permits page again. The TRMNL plugin is a private plugin with the webhook strategy, and `markup/full.liquid` is its markup.

The webhook URL is a secret. Never commit it: `scripts/trmnl.env` is ignored by git so a local copy can live there for `scripts/preview.sh`.

## Layout

| path | what it is |
|---|---|
| `code/` | the desk's code tree, as grubbery builds it |
| `code/nex/trmnl/app.hoon` | the nexus: settings, the tick, the grocery route |
| `code/lib/trmnl.hoon` | the screen's logic, pure: which events, who drives, the view, the payload |
| `code/lib/trmnl-orrery.hoon` | arms copied from orrery's lib, plus `+to-local` and `+to-utc` |
| `code/mar/` | the marks the desk needs |
| `markup/full.liquid` | the TRMNL plugin's markup |
| `tests/lib/` | the Hoon suites; `tests/payloads/` payloads to preview |
| `scripts/` | deploy, test and gate scripts (below) |

A grubbery desk cannot import another desk's code, so the orrery arms the desk reads with are copied from orrery version 156, word for word, each section naming the lines it came from. The nexus copies its restart, timer and fetch helpers from the calendar desk the same way.

## Testing

The offline run needs no ship. It runs each suite through `vere eval`, and takes a few seconds:

```sh
scripts/offline-tests.sh                 # every suite
scripts/offline-tests.sh trmnl-orrery    # by name
python3 scripts/hoon-test-kit/offline-test.py tests/lib/trmnl-orrery.hoon test-to-utc-round-trip   # one arm
```

Judge a run by its exit code and the failures it prints.

The ship run is the verdict. The test ship is `~nyt`, the fleet set `trmnl` in [hoon-development](https://github.com/nisfeb/hoon-development), on http://localhost:8143. Make the test desk once, in its dojo:

```
|new-desk %trmnl-test
|mount %trmnl-test
```

Then, from this repo:

```sh
scripts/hoon-test-kit/hoon-test.sh ~/fleet/piers/nyt setup
scripts/hoon-test-kit/hoon-test.sh ~/fleet/piers/nyt               # every suite
scripts/hoon-test-kit/hoon-test.sh ~/fleet/piers/nyt trmnl-orrery  # one suite
```

`hoon-test.conf` names the libs and the suites. Tests use invented people only.

To see the whole desk work on a test ship (`jar` from `scripts/hoon-test-kit/ship-cookie.sh`):

```sh
python3 scripts/dev-deploy.py http://localhost:8143 jar --approve --wait   # this checkout's code/
python3 scripts/seed.py http://localhost:8143 jar                          # an invented household
python3 scripts/fake-trmnl.py 8190 /tmp/posts                              # a stand-in webhook
```

Point `settings.json`'s `webhook` at `http://localhost:8190/hook`, `calendar` at `seed-week` and `her` at `person/pat`, then reload trmnl: the tick posts at once. The gates: `scripts/quiet-check.sh` (a healthy desk prints nothing; a refused road is said once) and `scripts/weir-check.sh` with `/sys/behn/` and `/sys/bowl.sig` (the desk parks and comes back, and never spins).
