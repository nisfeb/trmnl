::  trmnl: the family screen's rows. The calendar's file of the next 8
::  days, which of its events show, and for each one: who drives each
::  leg, which child it is for, and where it is. Orrery's bodies answer
::  those, through the copied arms in trmnl-orrery. Then which events
::  fall on a day, her trips and their chains, when to leave, and which
::  view the hour gets.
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
::  is one child's and the title does not already name them
::
++  label
  |=  =occ
  ^-  @t
  ?.  ?=([@ ~] kids.occ)  title.occ
  =/  kid=@t  i.kids.occ
  ?^  (find (trip (lower:orr kid)) (trip (lower:orr title.occ)))  title.occ
  (rap 3 ~[kid sep title.occ])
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
::  when her last trip today ends if that is later, and runs to 05:00;
::  it shows the week from Sunday's evening to Monday's 05:00, and
::  tomorrow on the others. By day, the next trip shows from an hour
::  before leave-by (or before its chain's first start, with no drive
::  time) until that start, and today otherwise.
::
++  pick-view
  |=  [now=@da tz=@t today=(list occ) chain=(unit (list occ)) leave=(unit @da)]
  ^-  view
  =/  l=@da  (to-local:orr now tz)
  =/  mid=@da  (sub l (mod l ~d1))
  =/  last=@da  (roll today |=([o=occ e=@da] (max e (to-local:orr end.o tz))))
  =/  eve=@da  (max (add mid ~h18.m30) last)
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
--
