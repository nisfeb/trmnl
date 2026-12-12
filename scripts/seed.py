#!/usr/bin/env python3
"""seed.py: an invented household on a FAKE ship, for the tick to draw.

usage: seed.py <base-url> <cookie-jar> [--zone ZONE] [--day YYYY-MM-DD]
               [--fillers N] [--suffix S]

Puts the offline tests' invented Wednesday (tests/lib/trmnl.hoon) on one
day of a test ship, in orrery and then in the calendar desk:

  orrery    person/pat (her), person/me with the timezone, the children
            Ada (daughter) and Max (son), place/home and the gym with a
            geo, and an activity per event, named by its title as
            orrery's own calendar import names one, whose rows carry the
            event's uid as their source ({"kind":"calendar","id":"<uid>"}).
            Pat drops off and Sam picks up at the gym and the ballet. Then
            N filler people, activities and situations (200 by default),
            so the tick is timed against an orrery of a household's size.
  calendar  a calendar "seed-week", listed in the calendar's next.json so
            it keeps next/seed-week.json, with Swim lessons 9:00, Ada's
            party 11:00, Gymnastics 4:00 at Bluebird Gym and Ballet 4:45 at
            City Ballet on the day, and Tutor 9:00 the day after.

The day is the one the screen draws next in ZONE (America/New_York by
default): today before 18:30 there, else tomorrow. Everyone and every
place is invented. Run it again to start the calendar over; orrery's
rows are the same rows again, and the fillers are made once. Nothing in
orrery is deleted: orrery cannot make a body again under an id it once
deleted (the kernel keeps the old body's history). On a ship where that
happened, --suffix gives the household new ids (person/pat-S and so on;
person/me and place/home keep theirs), and settings.json's her follows.
Never point this at a real ship.
"""
import argparse, datetime, json, re, sys, time, urllib.error, urllib.parse, urllib.request
from zoneinfo import ZoneInfo

CAL = '/apps/shell/desks/calendar.desk/desk/data/calendar.calendar_app'
CAL_ID = 'seed-week'


def cookie(jar):
    for line in open(jar):
        f = line.removeprefix('#HttpOnly_').rstrip('\n').split('\t')
        if len(f) == 7 and f[5].startswith('urbauth-'):
            return f'{f[5]}={f[6]}'
    sys.exit(f'seed: no urbauth cookie in {jar}')


class Ship:
    def __init__(self, base, jar):
        self.base, self.cookie = base.rstrip('/'), cookie(jar)

    def req(self, method, path, body=None, ctype='application/json'):
        h = {'Cookie': self.cookie}
        if body is not None:
            h['Content-Type'] = ctype
            if not isinstance(body, bytes):
                body = (body if isinstance(body, str) else json.dumps(body)).encode()
        r = urllib.request.Request(self.base + path, data=body, headers=h, method=method)
        try:
            with urllib.request.urlopen(r, timeout=300) as resp:
                text = resp.read().decode(errors='replace')
                status = resp.status
        except urllib.error.HTTPError as e:
            text, status = e.read().decode(errors='replace'), e.code
        try:
            return status, json.loads(text)
        except ValueError:
            return status, text

    def poke_cal(self, act):
        st, out = self.req('POST', f'/grubbery/api/poke{CAL}/calendar.calendar?blot=/json', act)
        if st != 200:
            sys.exit(f'seed: calendar poke {act["action"]}: {st} {str(out)[:200]}')

    def observe(self, bodies, observations):
        st, out = self.req('POST', '/apps/orrery/api/observe', {'bodies': bodies, 'observations': observations})
        if st != 200:
            sys.exit(f'seed: observe: {st} {str(out)[:300]}')
        bad = [x for k in ('bodies', 'observations') for x in out.get(k, []) if not x.get('ok')]
        if bad:
            print(f'seed: orrery refused {len(bad)}: {bad[:3]}')

    def made(self, ids):
        """until orrery's writer has made each body: it makes them after
        it answers, so an observation sent at once finds no subject. A
        body orrery once deleted is never made again under its id (the
        kernel keeps its history): that one is named, and --suffix gives
        the household new ids"""
        for _ in range(30):
            gone = [b for b in ids if self.req('GET', '/apps/orrery/api/body/' + b)[0] != 200]
            if not gone:
                return
            time.sleep(1)
        print(f'seed: orrery did not make {gone}')


