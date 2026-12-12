::  trmnl: the family screen's rows. The calendar's file of the next 8
::  days, which of its events show, and for each one: who drives each
::  leg, which child it is for, and where it is. Orrery's bodies answer
::  those, through the copied arms in trmnl-orrery. Then which events
::  fall on a day, her trips and their chains, when to leave, and which
::  view the hour gets. Last, orrery's weather, the payload the markup
::  draws for each view, and its fit under TRMNL's 5 KB.
::
::    Pure: the tick (the desk's nexus) reads the files and bodies and
::    hands them in.
::
/<  orr  /lib/trmnl-orrery.hoon
|%
::  an event as the calendar's file has it: a timed event's start and
::  end are instants; an all-day one's are naive dates at UTC midnight,
::  the end exclusive
::
+$  ev    [uid=@t title=@t start=@da end=@da allday=? place=@t series=?]
+$  next  [from=@da to=@da zone=@t evs=(list ev)]
+$  who   [name=@t child=?]                       ::  first word of the body's name
+$  occ   [ev kids=(list @t) drop=@t pick=@t spot=@t]  ::  spot "lon,lat" or ''
+$  view  ?(%today %next %tomorrow %week)
::  orrery's weather: an hour of the hourly forecast, and a period of
::  the daily one, a day's (its high) or a night's (its low). Times UTC,
::  temperatures F, rain the chance in percent.
::
+$  hour    [start=@da end=@da temp=@ud short=@t]
+$  period  [start=@da day=? temp=@ud short=@t rain=@ud]
+$  sky     [hourly=(list hour) periods=(list period)]
::  the attributes read here that orrery folds a row per value
::
++  multi  ^-  (set @t)  (sy ~['drop-off' 'pick-up' 'participants' 'sphere'])
++  sep  ' · '                                  ::  between parts of a line
::  +parse-next: the calendar's file, or ~ when any part is missing or
::  of the wrong kind. Times are unix milliseconds.
::
++  parse-next
  |=  jon=json
  ^-  (unit next)
  =,  dejs-soft:format
  %.  jon
  %-  ot
  :~  from+di  to+di  zone+so
      :-  %events
      (ar (ot ~[uid+so title+so start+di end+di allday+bo location+so series+bo]))
  ==
::  +current: now is in the file's first day. from is that day's local
::  midnight, and a day runs at most 25 hours, when the clocks go back,
::  so a file whose from is further back is yesterday's.
::
++  current
  |=  [=next now=@da]
  ^-  ?
  &((lte from.next now) (lth now (add from.next ~h25)))
::  +people: each person body by id, with its first name and whether it
::  is a child, by the relationship orrery's +children reads
::
++  people
  |=  [ls=(list loaded:orr) now=@da]
  ^-  (map @t who)
  %-  malt
  %+  murn  ls
  |=  l=loaded:orr
  ^-  (unit [@t who])
  ?.  =(%person kind.body.l)  ~
  =/  w=(map @t (list row:orr))  (fold:orr rows.l multi now)
  =/  rel=@t  (lower:orr (trim-cord:orr (winner-text:orr w 'relationship')))
  `[id.l (first-word name.body.l) |(=('son' rel) =('daughter' rel) =('child' rel))]
++  first-word
  |=  t=@t
  ^-  @t
  =/  words=(list tape)  (split-ws:orr (trip t))
  ?~(words '' (crip i.words))
::  +namer: a ref's name on the screen: the names setting's, else the
::  person's first name, else the ref's text after its slash
::
++  namer
  |=  [names=(map @t @t) folk=(map @t who)]
  ^-  $-(@t @t)
  |=  ref=@t
  ^-  @t
  =/  given=@t  (fall (~(get by names) ref) '')
  ?.  =('' given)  given
  =/  w=(unit who)  (~(get by folk) ref)
  ?:  &(?=(^ w) !=('' name.u.w))  name.u.w
  =/  cut=(unit @ud)  (find "/" (trip ref))
  ?~(cut ref (rsh [3 +(u.cut)] ref))
::  +by-uid: each activity and situation by every calendar uid its rows
::  were imported from
::
++  by-uid
  |=  ls=(list loaded:orr)
  ^-  (map @t loaded:orr)
  %-  malt
  %-  zing
  %+  turn  ls
  |=  l=loaded:orr
  ^-  (list [@t loaded:orr])
  ?.  ?=(?(%activity %situation) kind.body.l)  ~
  %+  murn  rows.l
  |=  r=row:orr
  ^-  (unit [@t loaded:orr])
  =/  uid=@t  (uid-of-source:orr source.obs.r)
  ?:(=('' uid) ~ `[uid l])
