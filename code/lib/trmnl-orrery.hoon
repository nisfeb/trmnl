::  trmnl-orrery: the orrery arms the trmnl desk reads with, and two
::  clock conversions of its own.
::
::    A desk cannot import another desk's lib, so these arms are copied
::    from orrery's code/lib/orrery.hoon at orrery version 156. Each is
::    verbatim, with the comments it has there, so a diff against that
::    file shows any drift. Each section names the lines it came from.
::    Like orrery's lib, this one imports nothing.
::
::    Copied because trmnl uses them: the types body, source, obs, row,
::    loaded and zone; +zones, +dow, +in-dst, +de-iso, +en-iso, +gj,
::    +gs, +ga, +read-body, +read-obs, +is-live, +later, +find-value,
::    +fold, +fold-next, +fold-base, +winner-text, +ref-or-text,
::    +leg-days, +leg-for, +addr-key, +geo-of and +uid-of-source.
::
::    Copied because those call them: the types bid, body-1,
::    stored-body, stored-body-1 and stored-obs; +en-iso-yore,
::    +first-sunday, +last-sunday, +lower, +skip-spaces, +trim-tape,
::    +trim-cord, +split-char, +split-ws and +coordinate.
::
::    trmnl's own, at the end: +to-local and +to-utc.
::
|%
::  ~~  orrery lines 11 to 27
+$  bid     @t                                  ::  "<kind>/<slug>"
+$  body    [kind=@tas name=@t aliases=(set @t) created=@da ship=(unit @p)]
+$  body-1  [kind=@tas name=@t aliases=(set @t) created=@da]
+$  source  [kind=@t id=@t]
+$  obs
  $:  subject=bid
      attr=@t
      value=json
      at=@da                                    ::  when it became true
      until=(unit @da)                          ::  expected end
      conf=@ud                                  ::  0 to 100
      =source
      by=@t
      seen=@da                                  ::  when the ship recorded it
      retracted=?
      note=@t                                   ::  why it was retracted
  ==
