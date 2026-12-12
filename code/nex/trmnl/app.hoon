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
          ::  /tick.sig: the screen, drawn at start and every quarter hour
          ::  after (+draw). The next wake is set before each drawing. On
          ::  the pinned kernel (grubbery 817909022ab9, ricsul's) a crash
          ::  or a %fail bangs the fiber and nothing restarts it until a
          ::  take comes for it: the wake is that take, so a drawing that
          ::  crashes is tried again, from a clean start, at the next
          ::  quarter hour. On an older kernel that restarts a failed fiber
          ::  at once, +rise-later's wait does that job instead. A wake
          ::  that comes before its time (one a run before a restart left
          ::  in the queue) is waited past.
          ::
          [~ %'tick.sig']
        ;<  ~  bind:m  (rise-later prod "trmnl: the tick")
        =|  due=@da
        |-
        ;<  now=@da  bind:m  clock
        ?:  (lth now due)
          ;<  ~  bind:m  (take-wake /tick)
          $
        =/  next=@da  (add (sub now (mod now ~m15)) ~m15)
        ;<  ~  bind:m  (wake-at /tick next)
        ;<  ~  bind:m  (tick now)
        ;<  ~  bind:m  (take-wake /tick)
        $(due next)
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
::
::  +rise-later's own comment speaks of a kernel that restarts a failed
::  fiber at once, with its crash in prod: the kernels of 2026-09, and
::  any that still do. On the pinned kernel (grubbery 817909022ab9,
::  ricsul's) prod is always ~ and a crash bangs the fiber until a take
::  comes for it, so there +rise-later only takes the kick and rests an
::  old /rise timer; the tick's next wake is what brings it back.
::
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
::  ==  the tick
::
::  +tick: one drawing (+draw), then state.json written if the payload
::  sent or the faults moved. The payload kept there is built from the
::  calendar and orrery only: no URL, token or key reaches it.
::
++  tick
  |=  now=@da
  =/  m  (fiber:fiber:nexus ,~)
  ^-  form:m
  ;<  cfg=json  bind:m  (read-json-grub './' 'settings.json')
  ;<  st=json  bind:m  (read-json-grub './' 'state.json')
  =/  was=(map @t json)  (omap (gj:orr st 'faults'))
  ;<  [fs=(map @t json) sent=(unit json)]  bind:m  (draw now cfg (gj:orr st 'last') was)
  ?:  &(=(fs was) ?=(~ sent))  (pure:m ~)
  =/  new=(map @t json)  (~(put by (omap st)) 'faults' o+fs)
  =?  new  ?=(^ sent)  (~(put by new) 'last' u.sent)
  (write-json-grub './' 'state.json' o+new)
::  +draw: one tick's steps. Settings, the calendar's file and orrery's
::  bodies each stop the drawing when they cannot be had, and nothing is
::  posted: a screen that stops moving says so in its footer, which
::  beats one that draws who drives wrong. Then the drive, the view, the
::  payload fitted to 4,800 bytes (TRMNL takes 5,000 with the wrapper),
::  and a post when it differs from the last one sent. The footer's time
::  moves each tick, so a good tick posts, four an hour; the compare
::  stops a second post in the same minute, as after a restart. Gives
::  the faults, and the payload when TRMNL took it (any 2xx answer).
::
++  draw
  |=  [now=@da cfg=json last=json fs=(map @t json)]
  =/  m  (fiber:fiber:nexus ,[(map @t json) (unit json)])
  ^-  form:m
  =/  her=@t  (gs:orr cfg 'her')
  =/  cal=@t  (gs:orr cfg 'calendar')
  =/  webhook=@t  (gs:orr cfg 'webhook')
  ::  no token, no drive to ask: a Mapbox fault from before it was
  ::  taken out has nothing left to stand for
  =?  fs  =('' (gs:orr cfg 'mapbox'))  (clear fs 'mapbox')
  =/  unset=(list @t)
    %+  murn  ~[['webhook' webhook] ['calendar' cal] ['her' her]]
    |=([k=@t v=@t] ?:(=('' v) `k ~))
  ?^  unset
    %-  pure:m  :_  ~
    %:  raise  fs  now  'settings'
      "{(trip (rap 3 (join ', ' unset)))} not set, so nothing is posted"
      "fill it in settings.json"
    ==
  =.  fs  (clear fs 'settings')
  ;<  file=(unit (unit json))  bind:m  (peek-json cal-next (cat 3 cal '.json'))
  =/  nx=(unit next:tr)  ?~(file ~ ?~(u.file ~ (parse-next:tr u.u.file)))
  ?~  nx
    %-  pure:m  :_  ~
    %:  raise  fs  now  'calendar'
      "the calendar's next-days file cannot be read, so nothing is posted"
      "check the calendar id in settings.json, that the calendar lists it in its next.json, and the peek at /apps/grubbery/permits"
    ==
  ?.  (current:tr u.nx now)
    %-  pure:m  :_  ~
    %:  raise  fs  now  'calendar'
      "the calendar's next-days file is not today's, so nothing is posted"
      "the calendar's next fiber may be stopped; reload the calendar"
    ==
  =.  fs  (clear fs 'calendar')
  ;<  ls=(unit (list loaded:orr))  bind:m  read-bodies
  ?~  ls
    %-  pure:m  :_  ~
    %:  raise  fs  now  'orrery'
      "orrery's people, activities and situations cannot be read, so nothing is posted"
      "grant the peeks at /apps/grubbery/permits, then reload trmnl"
    ==
  =.  fs  (clear fs 'orrery')
  ;<  mj=(unit (unit json))  bind:m  (peek-json orr-base 'map.json')
  ;<  gc=(unit (unit json))  bind:m  (peek-json orr-base 'geocache.json')
  ;<  wx=(unit (unit json))  bind:m  (peek-json orr-base 'weather.json')
  ;<  gro=json  bind:m  (read-json-grub './' 'groceries.json')
  =/  or-null  |=(j=(unit (unit json)) ^-(json ?~(j ~ (fall u.j ~))))
  =/  pins=(map @t @t)  (pins-of (or-null mj))
  =/  home=@t  (~(gut by pins) 'place/home' '')
  =/  tz=@t
    =/  me=(list loaded:orr)  (skim u.ls |=(l=loaded:orr =('person/me' id.l)))
    =/  z=@t  ?~(me '' (trim-cord:orr (winner-text:orr (fold:orr rows.i.me multi:tr now) 'timezone')))
    ?:(=('' z) zone.u.nx z)
  =/  folk  (people:tr u.ls now)
  =/  name  (namer:tr (texts (gj:orr cfg 'names')) folk)
  =/  hidden=(set @t)  (silt (murn (ga:orr cfg 'hidden') |=(j=json ?.(?=([%s *] j) ~ `p.j))))
  =/  occs=(list occ:tr)
    =/  idx  (by-uid:tr u.ls)
    =/  geo  (texts (or-null gc))
    %+  murn  (skim evs.u.nx |=(e=ev:tr (visible:tr e hidden)))
    |=(e=ev:tr (enrich:tr e idx folk geo pins tz now))
  =/  hers=(list occ:tr)  (trips:tr occs her name)
  =/  chain=(unit (list occ:tr))  (next-chain:tr hers now)
  ::  the drive to the chain's first place, when it starts within three
  ::  hours, a token is set and both ends have a point
  =/  ask=(unit @t)
    ?~  chain  ~
    ?~  u.chain  ~
    =/  f=occ:tr  i.u.chain
    ?.  &((gth start.f now) (lte (sub start.f now) ~h3))  ~
    ?:  |(=('' (gs:orr cfg 'mapbox')) =('' home) =('' spot.f))  ~
    `spot.f
  ;<  [drive=(unit @dr) fs=(map @t json)]  bind:m
    =/  n  (fiber:fiber:nexus ,[(unit @dr) (map @t json)])
    ?~  ask  (pure:n ~ fs)
    ;<  [status=@ud code=@t secs=(unit @ud)]  bind:n  (drive-time (gs:orr cfg 'mapbox') home u.ask)
    ?^  secs  (pure:n `(mul u.secs ~s1) (clear fs 'mapbox'))
    =/  c=tape  ?:(=('' code) "" (weld " " (trip code)))
    %-  pure:n  :-  ~
    %:  raise  fs  now  'mapbox'
      "Mapbox answered {(answer status)}{c}, so the screen shows no leave-by"
      "check the mapbox token in settings.json"
    ==
  =/  leave=(unit @da)  ?~(chain ~ ?~(u.chain ~ (leave-by:tr start.i.u.chain drive)))
  =/  today=@da  (midnight:tr (to-local:orr now tz))
  =/  =view:tr  (pick-view:tr now tz (on-day:tr hers today tz) chain leave)
  =/  sky  (weather-of:tr (or-null wx) home)
  =/  p=json
    %+  shed:tr
      (payload:tr view now tz occs her name chain leave sky (gn gro 'count'))
    4.800
  ?:  =(p last)  (pure:m fs ~)
  ;<  [status=@ud *]  bind:m
    %^  fetch  %webhook  ~s30
    :^  %'POST'  webhook  ~[['content-type' 'application/json']]
    `(as-octs:mimes:html (en:json:html (pairs:enjs:format ~[['merge_variables' p]])))
  ?:  &((gte status 200) (lth status 300))  (pure:m (clear fs 'webhook') `p)
  %-  pure:m  :_  ~
  %:  raise  fs  now  'webhook'
    "TRMNL answered {(answer status)}, so the screen was not updated"
    "check the webhook URL in settings.json and the plugin"
  ==
