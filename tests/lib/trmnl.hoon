::  Unit tests for /lib/trmnl: the calendar's file, which events show,
::  who drives each leg, which child each is for, and where it is; the
::  weather, each view's payload, and its fit under 5 KB.
::
::    Everyone here is invented. Her ref is person/pat, person/me is Sam
::    through the names setting, the children are Ada and Max, Kim is a
::    neighbor, and person/gran has no body at all.
::
/+  *test, *trmnl, orr=trmnl-orrery
|%
++  ny   'America/New_York'
::  the tick: Thursday 2026-12-17, 7:00 in New York
::
++  now  ~2026.12.17..12.00.00
++  jo   |=(t=@t ^-(json (need (de:json:html t))))
::  a row of attr holding the JSON v, true from at, written by the
::  calendar import for the uid src, or by a model when src is ''
::
++  ob
  |=  [attr=@t v=@t at=@da src=@t]
  ^-  row:orr
  :-  ~.r
  :*  'x'  attr  (jo v)  at  ~  100
      ?:(=('' src) ['model' 'x'] ['calendar' src])
      'model'  at  |  ''
  ==
++  bod
  |=  [id=@t kind=@tas name=@t rows=(list row:orr)]
  ^-  loaded:orr
  [id [kind name ~ ~2026.1.1 ~] rows]
::  when the household's rows were written
::
++  then  ~2026.9.1
::  the household, and the events orrery imported from the calendar
::
++  world
  ^-  (list loaded:orr)
  :~  (bod 'person/pat' %person 'Pat Doe' ~[(ob 'relationship' '"wife"' then '')])
      (bod 'person/me' %person 'Samuel Doe' ~)
      (bod 'person/ada' %person 'Ada Doe' ~[(ob 'relationship' '"daughter"' then '')])
      (bod 'person/max' %person 'Max Doe' ~[(ob 'relationship' '" Son "' then '')])
      ::  a person's row from the calendar does not make Kim an event
      (bod 'person/kim' %person 'Kim Lee' ~[(ob 'phone' '"555-0100"' then 'kim-1')])
      ::  Pat drops off on Wednesdays and Sam on Thursdays; Sam's
      ::  Wednesday pick-up was written after the Wednesday class began
      %:  bod  'activity/ballet'  %activity  'Ballet'
        :~  (ob 'participants' '{"ref":"person/ada"}' then 'ballet-1')
            (ob 'participants' '{"ref":"person/pat"}' then 'ballet-1')
            (ob 'drop-off' '{"ref":"person/pat","days":["wednesday"]}' then '')
            (ob 'drop-off' '{"ref":"person/me","days":["thursday"]}' then '')
            (ob 'pick-up' '{"ref":"person/me","days":["wednesday"]}' ~2026.12.17..06.00.00 '')
            (ob 'pick-up' '{"ref":"person/pat","days":["thursday"]}' then '')
        ==
      ==
      %:  bod  'activity/gym'  %activity  'Gymnastics'
        :~  (ob 'participants' '{"ref":"person/max"}' then 'gym-1')
            (ob 'drop-off' '{"ref":"person/me"}' then '')
            (ob 'location' '{"ref":"place/gym"}' then '')
        ==
      ==
      %:  bod  'situation/standup'  %situation  'Standup'
        :~  (ob 'sphere' '{"ref":"sphere/home"}' then 'standup-1')
            (ob 'sphere' '{"ref":"sphere/work"}' then '')
        ==
      ==
      %:  bod  'activity/swim'  %activity  'Swim lessons'
        ~[(ob 'sphere' '{"ref":"sphere/home"}' then 'swim-1')]
      ==
  ==
++  an-ev
  |=  [uid=@t title=@t start=@da place=@t]
  ^-  ev
  [uid title start (add start ~h1) | place &]
++  occ-in
  |=  [=ev geo=(map @t @t) pins=(map @t @t)]
  ^-  (unit occ)
  (enrich ev (by-uid world) (people world now) geo pins ny now)
++  occ-of  |=(=ev (occ-in ev ~ ~))
++  name  (namer (my ~[['person/me' 'Sam']]) (people world now))
::  a 4:00 Wednesday ballet with the given legs
::
++  with-legs
  |=  [drop=@t pick=@t]
  ^-  occ
  [(an-ev 'x' 'Ballet' ~2026.12.16..21.00.00 '') ~ drop pick '']
::  a wall clock time in New York as an instant: on Wednesday
::  2026-12-16, or on the day given
::
++  ny-at  |=([day=@da t=@dr] ^-(@da (to-utc:orr (add day t) ny)))
++  wed  |=(t=@dr (ny-at ~2026.12.16 t))
::  an hour-long trip of hers, starting at an instant
::
++  trip-at
  |=  start=@da
  ^-  occ
  [(an-ev 'x' 'Ballet' start '') ~ 'person/pat' '' '']
::  the view at an instant, with her 4:00 Wednesday trip the next chain
::  and today's only trip, leaving by the time given
::
++  view-at
  |=  [at=@da leave=(unit @da)]
  ^-  view
  =/  four=occ  (trip-at (wed ~h16))
  (pick-view at ny ~[four] `~[four] leave)
::  ==  the calendar's file
::
++  test-parse-next
  =/  file=@t
    %+  rap  3
    :~  '{"from":1797397200000,"to":1798088400000,"zone":"America/New_York",'
        '"events":[{"uid":"ballet-1","title":"Ballet","start":1797454800000,'
        '"end":1797458400000,"allday":false,"location":"City Ballet",'
        '"series":true},{"uid":"eve-1","title":"Holiday",'
        '"start":1798070400000,"end":1798156800000,"allday":true,'
        '"location":"","series":false}]}'
    ==
  =/  want=next
    :^  ~2026.12.16..05.00.00  ~2026.12.24..05.00.00  ny
    :~  ['ballet-1' 'Ballet' ~2026.12.16..21.00.00 ~2026.12.16..22.00.00 | 'City Ballet' &]
        ['eve-1' 'Holiday' ~2026.12.24 ~2026.12.25 & '' |]
    ==
  ;:  weld
    (expect-eq !>(`(unit next)``want) !>((parse-next (jo file))))
    (expect-eq !>(~) !>((parse-next (jo '{"from":1797397200000,"to":1798088400000,"zone":"UTC"}'))))
    ::  an event the file does not spell out fails the whole file
    %+  expect-eq  !>(~)
    !>((parse-next (jo '{"from":1,"to":2,"zone":"UTC","events":[{"uid":"a","title":"A"}]}')))
  ==