::  ~~  orrery lines 53 to 59
::  what the grubs hold: a version head in front of each shape, so a
::  later shape is told apart by the reader instead of clamming by luck.
::  %1 bodies and actions are lifted by the readers; new writes are %2.
::
+$  stored-body      [%2 =body]
+$  stored-body-1    [%1 =body-1]
+$  stored-obs       [%1 =obs]
::  ~~  orrery lines 69 to 71
::  an observation with the grub name it lives under
::
+$  row  [id=@ta =obs]
::  ~~  orrery lines 2765 to 2767
::  a loaded body: its id, its record and every observation row
::
+$  loaded  [id=bid =body rows=(list row)]
::  ~~  orrery lines 133 to 341
::  +de-iso: "2026-09-16T22:05:00Z" (a fraction is allowed and dropped,
::  Z only) to a @da, or ~
::
::    A day the month does not have is refused rather than rolled over:
::    +year turns 2026-02-30 into March, so the date is re-encoded and
::    compared with the ten characters the caller sent.
::
++  de-iso
  |=  t=@t
  ^-  (unit @da)
  =/  two   (bass 10 (stun [2 2] dit))
  =/  four  (bass 10 (stun [4 4] dit))
  =/  rule
    ;~  plug
      four
      ;~(pfix hep two)
      ;~(pfix hep two)
      ;~(pfix (just 'T') two)
      ;~(pfix col two)
      ;~(pfix col two)
      (punt ;~(pfix dot (plus dit)))
      (cold ~ (just 'Z'))
    ==
  =/  got  (rush t rule)
  ?~  got  ~
  =/  [y=@ud mo=@ud d=@ud h=@ud mi=@ud s=@ud *]  u.got
  ?.  ?&  (gte mo 1)   (lte mo 12)
          (gte d 1)    (lte d 31)
          (lth h 24)   (lth mi 60)  (lth s 60)
      ==
    ~
  =/  when=@da  (year [[& y] mo d h mi s ~])
  ?.  =((end [3 10] (en-iso when)) (end [3 10] t))  ~
  `when
::  +en-iso: a @da to "2026-09-16T22:05:00Z", whole seconds. From 1970
::  to the year 9999 by day arithmetic (version 121): a state view writes
::  a thousand of these, and +yore took a tenth of a millisecond each.
::  The civil date is Howard Hinnant's civil_from_days. Any other time
::  goes through +yore as it always did
::
++  en-iso
  |=  when=@da
  ^-  @t
  ?.  &((gte when ~1970.1.1) (lth when ~10000.1.1))  (en-iso-yore when)
  =/  secs=@ud  (div (sub when ~1970.1.1) ~s1)
  =/  sod=@ud  (mod secs 86.400)
  =/  z=@ud  (add (div secs 86.400) 719.468)
  =/  era=@ud  (div z 146.097)
  =/  doe=@ud  (sub z (mul era 146.097))
  =/  yoe=@ud  (div (sub (add (sub doe (div doe 1.460)) (div doe 36.524)) (div doe 146.096)) 365)
  =/  doy=@ud  (sub doe (sub (add (mul 365 yoe) (div yoe 4)) (div yoe 100)))
  =/  mp=@ud  (div (add (mul 5 doy) 2) 153)
  =/  d=@ud  +((sub doy (div (add (mul 153 mp) 2) 5)))
  =/  mo=@ud  ?:((lth mp 10) (add mp 3) (sub mp 9))
  =/  y=@ud  :(add yoe (mul era 400) ?:((lte mo 2) 1 0))
  =/  two  |=(n=@ud ^-(@t (cat 3 (add '0' (div n 10)) (add '0' (mod n 10)))))
  %+  rap  3
  :~  (two (div y 100))  (two (mod y 100))  '-'  (two mo)  '-'  (two d)  'T'
      (two (div sod 3.600))  ':'  (two (mod (div sod 60) 60))  ':'  (two (mod sod 60))  'Z'
  ==
++  en-iso-yore
  |=  when=@da
  ^-  @t
  =/  [[* y=@ud] mo=@ud [d=@ud h=@ud mi=@ud s=@ud *]]  (yore when)
  =/  yy=tape  ((d-co:co 4) y)
  =/  mm=tape  ((d-co:co 2) mo)
  =/  dd=tape  ((d-co:co 2) d)
  =/  hh=tape  ((d-co:co 2) h)
  =/  ii=tape  ((d-co:co 2) mi)
  =/  ss=tape  ((d-co:co 2) s)
  (crip "{yy}-{mm}-{dd}T{hh}:{ii}:{ss}Z")
::  a named zone: how far from UTC its clock stands, in minutes, in
::  winter and in summer, and which summer rule it keeps. west is the
::  side of UTC the clock is on.
::
+$  zone  [west=? std=@ud dst=@ud rule=?(%us %uk %au %nz %none)]
::  +zones: the zones the ship can render a local clock for. The owner's
::  timezone is a name from the generator's config, and any name not
::  here leaves the time in UTC.
::
++  zones
  ^-  (map @t zone)
  %-  ~(gas by *(map @t zone))
  ^-  (list [@t zone])
  :~  ::  North America (US DST rule); Arizona and Hawaii do not shift
      ['America/New_York' & 300 240 %us]
      ['America/Detroit' & 300 240 %us]
      ['America/Toronto' & 300 240 %us]
      ['America/Chicago' & 360 300 %us]
      ['America/Winnipeg' & 360 300 %us]
      ['America/Denver' & 420 360 %us]
      ['America/Edmonton' & 420 360 %us]
      ['America/Phoenix' & 420 420 %none]
      ['America/Los_Angeles' & 480 420 %us]
      ['America/Vancouver' & 480 420 %us]
      ['America/Anchorage' & 540 480 %us]
      ['America/Halifax' & 240 180 %us]
      ['America/St_Johns' & 210 150 %us]
      ['Pacific/Honolulu' & 600 600 %none]
      ['America/Mexico_City' & 360 360 %none]
      ['America/Sao_Paulo' & 180 180 %none]
      ['America/Argentina/Buenos_Aires' & 180 180 %none]
      ['America/Bogota' & 300 300 %none]
      ::  Europe and Africa (EU/UK DST rule: same dates as the UK)
      ['Europe/London' | 0 60 %uk]
      ['Europe/Dublin' | 0 60 %uk]
      ['Europe/Lisbon' | 0 60 %uk]
      ['Atlantic/Reykjavik' | 0 0 %none]
      ['Europe/Madrid' | 60 120 %uk]
      ['Europe/Paris' | 60 120 %uk]
      ['Europe/Berlin' | 60 120 %uk]
      ['Europe/Rome' | 60 120 %uk]
      ['Europe/Amsterdam' | 60 120 %uk]
      ['Europe/Brussels' | 60 120 %uk]
      ['Europe/Zurich' | 60 120 %uk]
      ['Europe/Vienna' | 60 120 %uk]
      ['Europe/Prague' | 60 120 %uk]
      ['Europe/Warsaw' | 60 120 %uk]
      ['Europe/Stockholm' | 60 120 %uk]
      ['Europe/Oslo' | 60 120 %uk]
      ['Europe/Copenhagen' | 60 120 %uk]
      ['Europe/Athens' | 120 180 %uk]
      ['Europe/Helsinki' | 120 180 %uk]
      ['Europe/Bucharest' | 120 180 %uk]
      ['Europe/Kyiv' | 120 180 %uk]
      ['Europe/Istanbul' | 180 180 %none]
      ['Europe/Moscow' | 180 180 %none]
      ['Africa/Cairo' | 120 120 %none]
      ['Africa/Johannesburg' | 120 120 %none]
      ['Africa/Lagos' | 60 60 %none]
      ['Africa/Nairobi' | 180 180 %none]
      ::  Asia and the Gulf (no DST)
      ['Asia/Dubai' | 240 240 %none]
      ['Asia/Karachi' | 300 300 %none]
      ['Asia/Kolkata' | 330 330 %none]
      ['Asia/Dhaka' | 360 360 %none]
      ['Asia/Bangkok' | 420 420 %none]
      ['Asia/Jakarta' | 420 420 %none]
      ['Asia/Shanghai' | 480 480 %none]
      ['Asia/Singapore' | 480 480 %none]
      ['Asia/Hong_Kong' | 480 480 %none]
      ['Asia/Taipei' | 480 480 %none]
      ['Asia/Manila' | 480 480 %none]
      ['Asia/Tokyo' | 540 540 %none]
      ['Asia/Seoul' | 540 540 %none]
      ::  Australia and New Zealand (southern-hemisphere DST)
      ['Australia/Perth' | 480 480 %none]
      ['Australia/Brisbane' | 600 600 %none]
      ['Australia/Sydney' | 600 660 %au]
      ['Australia/Melbourne' | 600 660 %au]
      ['Australia/Adelaide' | 570 630 %au]
      ['Pacific/Auckland' | 720 780 %nz]
      ['UTC' | 0 0 %none]
  ==
::  +dow: the day of the week of a date, 0 for Sunday (Sakamoto's)
::
++  dow
  |=  [y=@ud m=@ud d=@ud]
  ^-  @ud
  =/  t=(list @ud)  ~[0 3 2 5 0 3 5 1 4 6 2 4]
  =/  yy=@ud  ?:((lth m 3) (dec y) y)
  =/  n=@ud  :(add yy (div yy 4) (div yy 400) (snag (dec m) t) d)
  (mod (sub n (div yy 100)) 7)
::  +first-sunday: the day of the month of a month's first Sunday
::
++  first-sunday
  |=  [y=@ud m=@ud]
  ^-  @ud
  (add 1 (mod (sub 7 (dow y m 1)) 7))
::  +last-sunday: the day of the month of the last Sunday, given the
::  month's last day
::
++  last-sunday
  |=  [y=@ud m=@ud last=@ud]
  ^-  @ud
  (sub last (dow y m last))
::  +in-dst: whether a moment falls in a zone's summer. The US rule runs
::  from the second Sunday of March to the first Sunday of November and
::  is judged on the standard clock; the UK rule runs from the last
::  Sunday of March to the last Sunday of October, both at 01:00 UTC.
::
++  in-dst
  |=  [z=zone when=@da]
  ^-  ?
  ?:  ?=(%none rule.z)  |
  ::  the US, AU and NZ rules switch on the standard local clock (east
  ::  zones add the offset, west zones subtract it); the EU/UK rule
  ::  switches at 01:00 UTC, the same instant whatever the offset
  =/  shift=@dr  (mul std.z ~m1)
  =/  t=@da  ?:(?=(%uk rule.z) when ?:(west.z (sub when shift) (add when shift)))
  =/  [[* y=@ud] *]  (yore t)
  ?:  ?=(%us rule.z)
    =/  start=@da  (year [[& y] 3 (add 7 (first-sunday y 3)) 2 0 0 ~])
    =/  end=@da  (year [[& y] 11 (first-sunday y 11) 1 0 0 ~])
    &((gte t start) (lth t end))
  ?:  ?=(%uk rule.z)
    =/  start=@da  (year [[& y] 3 (last-sunday y 3 31) 1 0 0 ~])
    =/  end=@da  (year [[& y] 10 (last-sunday y 10 31) 1 0 0 ~])
    &((gte t start) (lth t end))
  ::  southern hemisphere: summer wraps the new year, so DST holds before
  ::  the autumn end (first Sunday of April) or after the spring start
  ?:  ?=(%au rule.z)
    =/  spring=@da  (year [[& y] 10 (first-sunday y 10) 2 0 0 ~])
    =/  autumn=@da  (year [[& y] 4 (first-sunday y 4) 3 0 0 ~])
    |((gte t spring) (lth t autumn))
  ::  %nz: last Sunday of September to the first Sunday of April
  =/  spring=@da  (year [[& y] 9 (last-sunday y 9 30) 2 0 0 ~])
  =/  autumn=@da  (year [[& y] 4 (first-sunday y 4) 3 0 0 ~])
  |((gte t spring) (lth t autumn))
::  ~~  orrery lines 397 to 403
::  ==  json, read without crashing
::
++  gj                                          ::  a key's value, or null
  |=  [jon=json k=@t]
  ^-  json
  ?.  ?=([%o *] jon)  ~
  (fall (~(get by p.jon) k) ~)
::  ~~  orrery lines 419 to 423
++  gs                                          ::  a string, or ''
  |=  [jon=json k=@t]
  ^-  @t
  =/  v=json  (gj jon k)
  ?:(?=([%s *] v) p.v '')
::  ~~  orrery lines 456 to 460
++  ga                                          ::  an array's items, or ~
  |=  [jon=json k=@t]
  ^-  (list json)
  =/  v=json  (gj jon k)
  ?:(?=([%a *] v) p.v ~)
::  ~~  orrery lines 661 to 676
::  ==  readers: a stored noun to its shape, newest shape first, or ~
::
++  read-body
  |=  n=*
  ^-  (unit body)
  =/  r2  (mule |.(;;(stored-body n)))
  ?:  ?=(%& -.r2)  `body.p.r2
  =/  r1  (mule |.(;;(stored-body-1 n)))
  ?.  ?=(%& -.r1)  ~
  =/  b=body-1  body-1.p.r1
  `[kind.b name.b aliases.b created.b ~]
++  read-obs
  |=  n=*
  ^-  (unit obs)
  =/  r  (mule |.(;;(stored-obs n)))
  ?:(?=(%& -.r) `obs.p.r ~)