::  +drive-time: Mapbox's drive from home to a spot, both "lon,lat", as
::  orrery asks it (+directions-url, +directions-body in its lib): a
::  POST, because the ship's client cuts a GET's path at the ; between
::  the points. Its status, its code, and the first route's whole
::  seconds when the code is "Ok".
::  ponytail: no depart_at. It asks for the traffic now, and is asked
::  again each tick, so it tightens as the trip nears.
::
++  drive-time
  |=  [token=@t home=@t spot=@t]
  =/  m  (fiber:fiber:nexus ,[status=@ud code=@t secs=(unit @ud)])
  ^-  form:m
  ;<  [status=@ud body=@t]  bind:m
    %^  fetch  %mapbox  ~s15
    :^  %'POST'
        (cat 3 'https://api.mapbox.com/directions/v5/mapbox/driving-traffic?access_token=' token)
      ~[['content-type' 'application/x-www-form-urlencoded']]
    `(as-octs:mimes:html (rap 3 ~['coordinates=' home ';' spot '&overview=false&steps=false']))
  =/  jon=json  (fall (de:json:html body) ~)
  ::  the code goes into a console line: a word, or nothing
  =/  code=@t  (gs:orr jon 'code')
  =?  code  !(word code)  ''
  ?.  &(=(200 status) =('Ok' code))  (pure:m status code ~)
  =/  rs=(list json)  (ga:orr jon 'routes')
  (pure:m status code ?~(rs ~ (whole (gj:orr i.rs 'duration'))))
::  +word: letters only, at most 32 of them
::
++  word
  |=  t=@t
  ^-  ?
  &((lte (met 3 t) 32) ?=(^ (rush t (plus alf))))
::  +answer: a status as a line says it; 0 is no answer at all (the
::  deadline passed, the road is refused, the connection dropped)
::
++  answer  |=(s=@ud ^-(tape ?:(=(0 s) "nothing" (a-co:co s))))
::  +raise: a fault stands under key, said once, when it starts; +clear:
::  it has cleared, said once, if it stood. Lines carry the key and fixed
::  words: never a URL, token, key or an event's content.
::
++  raise
  |=  [fs=(map @t json) now=@da key=@t what=tape remedy=tape]
  ^-  (map @t json)
  ?:  (~(has by fs) key)  fs
  ~&  >>  "trmnl: {(trip key)}: {what}; {remedy}"
  (~(put by fs) key (pairs:enjs:format ~[['since_ms' (numb:enjs:format (da-to-ms now))]]))
++  clear
  |=  [fs=(map @t json) key=@t]
  ^-  (map @t json)
  ?.  (~(has by fs) key)  fs
  ~&  >  "trmnl: {(trip key)} cleared"
  (~(del by fs) key)
::  +texts: an object's string values by key
::
++  texts
  |=  jon=json
  ^-  (map @t @t)
  %-  malt
  %+  murn  ~(tap by (omap jon))
  |=([k=@t v=json] ?.(?=([%s *] v) ~ `[k p.v]))