def ics(day, zone):
    """the invented Wednesday on day, in zone"""
    nxt = day + datetime.timedelta(days=1)
    at = lambda d, hm: '%sT%s00' % (d.strftime('%Y%m%d'), hm)
    ev = [  # uid, title, day, start, end, place, weekly
        ('swim-seed', 'Swim lessons', day, '0900', '1000', '', True),
        ('party-seed', 'Party', day, '1100', '1300', '', False),
        ('gym-seed', 'Gymnastics', day, '1600', '1700', 'Bluebird Gym, 12 Main St', True),
        ('ballet-seed', 'Ballet', day, '1645', '1745', 'City Ballet', True),
        ('tutor-seed', 'Tutor', nxt, '0900', '1000', '', False),
    ]
    out = ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//trmnl//seed//EN']
    for uid, title, d, s, e, place, weekly in ev:
        out += ['BEGIN:VEVENT', f'UID:{uid}', 'DTSTAMP:20261201T000000Z',
                f'DTSTART;TZID={zone}:{at(d, s)}', f'DTEND;TZID={zone}:{at(d, e)}', f'SUMMARY:{title}']
        if place:
            out.append('LOCATION:' + place.replace(',', '\\,'))
        if weekly:
            out.append('RRULE:FREQ=WEEKLY')
        out.append('END:VEVENT')
    out.append('END:VCALENDAR')
    return '\r\n'.join(out) + '\r\n'


def seed_calendar(ship, day, zone):
    ship.poke_cal({'action': 'del-calendar', 'id': CAL_ID})
    time.sleep(2)
    ship.poke_cal({'action': 'add-calendar', 'id': CAL_ID, 'name': 'Seed week', 'color': '#557733'})
    time.sleep(2)
    st, out = ship.req('POST', f'/apps/calendar/import?cal={CAL_ID}', ics(day, zone), 'text/calendar')
    print(f'calendar: import {st} {str(out)[:120]}')
    st, cfg = ship.req('GET', f'/grubbery/api/peek{CAL}/next.json')
    ids = cfg.get('calendars', []) if st == 200 and isinstance(cfg, dict) else []
    if CAL_ID not in ids:
        st, out = ship.req('PUT', f'/grubbery/api/make{CAL}/next.json?force=1&blot=/json',
                           {'calendars': ids + [CAL_ID]})
        print(f'calendar: next.json lists {ids + [CAL_ID]}: {st}')
    for _ in range(30):
        st, f = ship.req('GET', f'/grubbery/api/peek{CAL}/next/{CAL_ID}.json')
        if st == 200 and isinstance(f, dict) and len(f.get('events', [])) >= 5:
            print(f'calendar: next/{CAL_ID}.json has {len(f["events"])} events, zone {f.get("zone")}')
            return
        time.sleep(2)
    sys.exit(f'seed: next/{CAL_ID}.json did not appear with the events')


def obs(subject, attr, value, at, uid=None):
    return {'subject': subject, 'attr': attr, 'value': value, 'at': at, 'conf': 100,
            'source': {'kind': 'calendar', 'id': uid} if uid else {'kind': 'user', 'id': 'seed'},
            'by': 'seed'}


