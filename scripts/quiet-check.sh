#!/usr/bin/env bash
# The quiet gate (calendar's docs/logging.md, the logging policy's
# Enforcement): a healthy trmnl prints nothing; a refused road is said
# once, with its remedy.
#
#   quiet-check.sh <pier> <ship-url> <cookie-jar>
#
# Captures the ship's console (the tmux pane of the pier's king) while
# trmnl
#   reload       is reloaded: no trmnl line;
#   refuse       loses /sys/behn/ and is reloaded: no trmnl line, and
#                exactly one line about it, the kernel's for the tick it
#                parks, naming the permits page. A kernel with the quiet
#                console says "grubbery: <app> is parked: ..."; the pinned
#                kernel (817909022ab9) prints "BANG file <...>/tick.sig"
#                and the tick's own reason after it, which names the road
#                and the permits page;
#   grant        gets it back and is reloaded: no trmnl line;
#   refuse-web   loses /sys/eyre/ and is reloaded. Nothing parks on that
#                road, so the kernel says nothing and the one line is
#                trmnl's, naming the road and the permits page;
#   grant-web    gets it back and is reloaded: no trmnl line.
# A trmnl line is one that begins, after its marker, with "trmnl: ", or
# anything in the old style (a %trmnl-... noun). Whatever else the
# console shows is the kernel's or a vane's: named and counted, not
# failed. Needs a kernel with the quiet console (grubbery
# dist/single-release 5ae72f0 or later). The roads are put back and the
# capture stopped whatever happens.
set -uo pipefail
pier=$(cd "$1" && pwd) || exit 2; B=${2%/}; JAR=$3; shift 3
here=$(cd "$(dirname "$0")" && pwd)
permit() { python3 "$here/permit.py" "$B" "$JAR" "$@"; }
WAIT=${QUIET_WAIT:-60}
# the console pane: QUIET_PANE (e.g. fleet:nyt) when it is not found by the
# king's tty. The king is the pier's worker's parent
serf=$(pgrep -f "work --snap-dir $pier( |$)" | head -1)
king=$([[ -n "$serf" ]] && ps -o ppid= -p "$serf" | tr -d ' ')
pane=${QUIET_PANE:-$(tmux list-panes -a -F '#{pane_tty} #{session_name}:#{window_index}.#{pane_index}' |
  awk -v t="$(readlink "/proc/$king/fd/0" 2>/dev/null)" '$1==t{print $2}')}
[[ -n "$pane" ]] || { echo "no tmux pane found for $pier" >&2; exit 2; }
cap=$(mktemp)
road() { permit "$1" poke "$2"; }
finish() { tmux pipe-pane -t "$pane"; road grant /sys/behn/; road grant /sys/eyre/; permit reload; rm -f "$cap"; }
trap finish EXIT
tmux pipe-pane -o -t "$pane" "cat >> $cap"
mark() { sleep 1; printf '\n### %s\n' "$1" >> "$cap"; }

mark reload;      permit reload; sleep "$WAIT"
mark refuse;      road refuse /sys/behn/; permit reload; sleep "$WAIT"
mark grant;       road grant /sys/behn/;  permit reload; sleep "$WAIT"
mark refuseweb;   road refuse /sys/eyre/; permit reload; sleep "$WAIT"
mark grantweb;    road grant /sys/eyre/;  permit reload; sleep "$WAIT"
mark end
tmux pipe-pane -t "$pane"

python3 - "$cap" <<'PY'
import re, sys
raw = open(sys.argv[1], 'rb').read().decode('utf-8', 'replace')
txt = re.sub(r'\x1b\[[0-9;?]*[A-Za-z]|\x1b[()][A-Za-z0-9]|\r', '', raw)
seg, cur = {}, None
for l in txt.split('\n'):
    m = re.match(r'### (\w+)$', l.strip())
    if m: cur = m.group(1); seg[cur] = []; continue
    if cur and l.strip(): seg[cur].append(l)
# The terminal wraps a long line and the dojo redraws its prompt and
# spinner in front of one, so a line is looked for anywhere in the
# segment with its wraps joined, never at a line's start.
joined = {k: ''.join(v) for k, v in seg.items()}
# a trmnl line: the convention ("trmnl: ..."), or anything in the old
# style (a %trmnl-... noun, a "%trmnl ..." tape) that a change might
# bring in
mine = lambda s: re.findall(r'>+ +"trmnl: [^"]*|%trmnl[-: ][^\]"]{0,80}', joined.get(s, ''))
# the kernel's line for a parked trmnl fiber: the quiet console's, or
# the pinned kernel's bang on the grub. Either is followed or carried by
# the reason, which names the permits page
parked = lambda s: [x for x in re.findall(r'>+ +"grubbery: [^"]*is parked[^"]*|>+ +"BANG file [^"]*', joined.get(s, '')) if 'trmnl' in x]
named = lambda s: 'permits' in joined.get(s, '').lower()
fails = []
def check(name, ok, detail=''):
    print(('ok   ' if ok else 'FAIL ') + name + ('' if ok else ': ' + str(detail)[:400]))
    if not ok: fails.append(name)
check('reload: trmnl prints nothing', not mine('reload'), mine('reload'))
p = parked('refuse')
check('refuse: trmnl adds no line of its own', not mine('refuse'), mine('refuse'))
check('refuse: exactly one line about it, the kernel\'s for the parked tick', len(p) == 1, p)
check('refuse: it names the permits page', named('refuse'), p)
check('grant: trmnl prints nothing', not mine('grant'), mine('grant'))
w = mine('refuseweb')
check('refuse-web: nothing parks, so the kernel says nothing', not parked('refuseweb'), parked('refuseweb'))
check('refuse-web: exactly one line, trmnl\'s, naming the road and the permits page',
      len(w) == 1 and '/sys/eyre/' in w[0] and 'permits' in w[0].lower(), w)
check('grant-web: trmnl prints nothing', not mine('grantweb'), mine('grantweb'))
print('--- not trmnl\'s (kernel, vanes, other apps):')
noise = [('the parked app line', r'"grubbery: [^"]*is parked|"BANG file'), ('%sand-applied', r'%sand-applied'), ('%desk-instance-reloaded', r'%desk-instance-reloaded'),
         ('%fiber-crash', r'%fiber-crash'), ('BANG nexus', r'BANG nexus'), ('eyre binding', r'replacing existing binding'),
         ('desk source unreachable', r'%desk-source-unreachable'), ('veto nouns (an older kernel)', r'%weir-veto-at|%process-dart-vetoed|%sand-applying')]
for s in ('reload', 'refuse', 'grant', 'refuseweb', 'grantweb'):
    if s not in seg: continue
    found = ['%s x%d' % (n, len(re.findall(pat, joined[s]))) for n, pat in noise if re.search(pat, joined[s])]
    print('  %s: %s' % (s, ', '.join(found) or 'nothing known'))
print('QUIET CHECK ' + ('PASSED' if not fails else 'FAILED (%d)' % len(fails)))
sys.exit(1 if fails else 0)
PY