::  +pins-of: orrery's map.json, each body's point as "lon,lat" by its
::  ref (a place's area, a polygon, is left out)
::
++  pins-of
  |=  jon=json
  ^-  (map @t @t)
  %-  malt
  %+  murn  (ga:orr jon 'features')
  |=  f=json
  ^-  (unit [@t @t])
  =/  g=json  (gj:orr f 'geometry')
  =/  c=(list json)  (ga:orr g 'coordinates')
  =/  ref=@t  (gs:orr (gj:orr f 'properties') 'orrery')
  ?.  &(=('Point' (gs:orr g 'type')) !=('' ref))  ~
  ?.  ?=([[%n *] [%n *] *] c)  ~
  `[ref (rap 3 ~[p.i.c ',' p.i.t.c])]
::  ~~  orrery's code/lib/orrery.hoon (version 156) lines 7943 to 7948,
::  word for word: +whole
++  whole
  |=  v=json
  ^-  (unit @ud)
  ?.  ?=([%n *] v)  ~
  =/  t=tape  (trip p.v)
  (rush (crip (scag (fall (find "." t) (lent t)) t)) dem)
::  ==  reading the other desks
::
::  the calendar's next-days files, and orrery's instance
::
++  cal-next  `path`/apps/shell/desks/'calendar.desk'/desk/data/'calendar.calendar_app'/next
++  orr-base  `path`/apps/shell/desks/'orrery.desk'/desk/data/'orrery.orrery_app'
::  +peek-json: a JSON file another desk keeps: ~ when the road is
::  refused, [~ ~] when there is no such file or it is not JSON
::
++  peek-json
  |=  [dir=path name=@ta]
  =/  m  (fiber:fiber:nexus ,(unit (unit json)))
  ^-  form:m
  ;<  vw=(unit view:nexus)  bind:m  (peek-soft:io [%& %& dir name] ~)
  ?:  |(?=(~ vw) ?=([~ %veto *] vw))  (pure:m ~)
  ?.  ?=([~ %file *] vw)  (pure:m `~)
  (pure:m `(mole |.(!<(json (need-vase:tarball sang.u.vw)))))
::  +read-bodies: orrery's people, activities and situations, as its MCP
::  tools walk its bodies (+bodies-in), a peek for each kind, the three
::  roads the weir asks. ~ when a road is refused, or when none of the
::  three is there (no orrery): a kind with no bodies yet has no
::  directory, and is none.
::
++  read-bodies
  =/  m  (fiber:fiber:nexus ,(unit (list loaded:orr)))
  ^-  form:m
  =|  got=(map @ta ball:tarball)
  =/  kinds=(list @ta)  ~[%person %activity %situation]
  |-
  ?~  kinds
    ?~  got  (pure:m ~)
    (pure:m `(bodies-in `ball:tarball`[~ got]))
  ;<  vw=(unit view:nexus)  bind:m  (peek-soft:io [%& %| (weld orr-base /bodies/[i.kinds])] ~)
  ?:  |(?=(~ vw) ?=([~ %veto *] vw))  (pure:m ~)
  =?  got  ?=([~ %ball *] vw)  (~(put by got) i.kinds ball.u.vw)
  $(kinds t.kinds)