::  ~~  orrery lines 763 to 854
::  ==  the fold: live observations to current attributes
::
::  +is-live: not retracted, already true at when, not yet expired
::
++  is-live
  |=  [o=obs when=@da]
  ^-  ?
  ?&  !retracted.o
      (lte at.o when)
      ?~(until.o & (gth u.until.o when))
  ==
::  +later: a wins over b: the later at, then the later seen
::
++  later
  |=  [a=row b=row]
  ^-  ?
  ?:  =(at.obs.a at.obs.b)  (gth seen.obs.a seen.obs.b)
  (gth at.obs.a at.obs.b)
++  find-value
  |=  [rs=(list row) v=json]
  ^-  (unit row)
  ?~  rs  ~
  ?:  =(value.obs.i.rs v)  `i.rs
  $(rs t.rs)
::  +fold: attr to its winners. A single-valued attr keeps the latest
::  row; a multi-valued one (named in multi) keeps the latest row per
::  distinct value. A null value on a multi attr contributes nothing.
::  An activity's next is the soonest still ahead (+fold-next).
::
++  fold
  |=  [rows=(list row) multi=(set @t) when=@da]
  ^-  (map @t (list row))
  =/  live=(list row)  (skim rows |=(r=row (is-live obs.r when)))
  (fold-next (fold-base live multi) live when)
::  +fold-next: the soonest of the live next claims still ahead, laid
::  over the fold (version 134). The calendar reader writes each
::  series' next once, reconcile its own, a model or the owner theirs,
::  and the latest at was not the soonest: the series begun last, or
::  an occurrence that had just passed and was still both last and
::  next. A time past never wins; a claim that is no time (words, or
::  null) is taken only when no time is ahead, the latest said; a
::  cancelled activity has none
::
++  fold-next
  |=  [base=(map @t (list row)) live=(list row) when=@da]
  ^-  (map @t (list row))
  =/  cands=(list row)  (skim live |=(r=row =('next' attr.obs.r)))
  ?~  cands  base
  =/  st=(list row)  (fall (~(get by base) 'status') ~)
  ?:  &(?=(^ st) =(value.obs.i.st [%s 'cancelled']))  (~(del by base) 'next')
  =/  timed=(list [t=@da r=row])
    %+  murn  `(list row)`cands
    |=  r=row
    ^-  (unit [t=@da r=row])
    ?.  ?=([%s *] value.obs.r)  ~
    =/  t=(unit @da)  (de-iso p.value.obs.r)
    ?~  t  ~
    ?.  (gth u.t when)  ~
    `[u.t r]
  ?^  timed
    =/  best=[t=@da r=row]
      %+  roll  t.timed
      |=  [x=[t=@da r=row] acc=_i.timed]
      ?:  (lth t.x t.acc)  x
      ?:  &(=(t.x t.acc) (later r.x r.acc))  x
      acc
    (~(put by base) 'next' ~[r.best])
  =/  words=(list row)
    %+  skim  `(list row)`cands
    |=(r=row ?.(?=([%s *] value.obs.r) & =(~ (de-iso p.value.obs.r))))
  ?~  words  (~(del by base) 'next')
  (~(put by base) 'next' ~[(roll t.words |=([x=row acc=_i.words] ?:((later x acc) x acc)))])