::  +visible: not one of the hidden titles, both sides lower case and
::  trimmed, so a title pasted from the calendar as it is still hides
::
++  visible
  |=  [=ev hidden=(set @t)]
  ^-  ?
  =/  norm  |=(t=@t (lower:orr (trim-cord:orr t)))
  =/  t=@t  (norm title.ev)
  !(~(any in hidden) |=(h=@t =(t (norm h))))
::  +enrich: an event with its body's legs, children and place, or ~
::  for a work event. A moved instance, <uid>#<recurrence>, is found by
::  its series' uid. The rows are folded at the tick's time; the legs
::  are the occurrence's own weekday's.
::
++  enrich
  |=  [=ev idx=(map @t loaded:orr) folk=(map @t who) geo=(map @t @t) pins=(map @t @t) tz=@t now=@da]
  ^-  (unit occ)
  =/  hit=(unit loaded:orr)
    =/  whole  (~(get by idx) uid.ev)
    ?^  whole  whole
    =/  cut=(unit @ud)  (find "#" (trip uid.ev))
    ?~(cut ~ (~(get by idx) (end [3 u.cut] uid.ev)))
  =/  w=(map @t (list row:orr))  ?~(hit ~ (fold:orr rows.u.hit multi now))
  =/  all  |=(a=@t `(list row:orr)`(fall (~(get by w) a) ~))
  ?:  (lien (all 'sphere') |=(r=row:orr =('sphere/work' (ref-or-text:orr value.obs.r))))
    ~
  =/  day=@ud  (weekday ev tz)
  =/  kids=(list @t)
    %+  murn  (all 'participants')
    |=  r=row:orr
    ^-  (unit @t)
    =/  p=(unit who)  (~(get by folk) (ref-or-text:orr value.obs.r))
    ?.  &(?=(^ p) child.u.p)  ~
    `name.u.p
  :-  ~
  :*  ev  kids
      (leg-for:orr (all 'drop-off') day)
      (leg-for:orr (all 'pick-up') day)
      (spot place.ev (all 'location') geo pins)
  ==
::  +weekday: Sunday 0. A timed event's in tz; an all-day event's from
::  its date as written
::
++  weekday
  |=  [=ev tz=@t]
  ^-  @ud
  =/  at=@da  ?:(allday.ev start.ev (to-local:orr start.ev tz))
  =/  [[* y=@ud] m=@ud [d=@ud *]]  (yore at)
  (dow:orr y m d)
::  +spot: where an event is, "lon,lat": the geocache's point for its
::  address ("lat,lon", or "none"), else the pin for its body's place,
::  else ''
::
++  spot
  |=  [place=@t location=(list row:orr) geo=(map @t @t) pins=(map @t @t)]
  ^-  @t
  =/  ll  (geo-of:orr s+(fall (~(get by geo) (addr-key:orr place)) ''))
  ?^  ll  (rap 3 ~[lon.u.ll ',' lat.u.ll])
  ?~  location  ''
  =/  v=json  value.obs.i.location
  ?.  ?=([%o *] v)  ''
  (fall (~(get by pins) (gs:orr v 'ref')) '')
::  +legs: whether the row is gray, and the gray line naming who drives.
::  Her leg, or no leg at all, keeps the row plain, with a line for a
::  leg someone else has. Someone else with every leg grays the row.
::
++  legs
  |=  [=occ her=@t name=$-(@t @t)]
  ^-  [gray=? line=@t]
  =/  d=@t  drop.occ
  =/  p=@t  pick.occ
  =/  hers  |=(a=@t &(!=('' her) =(her a)))
  =/  off  |=(a=@t (cat 3 (name a) ' drops off'))
  =/  up  |=(a=@t (cat 3 (name a) ' picks up'))
  ?:  |((hers d) (hers p))
    :-  |
    ?:  &(!=('' d) !(hers d))  (off d)
    ?:  &(!=('' p) !(hers p))  (up p)
    ''
  ?:  =('' p)  ?:(=('' d) [| ''] [& (off d)])
  ?:  =('' d)  [& (up p)]
  ?:  =(d p)  [& (cat 3 (name d) ' drives')]
  [& (rap 3 ~[(off d) sep (up p)])]
::  +label: the title, with the child's name before it when the event
::  is one child's and the title does not already name them. The day
::  views join the two with sep; +label-by joins them with any text, as
::  the week's items do with a space.
::
++  label  |=(=occ ^-(@t (label-by occ sep)))
++  label-by
  |=  [=occ by=@t]
  ^-  @t
  ?.  ?=([@ ~] kids.occ)  title.occ
  =/  kid=@t  i.kids.occ
  ?^  (find (trip (lower:orr kid)) (trip (lower:orr title.occ)))  title.occ
  (rap 3 ~[kid by title.occ])
::  +place-name: an address's first part, trimmed, at most 32 characters
::
++  place-name
  |=  place=@t
  ^-  @t
  =/  t=tape  (trip place)
  =/  head=tape  (scag (fall (find "," t) (lent t)) t)
  (crip (tufa (scag 32 (tuba (trim-tape:orr head)))))
::  +on-day: the occurrences on a local date, day its wall clock
::  midnight. A timed one is on the local date of its start; an all-day
::  one on each date from its start up to its end.
::
++  on-day
  |=  [occs=(list occ) day=@da tz=@t]
  ^-  (list occ)
  =/  d=@da  (sub day (mod day ~d1))
  %+  skim  occs
  |=  o=occ
  ?:  allday.o  &((lte start.o d) (lth d end.o))
  =/  at=@da  (to-local:orr start.o tz)
  =(d (sub at (mod at ~d1)))
::  +trips: her trips, the timed occurrences whose row is not gray
::
++  trips
  |=  [occs=(list occ) her=@t name=$-(@t @t)]
  ^-  (list occ)
  (skim occs |=(o=occ &(!allday.o !gray:(legs o her name))))
::  +chains: the trips by start, a trip that starts at most 90 minutes
::  after the one before it in the same chain
::
++  chains
  |=  trips=(list occ)
  ^-  (list (list occ))
  =/  by=(list occ)  (sort trips |=([a=occ b=occ] (lth start.a start.b)))
  =|  out=(list (list occ))
  =|  cur=(list occ)                              ::  newest first
  |-
  =/  done  ?~(cur out [(flop cur) out])
  ?~  by  (flop done)
  ?:  &(?=(^ cur) (lte start.i.by (add start.i.cur ~m90)))
    $(by t.by, cur [i.by cur])
  $(by t.by, out done, cur ~[i.by])
::  +next-chain: the first chain whose first trip starts after now. One
::  that has begun is past, its later trips with it.
::
++  next-chain
  |=  [trips=(list occ) now=@da]
  ^-  (unit (list occ))
  =/  cs=(list (list occ))  (chains trips)
  |-
  ?~  cs  ~
  ?:  &(?=(^ i.cs) (gth start.i.i.cs now))  `i.cs
  $(cs t.cs)