::  midnight in New York is 05:00 UTC in December
::
++  test-current-rejects-yesterday
  =/  n=next  [~2026.12.16..05.00.00 ~2026.12.24..05.00.00 ny ~]
  ;:  weld
    (expect-eq !>(&) !>((current n ~2026.12.16..12.00.00)))
    (expect-eq !>(|) !>((current n(from ~2026.12.15..05.00.00) ~2026.12.16..12.00.00)))
    ::  a file from the future, and the edge 25 hours on
    (expect-eq !>(|) !>((current n ~2026.12.16..04.59.59)))
    (expect-eq !>(&) !>((current n ~2026.12.17..05.59.59)))
    (expect-eq !>(|) !>((current n ~2026.12.17..06.00.00)))
  ==
::  ==  who drives
::
++  test-legs-hers
  ;:  weld
    (expect-eq !>([| '']) !>((legs (with-legs 'person/pat' 'person/pat') 'person/pat' name)))
    (expect-eq !>([| '']) !>((legs (with-legs 'person/pat' '') 'person/pat' name)))
    (expect-eq !>([| '']) !>((legs (with-legs '' 'person/pat') 'person/pat' name)))
  ==
++  test-legs-nobody
  ;:  weld
    (expect-eq !>([| '']) !>((legs (with-legs '' '') 'person/pat' name)))
    ::  with her unset too
    (expect-eq !>([| '']) !>((legs (with-legs '' '') '' name)))
  ==
++  test-legs-other-picks-up
  ;:  weld
    %+  expect-eq  !>([| 'Sam picks up'])
    !>((legs (with-legs 'person/pat' 'person/me') 'person/pat' name))
    %+  expect-eq  !>([| 'Sam drops off'])
    !>((legs (with-legs 'person/me' 'person/pat') 'person/pat' name))
  ==
::  Sam is named by the setting, Kim by the body's first name, and gran
::  by the ref alone
::
++  test-legs-other-every-leg
  ;:  weld
    %+  expect-eq  !>([& 'Sam drops off'])
    !>((legs (with-legs 'person/me' '') 'person/pat' name))
    %+  expect-eq  !>([& 'Sam drives'])
    !>((legs (with-legs 'person/me' 'person/me') 'person/pat' name))
    %+  expect-eq  !>([& 'Sam drops off · Kim picks up'])
    !>((legs (with-legs 'person/me' 'person/kim') 'person/pat' name))
    %+  expect-eq  !>([& 'gran picks up'])
    !>((legs (with-legs '' 'person/gran') 'person/pat' name))
    ::  with her unset, nobody's leg is hers
    %+  expect-eq  !>([& 'Sam picks up'])
    !>((legs (with-legs '' 'person/me') '' name))
  ==
::  ==  an event and its body
::
::  Wednesday 23:30 in New York is Thursday 04:30 UTC. An all-day event
::  on Thursday is Thursday, though its UTC midnight is Wednesday there
::
++  test-enrich-weekday-of-occurrence
  =/  wed=occ  (need (occ-of (an-ev 'ballet-1' 'Ballet' ~2026.12.17..04.30.00 '')))
  =/  day=ev  (an-ev 'ballet-1' 'Ballet' ~2026.12.17 '')
  =/  thu=occ  (need (occ-of day(allday &)))
  ;:  weld
    (expect-eq !>(['person/pat' 'person/me']) !>([drop.wed pick.wed]))
    (expect-eq !>(`(list @t)`~['Ada']) !>(kids.wed))
    (expect-eq !>(['person/me' 'person/pat']) !>([drop.thu pick.thu]))
  ==
++  test-enrich-no-body
  =/  o=occ  (need (occ-of (an-ev 'nope' 'Tutor' ~2026.12.16..14.00.00 '')))
  ;:  weld
    (expect-eq !>(`(list @t)`~) !>(kids.o))
    (expect-eq !>(['' '' '']) !>([drop.o pick.o spot.o]))
    (expect-eq !>([| '']) !>((legs o 'person/pat' name)))
    ::  only activities and situations are found by uid
    (expect-eq !>(|) !>((~(has by (by-uid world)) 'kim-1')))
  ==
::  a body in the work sphere is dropped, even when it is home's too
::
++  test-enrich-work-dropped
  ;:  weld
    (expect-eq !>(~) !>((occ-of (an-ev 'standup-1' 'Standup' ~2026.12.16..14.00.00 ''))))
    %+  expect-eq  !>(&)
    !>(!=(~ (occ-of (an-ev 'swim-1' 'Swim lessons' ~2026.12.16..14.00.00 ''))))
  ==
++  test-enrich-moved-instance
  =/  o=occ  (need (occ-of (an-ev 'gym-1#20261216' 'Gymnastics' ~2026.12.16..21.00.00 '')))
  ;:  weld
    (expect-eq !>(`(list @t)`~['Max']) !>(kids.o))
    (expect-eq !>(['person/me' '']) !>([drop.o pick.o]))
    (expect-eq !>('gym-1#20261216') !>(uid.o))
  ==
::  the geocache is keyed by lower case, one space, and holds "lat,lon";
::  the gym's body names place/gym, which map.json pins
::
++  test-enrich-spot
  =/  geo=(map @t @t)
    %-  my
    :~  ['bluebird gym, 12 main st, town' '40.71,-74.01']
        ['city ballet' 'none']
    ==
  =/  pins=(map @t @t)  (my ~[['place/gym' '-74.00,40.70']])
  =/  at=@da  ~2026.12.16..21.00.00
  =/  spot-of
    |=  [uid=@t place=@t]
    ^-  @t
    spot:(need (occ-in (an-ev uid 'x' at place) geo pins))
  ;:  weld
    (expect-eq !>('-74.01,40.71') !>((spot-of 'gym-1' 'Bluebird  Gym, 12 MAIN St, Town')))
    (expect-eq !>('-74.00,40.70') !>((spot-of 'gym-1' 'City Ballet')))
    (expect-eq !>('-74.00,40.70') !>((spot-of 'gym-1' 'Elsewhere')))
    (expect-eq !>('') !>((spot-of 'swim-1' 'Elsewhere')))
    (expect-eq !>('') !>((spot-of 'nope' '')))
  ==