::  +fold-base: the fold before +fold-next: a single-valued attr keeps
::  the latest row, a multi-valued one the latest row per value
::
++  fold-base
  |=  [live=(list row) multi=(set @t)]
  ^-  (map @t (list row))
  %+  roll  live
  |=  [r=row acc=(map @t (list row))]
  =/  attr=@t  attr.obs.r
  =/  cur=(list row)  (fall (~(get by acc) attr) ~)
  ?.  (~(has in multi) attr)
    ?~  cur  (~(put by acc) attr ~[r])
    ?:  (later r i.cur)  (~(put by acc) attr ~[r])
    acc
  ?~  value.obs.r  acc
  =/  same=(unit row)  (find-value cur value.obs.r)
  ?~  same  (~(put by acc) attr [r cur])
  ?.  (later r u.same)  acc
  =/  rest=(list row)  (skip cur |=(x=row =(value.obs.x value.obs.r)))
  (~(put by acc) attr [r rest])
::  ~~  orrery line 1110
++  lower  |=(t=@t ^-(@t (crip (cass (trip t)))))
::  ~~  orrery lines 2989 to 2996
::  +winner-text: the current string value of an attribute, or ''
::
++  winner-text
  |=  [winners=(map @t (list row)) name=@t]
  ^-  @t
  =/  w=(list row)  (fall (~(get by winners) name) ~)
  ?~  w  ''
  ?:(?=([%s *] value.obs.i.w) p.value.obs.i.w '')