::  +leave-by: when to leave for a first start, with 5 minutes to
::  spare, or ~ with no drive time
::
++  leave-by
  |=  [first=@da drive=(unit @dr)]
  ^-  (unit @da)
  ?~  drive  ~
  `(sub (sub first u.drive) ~m5)
::  +pick-view: the view for the hour. The evening starts at 18:30, or
::  when her last trip today ends if that is later, but by 22:00, when
::  the screen sleeps, and runs to 05:00; it shows the week from
::  Sunday's evening to Monday's 05:00, and tomorrow on the others. By
::  day, the next trip shows from an hour before leave-by (or before its
::  chain's first start, with no drive time) until that start, and
::  today otherwise.
::
++  pick-view
  |=  [now=@da tz=@t today=(list occ) chain=(unit (list occ)) leave=(unit @da)]
  ^-  view
  =/  l=@da  (to-local:orr now tz)
  =/  mid=@da  (sub l (mod l ~d1))
  =/  last=@da  (roll today |=([o=occ e=@da] (max e (to-local:orr end.o tz))))
  =/  eve=@da  (min (add mid ~h22) (max (add mid ~h18.m30) last))
  =/  dawn=@da  (add mid ~h5)
  ?:  |((lth l dawn) (gte l eve))
    =/  [[* y=@ud] m=@ud [d=@ud *]]  (yore l)
    =/  wd=@ud  (dow:orr y m d)
    ?:  |(&(=(0 wd) (gte l eve)) &(=(1 wd) (lth l dawn)))  %week
    %tomorrow
  ?~  chain  %today
  ?~  u.chain  %today
  =/  first=@da  start.i.u.chain
  ?:  &((lte (sub (fall leave first) ~h1) now) (lth now first))  %next
  %today
::  ==  the weather
::
::  +weather-of: orrery's weather.json, or ~ when weather is off ({}), a
::  period or hour will not parse (a temperature that is not a whole
::  number), or its point ("lat,lon") is more than 0.25° from home
::  ("lon,lat") in either axis. Orrery follows the phone when it is far
::  from home, and another city's weather is worse than none. Its alerts
::  are never read.
::
++  weather-of
  |=  [jon=json home=@t]
  ^-  (unit sky)
  =/  pt  (degrees (gs:orr jon 'point'))
  =/  hm  (degrees home)
  ?.  &(?=(^ pt) ?=(^ hm) (near -.u.pt +.u.hm) (near +.u.pt -.u.hm))  ~
  =,  dejs-soft:format
  =/  when  (ci de-iso:orr so)
  =/  hs  ((ar (ot ~[start+when end+when temp+ni short+so])) (gj:orr jon 'hourly'))
  =/  ps  ((ar (ot ~[start+when day+bo temp+ni short+so rain+ni])) (gj:orr jon 'periods'))
  ?.  &(?=(^ hs) ?=(^ ps))  ~
  `[u.hs u.ps]