::  ==  how a row reads
::
++  test-label-child-prefix
  =/  o=occ  (with-legs '' '')
  ;:  weld
    (expect-eq !>('Ada · Ballet') !>((label o(kids `(list @t)`~['Ada']))))
    (expect-eq !>('Ballet') !>((label o(kids `(list @t)`~['Ada' 'Max']))))
    (expect-eq !>('Ballet') !>((label o)))
    ::  the week's items join them with a space
    (expect-eq !>('Ada Ballet') !>((label-by o(kids `(list @t)`~['Ada']) ' ')))
    (expect-eq !>('Ada ballet') !>((label-by o(kids `(list @t)`~['Ada'], title 'Ada ballet') ' ')))
  ==
++  test-label-no-double-name
  =/  o=occ  (with-legs '' '')
  =.  kids.o  ~['Ada']
  ;:  weld
    (expect-eq !>('Ada ballet') !>((label o(title 'Ada ballet'))))
    (expect-eq !>('Ballet with ADA') !>((label o(title 'Ballet with ADA'))))
  ==
++  test-place-name
  ;:  weld
    (expect-eq !>('Bluebird Gym') !>((place-name 'Bluebird Gym, 12 Main St, Town')))
    %+  expect-eq  !>('Riverside Community Center and N')
    !>((place-name 'Riverside Community Center and Natatorium Hall Two'))
    (expect-eq !>('City Ballet') !>((place-name '  City Ballet ')))
    (expect-eq !>('') !>((place-name '')))
  ==
++  test-visible
  =/  hid=(set @t)  (sy ~['gym'])
  =/  at=@da  ~2026.12.16..13.00.00
  ;:  weld
    (expect-eq !>(|) !>((visible (an-ev 'g' 'Gym' at '') hid)))
    (expect-eq !>(|) !>((visible (an-ev 'g' ' GYM ' at '') hid)))
    (expect-eq !>(&) !>((visible (an-ev 'g' 'Gymnastics' at '') hid)))
    ::  a hidden title as pasted from the calendar, case and spaces kept
    (expect-eq !>(|) !>((visible (an-ev 'g' 'gym' at '') (sy ~['Gym ']))))
  ==
::  ==  which day, which chain, which view
::
::  a two-day all-day event, the end exclusive, and a 23:30 Wednesday
::  trip, which is Thursday in UTC
::
++  test-on-day
  =/  hol=occ  (trip-at ~2026.12.16)
  =.  hol  hol(allday &, end ~2026.12.18)
  =/  late=occ  (trip-at (wed ~h23.m30))
  =/  os=(list occ)  ~[hol late]
  ;:  weld
    (expect-eq !>(`(list occ)`~[hol late]) !>((on-day os ~2026.12.16 ny)))
    (expect-eq !>(`(list occ)`~[hol]) !>((on-day os ~2026.12.17 ny)))
    (expect-eq !>(`(list occ)`~) !>((on-day os ~2026.12.18 ny)))
    (expect-eq !>(`(list occ)`~) !>((on-day os ~2026.12.15 ny)))
  ==
::  her trips are the timed ones whose row is not gray
::
++  test-trips
  =/  hers=occ  (with-legs 'person/pat' '')
  =/  gray=occ  (with-legs 'person/me' '')
  =/  day=occ  hers(allday &)
  %+  expect-eq  !>(`(list occ)`~[hers])
  !>((trips ~[gray hers day] 'person/pat' name))
::  each list is a chain's starts, given in any order
::
++  test-chains-90
  =/  starts
    |=  ts=(list @dr)
    ^-  (list (list @da))
    %+  turn  (chains (turn ts |=(t=@dr (trip-at (wed t)))))
    |=(c=(list occ) (turn c |=(o=occ start.o)))
  ;:  weld
    %+  expect-eq  !>(`(list (list @da))`~[~[(wed ~h16) (wed ~h16.m45)]])
    !>((starts ~[~h16 ~h16.m45]))
    %+  expect-eq  !>(`(list (list @da))`~[~[(wed ~h16) (wed ~h17.m30)]])
    !>((starts ~[~h17.m30 ~h16]))
    %+  expect-eq  !>(`(list (list @da))`~[~[(wed ~h16)] ~[(wed ~h17.m31)]])
    !>((starts ~[~h16 ~h17.m31]))
    ::  6:30 is 150 minutes after 4:00 but 75 after 5:15
    %+  expect-eq
      !>(`(list (list @da))`~[~[(wed ~h16) (wed ~h17.m15) (wed ~h18.m30)]])
    !>((starts ~[~h16 ~h17.m15 ~h18.m30]))
    (expect-eq !>(`(list (list @da))`~) !>((starts ~)))
  ==
++  test-leave-by
  ;:  weld
    (expect-eq !>(`(unit @da)``(wed ~h15.m35)) !>((leave-by (wed ~h16) `~m20)))
    (expect-eq !>(`(unit @da)`~) !>((leave-by (wed ~h16) ~)))
  ==
::  at 4:10 the 4:00 chain, with its 4:45, has begun
::
++  test-next-chain-skips-started
  =/  ts=(list occ)  (turn ~[~h16 ~h16.m45 ~h19] |=(t=@dr (trip-at (wed t))))
  ;:  weld
    %+  expect-eq  !>(`(unit (list occ))``~[(trip-at (wed ~h19))])
    !>((next-chain ts (wed ~h16.m10)))
    ::  before 4:00, the 4:00 and 4:45 trips
    %+  expect-eq  !>(`(unit (list occ))``(scag 2 ts))
    !>((next-chain ts (wed ~h15)))
    (expect-eq !>(`(unit (list occ))`~) !>((next-chain ts (wed ~h19))))
  ==
