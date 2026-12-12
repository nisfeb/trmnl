::  trmnl: the family screen
::
::  /settings.json   the TRMNL webhook, the Mapbox token, the key Home
::                   Assistant sends, the calendar's id, her person ref,
::                   names for people refs, hidden titles. The owner
::                   fills it in; no route here serves it.
::  /groceries.json  {"count": n}, Home Assistant's last count
::  /state.json      the tick's: the payload last sent, the faults
::  /main.sig        binds /apps/trmnl
::  /tick.sig        the 15-minute tick
::  /requests        one fiber per HTTP request: the grocery count, and
::                   the owner's look at the payload last sent
::
/<  orr  /lib/trmnl-orrery.hoon
/<  tr   /lib/trmnl.hoon
=<  ^-  nexus:nexus
    |%
    ++  on-load
      |=  =ball:tarball
      ^-  bole:tarball
      %+  spin:loader  ball
      :~  (manifest:loader 0)
          [%over %& [/ %'link.json'] [[/ %json] (pairs:enjs:format ~[['name' s+'trmnl'] ['description' s+'The family screen']])]]
          [%over %& [/ %'weir.json'] [[/ %json] weir-json]]
          [%fall %& [/ %'settings.json'] [[/ %json] settings-default]]
          [%fall %& [/ %'groceries.json'] [[/ %json] [%o ~]]]
          [%fall %& [/ %'state.json'] [[/ %json] [%o ~]]]
          [%fall %& [/ %'main.sig'] [[/ %sig] ~]]
          [%fall %& [/ %'tick.sig'] [[/ %sig] ~]]
          ::  rise.json: per fiber, its crashes in a row and when it tries
          ::  again (+rise-later)
          [%fall %& [/ %'rise.json'] [[/ %json] [%o ~]]]
          [%fall %| /requests empty-dir:loader]
      ==
    ::
    ++  on-file
      |=  [=rail:tarball =blot:tarball]
      ^-  spool:fiber:nexus
      |=  =prod:fiber:nexus
      =/  m  (fiber:fiber:nexus ,~)
      ^-  process:fiber:nexus
      ?+    rail  stay:m
          ::
          [~ %'main.sig']
        ;<  ~  bind:m  (rise-later prod "trmnl: the main fiber")
        ::  the web binding, made softly: the kernel's bind swallows a
        ::  refusal and parks nothing, so with /sys/eyre/ refused the
        ::  grocery count would stop and nothing would say so. The timer
        ::  is asked too: with it refused the tick parks, and the
        ::  kernel's one line for the app covers it (a fresh install is
        ::  refused everything). Said once per start; nothing is written
        ;<  web=?  bind:m  (soft-bind [~ /apps/trmnl])
        ;<  timer=?  bind:m  (soft-behn /rise/rest [[/ %timer-rest] `wire`/rise])
        ?:  |(web !timer)  http-dispatch:io
        ~&  >>>  "trmnl: the web road /sys/eyre/ is refused, so the grocery count is not taken; grant it at /apps/grubbery/permits, then reload trmnl"
        http-dispatch:io
          ::
          ::  /requests: POST /apps/trmnl/grocery, GET /apps/trmnl
          ::
          [[%requests ~] @]
        ::  the kick first, or a late answer queued before it would crash
        ::  the request's first step at a reload. A request that crashed
        ::  ends unanswered (orrery's): the kernel has printed the trace,
        ::  and an answer is a dart that could fail it again at once
        ;<  ~  bind:m  take-kick
        ?^  prod  (pure:m ~)
        =/  eyre-id=@ta  name.rail
        ;<  [src=@p req=inbound-request:eyre]  bind:m
          (get-state-as:io ,[src=@p inbound-request:eyre])
        =/  [site=path args=quay:eyre]  (parse-url:http-utils url.request.req)
        ::  Home Assistant carries no cookie: its key is its whole
        ::  credential, so its route comes before the owner's gate
        ?:  &(=('POST' method.request.req) ?=([%apps %trmnl %grocery ~] site))
          (grocery eyre-id req)
        ;<  our=@p  bind:m  get-our:io
        ?.  =(src our)
          (send-text eyre-id 403 'Forbidden')
        ::  the payload last sent, for the owner to see what the screen
        ::  shows. Nothing else here is served: settings.json holds the
        ::  webhook, the token and the key
        ?.  &(=('GET' method.request.req) ?=([%apps %trmnl ~] site))
          (send-text eyre-id 404 'Not found')
        ;<  st=json  bind:m  (read-json-grub '../' 'state.json')
        (send-json eyre-id (~(gut by (omap st)) 'last' [%o ~]))
      ==
    --
|%
::  ---- copied from calendar's code/nex/calendar/app.hoon (version 45),
::  word for word: +srv, +rise-later, +take-kick, +rise-park,
::  +soft-behn, +soft-now, +grub-road, +read-json-grub,
::  +write-json-grub, +soft-bind, +send-text and +send-json. A desk
::  cannot import another desk's code. docs/logging.md in them is the
::  calendar's; this desk follows it with lines that begin "trmnl: ".
::  The four helpers they call, from calendar's libs, follow them.
::  develop's http-res is a core, the dist kernel's a door whose road is
::  unused: taken bare, it builds on both (version 43)
++  srv  http-res:io
::  +rise-later: a fiber that crashed goes on after a while by itself (a
::  %sig poke no one sends used to be the only way back). A crash that
::  comes again waits longer each time, 1, 2, 4 and up to 60 minutes (the
::  count starts over two quiet hours after the last), and only the first two
::  print their whole trace, so a fiber that crashes on the same data every
::  time neither floods the console nor keeps the ship busy. A poke that
::  comes while it waits is refused at once (a nack) rather than held:
::  held pokes hang whoever sent them, and grubbery offers every held one
::  again on each step, which is what locked a ship up.
::
::  rise-later itself never fails. grubbery restarts a failed fiber at
::  once, within the same event, so a failure in here would come straight
::  back to it: a weir that refuses /sys/behn (or /sys/bowl.sig) made every
::  fiber spin that way and locked ~feb on 2026-09-25. Its clock and timer
::  are soft, on fixed wires (a nonce is itself a bowl.sig poke); with
::  either refused it parks until a poke comes instead of setting a timer.
++  rise-later
  |=  [=prod:fiber:nexus msg=tape]
  =/  m  (fiber:fiber:nexus ,~)
  ^-  form:m
  ::  the first step takes the start's own kick (~). A real input queued
  ::  ahead of it (a timer, news, a late answer, across a reload) used to
  ::  reach a step that only sends, which asserts it was kicked: a crash
  ::  on every reload, each one lengthening the wait below.
  ;<  ~  bind:m  take-kick
  ::  a clean start takes down any wait an earlier run left set: its wake
  ::  would come to a fiber no longer waiting for it
  ?~  prod
    ;<  *  bind:m  (soft-behn /rise/rest [[/ %timer-rest] `wire`/rise])
    (pure:m ~)
  =/  key=@t  (crip msg)
  ::  what a refused poke fails with; the restart that follows is not a crash
  =/  note=tang  ~[leaf+"{msg}: waiting after a crash; the poke was refused"]
  =/  crash=?  !=(note u.prod)
  ;<  clock=(unit @da)  bind:m  soft-now
  ::  no clock to time a retry by: /sys/bowl.sig is refused, and every
  ::  file read asks it for a nonce, so nothing can be counted either.
  ::  It parks until a poke comes; the kernel has printed the crash, and
  ::  its permits page shows the road
  ?~  clock  (rise-park note)
  =/  now=@da  u.clock
  ;<  log=json  bind:m  (read-json-grub './' 'rise.json')
  =/  row=json  (fall (~(get by (omap log)) key) [%o ~])
  ::  the count starts over only after a quiet spell longer than the
  ::  longest wait, so the waits stay at an hour, not back to a minute
  =/  n=@ud
    =/  was=@ud  (fall (gn row 'n') 0)
    ?.  crash  was
    ?:((gth now (add (ms-to-da (fall (gn row 'last_ms') 0)) ~h2)) 1 +(was))
  =/  until=@da
    ?.  crash  (ms-to-da (fall (gn row 'until_ms') 0))
    (add now (min ~h1 (mul ~m1 (bex (dec (min n 7))))))
  ?.  (gth until now)  (pure:m ~)
  ;<  ~  bind:m
    =/  m  (fiber:fiber:nexus ,~)
    ?.  crash  (pure:m ~)
    ::  counted here, not printed: the kernel prints every fiber crash
    ::  with its trace (%fiber-crash), and a second line would be one
    ::  cause said twice (docs/logging.md)
    ;<  *  bind:m
      %^  over-as-soft:io  (grub-road './' 'rise.json')
        :-  [/ %json]
        :-  %o
        %+  ~(put by (omap log))  key
        %-  pairs:enjs:format
        :~  ['n' (numb:enjs:format n)]
            ['last_ms' (numb:enjs:format (da-to-ms now))]
            ['until_ms' (numb:enjs:format (da-to-ms until))]
        ==
      [/ %json]
    (pure:m ~)
  ;<  set=?  bind:m
    (soft-behn /rise/set [[/ %timer-set] `[wire @da]`[/rise until]])
  (rise-park note)
::  +take-kick: wait for the null input that starts a fiber; anything
::  real before it is held for the steps that follow
++  take-kick
  =/  m  (fiber:fiber:nexus ,~)
  ^-  form:m
  |=  input:fiber:nexus
  :+  ~  q.state
  ?~(in [%done ~] [%skip ~])
::  +rise-park: wait for the /rise wake; a poke meanwhile is refused with
::  note (the restart it brings is not a crash, see +rise-later)
++  rise-park
  |=  note=tang
  =/  m  (fiber:fiber:nexus ,~)
  ^-  form:m
  |=  input:fiber:nexus
  :+  ~  q.state
  ?+  in  [%wait ~]
      [~ %poke * *]
    ?.  =([/ %timer-wake] p.sage.u.in)  [%fail note]
    ?.  ?=([%rise *] !<(path q.sage.u.in))  [%wait ~]
    [%done ~]
  ==
::  +soft-behn: a poke to the timer service, & when it landed. A refusal
::  (a weir without /sys/behn) is | rather than a failure. The wire is
::  fixed: a nonce would ask /sys/bowl.sig for entropy, refusable too.
++  soft-behn
  |=  [=wire =bask:tarball]
  =/  m  (fiber:fiber:nexus ,?)
  ^-  form:m
  ;<  ~  bind:m
    (send-dart:io %node wire &+&+[/sys/behn %'main.behn-state'] %poke bask)
  |=  input:fiber:nexus
  :+  ~  q.state
  ?+  in  [%skip ~]
      ~  [%wait ~]
      [~ %veto *]  [%done |]
      [~ %pack * *]
    ?.  =(wire wire.u.in)  [%skip ~]
    [%done =(~ err.u.in)]
  ==
::  +soft-now: the time, or ~ when /sys/bowl.sig refuses (+get-time:io
::  fails instead). The answer and its ack come in either order.
++  soft-now
  =/  m  (fiber:fiber:nexus ,(unit @da))
  ^-  form:m
  ;<  ~  bind:m
    (send-dart:io %node /rise/now &+&+[/sys %'bowl.sig'] %poke [[/ %bowl-req] %now])
  ;<  first=(unit (each @da ~))  bind:m
    =/  mi  (fiber:fiber:nexus ,(unit (each @da ~)))
    ^-  form:mi
    |=  input:fiber:nexus
    :+  ~  q.state
    ?+  in  [%skip ~]
        ~  [%wait ~]
        [~ %veto *]  [%done ~]
        [~ %pack * *]  ?^(err.u.in [%done ~] [%done `[%| ~]])
        [~ %poke * *]
      ?.  =([/ %time] p.sage.u.in)  [%skip ~]
      [%done `[%& !<(@da q.sage.u.in)]]
    ==
  ?~  first  (pure:m ~)
  ?:  ?=(%| -.u.first)
    ::  acked: now the answer
    |=  input:fiber:nexus
    :+  ~  q.state
    ?+  in  [%skip ~]
        ~  [%wait ~]
        [~ %poke * *]
      ?.  =([/ %time] p.sage.u.in)  [%skip ~]
      [%done `!<(@da q.sage.u.in)]
    ==
  ::  the answer first: take its ack
  ;<  ~  bind:m
    =/  md  (fiber:fiber:nexus ,~)
    ^-  form:md
    |=  input:fiber:nexus
    :+  ~  q.state
    ?+  in  [%skip ~]
        ~  [%wait ~]
        [~ %pack *]  [%done ~]
    ==
  (pure:m `p.u.first)
::  +grub-road: a grub at the instance root, from any fiber depth (the
::  request fibers live one dir down, at /requests/<id>)
++  grub-road
  |=  [pre=@t name=@t]
  ^-  road:tarball
  (cord-to-road:tarball (cat 3 pre name))
++  read-json-grub
  |=  [pre=@t name=@t]
  =/  m  (fiber:fiber:nexus ,json)
  ^-  form:m
  ;<  vw=view:nexus  bind:m  (peek:io (grub-road pre name) ~)
  ?.  ?=([%file *] vw)  (pure:m [%o ~])
  (pure:m (fall (mole |.(!<(json (need-vase:tarball sang.vw)))) [%o ~]))
++  write-json-grub
  |=  [pre=@t name=@t jon=json]
  =/  m  (fiber:fiber:nexus ,~)
  ^-  form:m
  (over:io (grub-road pre name) [[/ %json] jon])
::  +soft-bind: bind our route to this grub, & when eyre took it. The
::  kernel's +bind-http-self is this poke with the refusal swallowed.
::  The wire is fixed: a nonce would ask /sys/bowl.sig, refusable too.
++  soft-bind
  |=  =binding:eyre
  =/  m  (fiber:fiber:nexus ,?)
  ^-  form:m
  ;<  ~  bind:m
    (send-dart:io %node /bind-self &+&+[/sys/eyre %'main.server-state'] %poke [[/ %eyre-action] [%bind-self binding]])
  |=  input:fiber:nexus
  :+  ~  q.state
  ?+  in  [%skip ~]
      ~  [%wait ~]
      [~ %veto *]  [%done |]
      [~ %pack * *]
    ?.  =(/bind-self wire.u.in)  [%skip ~]
    [%done &]
  ==
::  +send-text: a plain-text answer, an error mostly
++  send-text
  |=  [eyre-id=@ta code=@ud why=@t]
  =/  m  (fiber:fiber:nexus ,~)
  ^-  form:m
  (send-simple:srv eyre-id [[code ~] `(as-octs:mimes:html why)])
++  send-json
  |=  [eyre-id=@ta =json]
  =/  m  (fiber:fiber:nexus ,~)
  ^-  form:m
  =/  bod=octs  (as-octs:mimes:html (en:json:html json))
  (send-simple:srv eyre-id [[200 ['content-type' 'application/json'] ~] `bod])
::  calendar-core's +omap, +gn and +ms-to-da, and calendar's +da-to-ms
++  omap  |=(j=json ^-((map @t json) ?:(?=([%o *] j) p.j ~)))
++  gn
  |=  [jon=json k=@t]
  ^-  (unit @ud)
  ?.  ?=([%o *] jon)  ~
  =/  j=(unit json)  (~(get by p.jon) k)
  ?~  j  ~
  ?.  ?=([%n *] u.j)  ~
  (rush p.u.j dem)
++  ms-to-da  |=(ms=@ud `@da`(add ~1970.1.1 (div (mul ms ~s1) 1.000)))
++  da-to-ms  |=(d=@da `@ud`?:((lth d ~1970.1.1) 0 (div (mul (sub d ~1970.1.1) 1.000) ~s1)))
::  ---- trmnl's own
::
::  +grocery: Home Assistant's grocery count, POST {"count": n}. The
::  x-trmnl-key header is its whole credential: it must equal
::  settings.json's key, and an empty key matches nothing, so the route
::  is shut until the owner sets one. Then the size, then the count, a
::  whole number. It is stored for the next tick to draw, and the
::  request answers at once (orrery's Telegram hook). No line is
::  printed: a refusal is the caller's to see, in its status.
++  grocery
  |=  [eyre-id=@ta req=inbound-request:eyre]
  =/  m  (fiber:fiber:nexus ,~)
  ^-  form:m
  ;<  cfg=json  bind:m  (read-json-grub '../' 'settings.json')
  =/  key=@t  (gs:orr cfg 'key')
  =/  given=@t  (fall (get-header:http 'x-trmnl-key' header-list.request.req) '')
  ?:  |(=('' key) !=(given key))
    (send-text eyre-id 403 'Forbidden')
  ?:  &(?=(^ body.request.req) (gth p.u.body.request.req 1.024))
    (send-text eyre-id 413 'Too large')
  =/  jon=json  (fall (de:json:html ?~(body.request.req '' q.u.body.request.req)) ~)
  =/  n=(unit @ud)  (gn jon 'count')
  ?~  n
    (send-text eyre-id 400 'Bad request: {"count": n}, n a whole number')
  ;<  ~  bind:m
    (write-json-grub '../' 'groceries.json' (pairs:enjs:format ~[['count' (numb:enjs:format u.n)]]))
  (send-simple:srv eyre-id [[204 ~] ~])
::  +settings-default: every field empty. The owner fills them in
::  through grubbery's file explorer; the tick posts nothing until the
::  webhook, the calendar and her ref are set.
++  settings-default
  ^-  json
  %-  pairs:enjs:format
  :~  ['webhook' s+'']
      ['mapbox' s+'']
      ['key' s+'']
      ['calendar' s+'']
      ['her' s+'']
      ['names' [%o ~]]
      ['hidden' [%a ~]]
  ==
::  +weir-json: the roads trmnl reaches (declared for the shell). It
::  makes nothing, and peeks only the calendar's next-days files and
::  the parts of orrery the screen draws from.
++  weir-json
  ^-  json
  =/  line  |=([r=@t w=@t] `json`(pairs:enjs:format ~[['road' s+r] ['why' s+w]]))
  =/  cal-at=@t  '/apps/shell/desks/calendar.desk/desk/data/calendar.calendar_app/'
  =/  orr-at=@t  '/apps/shell/desks/orrery.desk/desk/data/orrery.orrery_app/'
  %-  pairs:enjs:format
  :~  :-  'poke'
      :-  %a
      :~  (line '/sys/bowl.sig' 'read the time and this ship, which every step and every file read needs')
          (line '/sys/behn/' 'wake every 15 minutes to draw the screen again')
          (line '/sys/eyre/' 'take the grocery count Home Assistant sends, and show you the screen last sent at /apps/trmnl')
          (line '/sys/iris/' 'send the screen to your TRMNL, and ask Mapbox how long the drive to the next trip takes')
      ==
      :-  'peek'
      :-  %a
      :~  (line (cat 3 cal-at 'next/') 'read the next 8 days of the calendar you chose, which the calendar keeps for apps like this one')
          (line (cat 3 orr-at 'bodies/activity/') 'read who drops off and picks up for each activity, and which child it is for')
          (line (cat 3 orr-at 'bodies/situation/') 'read who drops off and picks up for each situation')
          (line (cat 3 orr-at 'bodies/person/') 'read the names of the people who drive, which of them are children, and your time zone')
          (line (cat 3 orr-at 'map.json') 'read the places you pinned, to time the drive to one')
          (line (cat 3 orr-at 'geocache.json') 'read where an event\'s address is, to time the drive there')
          (line (cat 3 orr-at 'weather.json') 'read the weather, to show the day\'s and the week\'s')
      ==
      ['make' a+~]
  ==
--