::  +degrees: "a,b" as two decimal degrees, or ~
::
++  degrees
  |=  t=@t
  ^-  (unit [@rd @rd])
  =/  parts=(list @t)
    (turn (split-char:orr ',' (trip t)) |=(p=tape (trim-cord:orr (crip p))))
  ?.  ?=([@ @ ~] parts)  ~
  =/  a  (slaw %rd (cat 3 '.~' i.parts))
  =/  b  (slaw %rd (cat 3 '.~' i.t.parts))
  ?.  &(?=(^ a) ?=(^ b))  ~
  `[u.a u.b]
++  near
  |=  [a=@rd b=@rd]
  ^-  ?
  =/  d=@rd  (sub:rd a b)
  (lte:rd ?:((lth:rd d .~0) (sub:rd .~0 d) d) .~0.25)
::  +outlook: a local date's high, sky and low. The high and sky are its
::  day period's, else its warmest hour and its first hour's sky (the
::  evening, after the service drops the day). The low is the night
::  that starts on it, the later when two do (after midnight and 18:00).
::
++  outlook
  |=  [s=sky day=@da tz=@t]
  ^-  (unit [high=@ud what=@t low=(unit @ud)])
  =/  on  |=(at=@da =(day (date-of at tz)))
  =/  ds=(list period)  (skim periods.s |=(p=period &(day.p (on start.p))))
  =/  ns=(list period)
    %+  sort  (skim periods.s |=(p=period &(!day.p (on start.p))))
    |=([a=period b=period] (gth start.a start.b))
  =/  hs=(list hour)  (skim hourly.s |=(h=hour (on start.h)))
  =/  low=(unit @ud)  ?~(ns ~ `temp.i.ns)
  ?^  ds  `[temp.i.ds short.i.ds low]
  ?~  hs  ~
  `[(roll (turn hs |=(h=hour temp.h)) max) short.i.hs low]
::  ==  the screen's words
::
++  day-names
  ^-  (list @t)
  ~['Sunday' 'Monday' 'Tuesday' 'Wednesday' 'Thursday' 'Friday' 'Saturday']