++  test-view-morning
  (expect-eq !>(`view`%today) !>((view-at (wed ~h7.m15) `(wed ~h15.m35))))
::  the banner runs from an hour before leave-by until the trip starts
::
++  test-view-banner
  =/  leave=(unit @da)  `(wed ~h15.m35)
  ;:  weld
    (expect-eq !>(`view`%today) !>((view-at (wed ~h14.m34) leave)))
    (expect-eq !>(`view`%next) !>((view-at (wed ~h14.m35) leave)))
    (expect-eq !>(`view`%next) !>((view-at (wed ~h15.m59) leave)))
    (expect-eq !>(`view`%today) !>((view-at (wed ~h16) leave)))
  ==
::  with no drive time, an hour before the trip itself
::
++  test-view-banner-no-route
  ;:  weld
    (expect-eq !>(`view`%today) !>((view-at (wed ~h14.m59) ~)))
    (expect-eq !>(`view`%next) !>((view-at (wed ~h15) ~)))
  ==
::  her last trip, listed first, ends at 19:00. However late her last
::  trip ends, at 22:30 or after midnight, the evening starts by 22:00,
::  when the screen sleeps.
::
++  test-view-evening
  =/  late=(list occ)  ~[(trip-at (wed ~h18)) (trip-at (wed ~h16))]
  =/  later=(list occ)  ~[(trip-at (wed ~h21.m30))]
  =/  owl=(list occ)  ~[(trip-at (wed ~h23.m30))]
  =/  thu  |=(t=@dr (ny-at ~2026.12.17 t))
  ;:  weld
    (expect-eq !>(`view`%today) !>((pick-view (wed ~h21.m59) ny later ~ ~)))
    (expect-eq !>(`view`%tomorrow) !>((pick-view (wed ~h22) ny later ~ ~)))
    (expect-eq !>(`view`%tomorrow) !>((pick-view (wed ~h22) ny owl ~ ~)))
    (expect-eq !>(`view`%today) !>((pick-view (wed ~h18.m29) ny ~ ~ ~)))
    (expect-eq !>(`view`%tomorrow) !>((pick-view (wed ~h18.m30) ny ~ ~ ~)))
    (expect-eq !>(`view`%today) !>((pick-view (wed ~h18.m30) ny late ~ ~)))
    (expect-eq !>(`view`%tomorrow) !>((pick-view (wed ~h19) ny late ~ ~)))
    (expect-eq !>(`view`%tomorrow) !>((pick-view (thu ~h4.m59) ny ~ ~ ~)))
    (expect-eq !>(`view`%today) !>((pick-view (thu ~h5) ny ~ ~ ~)))
  ==
::  Sunday 2026-12-20 and Monday 2026-12-21
::
++  test-view-sunday
  =/  sun  |=(t=@dr (ny-at ~2026.12.20 t))
  =/  mon  |=(t=@dr (ny-at ~2026.12.21 t))
  ;:  weld
    (expect-eq !>(`view`%week) !>((pick-view (sun ~h18.m30) ny ~ ~ ~)))
    (expect-eq !>(`view`%week) !>((pick-view (mon ~h4.m59) ny ~ ~ ~)))
    (expect-eq !>(`view`%today) !>((pick-view (mon ~h5) ny ~ ~ ~)))
    (expect-eq !>(`view`%tomorrow) !>((pick-view (sun ~h4.m59) ny ~ ~ ~)))
    (expect-eq !>(`view`%tomorrow) !>((pick-view (mon ~h18.m30) ny ~ ~ ~)))
  ==
::  the weekday is New York's: Sunday 20:00 there is Monday 01:00 UTC,
::  and Saturday 20:00 is Sunday 01:00 UTC
::
++  test-view-weekday-local
  ;:  weld
    %+  expect-eq  !>(`view`%week)
    !>((pick-view (ny-at ~2026.12.20 ~h20) ny ~ ~ ~))
    %+  expect-eq  !>(`view`%tomorrow)
    !>((pick-view (ny-at ~2026.12.19 ~h20) ny ~ ~ ~))
  ==
::  ==  the screen
::
::  the invented Wednesday 2026-12-16: swim lessons at 9:00 and Ada's
::  party at 11:00, with no legs, then her afternoon, Max's gymnastics
::  at 4:00 and Ada's ballet at 4:45, which she drops off and Sam picks
::  up. The tutor comes at 9:00 Thursday.
::
++  thu  |=(t=@dr (ny-at ~2026.12.17 t))
++  oc
  |=  [title=@t start=@da place=@t kids=(list @t) drop=@t pick=@t]
  ^-  occ
  [(an-ev 'x' title start place) kids drop pick '']
++  all-day
  |=  [title=@t day=@da]
  ^-  occ
  [['x' title day (add day ~d1) & '' |] ~ '' '' '']
++  gym
  (oc 'Gymnastics' (wed ~h16) 'Bluebird Gym, 12 Main St' ~['Max'] 'person/pat' 'person/me')
++  ballet  (oc 'Ballet' (wed ~h16.m45) 'City Ballet' ~['Ada'] 'person/pat' 'person/me')
++  tutor   (oc 'Tutor' (thu ~h9) '' ~ '' '')
++  wednesday
  ^-  (list occ)
  :~  (oc 'Swim lessons' (wed ~h9) '' ~ '' '')
      (oc 'Party' (wed ~h11) '' ~['Ada'] '' '')
      gym
      ballet
      tutor
  ==
::  the weather near home, as +weather-of reads it: Wednesday sunny, 71°
::  with a low of 54°, Thursday partly cloudy, 68° and 52°, and the hour
::  from 3:00 Wednesday, 74°
::
++  home  '-140.00,35.00'
++  sky-wed
  ^-  sky
  :-  ~[[(wed ~h15) (wed ~h16) 74 'Sunny']]
  :~  [(wed ~h6) & 71 'Sunny' 10]
      [(wed ~h18) | 54 'Clear' 0]
      [(thu ~h6) & 68 'Partly Cloudy' 20]
      [(thu ~h18) | 52 'Mostly Clear' 0]
  ==
::  orrery's weather.json for it, at a point, with Wednesday's high as
::  written there
::
++  weather-json
  |=  [point=@t high=@t]
  ^-  json
  %-  jo
  %+  rap  3
  :~  '{"point":"'  point  '","api":"https://api.weather.gov",'
      '"forecast_at":"2026-12-16T10:00:00Z","periods":['
      '{"start":"2026-12-16T11:00:00Z","end":"2026-12-16T23:00:00Z","day":true,'
      '"temp":'  high  ',"wind_lo":5,"wind_hi":10,"rain":10,"short":"Sunny"},'
      '{"start":"2026-12-16T23:00:00Z","end":"2026-12-17T11:00:00Z","day":false,'
      '"temp":54,"wind_lo":0,"wind_hi":5,"rain":0,"short":"Clear"},'
      '{"start":"2026-12-17T11:00:00Z","end":"2026-12-17T23:00:00Z","day":true,'
      '"temp":68,"wind_lo":5,"wind_hi":10,"rain":20,"short":"Partly Cloudy"},'
      '{"start":"2026-12-17T23:00:00Z","end":"2026-12-18T11:00:00Z","day":false,'
      '"temp":52,"wind_lo":0,"wind_hi":5,"rain":0,"short":"Mostly Clear"}],'
      '"hourly":[{"start":"2026-12-16T20:00:00Z","end":"2026-12-16T21:00:00Z",'
      '"day":true,"temp":74,"wind_lo":5,"wind_hi":5,"rain":0,"short":"Sunny"}],'
      '"alerts":[{"event":"Wind Advisory"}],"alerts_at":"2026-12-16T10:00:00Z",'
      '"note":""}'
  ==
::  JSON written over several lines, and a payload's plain fields
::
++  jl  |=(ts=(list @t) ^-(json (jo (rap 3 ts))))
++  heads
  |=  p=json
  ^-  [@t @t @t @t @t @t]
  =/  g  |=(k=@t (gs:orr p k))
  [(g 'view') (g 'head') (g 'label') (g 'at') (g 'allday') (g 'none')]
++  side-of  |=(p=json (gj:orr p 'side'))
++  her-day
  |=  [=view at=@da os=(list occ) chain=(unit (list occ)) leave=(unit @da)]
  ^-  json
  (payload view at ny os 'person/pat' name chain leave `sky-wed `28)
++  test-payload-today
  =/  p=json  (her-day %today (wed ~h7.m15) wednesday ~ ~)
  ::  at 6:15, after the weather service drops the day's period, the
  ::  hours that are left give the high and the sky
  =/  late=sky
    :-  ~[[(wed ~h17) (wed ~h18) 62 'Mostly Sunny'] [(wed ~h18) (wed ~h19) 64 'Clear']]
    ~[[(wed ~h18) | 54 'Clear' 0]]
  =/  eve=json  (payload %today (wed ~h18.m15) ny wednesday 'person/pat' name ~ ~ `late ~)
  =/  noon=json
    %:  payload  %today  (wed ~h0.m15)  ny
      ~[(oc 'Lunch' (wed ~h12.m5) '' ~ '' '') (oc 'Owl' (wed ~h0.m30) '' ~ '' '')]
      'person/pat'  name  ~  ~  ~  `1
    ==
  ;:  weld
    (expect-eq !>(['today' 'Wed, Dec 16' 'Today' '7:15' '' '']) !>((heads p)))
    %+  expect-eq
      !>  %-  jl
          :~  '[{"t":"9:00","e":"Swim lessons","s":"","g":"","o":0},'
              '{"t":"11:00","e":"Ada · Party","s":"","g":"","o":0},'
              '{"t":"4:00","e":"Max · Gymnastics","s":"Bluebird Gym",'
              '"g":"Sam picks up","o":0},'
              '{"t":"4:45","e":"Ada · Ballet","s":"City Ballet",'
              '"g":"Sam picks up","o":0}]'
          ==
    !>((gj:orr p 'rows'))
    %+  expect-eq
      !>  %-  jl
          :~  '[{"k":"","big":"71°","v":"Sunny · low 54°"},'
              '{"k":"GROCERY LIST","big":"28","v":"items"},'
              '{"k":"TOMORROW","big":"","v":"9:00 Tutor"}]'
          ==
    !>((side-of p))
    (expect-eq !>(~) !>((gj:orr p 'banner')))
    (expect-eq !>(~) !>((gj:orr p 'days')))
    %+  expect-eq  !>((jo '{"k":"","big":"64°","v":"Mostly Sunny · low 54°"}'))
    !>((snag 0 (ga:orr eve 'side')))
    ::  the clock has 12 hours, and a count of one is one item
    %+  expect-eq  !>(['12:15' `(list @t)`~['12:30' '12:05']])
    !>([(gs:orr noon 'at') (turn (ga:orr noon 'rows') |=(r=json (gs:orr r 't')))])
    %+  expect-eq  !>((jo '[{"k":"GROCERY LIST","big":"1","v":"item"}]'))
    !>((side-of noon))
  ==
::  a busy Wednesday of hour-long rows, with a camp from 7:00 to 3:00.
::  Past five rows, the rows that have ended go, the earliest first and
::  only as many as it takes; a row that has not ended always stays.
::
++  test-payload-today-busy
  =/  at  |=([title=@t t=@dr] (oc title (wed t) '' ~ '' ''))
  =/  camp=occ  (at 'Camp' ~h7)
  =.  end.camp  (wed ~h15)
  =/  shown
    |=  [now=@da os=(list occ)]
    ^-  (list @t)
    (turn (ga:orr (her-day %today now os ~ ~) 'rows') |=(r=json (gs:orr r 'e')))
  =/  six=(list occ)
    ~[camp (at 'A' ~h8) (at 'D' ~h14.m30) (at 'E' ~h16) (at 'F' ~h17) (at 'G' ~h18)]
  =/  seven=(list occ)
    ~[camp (at 'A' ~h8) (at 'B' ~h9) (at 'C' ~h13) (at 'D' ~h14.m30) (at 'E' ~h16) (at 'F' ~h17)]
  ;:  weld
    ::  in the morning nothing has ended, and all seven stay
    %+  expect-eq  !>(`(list @t)`~['Camp' 'A' 'B' 'C' 'D' 'E' 'F'])
    !>((shown (wed ~h7.m15) seven))
    ::  at 2:00 A, B and C have ended; two go, A and B, and the camp,
    ::  still on, stays ahead of C
    %+  expect-eq  !>(`(list @t)`~['Camp' 'C' 'D' 'E' 'F'])
    !>((shown (wed ~h14) seven))
    ::  of six, A goes as it ends at 9:00, and not a minute before
    (expect-eq !>(`(list @t)`~['Camp' 'D' 'E' 'F' 'G']) !>((shown (wed ~h9) six)))
    %+  expect-eq  !>(`(list @t)`~['Camp' 'A' 'D' 'E' 'F' 'G'])
    !>((shown (wed ~h8.m59) six))
    ::  five rows stay whole, ended or not
    (expect-eq !>(`(list @t)`~['Camp' 'A' 'D' 'E' 'F']) !>((shown (wed ~h14) (scag 5 six))))
    ::  and the next view still shows only what is to start
    %+  expect-eq  !>(`(list @t)`~['D' 'E' 'F'])
    !>((turn (ga:orr (her-day %next (wed ~h14) seven ~ ~) 'rows') |=(r=json (gs:orr r 'e'))))
  ==
::  at 3:00, with a 20-minute drive to the gym
::
++  test-payload-next
  =/  leave=(unit @da)  (leave-by (wed ~h16) `~m20)
  =/  p=json  (her-day %next (wed ~h15) wednesday `~[gym ballet] leave)
  ;:  weld
    (expect-eq !>(['next' 'Wed, Dec 16' 'Today' '3:00' '' '']) !>((heads p)))
    %+  expect-eq
      !>  %-  jl
          :~  '{"lead":"LEAVE BY 3:35","who":"Max, then Ada",'
              '"where":"Bluebird Gym 4:00 · City Ballet 4:45"}'
          ==
    !>((gj:orr p 'banner'))
    %+  expect-eq
      !>  %-  jl
          :~  '[{"t":"4:00","e":"Max · Gymnastics","s":"Bluebird Gym",'
              '"g":"Sam picks up","o":0},'
              '{"t":"4:45","e":"Ada · Ballet","s":"City Ballet",'
              '"g":"Sam picks up","o":0}]'
          ==
    !>((gj:orr p 'rows'))
    %+  expect-eq
      !>  %-  jl
          :~  '[{"k":"","big":"74°","v":"now · low 54°"},'
              '{"k":"GROCERY LIST","big":"28","v":"items"},'
              '{"k":"TOMORROW","big":"","v":"9:00 Tutor"}]'
          ==
    !>((side-of p))
  ==
++  test-payload-next-no-route
  =/  p=json  (her-day %next (wed ~h15) wednesday `~[gym ballet] ~)
  =/  both=occ  (oc 'Dentist' (wed ~h16) '' ~['Ada' 'Max'] '' '')
  ;:  weld
    %+  expect-eq  !>((jo '{"lead":"NEXT","who":"4:00 Max · Gymnastics","where":""}'))
    !>((gj:orr p 'banner'))
    ::  a trip for both children, with no place
    %+  expect-eq  !>((jo '{"lead":"LEAVE BY 3:35","who":"Ada & Max","where":"4:00"}'))
    !>((gj:orr (her-day %next (wed ~h15) ~[both] `~[both] `(wed ~h15.m35)) 'banner'))
    ::  with nothing left today
    %+  expect-eq  !>(['next' 'Wed, Dec 16' 'Today' '5:00' '' 'Nothing today.'])
    !>((heads (her-day %next (wed ~h17) wednesday `~[gym ballet] ~)))
  ==
::  Wednesday at 7:00 in the evening: Thursday has the tutor at 9:00, and
::  the weekend a recital, Saturday at 4:30 and Sunday at 2:00. The
::  weekend runs from the day after the day ahead to the Sunday on or
::  after it: Friday's is Saturday and Sunday, Saturday's is Sunday, and
::  Sunday has none.
::
++  test-payload-tomorrow-weekend
  =/  sat  |=(t=@dr (ny-at ~2026.12.19 t))
  =/  sun  |=(t=@dr (ny-at ~2026.12.20 t))
  =/  one  |=(o=occ o(series |))
  =/  os=(list occ)
    %+  weld  wednesday
    :~  (one (oc 'Recital' (sun ~h14) 'City Ballet' ~['Ada'] '' ''))
        (one (oc 'Recital' (sat ~h16.m30) 'City Ballet' ~['Ada'] '' ''))
        ::  the weekly class is not notable
        (oc 'Ballet' (sat ~h10) 'City Ballet' ~['Ada'] '' '')
        ::  nor a one-off the Saturday after
        (one (oc 'Fair' (ny-at ~2026.12.26 ~h10) '' ~ '' ''))
    ==
  =/  p=json  (her-day %tomorrow (wed ~h19) os ~ ~)
  ::  an overnight period, listed last
  =/  owl=sky  sky-wed
  =.  periods.owl  (snoc periods.owl [(thu ~h1) | 50 'Clear' 0])
  =/  empty-with
    |=  os=(list occ)
    (gs:orr (her-day %tomorrow (wed ~h19) os ~ ~) 'none')
  =/  weekend-at
    |=  at=@da
    ^-  (unit @t)
    =/  bs=(list json)  (ga:orr (her-day %tomorrow at os ~ ~) 'side')
    =/  hit  (skim bs |=(b=json =('THIS WEEKEND' (gs:orr b 'k'))))
    ?~(hit ~ `(gs:orr i.hit 'v'))
  ;:  weld
    %+  expect-eq
      !>(['tomorrow' 'Tomorrow · Thu, Dec 17' 'Tomorrow' '7:00' '' 'Nothing before 9.'])
    !>((heads p))
    %+  expect-eq  !>((jo '[{"t":"9:00","e":"Tutor","s":"","g":"","o":0}]'))
    !>((gj:orr p 'rows'))
    %+  expect-eq
      !>  %-  jl
          :~  '[{"k":"TOMORROW","big":"68°","v":"Partly Cloudy · low 52°"},'
              '{"k":"GROCERY LIST","big":"28","v":"items"},'
              '{"k":"THIS WEEKEND","big":"","v":"Recital Sat 4:30 & Sun 2:00"}]'
          ==
    !>((side-of p))
    ::  before 5:00 Thursday, the day ahead is still Thursday. Its low is
    ::  the night from 18:00, not the one that began after midnight.
    %+  expect-eq  !>('Tomorrow · Thu, Dec 17')
    !>((gs:orr (her-day %tomorrow (thu ~h4.m59) os ~ ~) 'head'))
    %+  expect-eq  !>((jo '{"k":"TOMORROW","big":"68°","v":"Partly Cloudy · low 52°"}'))
    !>((snag 0 (ga:orr (payload %tomorrow (thu ~h1) ny ~ 'person/pat' name ~ ~ `owl ~) 'side')))
    (expect-eq !>('Nothing before 9:30.') !>((empty-with ~[(oc 'Tutor' (thu ~h9.m30) '' ~ '' '')])))
    (expect-eq !>('Nothing before 10.') !>((empty-with ~[(oc 'Tutor' (thu ~h10) '' ~ '' '')])))
    (expect-eq !>('') !>((empty-with ~[(oc 'Tutor' (thu ~h8.m59) '' ~ '' '')])))
    (expect-eq !>('Nothing planned.') !>((empty-with ~[(all-day 'Holiday' ~2026.12.17)])))
    ::  the day ahead Friday, Saturday, then Sunday (from Saturday evening,
    ::  and before 5:00 Sunday)
    %+  expect-eq  !>(`(unit @t)``'Recital Sat 4:30 & Sun 2:00')
    !>((weekend-at (thu ~h19)))
    %+  expect-eq  !>(`(unit @t)``'Recital Sun 2:00')
    !>((weekend-at (ny-at ~2026.12.18 ~h19)))
    (expect-eq !>(`(unit @t)`~) !>((weekend-at (sat ~h19))))
    (expect-eq !>(`(unit @t)`~) !>((weekend-at (sun ~h4))))
  ==