def seed_orrery(ship, zone, fillers, suffix):
    at = (datetime.datetime.now(datetime.timezone.utc) - datetime.timedelta(days=1)).strftime('%Y-%m-%dT%H:%M:%SZ')
    ref = lambda b: {'ref': b}
    # the activities are named as orrery's own calendar import names a
    # body, by the event's title, so its import finds these by their
    # uids and writes onto them rather than beside them
    sx = lambda b: b + ('-' + suffix if suffix else '')
    pat, ada, max_, gym = sx('person/pat'), sx('person/ada'), sx('person/max'), sx('place/bluebird')
    swim, party, gymn, ballet = (sx('activity/' + a) for a in ('swim-lessons', 'party', 'gymnastics', 'ballet'))
    house = {pat: 'Pat Doe', 'person/me': 'Sam Doe', ada: 'Ada Doe', max_: 'Max Doe', 'place/home': 'Home',
             gym: 'Bluebird Gym', swim: 'Swim lessons', party: 'Party', gymn: 'Gymnastics', ballet: 'Ballet'}
    ship.observe([{'id': b, 'name': n} for b, n in house.items()], [])
    ship.made(list(house))
    ship.observe([], [
        obs(pat, 'relationship', 'wife', at),
        obs(ada, 'relationship', 'daughter', at),
        obs(max_, 'relationship', 'son', at),
        obs('person/me', 'timezone', zone, at),
        obs('place/home', 'geo', '35.00,-140.00', at),
        obs(gym, 'geo', '35.02,-140.03', at),
        obs(swim, 'status', 'active', at, 'swim-seed'),
        obs(party, 'participants', ref(ada), at, 'party-seed'),
        obs(gymn, 'participants', ref(max_), at, 'gym-seed'),
        obs(gymn, 'drop-off', ref(pat), at),
        obs(gymn, 'pick-up', ref('person/me'), at),
        obs(gymn, 'location', ref(gym), at),
        obs(ballet, 'participants', ref(ada), at, 'ballet-seed'),
        obs(ballet, 'drop-off', ref(pat), at),
        obs(ballet, 'pick-up', ref('person/me'), at),
    ])
    print(f'orrery: the household, {len(house)} bodies, timezone {zone}')
    st, _ = ship.req('GET', '/apps/orrery/api/body/activity/filler-000')
    if st == 200 or fillers == 0:
        print('orrery: fillers already there' if st == 200 else 'orrery: no fillers')
        return
    # a fifth people, three fifths activities, a fifth situations
    n_p, n_s = fillers // 5, fillers // 5
    n_a = fillers - n_p - n_s
    bodies = ([{'id': f'person/filler-{i:03d}', 'name': f'Filler Person {i}'} for i in range(n_p)] +
              [{'id': f'activity/filler-{i:03d}', 'name': f'Filler Activity {i}'} for i in range(n_a)] +
              [{'id': f'situation/filler-{i:03d}', 'name': f'Filler Situation {i}'} for i in range(n_s)])
    rows = ([obs(f'person/filler-{i:03d}', 'relationship', 'friend', at) for i in range(n_p)] +
            [r for i in range(n_a) for r in (
                obs(f'activity/filler-{i:03d}', 'participants', ref(f'person/filler-{i % max(n_p, 1):03d}'), at, f'filler-{i:03d}-seed'),
                obs(f'activity/filler-{i:03d}', 'drop-off', ref(f'person/filler-{(i + 1) % max(n_p, 1):03d}'), at),
                obs(f'activity/filler-{i:03d}', 'pick-up', ref('person/me'), at))] +
            [r for i in range(n_s) for r in (
                obs(f'situation/filler-{i:03d}', 'status', 'open', at, f'sit-{i:03d}-seed'),
                obs(f'situation/filler-{i:03d}', 'summary', f'Filler situation {i}', at))])
    for k in range(0, len(bodies), 50):
        ship.observe(bodies[k:k + 50], [])
    ship.made([b['id'] for b in bodies[::25]] + [bodies[-1]['id']])
    for k in range(0, len(rows), 200):
        ship.observe([], rows[k:k + 200])
    print(f'orrery: {len(bodies)} fillers ({n_p} people, {n_a} activities, {n_s} situations), {len(rows)} rows')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('base'); ap.add_argument('jar')
    ap.add_argument('--zone', default='America/New_York')
    ap.add_argument('--day', help='YYYY-MM-DD; by default the day the screen draws next')
    ap.add_argument('--fillers', type=int, default=200)
    ap.add_argument('--suffix', default='', help='appended to the household ids but person/me and place/home')
    a = ap.parse_args()
    if a.day:
        day = datetime.date.fromisoformat(a.day)
    else:
        local = datetime.datetime.now(ZoneInfo(a.zone))
        day = local.date() + datetime.timedelta(days=0 if (local.hour, local.minute) < (18, 30) else 1)
    print(f'seed: the invented Wednesday on {day} ({day.strftime("%A")}) in {a.zone}')
    ship = Ship(a.base, a.jar)
    if not re.match(r'https?://(localhost|127\.0\.0\.1)(:\d+)?$', ship.base):
        sys.exit('seed: refusing a non-local ship; this is for fake fleet ships only')
    # orrery first: its calendar import then finds each body by its uid
    seed_orrery(ship, a.zone, a.fillers, a.suffix)
    seed_calendar(ship, day, a.zone)


if __name__ == '__main__':
    main()
