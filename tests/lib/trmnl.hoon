::  Unit tests for /lib/trmnl: the calendar's file, which events show,
::  who drives each leg, which child each is for, and where it is.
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
::  her last trip, listed first, ends at 19:00
::
++  test-view-evening
  =/  late=(list occ)  ~[(trip-at (wed ~h18)) (trip-at (wed ~h16))]
  =/  thu  |=(t=@dr (ny-at ~2026.12.17 t))
  ;:  weld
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
--