++  month-names
  ^-  (list @t)
  ~['Jan' 'Feb' 'Mar' 'Apr' 'May' 'Jun' 'Jul' 'Aug' 'Sep' 'Oct' 'Nov' 'Dec']
++  num  |=(n=@ud ^-(@t (crip (a-co:co n))))
++  deg  |=(n=@ud ^-(@t (cat 3 (num n) '°')))
++  low-text  |=(l=(unit @ud) ^-(@t ?~(l '' (cat 3 'low ' (deg u.l)))))
::  +joined: the parts that are not empty, joined by one text
::
++  joined
  |=  [by=@t parts=(list @t)]
  ^-  @t
  (rap 3 (join by (skip parts |=(t=@t =('' t)))))
::  +uniq: each text once, where it first comes
::
++  uniq
  |=  ts=(list @t)
  ^-  (list @t)
  %+  roll  ts
  |=  [t=@t seen=(list @t)]
  ?^((find ~[t] seen) seen (snoc seen t))
::  +midnight: a wall clock time's date; +date-of: an instant's local
::  date; +wd: a date's weekday, Sunday 0; +after: the first date after
::  day that falls on a weekday
::
++  midnight  |=(at=@da ^-(@da (sub at (mod at ~d1))))
++  date-of  |=([at=@da tz=@t] ^-(@da (midnight (to-local:orr at tz))))
++  wd
  |=  day=@da
  ^-  @ud
  =/  [[* y=@ud] m=@ud [d=@ud *]]  (yore day)
  (dow:orr y m d)
++  after
  |=  [day=@da want=@ud]
  ^-  @da
  (add day (mul ~d1 +((mod (sub (add want 6) (wd day)) 7))))
::  +clock: a wall clock time as "h:mm" on 12 hours, with no am or pm
::
++  clock
  |=  wall=@da
  ^-  @t
  =/  mins=@ud  (div (mod wall ~d1) ~m1)
  =/  h=@ud  (mod (div mins 60) 12)
  =/  m=@ud  (mod mins 60)
  (rap 3 ~[(num ?:(=(0 h) 12 h)) ':' (num (div m 10)) (num (mod m 10))])
::  "Wed", "Dec 16", "Wed, Dec 16"
::
++  short-day  |=(day=@da ^-(@t (end [3 3] (snag (wd day) day-names))))
++  month-day
  |=  day=@da
  ^-  @t
  =/  [[* *] m=@ud [d=@ud *]]  (yore day)
  (rap 3 ~[(snag (dec m) month-names) ' ' (num d)])
++  dated  |=(day=@da ^-(@t (rap 3 ~[(short-day day) ', ' (month-day day)])))
::  +in-order: a day's all-day occurrences as given, then its timed ones
::  by start
::
++  in-order
  |=  os=(list occ)
  ^-  (list occ)
  %+  weld  (skim os |=(o=occ allday.o))
  (sort (skip os |=(o=occ allday.o)) |=([a=occ b=occ] (lth start.a start.b)))