::  ~~  orrery's code/lib/orrery-mcp.hoon (version 156) lines 83 to 114,
::  word for word: +bodies-in, +body-in, +rows-in
++  bodies-in
  |=  b=ball:tarball
  ^-  (list loaded:orr)
  %-  zing
  %+  turn  ~(tap by dir.b)
  |=  [kind=@ta kb=ball:tarball]
  ^-  (list loaded:orr)
  %+  murn  ~(tap by dir.kb)
  |=  [slug=@ta sb=ball:tarball]
  ^-  (unit loaded:orr)
  =/  bf=(unit body:orr)  (body-in sb)
  ?~  bf  ~
  `[(rap 3 kind '/' slug ~) u.bf (rows-in sb)]
++  body-in
  |=  sb=ball:tarball
  ^-  (unit body:orr)
  ?~  fil.sb  ~
  =/  got  (~(get by contents.u.fil.sb) %body)
  ?~  got  ~
  (read-body:orr (sang-noun:tarball sang.u.got))
++  rows-in
  |=  sb=ball:tarball
  ^-  (list row:orr)
  =/  ob=(unit ball:tarball)  (~(get by dir.sb) %obs)
  ?~  ob  ~
  ?~  fil.u.ob  ~
  %+  murn  ~(tap by contents.u.fil.u.ob)
  |=  [nam=@ta c=[=sang:tarball gain=? bang=(unit tang)]]
  ^-  (unit row:orr)
  =/  o=(unit obs:orr)  (read-obs:orr (sang-noun:tarball sang.c))
  ?~  o  ~
  `[nam u.o]
