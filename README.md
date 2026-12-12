# trmnl

A grubbery desk that draws a household e-ink screen. It reads the calendar desk and the orrery desk on the same ship, builds an 800 × 480 black and white view of the day, and sends it to a [TRMNL](https://usetrmnl.com) webhook plugin. The screen is read-only. It shows what the day holds and who is covering what, so nobody has to ask.

The desk is being built. This first part holds the repo, the test setup, and `code/lib/trmnl-orrery.hoon`: the orrery arms the desk reads with, and two clock conversions.

## Layout

| path | what it is |
|---|---|
| `code/` | the desk's code tree, as grubbery builds it |
| `code/lib/trmnl-orrery.hoon` | arms copied from orrery's lib, plus `+to-local` and `+to-utc` |
| `code/mar/` | the marks the desk needs, copied from orrery |
| `tests/lib/` | the Hoon suites |
| `scripts/hoon-test-kit/` | the vendored test kit (its README says how it works) |
| `scripts/offline-tests.sh` | runs the suites with no ship |

### Why the orrery arms are copied

A grubbery desk cannot import another desk's lib. The desk reads orrery's bodies and observations as orrery stores them, so it needs orrery's types and the arms that read them. `code/lib/trmnl-orrery.hoon` copies them from orrery version 156, word for word, and each section names the lines of orrery's `code/lib/orrery.hoon` it came from. When orrery changes one of them, diff the section against orrery and copy it again.

## Testing

The offline run needs no ship. It runs each suite through `vere eval`, and takes a few seconds:

```sh
scripts/offline-tests.sh                 # every suite
scripts/offline-tests.sh trmnl-orrery    # by name
python3 scripts/hoon-test-kit/offline-test.py tests/lib/trmnl-orrery.hoon test-to-utc-round-trip   # one arm
```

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

## Installing

The desk installs on a ship that runs grubbery and already has the calendar and orrery desks. Add it through the shell by name and code path, as the other grubbery desks are added:

```bash
curl -s -b jar -H 'content-type: application/json' -X POST $SHIP/apps/grubbery/desks/add \
  -d '{"name": "trmnl", "code": "~<publisher>/apps/shell/desks/trmnl.desk/desk/code"}'
```

When it lands, approve the roads it asks for on `/apps/grubbery/permits`, then open `/apps/trmnl`.

The TRMNL plugin's webhook URL is a secret. Never commit it: `scripts/trmnl.env` is ignored by git so a local copy can live there.