::  ==  the payload
::
::  +payload: the merge variables the markup draws, for a view at now.
::  Every view has view, head, label (the footer's), at (the tick's
::  time, and on the week its day too, so a stale week is plain),
::  allday and side, a list of blocks {k, big, v}; a block with
::  nothing to say is left out. The day views add rows and none, the
::  next view its banner, and the week its days.
::
++  payload
  |=  $:  =view  now=@da  tz=@t  occs=(list occ)  her=@t  name=$-(@t @t)
          chain=(unit (list occ))  leave=(unit @da)  sky=(unit sky)  groceries=(unit @ud)
      ==
  ^-  json
  =/  l=@da  (to-local:orr now tz)
  =/  today=@da  (midnight l)
  ::  before 05:00 the evening's tomorrow is still the day ahead
  =/  dawn=?  (lth l (add today ~h5))
  |^
  =/  at=@t  ?.(?=(%week view) (clock l) (rap 3 ~[(short-day today) ' ' (clock l)]))
  %-  pairs:enjs:format
  %+  weld  `(list [@t json])`~[['view' s+view] ['at' s+at]]
  ?-  view
    %today     today-view
    %next      next-view
    %tomorrow  tomorrow-view
    %week      week-view
  ==
  ::  today: its timed events, its weather, the count, tomorrow's first
  ::
  ++  today-view
    ^-  (list [@t json])
    =/  rows=(list occ)  (fewer (timed today))
    %+  weld  (day-fields 'Today' (dated today) today rows ?~(rows 'Nothing today.' ''))
    ~[(side ~[(sky-block '' today) groceries-block tomorrow-block])]
  ::  past five rows, the rows that have ended (at or before now) go,
  ::  the earliest first, until five are left; a row that has not
  ::  ended always stays, however many that leaves
  ::
  ++  fewer
    |=  rows=(list occ)
    ^-  (list occ)
    =/  over=@ud  (sub (max 5 (lent rows)) 5)
    |-
    ?~  rows  ~
    ?:  &(!=(0 over) (lte end.i.rows now))  $(rows t.rows, over (dec over))
    [i.rows $(rows t.rows)]
  ::  next: the banner, then today's events still to start, the
  ::  temperature now, the count and tomorrow's first
  ::
  ++  next-view
    ^-  (list [@t json])
    =/  rows=(list occ)  (skim (timed today) |=(o=occ (gth start.o now)))
    ;:  weld
      (day-fields 'Today' (dated today) today rows ?~(rows 'Nothing today.' ''))
      banner
      ~[(side ~[now-block groceries-block tomorrow-block])]
    ==
  ::  tomorrow: the day ahead, its weather, the count and the weekend
  ::
  ++  tomorrow-view
    ^-  (list [@t json])
    =/  day=@da  ?:(dawn today (add today ~d1))
    =/  rows=(list occ)  (timed day)
    %+  weld
      (day-fields 'Tomorrow' (rap 3 ~['Tomorrow' sep (dated day)]) day rows (late-start rows))
    ~[(side ~[(sky-block 'TOMORROW' day) groceries-block (weekend day)])]
  ::  the week: Monday to Sunday of the coming week, the busiest day,
  ::  the count and the week's weather
  ::
  ++  week-view
    ^-  (list [@t json])
    =/  mon=@da  (after ?:(dawn (sub today ~d1) today) 1)
    =/  ds=(list @da)  (turn (gulf 0 6) |=(i=@ud `@da`(add mon (mul i ~d1))))
    :~  ['head' s+(cat 3 'Week of ' (month-day mon))]
        ['label' s+'This week']
        ['allday' s+'']
        ['days' a+(turn ds week-day)]
        (side ~[(busiest ds) groceries-block (week-block ds)])
    ==
  ++  day-fields
    |=  [foot=@t head=@t day=@da rows=(list occ) empty=@t]
    ^-  (list [@t json])
    =/  all=(list occ)  (skim (on-day occs day tz) |=(o=occ allday.o))
    :~  ['head' s+head]
        ['label' s+foot]
        ['allday' s+(joined sep (turn all |=(o=occ title.o)))]
        ['rows' a+(turn rows row)]
        ['none' s+empty]
    ==
  ++  side
    |=  bs=(list (unit json))
    ^-  [@t json]
    ['side' a+(murn bs same)]
  ++  timed
    |=  day=@da
    ^-  (list occ)
    (skip (in-order (on-day occs day tz)) |=(o=occ allday.o))
  ++  time-of  |=(at=@da ^-(@t (clock (to-local:orr at tz))))
  ++  gray-flag  |=(g=? ^-(json n+?:(g ~.1 ~.0)))
  ++  row
    |=  o=occ
    ^-  json
    =/  g  (legs o her name)
    %-  pairs:enjs:format
    :~  ['t' s+(time-of start.o)]
        ['e' s+(label o)]
        ['s' s+(place-name place.o)]
        ['g' s+line.g]
        ['o' (gray-flag gray.g)]
    ==
  ::  a week's item: the child and title joined by a space, the place
  ::  of a one-off only, and w naming who holds the legs of a gray one
  ::
  ++  week-day
    |=  day=@da
    ^-  json
    %-  pairs:enjs:format
    :~  ['d' s+(short-day day)]
        ['x' a+(turn (in-order (on-day occs day tz)) item)]
    ==
  ++  item
    |=  o=occ
    ^-  json
    =/  g  (legs o her name)
    =/  who=(list @t)  (murn ~[drop.o pick.o] |=(r=@t ?:(=('' r) ~ `(name r))))
    =/  ps=(list [@t json])
      :~  ['t' s+?:(allday.o '' (time-of start.o))]
          ['e' s+(label-by o ' ')]
          ['w' s+?.(gray.g '' (joined ' & ' (uniq who)))]
          ['o' (gray-flag gray.g)]
      ==
    %-  pairs:enjs:format
    ?:(series.o ps [['p' s+(place-name place.o)] ps])
  ::  with a leave-by: who, by each trip's children or title, and where,
  ::  by each trip's place and time. Without: the first trip.
  ::
  ++  banner
    ^-  (list [@t json])
    ?~  chain  ~
    =/  c=(list occ)  u.chain
    ?~  c  ~
    =/  [lead=@t who=@t where=@t]
      ?~  leave
        ['NEXT' (rap 3 ~[(time-of start.i.c) ' ' (label i.c)]) '']
      :+  (cat 3 'LEAVE BY ' (time-of u.leave))
        (joined ', then ' (turn c |=(o=occ ?~(kids.o title.o (joined ' & ' kids.o)))))
      (joined sep (turn c |=(o=occ (joined ' ' ~[(place-name place.o) (time-of start.o)]))))
    ~[['banner' (pairs:enjs:format ~[['lead' s+lead] ['who' s+who] ['where' s+where]])]]
  ::  "Nothing before 9." when the day's first timed event is at 9:00
  ::  or later ("Nothing before 9:30." off the hour)
  ::
  ++  late-start
    |=  rows=(list occ)
    ^-  @t
    ?~  rows  'Nothing planned.'
    =/  w=@da  (to-local:orr start.i.rows tz)
    ?:  (lth (mod w ~d1) ~h9)  ''
    =/  c=@t  (clock w)
    =?  c  =(0 (mod (div w ~m1) 60))  (end [3 (sub (met 3 c) 3)] c)
    (rap 3 ~['Nothing before ' c '.'])
  ::  ==  the side blocks
  ::
  ++  block
    |=  [k=@t big=@t v=@t]
    ^-  json
    (pairs:enjs:format ~[['k' s+k] ['big' s+big] ['v' s+v]])
  ++  sky-block
    |=  [k=@t day=@da]
    ^-  (unit json)
    ?~  sky  ~
    =/  o  (outlook u.sky day tz)
    ?~  o  ~
    `(block k (deg high.u.o) (joined sep ~[what.u.o (low-text low.u.o)]))
  ::  the hour now's temperature, and tonight's low
  ::
  ++  now-block
    ^-  (unit json)
    ?~  sky  ~
    =/  hs  (skim hourly.u.sky |=(h=hour &((lte start.h now) (lth now end.h))))
    ?~  hs  ~
    =/  o  (outlook u.sky today tz)
    `(block '' (deg temp.i.hs) (joined sep ~['now' (low-text ?~(o ~ low.u.o))]))
  ++  groceries-block
    ^-  (unit json)
    ?~  groceries  ~
    `(block 'GROCERY LIST' (num u.groceries) ?:(=(1 u.groceries) 'item' 'items'))
  ::  tomorrow's first timed event
  ::
  ++  tomorrow-block
    ^-  (unit json)
    =/  rows=(list occ)  (timed (add today ~d1))
    ?~  rows  ~
    `(block 'TOMORROW' '' (rap 3 ~[(time-of start.i.rows) ' ' (label i.rows)]))
  ::  the one-off events on the weekend days after day, up to the Sunday
  ::  on or after it, by title: "Recital Sat 4:30 & Sun 2:00". A
  ::  Saturday has only its Sunday, and a Sunday none.
  ::
  ++  weekend
    |=  day=@da
    ^-  (unit json)
    =/  sun=@da  ?:(=(0 (wd day)) day (after day 0))
    =/  hits=(list [title=@t when=@t])
      %-  zing
      %+  turn  (skip `(list @da)`~[(sub sun ~d1) sun] |=(d=@da (lte d day)))
      |=  d=@da
      %+  turn  (skip (in-order (on-day occs d tz)) |=(o=occ series.o))
      |=  o=occ
      [title.o (joined ' ' ~[(short-day d) ?:(allday.o '' (time-of start.o))])]
    ?~  hits  ~
    =/  each
      |=  t=@t
      (rap 3 ~[t ' ' (joined ' & ' (murn hits |=([a=@t b=@t] ?.(=(a t) ~ `b))))])
    `(block 'THIS WEEKEND' '' (joined sep (turn (uniq (turn hits head)) each)))
  ::  the day with the most of her trips, the earliest of a tie
  ::
  ++  busiest
    |=  ds=(list @da)
    ^-  (unit json)
    =/  best=[n=@ud on=@da]
      %+  roll  ds
      |=  [d=@da b=[n=@ud on=@da]]
      =/  n=@ud  (lent (trips (on-day occs d tz) her name))
      ?:((gth n n.b) [n d] b)
    ?:  =(0 n.best)  ~
    =/  v=@t  (rap 3 ~[(num n.best) ' trip' ?:(=(1 n.best) '' 's')])
    `(block 'BUSIEST' (snag (wd on.best) day-names) v)
  ::  the range of the week's highs, and which days' periods reach a 40%
  ::  chance of rain
  ::
  ++  week-block
    |=  ds=(list @da)
    ^-  (unit json)
    ?~  sky  ~
    =/  his=(list @ud)  (sort (murn ds |=(d=@da (bind (outlook u.sky d tz) head))) lth)
    ?~  his  ~
    =/  top=@ud  (rear his)
    =/  range=@t  ?:(=(i.his top) (deg top) (rap 3 ~[(num i.his) '–' (deg top)]))
    =/  wet=(list @t)
      %+  murn  ds
      |=  d=@da
      ?.  (lien periods.u.sky |=(p=period &((gte rain.p 40) =(d (date-of start.p tz)))))
        ~
      `(short-day d)
    `(block 'WEEK' '' (joined sep ~[range ?~(wet 'dry' (cat 3 'rain ' (joined ', ' wet)))]))
  --