::  ==  the clock, the timer and the web, asked softly
::
::  +clock: the time; with /sys/bowl.sig refused the tick stops here,
::  and the kernel's bang on tick.sig says so (every file read needs
::  that road too)
::
++  clock
  =/  m  (fiber:fiber:nexus ,@da)
  ^-  form:m
  ;<  c=(unit @da)  bind:m  soft-now
  ?~  c
    |=  input:fiber:nexus
    [~ q.state %fail ~[leaf+"the clock road /sys/bowl.sig is refused; grant it at /apps/grubbery/permits, then reload trmnl"]]
  (pure:m u.c)
::  +wake-at: a timer on a wire; with /sys/behn/ refused the tick stops
::  here, as +clock does. What comes before the timer is set is stale,
::  and dropped: an HTTP answer is an earlier request's (a late one, or
::  one asked before a restart; iris answers name no request), so the
::  request that follows cannot take it for its own; a wake on the same
::  wire is an earlier timer's, so it cannot end this one early.
::
++  wake-at
  |=  [wir=wire at=@da]
  =/  m  (fiber:fiber:nexus ,~)
  ^-  form:m
  ;<  ~  bind:m
    %-  send-dart:io
    [%node (weld wir /set) &+&+[/sys/behn %'main.behn-state'] %poke [/ %timer-set] `[wire @da]`[wir at]]
  |=  input:fiber:nexus
  :+  ~  q.state
  ?+  in  [%skip ~]
      ~  [%wait ~]
      [~ %veto *]  [%fail ~[leaf+"the timer road /sys/behn/ is refused; grant it at /apps/grubbery/permits, then reload trmnl"]]
      [~ %pack * *]
    ?.  =((weld wir /set) wire.u.in)  [%skip ~]
    ?^  err.u.in  [%fail u.err.u.in]
    [%done ~]
      [~ %poke * *]
    ?:  =([/ %http-response] p.sage.u.in)  [%wait ~]
    ?.  =([/ %timer-wake] p.sage.u.in)  [%skip ~]
    ?:(=(`wir (mole |.(!<(path q.sage.u.in)))) [%wait ~] [%skip ~])
  ==
::  +take-wake: the timer on wire. Anything else that comes meanwhile is
::  dropped: a late HTTP answer, a wake for a deadline already past, an
::  ack, a poke (a held poke would hang its sender).
::
++  take-wake
  |=  wir=wire
  =/  m  (fiber:fiber:nexus ,~)
  ^-  form:m
  |=  input:fiber:nexus
  :+  ~  q.state
  ?.  ?=([~ %poke * *] in)  [%wait ~]
  ?.  =([/ %timer-wake] p.sage.u.in)  [%wait ~]
  ?.  =(wir (fall (mole |.(!<(path q.sage.u.in))) /))  [%wait ~]
  [%done ~]
::  +fetch: an HTTP request with a deadline, calendar's +fetch-hdr with
::  the clock and the send asked softly: status 0 when the road
::  /sys/iris/ is refused, the deadline passes or the connection drops.
::  The deadline's timer is not soft, by design: with /sys/behn/ refused
::  the tick stops in +wake-at before anything is sent, rather than
::  send a request it could not stop waiting for. Earlier answers are
::  dropped before it is sent (+wake-at). A late answer is waited for
::  two minutes more, as the calendar waits, and dropped, so the next
::  request (the webhook's, after a late Mapbox answer) cannot take it
::  for its own. The send's wire carries the time, so two requests are
::  never one to iris.
::
++  fetch
  |=  [tag=@ta life=@dr =request:http]
  =/  m  (fiber:fiber:nexus ,[status=@ud body=@t])
  ^-  form:m
  ;<  now=@da  bind:m  clock
  ;<  ~  bind:m  (wake-at /fetch (add now life))
  ;<  sent=?  bind:m  (send-iris /iris/[tag]/(scot %da now) request)
  ;<  res=$@(?(%none %late) client-response:iris)  bind:m
    ?.  sent  (pure:(fiber:fiber:nexus ,$@(?(%none %late) client-response:iris)) %none)
    (take-fetch %fetch)
  ;<  *  bind:m  (soft-behn /fetch/rest [[/ %timer-rest] `wire`/fetch])
  ;<  ~  bind:m
    =/  m  (fiber:fiber:nexus ,~)
    ?.  ?=(%late res)  (pure:m ~)
    ;<  now=@da  bind:m  clock
    ;<  ~  bind:m  (wake-at /fetch-drain (add now ~m2))
    ;<  *  bind:m  (take-fetch %fetch-drain)
    ;<  *  bind:m  (soft-behn /fetch-drain/rest [[/ %timer-rest] `wire`/fetch-drain])
    (pure:m ~)
  =/  res=(unit client-response:iris)  ?@(res ~ `res)
  ?~  res  (pure:m [0 ''])
  ?.  ?=(%finished -.u.res)  (pure:m [0 ''])
  =/  body=@t  ?~(full-file.u.res '' q.data.u.full-file.u.res)
  (pure:m [status-code.response-header.u.res body])
::  +send-iris: a request to the HTTP client, & when it was taken; | when
::  /sys/iris/ is refused (+send-request:io fails instead)
::
++  send-iris
  |=  [wir=wire =request:http]
  =/  m  (fiber:fiber:nexus ,?)
  ^-  form:m
  ;<  ~  bind:m
    (send-dart:io %node wir &+&+[/sys/iris %'main.iris-state'] %poke [[/ %iris-request] request])
  |=  input:fiber:nexus
  :+  ~  q.state
  ?+  in  [%skip ~]
      ~  [%wait ~]
      [~ %veto *]  [%done |]
      [~ %pack * *]
    ?.  =(wir wire.u.in)  [%skip ~]
    [%done =(~ err.u.in)]
  ==
::  ~~  calendar's code/nex/calendar/app.hoon (version 45) lines 2835 to
::  2856, word for word: +take-fetch
::  +take-fetch: iris's answer; %late when the timer on wire /tag fires
::  first; %none when the request was refused or cancelled (no answer
::  will follow)
++  take-fetch
  |=  tag=@ta
  =/  m  (fiber:fiber:nexus ,$@(?(%none %late) client-response:iris))
  ^-  form:m
  |=  input:fiber:nexus
  :+  ~  q.state
  ?+  in  [%skip ~]
      ~  [%wait ~]
      [~ %veto *]  [%done %none]
      [~ %poke * *]
    ?:  =([/ %timer-wake] p.sage.u.in)
      ?.(=(/[tag] !<(path q.sage.u.in)) [%skip ~] [%done %late])
    ?.  =([/ %http-response] p.sage.u.in)  [%skip ~]
    =/  resp=client-response:iris  !<(client-response:iris q.sage.u.in)
    ::  a long body comes in parts: %progress, then %finished whole
    ?:  ?=(%progress -.resp)  [%wait ~]
    ?:  ?=(%cancel -.resp)  [%done %none]
    [%done resp]
  ==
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