::  Sunday 2026-12-13 at 7:00 in the evening: the week of Monday the 14th.
::  Sam drives Max to fencing on Monday; Wednesday is her busiest, with
::  four trips. Tuesday's day and Thursday's night bring rain.
::
++  test-payload-week
  =/  day  |=([d=@ud t=@dr] (ny-at (add ~2026.12.13 (mul d ~d1)) t))
  =/  one  |=(o=occ o(series |))
  =/  os=(list occ)
    %+  weld  wednesday
    :~  (oc 'Fencing' (day 1 ~h17) '' ~['Max'] 'person/me' 'person/me')
        (all-day 'Holiday' ~2026.12.18)
        (one (oc 'Recital' (day 7 ~h14) 'City Ballet' ~ '' ''))
        (one (oc 'Recital' (day 6 ~h16.m30) 'City Ballet' ~ '' ''))
        ::  the Monday after
        (oc 'Tutor' (day 8 ~h9) '' ~ '' '')
    ==
  =/  wet=sky
    :-  ~
    :~  [(day 0 ~h6) & 50 'Sunny' 0]
        [(day 1 ~h6) & 66 'Sunny' 10]
        [(day 2 ~h6) & 70 'Showers' 50]
        [(day 3 ~h6) & 71 'Sunny' 0]
        [(day 4 ~h6) & 74 'Cloudy' 30]
        [(day 4 ~h18) | 60 'Rain' 40]
        [(day 8 ~h6) & 80 'Storms' 90]
    ==
  =/  wk
    |=  [at=@da os=(list occ)]
    (payload %week at ny os 'person/pat' name ~ ~ `wet `28)
  =/  p=json  (wk (day 0 ~h19) os)
  =/  two=occ  (oc 'Fencing' (day 1 ~h17) '' ~['Max'] 'person/me' 'person/kim')
  =/  dry=json
    %:  payload  %week  (day 0 ~h19)  ny  ~[two]  'person/pat'  name  ~  ~
      `[~ ~[[(day 3 ~h6) & 70 'Sunny' 0]]]  ~
    ==
  ;:  weld
    ::  the footer's time names the day, so a stale week says so
    (expect-eq !>(['week' 'Week of Dec 14' 'This week' 'Sun 7:00' '' '']) !>((heads p)))
    ::  an item joins the child and the title with a space, and only a
    ::  one-off carries its place
    %+  expect-eq
      !>  %-  jl
          :~  '[{"d":"Mon","x":[{"t":"5:00","e":"Max Fencing","w":"Sam","o":1}]},'
              '{"d":"Tue","x":[]},'
              '{"d":"Wed","x":[{"t":"9:00","e":"Swim lessons","w":"","o":0},'
              '{"t":"11:00","e":"Ada Party","w":"","o":0},'
              '{"t":"4:00","e":"Max Gymnastics","w":"","o":0},'
              '{"t":"4:45","e":"Ada Ballet","w":"","o":0}]},'
              '{"d":"Thu","x":[{"t":"9:00","e":"Tutor","w":"","o":0}]},'
              '{"d":"Fri","x":[{"t":"","e":"Holiday","p":"","w":"","o":0}]},'
              '{"d":"Sat","x":[{"t":"4:30","e":"Recital","p":"City Ballet","w":"","o":0}]},'
              '{"d":"Sun","x":[{"t":"2:00","e":"Recital","p":"City Ballet","w":"","o":0}]}]'
          ==
    !>((gj:orr p 'days'))
    %+  expect-eq
      !>  %-  jl
          :~  '[{"k":"BUSIEST","big":"Wednesday","v":"4 trips"},'
              '{"k":"GROCERY LIST","big":"28","v":"items"},'
              '{"k":"WEEK","big":"","v":"66–74° · rain Tue, Thu"}]'
          ==
    !>((side-of p))
    (expect-eq !>(~) !>((gj:orr p 'rows')))
    ::  Monday before 5:00 is still the week of the 14th, on Monday
    %+  expect-eq  !>(['Week of Dec 14' 'Mon 4:59'])
    =/  q=json  (wk (day 1 ~h4.m59) os)
    !>([(gs:orr q 'head') (gs:orr q 'at')])
    ::  a tie goes to the earlier day, and one trip is one
    %+  expect-eq  !>((jo '{"k":"BUSIEST","big":"Thursday","v":"1 trip"}'))
    !>((snag 0 (ga:orr (wk (day 0 ~h19) ~[tutor (oc 'Tutor' (day 5 ~h9) '' ~ '' '')]) 'side')))
    ::  one day's weather, dry; Sam drops off and Kim picks up
    %+  expect-eq  !>((jo '[{"k":"WEEK","big":"","v":"70° · dry"}]'))
    !>((side-of dry))
    %+  expect-eq  !>('Sam & Kim')
    !>((gs:orr (snag 0 (ga:orr (snag 0 (ga:orr dry 'days')) 'x')) 'w'))
  ==
::  no weather and no grocery count yet
::
++  test-payload-missing-blocks
  =/  bare
    |=  [=view at=@da os=(list occ)]
    (side-of (payload view at ny os 'person/pat' name ~ ~ ~ ~))
  =/  gray=occ  (oc 'Fencing' (ny-at ~2026.12.14 ~h17) '' ~['Max'] 'person/me' '')
  ;:  weld
    %+  expect-eq  !>((jo '[{"k":"TOMORROW","big":"","v":"9:00 Tutor"}]'))
    !>((bare %today (wed ~h7.m15) wednesday))
    ::  nothing timed tomorrow, nothing on the weekend, no trips that week
    (expect-eq !>((jo '[]')) !>((bare %today (wed ~h7.m15) ~[(all-day 'Holiday' ~2026.12.17)])))
    (expect-eq !>((jo '[]')) !>((bare %tomorrow (wed ~h19) wednesday)))
    (expect-eq !>((jo '[]')) !>((bare %week (ny-at ~2026.12.13 ~h19) ~[gray])))
    ::  weather with nothing for the day leaves its block out too
    %+  expect-eq  !>((jo '[{"k":"GROCERY LIST","big":"28","v":"items"}]'))
    !>((side-of (her-day %tomorrow (ny-at ~2026.12.20 ~h19) ~ ~ ~)))
  ==
::  the point is "lat,lon" and home "lon,lat"; New York is far from it
::
++  test-weather-far-from-home
  =/  at  |=(point=@t (weather-of (weather-json point '71') home))
  ;:  weld
    (expect-eq !>(`(unit sky)`~) !>((at '40.71,-74.00')))
    (expect-eq !>(`(unit sky)``sky-wed) !>((at '35.00,-140.00')))
    ::  0.24° off in each axis is home; 0.26° off in either is not
    (expect-eq !>(&) !>(?=(^ (at '35.24,-139.76'))))
    (expect-eq !>(|) !>(?=(^ (at '35.26,-140.00'))))
    (expect-eq !>(|) !>(?=(^ (at '35.00,-140.26'))))
    ::  weather turned off, a high that is not a whole number, no home
    (expect-eq !>(`(unit sky)`~) !>((weather-of (jo '{}') home)))
    %+  expect-eq  !>(`(unit sky)`~)
    !>((weather-of (weather-json '35.00,-140.00' '71.5') home))
    %+  expect-eq  !>(`(unit sky)`~)
    !>((weather-of (weather-json '35.00,-140.00' '71') ''))
  ==