::  ==  under 5 KB
::
::  +shed: the payload fitted to max bytes. While it is over, every
::  place goes, then each gray row and item, then each title is cut to
::  24 characters. A plain row or item is never dropped, so a payload
::  may stay over.
::
++  shed
  |=  [jon=json max=@ud]
  ^-  json
  |^  =/  steps=(list $-(json (unit json)))  ~[unplace ungray clip]
      |-
      ?:  (lte (met 3 (en:json:html jon)) max)  jon
      ?~  steps  jon
      $(jon (each-item jon i.steps), steps t.steps)
  ++  unplace
    |=  j=json
    ^-  (unit json)
    ?.  ?=([%o *] j)  `j
    `o+(~(del by (~(del by p.j) 's')) 'p')
  ++  ungray
    |=  j=json
    ^-  (unit json)
    ?:(=(n+~.1 (gj:orr j 'o')) ~ `j)
  ++  clip
    |=  j=json
    ^-  (unit json)
    :-  ~
    %^  alter  j  'e'
    |=(e=json ?.(?=([%s *] e) e s+(crip (tufa (scag 24 (tuba (trip p.e)))))))
  --
::  +each-item: a gate run over each row and each day's item, ~ dropping
::  it
::
++  each-item
  |=  [jon=json f=$-(json (unit json))]
  ^-  json
  =/  run  |=(l=json ^-(json ?.(?=([%a *] l) l a+(murn p.l |=(j=json (f j))))))
  %^  alter  (alter jon 'rows' run)  'days'
  |=(ds=json ?.(?=([%a *] ds) ds a+(turn p.ds |=(d=json (alter d 'x' run)))))
::  +alter: an object with a gate run over one key's value, if it has it
::
++  alter
  |=  [jon=json k=@t f=$-(json json)]
  ^-  json
  ?.  ?=([%o *] jon)  jon
  =/  v=(unit json)  (~(get by p.jon) k)
  ?~  v  jon
  o+(~(put by p.jon) k (f u.v))
--