::  ~~  orrery lines 3392 to 3400
::  +ref-or-text: a value as one token: a ref's id, a string, or its JSON
::
++  ref-or-text
  |=  v=json
  ^-  @t
  ?:  ?=([%o *] v)
    =/  r=(unit json)  (~(get by p.v) 'ref')
    ?:(?=([~ %s *] r) p.u.r (en:json:html v))
  ?:(?=([%s *] v) p.v (en:json:html v))
::  ~~  orrery lines 4161 to 4182
++  skip-spaces
  |=  t=tape
  ^-  tape
  ?:  &(?=(^ t) |(=(' ' i.t) =(9 i.t) =(10 i.t) =(13 i.t)))  $(t t.t)
  t
++  trim-tape  |=(t=tape ^-(tape (flop (skip-spaces (flop (skip-spaces t))))))
++  trim-cord  |=(t=@t ^-(@t (crip (trim-tape (trip t)))))
::  +split-char: the non-empty runs between one separator
::
++  split-char
  |=  [sep=@ t=tape]
  ^-  (list tape)
  =|  cur=tape
  =|  out=(list tape)
  |-
  ?~  t  (flop ?:(=(~ cur) out [(flop cur) out]))
  ?:  =(sep i.t)  $(t t.t, cur ~, out ?:(=(~ cur) out [(flop cur) out]))
  $(t t.t, cur [i.t cur])
++  split-ws
  |=  t=tape
  ^-  (list tape)
  (split-char ' ' (turn t |=(c=@ ?:(|(=(c 9) =(c 10) =(c 13)) ' ' c))))
::  ~~  orrery lines 7713 to 7734
::  +leg-days: the weekdays a leg row names, Sunday 0 (version 85)
::
++  leg-days
  |=  v=json
  ^-  (list @ud)
  ?.  ?=([%o *] v)  ~
  %+  murn  (ga v 'days')
  |=  d=json
  ^-  (unit @ud)
  ?.  ?=([%s *] d)  ~
  (find ~[(end [3 3] (lower (trim-cord p.d)))] `(list @t)`~['sun' 'mon' 'tue' 'wed' 'thu' 'fri' 'sat'])