++  test-allday-line
  ::  the line has titles, with no child's name before them
  =/  off=occ  (all-day 'Day off' ~2026.12.16)
  =/  os=(list occ)
    :~  (all-day 'Holiday' ~2026.12.16)
        off(kids ~['Max'])
        (all-day 'Trip' ~2026.12.17)
        tutor
    ==
  =/  p=json  (her-day %today (wed ~h7.m15) os ~ ~)
  ;:  weld
    (expect-eq !>('Holiday · Day off') !>((gs:orr p 'allday')))
    ::  an all-day event is not a row
    (expect-eq !>((jo '[]')) !>((gj:orr p 'rows')))
    (expect-eq !>('Nothing today.') !>((gs:orr p 'none')))
    (expect-eq !>('Trip') !>((gs:orr (her-day %tomorrow (wed ~h19) os ~ ~) 'allday')))
  ==
::  ==  under 5 KB
::
::  a week of 7 days of 12 items, the first grays of each day gray, with
::  titles of n characters and places of 32
::
++  stuffed
  |=  [n=@ud grays=@ud]
  ^-  json
  =/  item
    |=  i=@ud
    ^-  json
    =/  gray=?  (lth i grays)
    %-  pairs:enjs:format
    :~  ['t' s+'10:00']  ['e' s+(crip (reap n 'e'))]  ['p' s+(crip (reap 32 'p'))]
        ['w' s+?:(gray 'Sam' '')]  ['o' n+?:(gray ~.1 ~.0)]
    ==
  =/  day  |=(d=@t (pairs:enjs:format ~[['d' s+d] ['x' a+(turn (gulf 0 11) item)]]))
  %-  pairs:enjs:format
  :~  ['view' s+'week']  ['head' s+'Week of Dec 14']
      ['days' a+(turn `(list @t)`~['Mon' 'Tue' 'Wed' 'Thu' 'Fri' 'Sat' 'Sun'] day)]
  ==
