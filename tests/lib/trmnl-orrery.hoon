::  Unit tests for /lib/trmnl-orrery: the two clock conversions, and the
::  copied orrery arms the screen reads drop-offs and events with.
::
/+  *test, orr=trmnl-orrery
|%
++  ny  'America/New_York'
++  jo  |=(t=@t ^-(json (need (de:json:html t))))
::  a drop-off row with value v, true from at
::
++  drop-row
  |=  [v=@t at=@da]
  ^-  row:orr
  :-  ~.r
  :*  'activity/school'  'drop-off'  (jo v)  at  ~  100
      ['model' 'x']  'model'  at  |  ''
  ==
::  ==  to-local
::
++  test-to-local-winter
  ;:  weld
    (expect-eq !>(~2026.12.16..07.00.00) !>((to-local:orr ~2026.12.16..12.00.00 ny)))
    ::  a zone the table does not know stays UTC
    (expect-eq !>(~2026.12.16..12.00.00) !>((to-local:orr ~2026.12.16..12.00.00 'Mars/Base')))
  ==
++  test-to-local-summer
  %+  expect-eq  !>(~2026.7.1..08.00.00)
  !>((to-local:orr ~2026.7.1..12.00.00 ny))
::  the clocks go back at 06:00 UTC: 01:30 comes twice
::
++  test-to-local-dst-end
  ;:  weld
    (expect-eq !>(~2026.11.1..01.30.00) !>((to-local:orr ~2026.11.1..05.30.00 ny)))
    (expect-eq !>(~2026.11.1..01.30.00) !>((to-local:orr ~2026.11.1..06.30.00 ny)))
  ==
::  ==  to-utc
::
++  test-to-utc-round-trip
  =/  winter=@da  ~2026.12.16..12.00.00
  =/  summer=@da  ~2026.7.1..12.00.00
  ;:  weld
    (expect-eq !>(winter) !>((to-utc:orr (to-local:orr winter ny) ny)))
    (expect-eq !>(summer) !>((to-utc:orr (to-local:orr summer ny) ny)))
    ::  the repeated 01:30 reads back as the earlier instant
    (expect-eq !>(~2026.11.1..05.30.00) !>((to-utc:orr ~2026.11.1..01.30.00 ny)))
    (expect-eq !>(winter) !>((to-utc:orr winter 'Mars/Base')))
  ==
::  the clocks skip ahead at 07:00 UTC: 02:00 to 03:00 never happens,
::  and a time in it takes the winter offset
::
++  test-to-utc-spring-forward
  ;:  weld
    (expect-eq !>(~2026.3.8..06.30.00) !>((to-utc:orr ~2026.3.8..01.30.00 ny)))
    (expect-eq !>(~2026.3.8..07.30.00) !>((to-utc:orr ~2026.3.8..03.30.00 ny)))
    (expect-eq !>(~2026.3.8..07.30.00) !>((to-utc:orr ~2026.3.8..02.30.00 ny)))
  ==
::  a zone east of UTC: London's summer clock is an hour ahead
::
++  test-east-zone
  =/  ldn  'Europe/London'
  ;:  weld
    (expect-eq !>(~2026.7.1..13.00.00) !>((to-local:orr ~2026.7.1..12.00.00 ldn)))
    (expect-eq !>(~2026.7.1..12.00.00) !>((to-utc:orr ~2026.7.1..13.00.00 ldn)))
  ==
::  ==  copied orrery arms
::
::  Pat drops off on Wednesdays and Sam on Fridays; nobody is named for
::  Monday and no row names no day, so Monday has nobody
::
++  test-leg-for-weekday
  =/  rows=(list row:orr)
    :~  (drop-row '{"ref":"person/pat","days":["wednesday"]}' ~2026.9.1)
        (drop-row '{"ref":"person/me","days":["friday"]}' ~2026.9.2)
    ==
  ;:  weld
    (expect-eq !>('person/pat') !>((leg-for:orr rows 3)))
    (expect-eq !>('person/me') !>((leg-for:orr rows 5)))
    (expect-eq !>('') !>((leg-for:orr rows 1)))
  ==
++  test-uid-of-source
  ;:  weld
    (expect-eq !>('abc') !>((uid-of-source:orr ['calendar' 'abc'])))
    (expect-eq !>('abc') !>((uid-of-source:orr ['calendar' 'cal/abc'])))
    ::  a row from anything but the calendar names no uid
    (expect-eq !>('') !>((uid-of-source:orr ['model' 'cal/abc'])))
  ==
--