::  +leg-for: who has a leg on a weekday: the newest row naming that
::  day, else the newest naming none; '' for nobody (version 85)
::
++  leg-for
  |=  [rows=(list row) day=@ud]
  ^-  @t
  =/  new=(list row)  (sort rows |=([a=row b=row] (gth at.obs.a at.obs.b)))
  =/  named=(list row)  (skim new |=(r=row ?=(^ (find ~[day] (leg-days value.obs.r)))))
  ?^  named  (ref-or-text value.obs.i.named)
  =/  plain=(list row)  (skim new |=(r=row =(~ (leg-days value.obs.r))))
  ?~(plain '' (ref-or-text value.obs.i.plain))
::  ~~  orrery lines 9985 to 10006
::  +addr-key: an address as the geocache keys it: lower case, one space
::
++  addr-key
  |=  t=@t
  ^-  @t
  =/  words=(list tape)  (split-ws (cass (trip t)))
  (crip (zing (join " " words)))
::  +geo-of: a place's geo as written, "lat,lon" or {lat, lon}, as text
::
++  geo-of
  |=  v=json
  ^-  (unit [lat=@t lon=@t])
  ?:  ?=([%o *] v)
    =/  la=json  (gj v 'lat')
    =/  lo=json  =/(x (gj v 'lon') ?~(x (gj v 'lng') x))
    ?.  &(?=([%n *] la) ?=([%n *] lo))  ~
    `[p.la p.lo]
  ?.  ?=([%s *] v)  ~
  =/  parts=(list @t)  (turn (split-char ',' (trip p.v)) |=(t=tape (trim-cord (crip t))))
  ?.  ?=([@ @ ~] parts)  ~
  ?.  &((coordinate i.parts 90) (coordinate i.t.parts 180))  ~
  `[i.parts i.t.parts]
::  ~~  orrery lines 10210 to 10219
::  +coordinate: a decimal degree no further than bound from zero: an
::  optional minus, digits, an optional point and digits
::
++  coordinate
  |=  [t=@t bound=@ud]
  ^-  ?
  =/  r  ;~(plug (punt hep) dem (punt ;~(pfix dot (plus nud))))
  =/  got  (rush t r)
  ?~  got  |
  (lte +<.u.got bound)
::  ~~  orrery lines 11182 to 11190
::  +uid-of-source: the calendar uid a row's source names, '' when the
::  row is not the calendar's
::
++  uid-of-source
  |=  s=source
  ^-  @t
  ?.  =('calendar' kind.s)  ''
  =/  cut=(unit @ud)  (find "/" (trip id.s))
  ?~(cut id.s (rsh [3 +(u.cut)] id.s))
::  ==  trmnl's own: the two clock conversions
::
::  +to-local: a UTC instant as a named zone's wall clock reads it, by
::  the arithmetic of orrery's +local-iso. An unknown zone stays UTC.
::
++  to-local
  |=  [at=@da tz=@t]
  ^-  @da
  =/  z=(unit zone)  (~(get by zones) tz)
  ?~  z  at
  =/  mins=@ud  ?:((in-dst u.z at) dst.u.z std.u.z)
  =/  shift=@dr  (mul mins ~m1)
  ?:(west.u.z (sub at shift) (add at shift))
::  +to-utc: a wall clock time in a named zone as a UTC instant, the
::  inverse of +to-local. Each of the zone's two offsets gives a
::  candidate, and a candidate fits when +to-local reads it back as the
::  wall time. In the hour the clocks go back both fit, and the earlier
::  wins. In the hour the clocks skip neither fits, and the winter
::  offset is used. An unknown zone stays UTC.
::
++  to-utc
  |=  [wall=@da tz=@t]
  ^-  @da
  =/  z=(unit zone)  (~(get by zones) tz)
  ?~  z  wall
  =/  back
    |=  mins=@ud
    ^-  @da
    =/  shift=@dr  (mul mins ~m1)
    ?:(west.u.z (add wall shift) (sub wall shift))
  =/  summer=@da  (back dst.u.z)
  =/  winter=@da  (back std.u.z)
  =/  summer-fits=?  =(wall (to-local summer tz))
  =/  winter-fits=?  =(wall (to-local winter tz))
  ?:  &(summer-fits winter-fits)  ?:((lth summer winter) summer winter)
  ?:(summer-fits summer winter)
--