::  what is left after shedding: its size, whether any place is, how
::  many gray and plain items, and the longest title
::
++  left
  |=  j=json
  ^-  [size=@ud places=? gray=@ud plain=@ud longest=@ud]
  =/  xs=(list json)  (zing (turn (ga:orr j 'days') |=(d=json (ga:orr d 'x'))))
  =/  o  |=(i=json (gj:orr i 'o'))
  :*  (met 3 (en:json:html j))
      (lien xs |=(i=json !=(~ (gj:orr i 'p'))))
      (lent (skim xs |=(i=json =(n+~.1 (o i)))))
      (lent (skim xs |=(i=json =(n+~.0 (o i)))))
      (roll (turn xs |=(i=json (lent (tuba (trip (gs:orr i 'e')))))) max)
  ==
++  test-shed-order
  =/  fit  |=([n=@ud grays=@ud] (left (shed (stuffed n grays) 4.800)))
  =/  light  (fit 10 4)
  =/  heavier  (fit 40 6)
  =/  heaviest  (fit 100 6)
  ::  past every step, the plain items stay, over the limit
  =/  over  (left (shed (stuffed 200 0) 4.800))
  =/  gray=occ  (oc 'Fencing' (wed ~h17) 'Bluebird Gym' ~['Max'] 'person/me' '')
  =/  day=json  (her-day %today (wed ~h7.m15) [gray wednesday] ~ ~)
  ;:  weld
    ::  each is over the limit before
    (expect-eq !>(&) !>((gth size:(left (stuffed 10 4)) 4.800)))
    (expect-eq !>([| 28 56 10]) !>(+.light))
    (expect-eq !>([| 0 42 40]) !>(+.heavier))
    (expect-eq !>([| 0 42 24]) !>(+.heaviest))
    %+  expect-eq  !>(&)
    !>(&((lte size.light 4.800) (lte size.heavier 4.800) (lte size.heaviest 4.800)))
    (expect-eq !>([| 0 84 24]) !>(+.over))
    (expect-eq !>(&) !>((gth size.over 4.800)))
    ::  a payload that fits, to the byte, is left as it is
    %+  expect-eq  !>((stuffed 10 4))
    !>((shed (stuffed 10 4) size:(left (stuffed 10 4))))
    ::  a day's rows lose their places, then the gray row
    %+  expect-eq
      !>  %-  jl
          :~  '[{"t":"9:00","e":"Swim lessons","g":"","o":0},'
              '{"t":"11:00","e":"Ada · Party","g":"","o":0},'
              '{"t":"4:00","e":"Max · Gymnastics","g":"Sam picks up","o":0},'
              '{"t":"4:45","e":"Ada · Ballet","g":"Sam picks up","o":0}]'
          ==
    !>((gj:orr (shed day 10) 'rows'))
  ==
--
