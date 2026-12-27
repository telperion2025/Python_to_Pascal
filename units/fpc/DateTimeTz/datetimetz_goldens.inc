{ Written by src/datetimetz_goldens.py with CPython 3.12.13; do not edit. }

const
  { the zones that ZoneInfo reads from the data of a file }
  cZoneNames: array[0..3] of string = ('London', 'NewYork', 'Lord', 'Same');
  cZoneData: array[0..3] of string = (
    '545a69663200000000000000000000000000000000000000000000000000000000' +
    '0000000000000100000004000000000000474d5400545a69663200000000000000' +
    '000000000000000000000000000000000000000000000000000000010000000400' +
    '0000000000474d54000a474d54304253542c4d332e352e302f312c4d31302e352e' +
    '300a',
    '545a69663200000000000000000000000000000000000000000000000000000000' +
    '0000000000000100000004ffffb9b0000045535400545a69663200000000000000' +
    '0000000000000000000000000000000000000000000000000000000100000004ff' +
    'ffb9b00000455354000a455354354544542c4d332e322e302c4d31312e312e300a',
    '545a69663200000000000000000000000000000000000000000000000000000000' +
    '0000000000000100000006000093a800002b3130333000545a6966320000000000' +
    '000000000000000000000000000000000000000000000000000000000001000000' +
    '06000093a800002b31303330000a3c2b313033303e2d31303a33303c2b31313e2d' +
    '31312c4d31302e312e302c4d342e312e300a',
    '545a69663200000000000000000000000000000000000000000000000000000000' +
    '000000000000010000000400007080000053475400545a69663200000000000000' +
    '000000000000000000000000000000000000000000000000000000010000000400' +
    '0070800000534754000a5347542d380a');
  cTzCases: array[0..5016] of string = (
    'names|utc|datetime.timezone.utc~UTC',
    'info|2024,7,4,1,30,0,0,0,utc|2024-07-04T01:30:00+00:00~datetime.da' +
    'tetime(2024, 7, 4, 1, 30, tzinfo=datetime.timezone.utc)~0,0,0~None' +
    '~UTC~01 +0000 +00:00 UTC %Z 000000',
    'info|2024,11,3,1,30,5,6,1,utc|2024-11-03T01:30:05.000006+00:00~dat' +
    'etime.datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzinfo=datetime.t' +
    'imezone.utc)~0,0,0~None~UTC~01 +0000 +00:00 UTC %Z 000006',
    'tinfo|1,2,0,0,0,utc|01:02:00+00:00~datetime.time(1, 2, tzinfo=date' +
    'time.timezone.utc)~0,0,0~None~UTC~01 +0000 +00:00 UTC %Z 000000',
    'names|none|<none>~<none>',
    'info|2024,7,4,1,30,0,0,0,none|2024-07-04T01:30:00~datetime.datetim' +
    'e(2024, 7, 4, 1, 30, tzinfo=<none>)~None~None~None~01    %Z 000000',
    'info|2024,11,3,1,30,5,6,1,none|2024-11-03T01:30:05.000006~datetime' +
    '.datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzinfo=<none>)~None~No' +
    'ne~None~01    %Z 000006',
    'tinfo|1,2,0,0,0,none|01:02:00~datetime.time(1, 2, tzinfo=<none>)~N' +
    'one~None~None~01    %Z 000000',
    'names|bare|<bare>~<bare>',
    'info|2024,7,4,1,30,0,0,0,bare|!a tzinfo subclass must implement ut' +
    'coffset()~datetime.datetime(2024, 7, 4, 1, 30, tzinfo=<bare>)~!a t' +
    'zinfo subclass must implement utcoffset()~!a tzinfo subclass must ' +
    'implement dst()~!a tzinfo subclass must implement tzname()~!a tzin' +
    'fo subclass must implement dst()',
    'info|2024,11,3,1,30,5,6,1,bare|!a tzinfo subclass must implement u' +
    'tcoffset()~datetime.datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzi' +
    'nfo=<bare>)~!a tzinfo subclass must implement utcoffset()~!a tzinf' +
    'o subclass must implement dst()~!a tzinfo subclass must implement ' +
    'tzname()~!a tzinfo subclass must implement dst()',
    'tinfo|1,2,0,0,0,bare|!a tzinfo subclass must implement utcoffset()' +
    '~datetime.time(1, 2, tzinfo=<bare>)~!a tzinfo subclass must implem' +
    'ent utcoffset()~!a tzinfo subclass must implement dst()~!a tzinfo ' +
    'subclass must implement tzname()~!a tzinfo subclass must implement' +
    ' utcoffset()',
    'names|East|<E>~<E>',
    'info|2024,7,4,1,30,0,0,0,East|2024-07-04T01:30:00-04:00~datetime.d' +
    'atetime(2024, 7, 4, 1, 30, tzinfo=<E>)~-1,72000,0~0,3600,0~ED~01 -' +
    '0400 -04:00 ED %Z 000000',
    'info|2024,11,3,1,30,5,6,1,East|2024-11-03T01:30:05.000006-05:00~da' +
    'tetime.datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzinfo=<E>)~-1,6' +
    '8400,0~0,0,0~ES~01 -0500 -05:00 ES %Z 000006',
    'tinfo|1,2,0,0,0,East|01:02:00-05:00~datetime.time(1, 2, tzinfo=<E>' +
    ')~-1,68400,0~0,0,0~ES~01 -0500 -05:00 ES %Z 000000',
    'names|Pacific|<P>~<P>',
    'info|2024,7,4,1,30,0,0,0,Pacific|2024-07-04T01:30:00-07:00~datetim' +
    'e.datetime(2024, 7, 4, 1, 30, tzinfo=<P>)~-1,61200,0~0,3600,0~PD~0' +
    '1 -0700 -07:00 PD %Z 000000',
    'info|2024,11,3,1,30,5,6,1,Pacific|2024-11-03T01:30:05.000006-08:00' +
    '~datetime.datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzinfo=<P>)~-' +
    '1,57600,0~0,0,0~PS~01 -0800 -08:00 PS %Z 000006',
    'tinfo|1,2,0,0,0,Pacific|01:02:00-08:00~datetime.time(1, 2, tzinfo=' +
    '<P>)~-1,57600,0~0,0,0~PS~01 -0800 -08:00 PS %Z 000000',
    'names|Rule|<R>~<R>',
    'info|2024,7,4,1,30,0,0,0,Rule|2024-07-04T01:30:00-04:00~datetime.d' +
    'atetime(2024, 7, 4, 1, 30, tzinfo=<R>)~-1,72000,0~0,3600,0~RD~01 -' +
    '0400 -04:00 RD %Z 000000',
    'info|2024,11,3,1,30,5,6,1,Rule|2024-11-03T01:30:05.000006-05:00~da' +
    'tetime.datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzinfo=<R>)~-1,6' +
    '8400,0~0,0,0~RS~01 -0500 -05:00 RS %Z 000006',
    'tinfo|1,2,0,0,0,Rule|01:02:00-05:00~datetime.time(1, 2, tzinfo=<R>' +
    ')~-1,68400,0~0,0,0~RS~01 -0500 -05:00 RS %Z 000000',
    'names|flip|<flip>~<flip>',
    'info|2024,7,4,1,30,0,0,0,flip|2024-07-04T01:30:00+01:00~datetime.d' +
    'atetime(2024, 7, 4, 1, 30, tzinfo=<flip>)~0,3600,0~0,0,0~flip~01 +' +
    '0100 +01:00 flip %Z 000000',
    'info|2024,11,3,1,30,5,6,1,flip|2024-11-03T01:30:05.000006+02:00~da' +
    'tetime.datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzinfo=<flip>)~0' +
    ',7200,0~0,0,0~flip~01 +0200 +02:00 flip %Z 000006',
    'tinfo|1,2,0,0,0,flip|01:02:00+01:00~datetime.time(1, 2, tzinfo=<fl' +
    'ip>)~0,3600,0~0,0,0~flip~01 +0100 +01:00 flip %Z 000000',
    'names|plus|<plus>~<plus>',
    'info|2024,7,4,1,30,0,0,0,plus|2024-07-04T01:30:00+01:30~datetime.d' +
    'atetime(2024, 7, 4, 1, 30, tzinfo=<plus>)~0,5400,0~0,0,0~plus~01 +' +
    '0130 +01:30 plus %Z 000000',
    'info|2024,11,3,1,30,5,6,1,plus|2024-11-03T01:30:05.000006+01:30~da' +
    'tetime.datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzinfo=<plus>)~0' +
    ',5400,0~0,0,0~plus~01 +0130 +01:30 plus %Z 000006',
    'tinfo|1,2,0,0,0,plus|01:02:00+01:30~datetime.time(1, 2, tzinfo=<pl' +
    'us>)~0,5400,0~0,0,0~plus~01 +0130 +01:30 plus %Z 000000',
    'names|summer|<100%z>~<100%z>',
    'info|2024,7,4,1,30,0,0,0,summer|2024-07-04T01:30:00+02:00~datetime' +
    '.datetime(2024, 7, 4, 1, 30, tzinfo=<100%z>)~0,7200,0~0,3600,0~100' +
    '%z~01 +0200 +02:00 100%z %Z 000000',
    'info|2024,11,3,1,30,5,6,1,summer|2024-11-03T01:30:05.000006+02:00~' +
    'datetime.datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzinfo=<100%z>' +
    ')~0,7200,0~0,3600,0~100%z~01 +0200 +02:00 100%z %Z 000006',
    'tinfo|1,2,0,0,0,summer|01:02:00+02:00~datetime.time(1, 2, tzinfo=<' +
    '100%z>)~0,7200,0~0,3600,0~100%z~01 +0200 +02:00 100%z %Z 000000',
    'names|other|<E'#195#169'>~<E'#195#169'>',
    'info|2024,7,4,1,30,0,0,0,other|2024-07-04T01:30:00-05:00~datetime.' +
    'datetime(2024, 7, 4, 1, 30, tzinfo=<E'#195#169'>)~-1,68400,0~0,0,0' +
    '~E'#195#169'~01 -0500 -05:00 E'#195#169' %Z 000000',
    'info|2024,11,3,1,30,5,6,1,other|2024-11-03T01:30:05.000006-05:00~d' +
    'atetime.datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzinfo=<E'#195#169 +
    '>)~-1,68400,0~0,0,0~E'#195#169'~01 -0500 -05:00 E'#195#169' %Z 000' +
    '006',
    'tinfo|1,2,0,0,0,other|01:02:00-05:00~datetime.time(1, 2, tzinfo=<E' +
    #195#169'>)~-1,68400,0~0,0,0~E'#195#169'~01 -0500 -05:00 E'#195#169 +
    ' %Z 000000',
    'names|day|<day>~<day>',
    'info|2024,7,4,1,30,0,0,0,day|!offset must be a timedelta strictly ' +
    'between -timedelta(hours=24) and timedelta(hours=24).~datetime.dat' +
    'etime(2024, 7, 4, 1, 30, tzinfo=<day>)~!offset must be a timedelta' +
    ' strictly between -timedelta(hours=24) and timedelta(hours=24).~0,' +
    '0,0~day~!offset must be a timedelta strictly between -timedelta(ho' +
    'urs=24) and timedelta(hours=24).',
    'info|2024,11,3,1,30,5,6,1,day|!offset must be a timedelta strictly' +
    ' between -timedelta(hours=24) and timedelta(hours=24).~datetime.da' +
    'tetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzinfo=<day>)~!offset mus' +
    't be a timedelta strictly between -timedelta(hours=24) and timedel' +
    'ta(hours=24).~0,0,0~day~!offset must be a timedelta strictly betwe' +
    'en -timedelta(hours=24) and timedelta(hours=24).',
    'tinfo|1,2,0,0,0,day|!offset must be a timedelta strictly between -' +
    'timedelta(hours=24) and timedelta(hours=24).~datetime.time(1, 2, t' +
    'zinfo=<day>)~!offset must be a timedelta strictly between -timedel' +
    'ta(hours=24) and timedelta(hours=24).~0,0,0~day~!offset must be a ' +
    'timedelta strictly between -timedelta(hours=24) and timedelta(hour' +
    's=24).',
    'names|minus|<minus>~<minus>',
    'info|2024,7,4,1,30,0,0,0,minus|!offset must be a timedelta strictl' +
    'y between -timedelta(hours=24) and timedelta(hours=24).~datetime.d' +
    'atetime(2024, 7, 4, 1, 30, tzinfo=<minus>)~!offset must be a timed' +
    'elta strictly between -timedelta(hours=24) and timedelta(hours=24)' +
    '.~0,0,0~minus~!offset must be a timedelta strictly between -timede' +
    'lta(hours=24) and timedelta(hours=24).',
    'info|2024,11,3,1,30,5,6,1,minus|!offset must be a timedelta strict' +
    'ly between -timedelta(hours=24) and timedelta(hours=24).~datetime.' +
    'datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzinfo=<minus>)~!offset' +
    ' must be a timedelta strictly between -timedelta(hours=24) and tim' +
    'edelta(hours=24).~0,0,0~minus~!offset must be a timedelta strictly' +
    ' between -timedelta(hours=24) and timedelta(hours=24).',
    'tinfo|1,2,0,0,0,minus|!offset must be a timedelta strictly between' +
    ' -timedelta(hours=24) and timedelta(hours=24).~datetime.time(1, 2,' +
    ' tzinfo=<minus>)~!offset must be a timedelta strictly between -tim' +
    'edelta(hours=24) and timedelta(hours=24).~0,0,0~minus~!offset must' +
    ' be a timedelta strictly between -timedelta(hours=24) and timedelt' +
    'a(hours=24).',
    'names|most|<most>~<most>',
    'info|2024,7,4,1,30,0,0,0,most|2024-07-04T01:30:00+23:59~datetime.d' +
    'atetime(2024, 7, 4, 1, 30, tzinfo=<most>)~0,86340,0~0,0,0~most~01 ' +
    '+2359 +23:59 most %Z 000000',
    'info|2024,11,3,1,30,5,6,1,most|2024-11-03T01:30:05.000006+23:59~da' +
    'tetime.datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzinfo=<most>)~0' +
    ',86340,0~0,0,0~most~01 +2359 +23:59 most %Z 000006',
    'tinfo|1,2,0,0,0,most|01:02:00+23:59~datetime.time(1, 2, tzinfo=<mo' +
    'st>)~0,86340,0~0,0,0~most~01 +2359 +23:59 most %Z 000000',
    'names|dstnone|<dstnone>~<dstnone>',
    'info|2024,7,4,1,30,0,0,0,dstnone|2024-07-04T01:30:00+01:00~datetim' +
    'e.datetime(2024, 7, 4, 1, 30, tzinfo=<dstnone>)~0,3600,0~None~dstn' +
    'one~01 +0100 +01:00 dstnone %Z 000000',
    'info|2024,11,3,1,30,5,6,1,dstnone|2024-11-03T01:30:05.000006+01:00' +
    '~datetime.datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzinfo=<dstno' +
    'ne>)~0,3600,0~None~dstnone~01 +0100 +01:00 dstnone %Z 000006',
    'tinfo|1,2,0,0,0,dstnone|01:02:00+01:00~datetime.time(1, 2, tzinfo=' +
    '<dstnone>)~0,3600,0~None~dstnone~01 +0100 +01:00 dstnone %Z 000000',
    'names|later|<later>~<later>',
    'info|2024,7,4,1,30,0,0,0,later|2024-07-04T01:30:00+01:00~datetime.' +
    'datetime(2024, 7, 4, 1, 30, tzinfo=<later>)~0,3600,0~0,3600,0~late' +
    'r~01 +0100 +01:00 later %Z 000000',
    'info|2024,11,3,1,30,5,6,1,later|2024-11-03T01:30:05.000006+01:00~d' +
    'atetime.datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzinfo=<later>)' +
    '~0,3600,0~0,3600,0~later~01 +0100 +01:00 later %Z 000006',
    'tinfo|1,2,0,0,0,later|01:02:00+01:00~datetime.time(1, 2, tzinfo=<l' +
    'ater>)~0,3600,0~None~later~01 +0100 +01:00 later %Z 000000',
    'names|badst|<badst>~<badst>',
    'info|2024,7,4,1,30,0,0,0,badst|2024-07-04T01:30:00+01:00~datetime.' +
    'datetime(2024, 7, 4, 1, 30, tzinfo=<badst>)~0,3600,0~!offset must ' +
    'be a timedelta strictly between -timedelta(hours=24) and timedelta' +
    '(hours=24).~badst~!offset must be a timedelta strictly between -ti' +
    'medelta(hours=24) and timedelta(hours=24).',
    'info|2024,11,3,1,30,5,6,1,badst|2024-11-03T01:30:05.000006+01:00~d' +
    'atetime.datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzinfo=<badst>)' +
    '~0,3600,0~!offset must be a timedelta strictly between -timedelta(' +
    'hours=24) and timedelta(hours=24).~badst~!offset must be a timedel' +
    'ta strictly between -timedelta(hours=24) and timedelta(hours=24).',
    'tinfo|1,2,0,0,0,badst|01:02:00+01:00~datetime.time(1, 2, tzinfo=<b' +
    'adst>)~0,3600,0~!offset must be a timedelta strictly between -time' +
    'delta(hours=24) and timedelta(hours=24).~badst~01 +0100 +01:00 bad' +
    'st %Z 000000',
    'names|London|zoneinfo.ZoneInfo(key=''London'')~London',
    'info|2024,7,4,1,30,0,0,0,London|2024-07-04T01:30:00+01:00~datetime' +
    '.datetime(2024, 7, 4, 1, 30, tzinfo=zoneinfo.ZoneInfo(key=''London' +
    '''))~0,3600,0~0,3600,0~BST~01 +0100 +01:00 BST %Z 000000',
    'info|2024,11,3,1,30,5,6,1,London|2024-11-03T01:30:05.000006+00:00~' +
    'datetime.datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzinfo=zoneinf' +
    'o.ZoneInfo(key=''London''))~0,0,0~0,0,0~GMT~01 +0000 +00:00 GMT %Z' +
    ' 000006',
    'tinfo|1,2,0,0,0,London|01:02:00~datetime.time(1, 2, tzinfo=zoneinf' +
    'o.ZoneInfo(key=''London''))~None~None~None~01    %Z 000000',
    'names|NewYork|zoneinfo.ZoneInfo(key=''NewYork'')~NewYork',
    'info|2024,7,4,1,30,0,0,0,NewYork|2024-07-04T01:30:00-04:00~datetim' +
    'e.datetime(2024, 7, 4, 1, 30, tzinfo=zoneinfo.ZoneInfo(key=''NewYo' +
    'rk''))~-1,72000,0~0,3600,0~EDT~01 -0400 -04:00 EDT %Z 000000',
    'info|2024,11,3,1,30,5,6,1,NewYork|2024-11-03T01:30:05.000006-05:00' +
    '~datetime.datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzinfo=zonein' +
    'fo.ZoneInfo(key=''NewYork''))~-1,68400,0~0,0,0~EST~01 -0500 -05:00' +
    ' EST %Z 000006',
    'tinfo|1,2,0,0,0,NewYork|01:02:00~datetime.time(1, 2, tzinfo=zonein' +
    'fo.ZoneInfo(key=''NewYork''))~None~None~None~01    %Z 000000',
    'names|Lord|zoneinfo.ZoneInfo(key=''Lord'')~Lord',
    'info|2024,7,4,1,30,0,0,0,Lord|2024-07-04T01:30:00+10:30~datetime.d' +
    'atetime(2024, 7, 4, 1, 30, tzinfo=zoneinfo.ZoneInfo(key=''Lord''))' +
    '~0,37800,0~0,0,0~+1030~01 +1030 +10:30 +1030 %Z 000000',
    'info|2024,11,3,1,30,5,6,1,Lord|2024-11-03T01:30:05.000006+11:00~da' +
    'tetime.datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzinfo=zoneinfo.' +
    'ZoneInfo(key=''Lord''))~0,39600,0~0,1800,0~+11~01 +1100 +11:00 +11' +
    ' %Z 000006',
    'tinfo|1,2,0,0,0,Lord|01:02:00~datetime.time(1, 2, tzinfo=zoneinfo.' +
    'ZoneInfo(key=''Lord''))~None~None~None~01    %Z 000000',
    'names|Same|zoneinfo.ZoneInfo(key=''Same'')~Same',
    'info|2024,7,4,1,30,0,0,0,Same|2024-07-04T01:30:00+08:00~datetime.d' +
    'atetime(2024, 7, 4, 1, 30, tzinfo=zoneinfo.ZoneInfo(key=''Same''))' +
    '~0,28800,0~0,0,0~SGT~01 +0800 +08:00 SGT %Z 000000',
    'info|2024,11,3,1,30,5,6,1,Same|2024-11-03T01:30:05.000006+08:00~da' +
    'tetime.datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzinfo=zoneinfo.' +
    'ZoneInfo(key=''Same''))~0,28800,0~0,0,0~SGT~01 +0800 +08:00 SGT %Z' +
    ' 000006',
    'tinfo|1,2,0,0,0,Same|01:02:00+08:00~datetime.time(1, 2, tzinfo=zon' +
    'einfo.ZoneInfo(key=''Same''))~0,28800,0~0,0,0~SGT~01 +0800 +08:00 ' +
    'SGT %Z 000000',
    'names|tz:0|datetime.timezone.utc~UTC',
    'info|2024,7,4,1,30,0,0,0,tz:0|2024-07-04T01:30:00+00:00~datetime.d' +
    'atetime(2024, 7, 4, 1, 30, tzinfo=datetime.timezone.utc)~0,0,0~Non' +
    'e~UTC~01 +0000 +00:00 UTC %Z 000000',
    'info|2024,11,3,1,30,5,6,1,tz:0|2024-11-03T01:30:05.000006+00:00~da' +
    'tetime.datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzinfo=datetime.' +
    'timezone.utc)~0,0,0~None~UTC~01 +0000 +00:00 UTC %Z 000006',
    'tinfo|1,2,0,0,0,tz:0|01:02:00+00:00~datetime.time(1, 2, tzinfo=dat' +
    'etime.timezone.utc)~0,0,0~None~UTC~01 +0000 +00:00 UTC %Z 000000',
    'names|tz:3600000000|datetime.timezone(datetime.timedelta(seconds=3' +
    '600))~UTC+01:00',
    'info|2024,7,4,1,30,0,0,0,tz:3600000000|2024-07-04T01:30:00+01:00~d' +
    'atetime.datetime(2024, 7, 4, 1, 30, tzinfo=datetime.timezone(datet' +
    'ime.timedelta(seconds=3600)))~0,3600,0~None~UTC+01:00~01 +0100 +01' +
    ':00 UTC+01:00 %Z 000000',
    'info|2024,11,3,1,30,5,6,1,tz:3600000000|2024-11-03T01:30:05.000006' +
    '+01:00~datetime.datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzinfo=' +
    'datetime.timezone(datetime.timedelta(seconds=3600)))~0,3600,0~None' +
    '~UTC+01:00~01 +0100 +01:00 UTC+01:00 %Z 000006',
    'tinfo|1,2,0,0,0,tz:3600000000|01:02:00+01:00~datetime.time(1, 2, t' +
    'zinfo=datetime.timezone(datetime.timedelta(seconds=3600)))~0,3600,' +
    '0~None~UTC+01:00~01 +0100 +01:00 UTC+01:00 %Z 000000',
    'names|tz:3600000000:CET|datetime.timezone(datetime.timedelta(secon' +
    'ds=3600), ''CET'')~CET',
    'info|2024,7,4,1,30,0,0,0,tz:3600000000:CET|2024-07-04T01:30:00+01:' +
    '00~datetime.datetime(2024, 7, 4, 1, 30, tzinfo=datetime.timezone(d' +
    'atetime.timedelta(seconds=3600), ''CET''))~0,3600,0~None~CET~01 +0' +
    '100 +01:00 CET %Z 000000',
    'info|2024,11,3,1,30,5,6,1,tz:3600000000:CET|2024-11-03T01:30:05.00' +
    '0006+01:00~datetime.datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzi' +
    'nfo=datetime.timezone(datetime.timedelta(seconds=3600), ''CET''))~' +
    '0,3600,0~None~CET~01 +0100 +01:00 CET %Z 000006',
    'tinfo|1,2,0,0,0,tz:3600000000:CET|01:02:00+01:00~datetime.time(1, ' +
    '2, tzinfo=datetime.timezone(datetime.timedelta(seconds=3600), ''CE' +
    'T''))~0,3600,0~None~CET~01 +0100 +01:00 CET %Z 000000',
    'names|tz:0:Z|datetime.timezone(datetime.timedelta(0), ''Z'')~Z',
    'info|2024,7,4,1,30,0,0,0,tz:0:Z|2024-07-04T01:30:00+00:00~datetime' +
    '.datetime(2024, 7, 4, 1, 30, tzinfo=datetime.timezone(datetime.tim' +
    'edelta(0), ''Z''))~0,0,0~None~Z~01 +0000 +00:00 Z %Z 000000',
    'info|2024,11,3,1,30,5,6,1,tz:0:Z|2024-11-03T01:30:05.000006+00:00~' +
    'datetime.datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzinfo=datetim' +
    'e.timezone(datetime.timedelta(0), ''Z''))~0,0,0~None~Z~01 +0000 +0' +
    '0:00 Z %Z 000006',
    'tinfo|1,2,0,0,0,tz:0:Z|01:02:00+00:00~datetime.time(1, 2, tzinfo=d' +
    'atetime.timezone(datetime.timedelta(0), ''Z''))~0,0,0~None~Z~01 +0' +
    '000 +00:00 Z %Z 000000',
    'names|tz:-12345000006:it''s|datetime.timezone(datetime.timedelta(d' +
    'ays=-1, seconds=74054, microseconds=999994), "it''s")~it''s',
    'info|2024,7,4,1,30,0,0,0,tz:-12345000006:it''s|2024-07-04T01:30:00' +
    '-03:25:45.000006~datetime.datetime(2024, 7, 4, 1, 30, tzinfo=datet' +
    'ime.timezone(datetime.timedelta(days=-1, seconds=74054, microsecon' +
    'ds=999994), "it''s"))~-1,74054,999994~None~it''s~01 -032545.000006' +
    ' -03:25:45.000006 it''s %Z 000000',
    'info|2024,11,3,1,30,5,6,1,tz:-12345000006:it''s|2024-11-03T01:30:0' +
    '5.000006-03:25:45.000006~datetime.datetime(2024, 11, 3, 1, 30, 5, ' +
    '6, fold=1, tzinfo=datetime.timezone(datetime.timedelta(days=-1, se' +
    'conds=74054, microseconds=999994), "it''s"))~-1,74054,999994~None~' +
    'it''s~01 -032545.000006 -03:25:45.000006 it''s %Z 000006',
    'tinfo|1,2,0,0,0,tz:-12345000006:it''s|01:02:00-03:25:45.000006~dat' +
    'etime.time(1, 2, tzinfo=datetime.timezone(datetime.timedelta(days=' +
    '-1, seconds=74054, microseconds=999994), "it''s"))~-1,74054,999994' +
    '~None~it''s~01 -032545.000006 -03:25:45.000006 it''s %Z 000000',
    'names|tz:-86399999999|datetime.timezone(datetime.timedelta(days=-1' +
    ', microseconds=1))~UTC-23:59:59.999999',
    'info|2024,7,4,1,30,0,0,0,tz:-86399999999|2024-07-04T01:30:00-23:59' +
    ':59.999999~datetime.datetime(2024, 7, 4, 1, 30, tzinfo=datetime.ti' +
    'mezone(datetime.timedelta(days=-1, microseconds=1)))~-1,0,1~None~U' +
    'TC-23:59:59.999999~01 -235959.999999 -23:59:59.999999 UTC-23:59:59' +
    '.999999 %Z 000000',
    'info|2024,11,3,1,30,5,6,1,tz:-86399999999|2024-11-03T01:30:05.0000' +
    '06-23:59:59.999999~datetime.datetime(2024, 11, 3, 1, 30, 5, 6, fol' +
    'd=1, tzinfo=datetime.timezone(datetime.timedelta(days=-1, microsec' +
    'onds=1)))~-1,0,1~None~UTC-23:59:59.999999~01 -235959.999999 -23:59' +
    ':59.999999 UTC-23:59:59.999999 %Z 000006',
    'tinfo|1,2,0,0,0,tz:-86399999999|01:02:00-23:59:59.999999~datetime.' +
    'time(1, 2, tzinfo=datetime.timezone(datetime.timedelta(days=-1, mi' +
    'croseconds=1)))~-1,0,1~None~UTC-23:59:59.999999~01 -235959.999999 ' +
    '-23:59:59.999999 UTC-23:59:59.999999 %Z 000000',
    'names|tz:86399999999|datetime.timezone(datetime.timedelta(seconds=' +
    '86399, microseconds=999999))~UTC+23:59:59.999999',
    'info|2024,7,4,1,30,0,0,0,tz:86399999999|2024-07-04T01:30:00+23:59:' +
    '59.999999~datetime.datetime(2024, 7, 4, 1, 30, tzinfo=datetime.tim' +
    'ezone(datetime.timedelta(seconds=86399, microseconds=999999)))~0,8' +
    '6399,999999~None~UTC+23:59:59.999999~01 +235959.999999 +23:59:59.9' +
    '99999 UTC+23:59:59.999999 %Z 000000',
    'info|2024,11,3,1,30,5,6,1,tz:86399999999|2024-11-03T01:30:05.00000' +
    '6+23:59:59.999999~datetime.datetime(2024, 11, 3, 1, 30, 5, 6, fold' +
    '=1, tzinfo=datetime.timezone(datetime.timedelta(seconds=86399, mic' +
    'roseconds=999999)))~0,86399,999999~None~UTC+23:59:59.999999~01 +23' +
    '5959.999999 +23:59:59.999999 UTC+23:59:59.999999 %Z 000006',
    'tinfo|1,2,0,0,0,tz:86399999999|01:02:00+23:59:59.999999~datetime.t' +
    'ime(1, 2, tzinfo=datetime.timezone(datetime.timedelta(seconds=8639' +
    '9, microseconds=999999)))~0,86399,999999~None~UTC+23:59:59.999999~' +
    '01 +235959.999999 +23:59:59.999999 UTC+23:59:59.999999 %Z 000000',
    'names|tz:0:|datetime.timezone(datetime.timedelta(0), '''')~',
    'info|2024,7,4,1,30,0,0,0,tz:0:|2024-07-04T01:30:00+00:00~datetime.' +
    'datetime(2024, 7, 4, 1, 30, tzinfo=datetime.timezone(datetime.time' +
    'delta(0), ''''))~0,0,0~None~~01 +0000 +00:00  %Z 000000',
    'info|2024,11,3,1,30,5,6,1,tz:0:|2024-11-03T01:30:05.000006+00:00~d' +
    'atetime.datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzinfo=datetime' +
    '.timezone(datetime.timedelta(0), ''''))~0,0,0~None~~01 +0000 +00:0' +
    '0  %Z 000006',
    'tinfo|1,2,0,0,0,tz:0:|01:02:00+00:00~datetime.time(1, 2, tzinfo=da' +
    'tetime.timezone(datetime.timedelta(0), ''''))~0,0,0~None~~01 +0000' +
    ' +00:00  %Z 000000',
    'names|tz:20700000000|datetime.timezone(datetime.timedelta(seconds=' +
    '20700))~UTC+05:45',
    'info|2024,7,4,1,30,0,0,0,tz:20700000000|2024-07-04T01:30:00+05:45~' +
    'datetime.datetime(2024, 7, 4, 1, 30, tzinfo=datetime.timezone(date' +
    'time.timedelta(seconds=20700)))~0,20700,0~None~UTC+05:45~01 +0545 ' +
    '+05:45 UTC+05:45 %Z 000000',
    'info|2024,11,3,1,30,5,6,1,tz:20700000000|2024-11-03T01:30:05.00000' +
    '6+05:45~datetime.datetime(2024, 11, 3, 1, 30, 5, 6, fold=1, tzinfo' +
    '=datetime.timezone(datetime.timedelta(seconds=20700)))~0,20700,0~N' +
    'one~UTC+05:45~01 +0545 +05:45 UTC+05:45 %Z 000006',
    'tinfo|1,2,0,0,0,tz:20700000000|01:02:00+05:45~datetime.time(1, 2, ' +
    'tzinfo=datetime.timezone(datetime.timedelta(seconds=20700)))~0,207' +
    '00,0~None~UTC+05:45~01 +0545 +05:45 UTC+05:45 %Z 000000',
    'names|-|None~None',
    'info|2024,7,4,1,30,0,0,0,-|2024-07-04T01:30:00~datetime.datetime(2' +
    '024, 7, 4, 1, 30)~None~None~None~01    %Z 000000',
    'info|2024,11,3,1,30,5,6,1,-|2024-11-03T01:30:05.000006~datetime.da' +
    'tetime(2024, 11, 3, 1, 30, 5, 6, fold=1)~None~None~None~01    %Z 0' +
    '00006',
    'tinfo|1,2,0,0,0,-|01:02:00~datetime.time(1, 2)~None~None~None~01  ' +
    '  %Z 000000',
    'names|tz:86400000000|!offset must be a timedelta strictly between ' +
    '-timedelta(hours=24) and timedelta(hours=24), not datetime.timedel' +
    'ta(days=1).',
    'names|tz:-86400000000|!offset must be a timedelta strictly between' +
    ' -timedelta(hours=24) and timedelta(hours=24), not datetime.timede' +
    'lta(days=-1).',
    'names|tz:86400000000000:x|!offset must be a timedelta strictly bet' +
    'ween -timedelta(hours=24) and timedelta(hours=24), not datetime.ti' +
    'medelta(days=1000).',
    'same|utc|utc|True',
    'same|utc|tz:0:Z|True',
    'same|utc|tz:3600000000:CET|False',
    'same|utc|plus|False',
    'same|tz:0|utc|True',
    'same|tz:0|tz:0:Z|True',
    'same|tz:0|tz:3600000000:CET|False',
    'same|tz:0|plus|False',
    'same|tz:0:Z|utc|True',
    'same|tz:0:Z|tz:0:Z|True',
    'same|tz:0:Z|tz:3600000000:CET|False',
    'same|tz:0:Z|plus|False',
    'same|tz:3600000000|utc|False',
    'same|tz:3600000000|tz:0:Z|False',
    'same|tz:3600000000|tz:3600000000:CET|True',
    'same|tz:3600000000|plus|False',
    'same|plus|utc|False',
    'same|plus|tz:0:Z|False',
    'same|plus|tz:3600000000:CET|False',
    'same|plus|plus|True',
    'same|none|utc|False',
    'same|none|tz:0:Z|False',
    'same|none|tz:3600000000:CET|False',
    'same|none|plus|False',
    'info|2024,2,29,23,30,5,0,1,tz:0:|2024-02-29T23:30:05+00:00~datetim' +
    'e.datetime(2024, 2, 29, 23, 30, 5, fold=1, tzinfo=datetime.timezon' +
    'e(datetime.timedelta(0), ''''))~0,0,0~None~~23 +0000 +00:00  %Z 00' +
    '0000',
    'info|2024,4,7,2,30,0,0,0,Pacific|2024-04-07T02:30:00-07:00~datetim' +
    'e.datetime(2024, 4, 7, 2, 30, tzinfo=<P>)~-1,61200,0~0,3600,0~PD~0' +
    '2 -0700 -07:00 PD %Z 000000',
    'info|2024,3,31,23,0,5,0,1,Pacific|2024-03-31T23:00:05-07:00~dateti' +
    'me.datetime(2024, 3, 31, 23, 0, 5, fold=1, tzinfo=<P>)~-1,61200,0~' +
    '0,3600,0~PD~23 -0700 -07:00 PD %Z 000000',
    'info|2024,3,10,1,30,5,0,1,later|2024-03-10T01:30:05+01:00~datetime' +
    '.datetime(2024, 3, 10, 1, 30, 5, fold=1, tzinfo=<later>)~0,3600,0~' +
    '0,3600,0~later~01 +0100 +01:00 later %Z 000000',
    'info|2024,3,31,3,59,5,0,0,day|!offset must be a timedelta strictly' +
    ' between -timedelta(hours=24) and timedelta(hours=24).~datetime.da' +
    'tetime(2024, 3, 31, 3, 59, 5, tzinfo=<day>)~!offset must be a time' +
    'delta strictly between -timedelta(hours=24) and timedelta(hours=24' +
    ').~0,0,0~day~!offset must be a timedelta strictly between -timedel' +
    'ta(hours=24) and timedelta(hours=24).',
    'info|2024,10,6,7,30,0,0,0,Lord|2024-10-06T07:30:00+11:00~datetime.' +
    'datetime(2024, 10, 6, 7, 30, tzinfo=zoneinfo.ZoneInfo(key=''Lord''' +
    '))~0,39600,0~0,1800,0~+11~07 +1100 +11:00 +11 %Z 000000',
    'info|2024,3,10,3,59,0,7000,0,plus|2024-03-10T03:59:00.007000+01:30' +
    '~datetime.datetime(2024, 3, 10, 3, 59, 0, 7000, tzinfo=<plus>)~0,5' +
    '400,0~0,0,0~plus~03 +0130 +01:30 plus %Z 007000',
    'info|2024,3,31,1,0,0,0,0,badst|2024-03-31T01:00:00+01:00~datetime.' +
    'datetime(2024, 3, 31, 1, 0, tzinfo=<badst>)~0,3600,0~!offset must ' +
    'be a timedelta strictly between -timedelta(hours=24) and timedelta' +
    '(hours=24).~badst~!offset must be a timedelta strictly between -ti' +
    'medelta(hours=24) and timedelta(hours=24).',
    'info|2024,7,4,1,59,0,0,1,minus|!offset must be a timedelta strictl' +
    'y between -timedelta(hours=24) and timedelta(hours=24).~datetime.d' +
    'atetime(2024, 7, 4, 1, 59, fold=1, tzinfo=<minus>)~!offset must be' +
    ' a timedelta strictly between -timedelta(hours=24) and timedelta(h' +
    'ours=24).~0,0,0~minus~!offset must be a timedelta strictly between' +
    ' -timedelta(hours=24) and timedelta(hours=24).',
    'info|2024,3,31,3,30,5,0,1,tz:0:Z|2024-03-31T03:30:05+00:00~datetim' +
    'e.datetime(2024, 3, 31, 3, 30, 5, fold=1, tzinfo=datetime.timezone' +
    '(datetime.timedelta(0), ''Z''))~0,0,0~None~Z~03 +0000 +00:00 Z %Z ' +
    '000000',
    'info|2024,4,7,12,0,0,7000,0,plus|2024-04-07T12:00:00.007000+01:30~' +
    'datetime.datetime(2024, 4, 7, 12, 0, 0, 7000, tzinfo=<plus>)~0,540' +
    '0,0~0,0,0~plus~12 +0130 +01:30 plus %Z 007000',
    'info|2024,3,31,2,0,0,123456,1,tz:-12345000006:it''s|2024-03-31T02:' +
    '00:00.123456-03:25:45.000006~datetime.datetime(2024, 3, 31, 2, 0, ' +
    '0, 123456, fold=1, tzinfo=datetime.timezone(datetime.timedelta(day' +
    's=-1, seconds=74054, microseconds=999994), "it''s"))~-1,74054,9999' +
    '94~None~it''s~02 -032545.000006 -03:25:45.000006 it''s %Z 123456',
    'info|2024,3,10,6,59,0,0,0,tz:20700000000|2024-03-10T06:59:00+05:45' +
    '~datetime.datetime(2024, 3, 10, 6, 59, tzinfo=datetime.timezone(da' +
    'tetime.timedelta(seconds=20700)))~0,20700,0~None~UTC+05:45~06 +054' +
    '5 +05:45 UTC+05:45 %Z 000000',
    'info|2024,2,29,0,59,0,7000,0,Pacific|2024-02-29T00:59:00.007000-08' +
    ':00~datetime.datetime(2024, 2, 29, 0, 59, 0, 7000, tzinfo=<P>)~-1,' +
    '57600,0~0,0,0~PS~00 -0800 -08:00 PS %Z 007000',
    'info|2024,10,6,3,59,0,0,0,tz:3600000000|2024-10-06T03:59:00+01:00~' +
    'datetime.datetime(2024, 10, 6, 3, 59, tzinfo=datetime.timezone(dat' +
    'etime.timedelta(seconds=3600)))~0,3600,0~None~UTC+01:00~03 +0100 +' +
    '01:00 UTC+01:00 %Z 000000',
    'info|2024,3,31,7,0,0,7000,0,later|2024-03-31T07:00:00.007000+01:00' +
    '~datetime.datetime(2024, 3, 31, 7, 0, 0, 7000, tzinfo=<later>)~0,3' +
    '600,0~0,3600,0~later~07 +0100 +01:00 later %Z 007000',
    'info|2024,10,6,1,59,5,0,1,tz:20700000000|2024-10-06T01:59:05+05:45' +
    '~datetime.datetime(2024, 10, 6, 1, 59, 5, fold=1, tzinfo=datetime.' +
    'timezone(datetime.timedelta(seconds=20700)))~0,20700,0~None~UTC+05' +
    ':45~01 +0545 +05:45 UTC+05:45 %Z 000000',
    'info|2024,10,27,12,59,5,7000,0,NewYork|2024-10-27T12:59:05.007000-' +
    '04:00~datetime.datetime(2024, 10, 27, 12, 59, 5, 7000, tzinfo=zone' +
    'info.ZoneInfo(key=''NewYork''))~-1,72000,0~0,3600,0~EDT~12 -0400 -' +
    '04:00 EDT %Z 007000',
    'info|2024,11,3,23,30,0,0,1,utc|2024-11-03T23:30:00+00:00~datetime.' +
    'datetime(2024, 11, 3, 23, 30, fold=1, tzinfo=datetime.timezone.utc' +
    ')~0,0,0~None~UTC~23 +0000 +00:00 UTC %Z 000000',
    'info|2024,2,29,6,59,0,0,0,tz:0:|2024-02-29T06:59:00+00:00~datetime' +
    '.datetime(2024, 2, 29, 6, 59, tzinfo=datetime.timezone(datetime.ti' +
    'medelta(0), ''''))~0,0,0~None~~06 +0000 +00:00  %Z 000000',
    'info|2024,3,31,3,0,0,0,1,badst|2024-03-31T03:00:00+01:00~datetime.' +
    'datetime(2024, 3, 31, 3, 0, fold=1, tzinfo=<badst>)~0,3600,0~!offs' +
    'et must be a timedelta strictly between -timedelta(hours=24) and t' +
    'imedelta(hours=24).~badst~!offset must be a timedelta strictly bet' +
    'ween -timedelta(hours=24) and timedelta(hours=24).',
    'info|2024,7,4,1,0,0,0,1,tz:0:Z|2024-07-04T01:00:00+00:00~datetime.' +
    'datetime(2024, 7, 4, 1, 0, fold=1, tzinfo=datetime.timezone(dateti' +
    'me.timedelta(0), ''Z''))~0,0,0~None~Z~01 +0000 +00:00 Z %Z 000000',
    'info|2024,10,6,2,0,0,0,1,Rule|2024-10-06T02:00:00-04:00~datetime.d' +
    'atetime(2024, 10, 6, 2, 0, fold=1, tzinfo=<R>)~-1,72000,0~0,3600,0' +
    '~RD~02 -0400 -04:00 RD %Z 000000',
    'info|2024,4,7,7,30,0,7000,0,plus|2024-04-07T07:30:00.007000+01:30~' +
    'datetime.datetime(2024, 4, 7, 7, 30, 0, 7000, tzinfo=<plus>)~0,540' +
    '0,0~0,0,0~plus~07 +0130 +01:30 plus %Z 007000',
    'info|2024,3,31,3,59,5,123456,0,London|2024-03-31T03:59:05.123456+0' +
    '1:00~datetime.datetime(2024, 3, 31, 3, 59, 5, 123456, tzinfo=zonei' +
    'nfo.ZoneInfo(key=''London''))~0,3600,0~0,3600,0~BST~03 +0100 +01:0' +
    '0 BST %Z 123456',
    'info|2024,7,4,2,59,0,0,0,tz:3600000000|2024-07-04T02:59:00+01:00~d' +
    'atetime.datetime(2024, 7, 4, 2, 59, tzinfo=datetime.timezone(datet' +
    'ime.timedelta(seconds=3600)))~0,3600,0~None~UTC+01:00~02 +0100 +01' +
    ':00 UTC+01:00 %Z 000000',
    'info|2024,3,10,3,30,5,0,1,later|2024-03-10T03:30:05+01:00~datetime' +
    '.datetime(2024, 3, 10, 3, 30, 5, fold=1, tzinfo=<later>)~0,3600,0~' +
    '0,3600,0~later~03 +0100 +01:00 later %Z 000000',
    'info|2024,11,3,1,0,0,0,1,London|2024-11-03T01:00:00+00:00~datetime' +
    '.datetime(2024, 11, 3, 1, 0, fold=1, tzinfo=zoneinfo.ZoneInfo(key=' +
    '''London''))~0,0,0~0,0,0~GMT~01 +0000 +00:00 GMT %Z 000000',
    'info|2024,4,7,12,30,0,0,0,day|!offset must be a timedelta strictly' +
    ' between -timedelta(hours=24) and timedelta(hours=24).~datetime.da' +
    'tetime(2024, 4, 7, 12, 30, tzinfo=<day>)~!offset must be a timedel' +
    'ta strictly between -timedelta(hours=24) and timedelta(hours=24).~' +
    '0,0,0~day~!offset must be a timedelta strictly between -timedelta(' +
    'hours=24) and timedelta(hours=24).',
    'info|2024,10,27,6,59,0,123456,0,summer|2024-10-27T06:59:00.123456+' +
    '02:00~datetime.datetime(2024, 10, 27, 6, 59, 0, 123456, tzinfo=<10' +
    '0%z>)~0,7200,0~0,3600,0~100%z~06 +0200 +02:00 100%z %Z 123456',
    'info|2024,3,31,1,30,0,123456,0,other|2024-03-31T01:30:00.123456-05' +
    ':00~datetime.datetime(2024, 3, 31, 1, 30, 0, 123456, tzinfo=<E'#195 +
    #169'>)~-1,68400,0~0,0,0~E'#195#169'~01 -0500 -05:00 E'#195#169' %Z' +
    ' 123456',
    'info|2024,2,29,12,0,0,0,0,tz:86399999999|2024-02-29T12:00:00+23:59' +
    ':59.999999~datetime.datetime(2024, 2, 29, 12, 0, tzinfo=datetime.t' +
    'imezone(datetime.timedelta(seconds=86399, microseconds=999999)))~0' +
    ',86399,999999~None~UTC+23:59:59.999999~12 +235959.999999 +23:59:59' +
    '.999999 UTC+23:59:59.999999 %Z 000000',
    'info|2025,1,1,6,59,0,7000,1,day|!offset must be a timedelta strict' +
    'ly between -timedelta(hours=24) and timedelta(hours=24).~datetime.' +
    'datetime(2025, 1, 1, 6, 59, 0, 7000, fold=1, tzinfo=<day>)~!offset' +
    ' must be a timedelta strictly between -timedelta(hours=24) and tim' +
    'edelta(hours=24).~0,0,0~day~!offset must be a timedelta strictly b' +
    'etween -timedelta(hours=24) and timedelta(hours=24).',
    'info|2024,7,4,23,30,0,0,1,Same|2024-07-04T23:30:00+08:00~datetime.' +
    'datetime(2024, 7, 4, 23, 30, fold=1, tzinfo=zoneinfo.ZoneInfo(key=' +
    '''Same''))~0,28800,0~0,0,0~SGT~23 +0800 +08:00 SGT %Z 000000',
    'info|2024,7,4,3,0,0,123456,0,Lord|2024-07-04T03:00:00.123456+10:30' +
    '~datetime.datetime(2024, 7, 4, 3, 0, 0, 123456, tzinfo=zoneinfo.Zo' +
    'neInfo(key=''Lord''))~0,37800,0~0,0,0~+1030~03 +1030 +10:30 +1030 ' +
    '%Z 123456',
    'info|2024,2,29,3,30,0,0,0,dstnone|2024-02-29T03:30:00+01:00~dateti' +
    'me.datetime(2024, 2, 29, 3, 30, tzinfo=<dstnone>)~0,3600,0~None~ds' +
    'tnone~03 +0100 +01:00 dstnone %Z 000000',
    'info|2024,10,27,1,30,0,0,0,-|2024-10-27T01:30:00~datetime.datetime' +
    '(2024, 10, 27, 1, 30)~None~None~None~01    %Z 000000',
    'info|2024,11,3,6,30,0,123456,1,other|2024-11-03T06:30:00.123456-05' +
    ':00~datetime.datetime(2024, 11, 3, 6, 30, 0, 123456, fold=1, tzinf' +
    'o=<E'#195#169'>)~-1,68400,0~0,0,0~E'#195#169'~06 -0500 -05:00 E'#195 +
    #169' %Z 123456',
    'info|2024,11,3,1,0,0,123456,0,tz:86399999999|2024-11-03T01:00:00.1' +
    '23456+23:59:59.999999~datetime.datetime(2024, 11, 3, 1, 0, 0, 1234' +
    '56, tzinfo=datetime.timezone(datetime.timedelta(seconds=86399, mic' +
    'roseconds=999999)))~0,86399,999999~None~UTC+23:59:59.999999~01 +23' +
    '5959.999999 +23:59:59.999999 UTC+23:59:59.999999 %Z 123456',
    'info|2024,10,6,1,0,0,123456,0,Same|2024-10-06T01:00:00.123456+08:0' +
    '0~datetime.datetime(2024, 10, 6, 1, 0, 0, 123456, tzinfo=zoneinfo.' +
    'ZoneInfo(key=''Same''))~0,28800,0~0,0,0~SGT~01 +0800 +08:00 SGT %Z' +
    ' 123456',
    'info|2024,10,27,23,30,0,123456,0,Lord|2024-10-27T23:30:00.123456+1' +
    '1:00~datetime.datetime(2024, 10, 27, 23, 30, 0, 123456, tzinfo=zon' +
    'einfo.ZoneInfo(key=''Lord''))~0,39600,0~0,1800,0~+11~23 +1100 +11:' +
    '00 +11 %Z 123456',
    'info|2024,4,7,6,30,5,0,0,tz:0|2024-04-07T06:30:05+00:00~datetime.d' +
    'atetime(2024, 4, 7, 6, 30, 5, tzinfo=datetime.timezone.utc)~0,0,0~' +
    'None~UTC~06 +0000 +00:00 UTC %Z 000000',
    'info|2024,10,27,1,30,0,0,0,later|2024-10-27T01:30:00+01:00~datetim' +
    'e.datetime(2024, 10, 27, 1, 30, tzinfo=<later>)~0,3600,0~0,3600,0~' +
    'later~01 +0100 +01:00 later %Z 000000',
    'info|2024,4,7,1,30,5,123456,0,utc|2024-04-07T01:30:05.123456+00:00' +
    '~datetime.datetime(2024, 4, 7, 1, 30, 5, 123456, tzinfo=datetime.t' +
    'imezone.utc)~0,0,0~None~UTC~01 +0000 +00:00 UTC %Z 123456',
    'info|2024,2,29,23,0,0,7000,0,plus|2024-02-29T23:00:00.007000+01:30' +
    '~datetime.datetime(2024, 2, 29, 23, 0, 0, 7000, tzinfo=<plus>)~0,5' +
    '400,0~0,0,0~plus~23 +0130 +01:30 plus %Z 007000',
    'info|2024,3,31,1,0,0,123456,0,Pacific|2024-03-31T01:00:00.123456-0' +
    '7:00~datetime.datetime(2024, 3, 31, 1, 0, 0, 123456, tzinfo=<P>)~-' +
    '1,61200,0~0,3600,0~PD~01 -0700 -07:00 PD %Z 123456',
    'info|2024,10,27,7,30,0,0,1,tz:20700000000|2024-10-27T07:30:00+05:4' +
    '5~datetime.datetime(2024, 10, 27, 7, 30, fold=1, tzinfo=datetime.t' +
    'imezone(datetime.timedelta(seconds=20700)))~0,20700,0~None~UTC+05:' +
    '45~07 +0545 +05:45 UTC+05:45 %Z 000000',
    'info|2024,3,10,12,30,0,123456,0,Pacific|2024-03-10T12:30:00.123456' +
    '-07:00~datetime.datetime(2024, 3, 10, 12, 30, 0, 123456, tzinfo=<P' +
    '>)~-1,61200,0~0,3600,0~PD~12 -0700 -07:00 PD %Z 123456',
    'info|2024,3,31,0,30,0,0,1,summer|2024-03-31T00:30:00+02:00~datetim' +
    'e.datetime(2024, 3, 31, 0, 30, fold=1, tzinfo=<100%z>)~0,7200,0~0,' +
    '3600,0~100%z~00 +0200 +02:00 100%z %Z 000000',
    'info|2024,4,7,3,59,0,0,0,summer|2024-04-07T03:59:00+02:00~datetime' +
    '.datetime(2024, 4, 7, 3, 59, tzinfo=<100%z>)~0,7200,0~0,3600,0~100' +
    '%z~03 +0200 +02:00 100%z %Z 000000',
    'info|2025,1,1,1,59,0,0,0,none|2025-01-01T01:59:00~datetime.datetim' +
    'e(2025, 1, 1, 1, 59, tzinfo=<none>)~None~None~None~01    %Z 000000',
    'info|2024,3,31,23,30,0,0,1,tz:3600000000|2024-03-31T23:30:00+01:00' +
    '~datetime.datetime(2024, 3, 31, 23, 30, fold=1, tzinfo=datetime.ti' +
    'mezone(datetime.timedelta(seconds=3600)))~0,3600,0~None~UTC+01:00~' +
    '23 +0100 +01:00 UTC+01:00 %Z 000000',
    'info|2024,3,31,1,0,5,0,1,London|2024-03-31T01:00:05+01:00~datetime' +
    '.datetime(2024, 3, 31, 1, 0, 5, fold=1, tzinfo=zoneinfo.ZoneInfo(k' +
    'ey=''London''))~0,3600,0~0,3600,0~BST~01 +0100 +01:00 BST %Z 00000' +
    '0',
    'info|2024,10,27,23,59,5,7000,1,summer|2024-10-27T23:59:05.007000+0' +
    '2:00~datetime.datetime(2024, 10, 27, 23, 59, 5, 7000, fold=1, tzin' +
    'fo=<100%z>)~0,7200,0~0,3600,0~100%z~23 +0200 +02:00 100%z %Z 00700' +
    '0',
    'info|2024,4,7,7,0,0,123456,0,tz:86399999999|2024-04-07T07:00:00.12' +
    '3456+23:59:59.999999~datetime.datetime(2024, 4, 7, 7, 0, 0, 123456' +
    ', tzinfo=datetime.timezone(datetime.timedelta(seconds=86399, micro' +
    'seconds=999999)))~0,86399,999999~None~UTC+23:59:59.999999~07 +2359' +
    '59.999999 +23:59:59.999999 UTC+23:59:59.999999 %Z 123456',
    'info|2024,2,29,0,30,5,0,0,London|2024-02-29T00:30:05+00:00~datetim' +
    'e.datetime(2024, 2, 29, 0, 30, 5, tzinfo=zoneinfo.ZoneInfo(key=''L' +
    'ondon''))~0,0,0~0,0,0~GMT~00 +0000 +00:00 GMT %Z 000000',
    'info|2024,2,29,23,0,0,7000,0,other|2024-02-29T23:00:00.007000-05:0' +
    '0~datetime.datetime(2024, 2, 29, 23, 0, 0, 7000, tzinfo=<E'#195#169 +
    '>)~-1,68400,0~0,0,0~E'#195#169'~23 -0500 -05:00 E'#195#169' %Z 007' +
    '000',
    'info|2024,10,6,2,59,0,0,0,minus|!offset must be a timedelta strict' +
    'ly between -timedelta(hours=24) and timedelta(hours=24).~datetime.' +
    'datetime(2024, 10, 6, 2, 59, tzinfo=<minus>)~!offset must be a tim' +
    'edelta strictly between -timedelta(hours=24) and timedelta(hours=2' +
    '4).~0,0,0~minus~!offset must be a timedelta strictly between -time' +
    'delta(hours=24) and timedelta(hours=24).',
    'info|2024,7,4,7,0,0,0,1,tz:-12345000006:it''s|2024-07-04T07:00:00-' +
    '03:25:45.000006~datetime.datetime(2024, 7, 4, 7, 0, fold=1, tzinfo' +
    '=datetime.timezone(datetime.timedelta(days=-1, seconds=74054, micr' +
    'oseconds=999994), "it''s"))~-1,74054,999994~None~it''s~07 -032545.' +
    '000006 -03:25:45.000006 it''s %Z 000000',
    'info|2024,3,31,12,30,0,7000,0,tz:-86399999999|2024-03-31T12:30:00.' +
    '007000-23:59:59.999999~datetime.datetime(2024, 3, 31, 12, 30, 0, 7' +
    '000, tzinfo=datetime.timezone(datetime.timedelta(days=-1, microsec' +
    'onds=1)))~-1,0,1~None~UTC-23:59:59.999999~12 -235959.999999 -23:59' +
    ':59.999999 UTC-23:59:59.999999 %Z 007000',
    'iso|2024,11,3,0,0,0,0,1,Same|T|auto|2024-11-03T00:00:00+08:00',
    'fmt|2024,11,3,0,0,0,0,1,Same|%Y-%m-%d %H:%M:%S.%f %Z%z|2024-11-03 ' +
    '00:00:00.000000 SGT+0800',
    'str|2024,11,3,0,0,0,0,1,Same|2024-11-03 00:00:00+08:00',
    'tuple|2024,11,3,0,0,0,0,1,Same|2024,11,3,0,0,0,6,308,0',
    'utctuple|2024,11,3,0,0,0,0,1,Same|2024,11,2,16,0,0,5,307,0',
    'ts|2024,11,3,0,0,0,0,1,Same|1730563200.0',
    'iso|2024,3,31,7,59,5,7000,1,plus| |seconds|2024-03-31 07:59:05+01:' +
    '30',
    'fmt|2024,3,31,7,59,5,7000,1,plus|%a %-d %b %Z|Sun 31 Mar plus',
    'str|2024,3,31,7,59,5,7000,1,plus|2024-03-31 07:59:05.007000+01:30',
    'tuple|2024,3,31,7,59,5,7000,1,plus|2024,3,31,7,59,5,6,91,0',
    'utctuple|2024,3,31,7,59,5,7000,1,plus|2024,3,31,6,29,5,6,91,0',
    'ts|2024,3,31,7,59,5,7000,1,plus|1711866545.007',
    'iso|2024,2,29,0,59,0,0,0,East| |seconds|2024-02-29 00:59:00-05:00',
    'fmt|2024,2,29,0,59,0,0,0,East|%:x %Z|%:x ES',
    'str|2024,2,29,0,59,0,0,0,East|2024-02-29 00:59:00-05:00',
    'tuple|2024,2,29,0,59,0,0,0,East|2024,2,29,0,59,0,3,60,0',
    'utctuple|2024,2,29,0,59,0,0,0,East|2024,2,29,5,59,0,3,60,0',
    'ts|2024,2,29,0,59,0,0,0,East|1709186340.0',
    'iso|2024,3,10,12,59,5,0,0,Rule| |auto|2024-03-10 12:59:05-04:00',
    'fmt|2024,3,10,12,59,5,0,0,Rule|%a %-d %b %Z|Sun 10 Mar RD',
    'str|2024,3,10,12,59,5,0,0,Rule|2024-03-10 12:59:05-04:00',
    'tuple|2024,3,10,12,59,5,0,0,Rule|2024,3,10,12,59,5,6,70,1',
    'utctuple|2024,3,10,12,59,5,0,0,Rule|2024,3,10,16,59,5,6,70,0',
    'ts|2024,3,10,12,59,5,0,0,Rule|1710089945.0',
    'iso|2025,1,1,6,0,0,0,1,-|T|minutes|2025-01-01T06:00',
    'fmt|2025,1,1,6,0,0,0,1,-|%a %-d %b %Z|Wed 1 Jan ',
    'str|2025,1,1,6,0,0,0,1,-|2025-01-01 06:00:00',
    'tuple|2025,1,1,6,0,0,0,1,-|2025,1,1,6,0,0,2,1,-1',
    'utctuple|2025,1,1,6,0,0,0,1,-|2025,1,1,6,0,0,2,1,0',
    'iso|2024,10,27,2,0,0,7000,1,-|'#226#130#172'|seconds|2024-10-27'#226 +
    #130#172'02:00:00',
    'fmt|2024,10,27,2,0,0,7000,1,-|%:|%:',
    'str|2024,10,27,2,0,0,7000,1,-|2024-10-27 02:00:00.007000',
    'tuple|2024,10,27,2,0,0,7000,1,-|2024,10,27,2,0,0,6,301,-1',
    'utctuple|2024,10,27,2,0,0,7000,1,-|2024,10,27,2,0,0,6,301,0',
    'iso|2024,3,31,1,0,0,7000,0,Lord|T|hours|2024-03-31T01+11:00',
    'fmt|2024,3,31,1,0,0,7000,0,Lord|%a %-d %b %Z|Sun 31 Mar +11',
    'str|2024,3,31,1,0,0,7000,0,Lord|2024-03-31 01:00:00.007000+11:00',
    'tuple|2024,3,31,1,0,0,7000,0,Lord|2024,3,31,1,0,0,6,91,1',
    'utctuple|2024,3,31,1,0,0,7000,0,Lord|2024,3,30,14,0,0,5,90,0',
    'ts|2024,3,31,1,0,0,7000,0,Lord|1711807200.007',
    'iso|2024,10,27,2,59,0,7000,1,utc| |minutes|2024-10-27 02:59+00:00',
    'fmt|2024,10,27,2,59,0,7000,1,utc|%Y-%m-%d %H:%M:%S.%f %Z%z|2024-10' +
    '-27 02:59:00.007000 UTC+0000',
    'str|2024,10,27,2,59,0,7000,1,utc|2024-10-27 02:59:00.007000+00:00',
    'tuple|2024,10,27,2,59,0,7000,1,utc|2024,10,27,2,59,0,6,301,-1',
    'utctuple|2024,10,27,2,59,0,7000,1,utc|2024,10,27,2,59,0,6,301,0',
    'ts|2024,10,27,2,59,0,7000,1,utc|1729997940.007',
    'iso|2024,2,29,2,30,0,123456,1,NewYork|T|microseconds|2024-02-29T02' +
    ':30:00.123456-05:00',
    'fmt|2024,2,29,2,30,0,123456,1,NewYork|%a %-d %b %Z|Thu 29 Feb EST',
    'str|2024,2,29,2,30,0,123456,1,NewYork|2024-02-29 02:30:00.123456-0' +
    '5:00',
    'tuple|2024,2,29,2,30,0,123456,1,NewYork|2024,2,29,2,30,0,3,60,0',
    'utctuple|2024,2,29,2,30,0,123456,1,NewYork|2024,2,29,7,30,0,3,60,0',
    'ts|2024,2,29,2,30,0,123456,1,NewYork|1709191800.123456',
    'iso|2024,10,27,2,0,0,0,1,Rule|T|hours|2024-10-27T02-04:00',
    'fmt|2024,10,27,2,0,0,0,1,Rule|'#226#130#172'%Z%%|'#226#130#172'RD%',
    'str|2024,10,27,2,0,0,0,1,Rule|2024-10-27 02:00:00-04:00',
    'tuple|2024,10,27,2,0,0,0,1,Rule|2024,10,27,2,0,0,6,301,1',
    'utctuple|2024,10,27,2,0,0,0,1,Rule|2024,10,27,6,0,0,6,301,0',
    'ts|2024,10,27,2,0,0,0,1,Rule|1730008800.0',
    'iso|2024,3,31,0,59,5,123456,0,tz:-12345000006:it''s|'#226#130#172'|' +
    'auto|2024-03-31'#226#130#172'00:59:05.123456-03:25:45.000006',
    'fmt|2024,3,31,0,59,5,123456,0,tz:-12345000006:it''s|%%z %:z %|%z -' +
    '03:25:45.000006 %',
    'str|2024,3,31,0,59,5,123456,0,tz:-12345000006:it''s|2024-03-31 00:' +
    '59:05.123456-03:25:45.000006',
    'tuple|2024,3,31,0,59,5,123456,0,tz:-12345000006:it''s|2024,3,31,0,' +
    '59,5,6,91,-1',
    'utctuple|2024,3,31,0,59,5,123456,0,tz:-12345000006:it''s|2024,3,31' +
    ',4,24,50,6,91,0',
    'ts|2024,3,31,0,59,5,123456,0,tz:-12345000006:it''s|1711859090.1234' +
    '62',
    'iso|2024,2,29,23,59,0,0,1,Pacific|T|minutes|2024-02-29T23:59-08:00',
    'fmt|2024,2,29,23,59,0,0,1,Pacific|%a %-d %b %Z|Thu 29 Feb PS',
    'str|2024,2,29,23,59,0,0,1,Pacific|2024-02-29 23:59:00-08:00',
    'tuple|2024,2,29,23,59,0,0,1,Pacific|2024,2,29,23,59,0,3,60,0',
    'utctuple|2024,2,29,23,59,0,0,1,Pacific|2024,3,1,7,59,0,4,61,0',
    'ts|2024,2,29,23,59,0,0,1,Pacific|1709279940.0',
    'iso|2024,3,31,1,0,5,7000,0,most|'#226#130#172'|minutes|2024-03-31'#226 +
    #130#172'01:00+23:59',
    'fmt|2024,3,31,1,0,5,7000,0,most|%a %-d %b %Z|Sun 31 Mar most',
    'str|2024,3,31,1,0,5,7000,0,most|2024-03-31 01:00:05.007000+23:59',
    'tuple|2024,3,31,1,0,5,7000,0,most|2024,3,31,1,0,5,6,91,0',
    'utctuple|2024,3,31,1,0,5,7000,0,most|2024,3,30,1,1,5,5,90,0',
    'ts|2024,3,31,1,0,5,7000,0,most|1711760465.007',
    'iso|2024,11,3,12,30,0,0,1,Pacific|T|minutes|2024-11-03T12:30-08:00',
    'fmt|2024,11,3,12,30,0,0,1,Pacific|%%z %:z %|%z -08:00 %',
    'str|2024,11,3,12,30,0,0,1,Pacific|2024-11-03 12:30:00-08:00',
    'tuple|2024,11,3,12,30,0,0,1,Pacific|2024,11,3,12,30,0,6,308,0',
    'utctuple|2024,11,3,12,30,0,0,1,Pacific|2024,11,3,20,30,0,6,308,0',
    'ts|2024,11,3,12,30,0,0,1,Pacific|1730665800.0',
    'iso|2024,2,29,2,59,5,123456,1,NewYork|T|milliseconds|2024-02-29T02' +
    ':59:05.123-05:00',
    'fmt|2024,2,29,2,59,5,123456,1,NewYork|%Y-%m-%d %H:%M:%S.%f %Z%z|20' +
    '24-02-29 02:59:05.123456 EST-0500',
    'str|2024,2,29,2,59,5,123456,1,NewYork|2024-02-29 02:59:05.123456-0' +
    '5:00',
    'tuple|2024,2,29,2,59,5,123456,1,NewYork|2024,2,29,2,59,5,3,60,0',
    'utctuple|2024,2,29,2,59,5,123456,1,NewYork|2024,2,29,7,59,5,3,60,0',
    'ts|2024,2,29,2,59,5,123456,1,NewYork|1709193545.123456',
    'iso|2024,10,27,6,30,5,0,0,-|T|microseconds|2024-10-27T06:30:05.000' +
    '000',
    'fmt|2024,10,27,6,30,5,0,0,-|%%z %:z %|%z  %',
    'str|2024,10,27,6,30,5,0,0,-|2024-10-27 06:30:05',
    'tuple|2024,10,27,6,30,5,0,0,-|2024,10,27,6,30,5,6,301,-1',
    'utctuple|2024,10,27,6,30,5,0,0,-|2024,10,27,6,30,5,6,301,0',
    'iso|2024,3,31,7,30,0,7000,1,London|T|auto|2024-03-31T07:30:00.0070' +
    '00+01:00',
    'fmt|2024,3,31,7,30,0,7000,1,London|'#226#130#172'%Z%%|'#226#130#172 +
    'BST%',
    'str|2024,3,31,7,30,0,7000,1,London|2024-03-31 07:30:00.007000+01:0' +
    '0',
    'tuple|2024,3,31,7,30,0,7000,1,London|2024,3,31,7,30,0,6,91,1',
    'utctuple|2024,3,31,7,30,0,7000,1,London|2024,3,31,6,30,0,6,91,0',
    'ts|2024,3,31,7,30,0,7000,1,London|1711866600.007',
    'iso|2024,11,3,0,0,5,123456,1,other|'#226#130#172'|minutes|2024-11-' +
    '03'#226#130#172'00:00-05:00',
    'fmt|2024,11,3,0,0,5,123456,1,other|%:|%:',
    'str|2024,11,3,0,0,5,123456,1,other|2024-11-03 00:00:05.123456-05:0' +
    '0',
    'tuple|2024,11,3,0,0,5,123456,1,other|2024,11,3,0,0,5,6,308,0',
    'utctuple|2024,11,3,0,0,5,123456,1,other|2024,11,3,5,0,5,6,308,0',
    'ts|2024,11,3,0,0,5,123456,1,other|1730610005.123456',
    'iso|2024,10,27,3,0,5,0,1,plus|'#226#130#172'|minutes|2024-10-27'#226 +
    #130#172'03:00+01:30',
    'fmt|2024,10,27,3,0,5,0,1,plus|%c|Sun Oct 27 03:00:05 2024',
    'str|2024,10,27,3,0,5,0,1,plus|2024-10-27 03:00:05+01:30',
    'tuple|2024,10,27,3,0,5,0,1,plus|2024,10,27,3,0,5,6,301,0',
    'utctuple|2024,10,27,3,0,5,0,1,plus|2024,10,27,1,30,5,6,301,0',
    'ts|2024,10,27,3,0,5,0,1,plus|1729992605.0',
    'iso|2024,2,29,23,59,0,123456,1,tz:-12345000006:it''s|'#226#130#172 +
    '|milliseconds|2024-02-29'#226#130#172'23:59:00.123-03:25:45.000006',
    'fmt|2024,2,29,23,59,0,123456,1,tz:-12345000006:it''s|%a %-d %b %Z|' +
    'Thu 29 Feb it''s',
    'str|2024,2,29,23,59,0,123456,1,tz:-12345000006:it''s|2024-02-29 23' +
    ':59:00.123456-03:25:45.000006',
    'tuple|2024,2,29,23,59,0,123456,1,tz:-12345000006:it''s|2024,2,29,2' +
    '3,59,0,3,60,-1',
    'utctuple|2024,2,29,23,59,0,123456,1,tz:-12345000006:it''s|2024,3,1' +
    ',3,24,45,4,61,0',
    'ts|2024,2,29,23,59,0,123456,1,tz:-12345000006:it''s|1709263485.123' +
    '462',
    'iso|2024,10,6,7,59,0,0,0,summer| |minutes|2024-10-06 07:59+02:00',
    'fmt|2024,10,6,7,59,0,0,0,summer|%%z %:z %|%z +02:00 %',
    'str|2024,10,6,7,59,0,0,0,summer|2024-10-06 07:59:00+02:00',
    'tuple|2024,10,6,7,59,0,0,0,summer|2024,10,6,7,59,0,6,280,1',
    'utctuple|2024,10,6,7,59,0,0,0,summer|2024,10,6,5,59,0,6,280,0',
    'ts|2024,10,6,7,59,0,0,0,summer|1728194340.0',
    'iso|2024,10,6,6,30,0,0,0,summer|T|milliseconds|2024-10-06T06:30:00' +
    '.000+02:00',
    'fmt|2024,10,6,6,30,0,0,0,summer|%Y-%m-%d %H:%M:%S.%f %Z%z|2024-10-' +
    '06 06:30:00.000000 100%z+0200',
    'str|2024,10,6,6,30,0,0,0,summer|2024-10-06 06:30:00+02:00',
    'tuple|2024,10,6,6,30,0,0,0,summer|2024,10,6,6,30,0,6,280,1',
    'utctuple|2024,10,6,6,30,0,0,0,summer|2024,10,6,4,30,0,6,280,0',
    'ts|2024,10,6,6,30,0,0,0,summer|1728189000.0',
    'iso|2024,7,4,1,59,0,0,1,London|T|microseconds|2024-07-04T01:59:00.' +
    '000000+01:00',
    'fmt|2024,7,4,1,59,0,0,1,London|%:x %Z|%:x BST',
    'str|2024,7,4,1,59,0,0,1,London|2024-07-04 01:59:00+01:00',
    'tuple|2024,7,4,1,59,0,0,1,London|2024,7,4,1,59,0,3,186,1',
    'utctuple|2024,7,4,1,59,0,0,1,London|2024,7,4,0,59,0,3,186,0',
    'ts|2024,7,4,1,59,0,0,1,London|1720054740.0',
    'iso|2024,10,27,6,30,5,0,1,London|T|milliseconds|2024-10-27T06:30:0' +
    '5.000+00:00',
    'fmt|2024,10,27,6,30,5,0,1,London|%a %-d %b %Z|Sun 27 Oct GMT',
    'str|2024,10,27,6,30,5,0,1,London|2024-10-27 06:30:05+00:00',
    'tuple|2024,10,27,6,30,5,0,1,London|2024,10,27,6,30,5,6,301,0',
    'utctuple|2024,10,27,6,30,5,0,1,London|2024,10,27,6,30,5,6,301,0',
    'ts|2024,10,27,6,30,5,0,1,London|1730010605.0',
    'iso|2024,3,31,2,59,0,0,1,Lord|T|minutes|2024-03-31T02:59+11:00',
    'fmt|2024,3,31,2,59,0,0,1,Lord|%a %-d %b %Z|Sun 31 Mar +11',
    'str|2024,3,31,2,59,0,0,1,Lord|2024-03-31 02:59:00+11:00',
    'tuple|2024,3,31,2,59,0,0,1,Lord|2024,3,31,2,59,0,6,91,1',
    'utctuple|2024,3,31,2,59,0,0,1,Lord|2024,3,30,15,59,0,5,90,0',
    'ts|2024,3,31,2,59,0,0,1,Lord|1711814340.0',
    'iso|2024,10,27,12,0,0,123456,0,-| |seconds|2024-10-27 12:00:00',
    'fmt|2024,10,27,12,0,0,123456,0,-|%c|Sun Oct 27 12:00:00 2024',
    'str|2024,10,27,12,0,0,123456,0,-|2024-10-27 12:00:00.123456',
    'tuple|2024,10,27,12,0,0,123456,0,-|2024,10,27,12,0,0,6,301,-1',
    'utctuple|2024,10,27,12,0,0,123456,0,-|2024,10,27,12,0,0,6,301,0',
    'iso|2024,10,27,1,30,0,123456,0,tz:-12345000006:it''s|'#226#130#172 +
    '|seconds|2024-10-27'#226#130#172'01:30:00-03:25:45.000006',
    'fmt|2024,10,27,1,30,0,123456,0,tz:-12345000006:it''s|%c|Sun Oct 27' +
    ' 01:30:00 2024',
    'str|2024,10,27,1,30,0,123456,0,tz:-12345000006:it''s|2024-10-27 01' +
    ':30:00.123456-03:25:45.000006',
    'tuple|2024,10,27,1,30,0,123456,0,tz:-12345000006:it''s|2024,10,27,' +
    '1,30,0,6,301,-1',
    'utctuple|2024,10,27,1,30,0,123456,0,tz:-12345000006:it''s|2024,10,' +
    '27,4,55,45,6,301,0',
    'ts|2024,10,27,1,30,0,123456,0,tz:-12345000006:it''s|1730004945.123' +
    '462',
    'iso|2024,2,29,1,30,0,0,0,flip| |auto|2024-02-29 01:30:00+01:00',
    'fmt|2024,2,29,1,30,0,0,0,flip|%a %-d %b %Z|Thu 29 Feb flip',
    'str|2024,2,29,1,30,0,0,0,flip|2024-02-29 01:30:00+01:00',
    'tuple|2024,2,29,1,30,0,0,0,flip|2024,2,29,1,30,0,3,60,0',
    'utctuple|2024,2,29,1,30,0,0,0,flip|2024,2,29,0,30,0,3,60,0',
    'ts|2024,2,29,1,30,0,0,0,flip|1709166600.0',
    'iso|2024,3,31,12,0,5,123456,1,utc| |minutes|2024-03-31 12:00+00:00',
    'fmt|2024,3,31,12,0,5,123456,1,utc|%:x %Z|%:x UTC',
    'str|2024,3,31,12,0,5,123456,1,utc|2024-03-31 12:00:05.123456+00:00',
    'tuple|2024,3,31,12,0,5,123456,1,utc|2024,3,31,12,0,5,6,91,-1',
    'utctuple|2024,3,31,12,0,5,123456,1,utc|2024,3,31,12,0,5,6,91,0',
    'ts|2024,3,31,12,0,5,123456,1,utc|1711886405.123456',
    'iso|2024,11,3,2,30,5,0,0,London|T|days|!Unknown timespec value',
    'fmt|2024,11,3,2,30,5,0,0,London|'#226#130#172'%Z%%|'#226#130#172'G' +
    'MT%',
    'str|2024,11,3,2,30,5,0,0,London|2024-11-03 02:30:05+00:00',
    'tuple|2024,11,3,2,30,5,0,0,London|2024,11,3,2,30,5,6,308,0',
    'utctuple|2024,11,3,2,30,5,0,0,London|2024,11,3,2,30,5,6,308,0',
    'ts|2024,11,3,2,30,5,0,0,London|1730601005.0',
    'iso|2024,2,29,12,59,5,123456,0,East| |days|!Unknown timespec value',
    'fmt|2024,2,29,12,59,5,123456,0,East|'#226#130#172'%Z%%|'#226#130#172 +
    'ES%',
    'str|2024,2,29,12,59,5,123456,0,East|2024-02-29 12:59:05.123456-05:' +
    '00',
    'tuple|2024,2,29,12,59,5,123456,0,East|2024,2,29,12,59,5,3,60,0',
    'utctuple|2024,2,29,12,59,5,123456,0,East|2024,2,29,17,59,5,3,60,0',
    'ts|2024,2,29,12,59,5,123456,0,East|1709229545.123456',
    'iso|2024,4,7,1,59,0,7000,0,flip|T|days|!Unknown timespec value',
    'fmt|2024,4,7,1,59,0,7000,0,flip|%c|Sun Apr  7 01:59:00 2024',
    'str|2024,4,7,1,59,0,7000,0,flip|2024-04-07 01:59:00.007000+01:00',
    'tuple|2024,4,7,1,59,0,7000,0,flip|2024,4,7,1,59,0,6,98,0',
    'utctuple|2024,4,7,1,59,0,7000,0,flip|2024,4,7,0,59,0,6,98,0',
    'ts|2024,4,7,1,59,0,7000,0,flip|1712451540.007',
    'iso|2024,4,7,12,30,0,0,1,Pacific|T|milliseconds|2024-04-07T12:30:0' +
    '0.000-07:00',
    'fmt|2024,4,7,12,30,0,0,1,Pacific|%c|Sun Apr  7 12:30:00 2024',
    'str|2024,4,7,12,30,0,0,1,Pacific|2024-04-07 12:30:00-07:00',
    'tuple|2024,4,7,12,30,0,0,1,Pacific|2024,4,7,12,30,0,6,98,1',
    'utctuple|2024,4,7,12,30,0,0,1,Pacific|2024,4,7,19,30,0,6,98,0',
    'ts|2024,4,7,12,30,0,0,1,Pacific|1712518200.0',
    'iso|2024,2,29,1,59,0,123456,0,utc|'#226#130#172'|hours|2024-02-29'#226 +
    #130#172'01+00:00',
    'fmt|2024,2,29,1,59,0,123456,0,utc|%Y-%m-%d %H:%M:%S.%f %Z%z|2024-0' +
    '2-29 01:59:00.123456 UTC+0000',
    'str|2024,2,29,1,59,0,123456,0,utc|2024-02-29 01:59:00.123456+00:00',
    'tuple|2024,2,29,1,59,0,123456,0,utc|2024,2,29,1,59,0,3,60,-1',
    'utctuple|2024,2,29,1,59,0,123456,0,utc|2024,2,29,1,59,0,3,60,0',
    'ts|2024,2,29,1,59,0,123456,0,utc|1709171940.123456',
    'iso|2024,10,6,3,0,5,0,0,tz:-12345000006:it''s|'#226#130#172'|days|' +
    '!Unknown timespec value',
    'fmt|2024,10,6,3,0,5,0,0,tz:-12345000006:it''s|%a %-d %b %Z|Sun 6 O' +
    'ct it''s',
    'str|2024,10,6,3,0,5,0,0,tz:-12345000006:it''s|2024-10-06 03:00:05-' +
    '03:25:45.000006',
    'tuple|2024,10,6,3,0,5,0,0,tz:-12345000006:it''s|2024,10,6,3,0,5,6,' +
    '280,-1',
    'utctuple|2024,10,6,3,0,5,0,0,tz:-12345000006:it''s|2024,10,6,6,25,' +
    '50,6,280,0',
    'ts|2024,10,6,3,0,5,0,0,tz:-12345000006:it''s|1728195950.000006',
    'iso|2024,3,10,1,59,0,7000,1,Lord|'#226#130#172'|auto|2024-03-10'#226 +
    #130#172'01:59:00.007000+11:00',
    'fmt|2024,3,10,1,59,0,7000,1,Lord|%%z %:z %|%z +11:00 %',
    'str|2024,3,10,1,59,0,7000,1,Lord|2024-03-10 01:59:00.007000+11:00',
    'tuple|2024,3,10,1,59,0,7000,1,Lord|2024,3,10,1,59,0,6,70,1',
    'utctuple|2024,3,10,1,59,0,7000,1,Lord|2024,3,9,14,59,0,5,69,0',
    'ts|2024,3,10,1,59,0,7000,1,Lord|1709996340.007',
    'iso|2024,4,7,2,0,0,123456,0,tz:-12345000006:it''s| |minutes|2024-0' +
    '4-07 02:00-03:25:45.000006',
    'fmt|2024,4,7,2,0,0,123456,0,tz:-12345000006:it''s|%c|Sun Apr  7 02' +
    ':00:00 2024',
    'str|2024,4,7,2,0,0,123456,0,tz:-12345000006:it''s|2024-04-07 02:00' +
    ':00.123456-03:25:45.000006',
    'tuple|2024,4,7,2,0,0,123456,0,tz:-12345000006:it''s|2024,4,7,2,0,0' +
    ',6,98,-1',
    'utctuple|2024,4,7,2,0,0,123456,0,tz:-12345000006:it''s|2024,4,7,5,' +
    '25,45,6,98,0',
    'ts|2024,4,7,2,0,0,123456,0,tz:-12345000006:it''s|1712467545.123462',
    'iso|2024,4,7,12,59,5,123456,0,other|'#226#130#172'|microseconds|20' +
    '24-04-07'#226#130#172'12:59:05.123456-05:00',
    'fmt|2024,4,7,12,59,5,123456,0,other|%Y-%m-%d %H:%M:%S.%f %Z%z|2024' +
    '-04-07 12:59:05.123456 E'#195#169'-0500',
    'str|2024,4,7,12,59,5,123456,0,other|2024-04-07 12:59:05.123456-05:' +
    '00',
    'tuple|2024,4,7,12,59,5,123456,0,other|2024,4,7,12,59,5,6,98,0',
    'utctuple|2024,4,7,12,59,5,123456,0,other|2024,4,7,17,59,5,6,98,0',
    'ts|2024,4,7,12,59,5,123456,0,other|1712512745.123456',
    'iso|2024,3,31,0,30,0,123456,0,flip| |microseconds|2024-03-31 00:30' +
    ':00.123456+01:00',
    'fmt|2024,3,31,0,30,0,123456,0,flip|%Y-%m-%d %H:%M:%S.%f %Z%z|2024-' +
    '03-31 00:30:00.123456 flip+0100',
    'str|2024,3,31,0,30,0,123456,0,flip|2024-03-31 00:30:00.123456+01:0' +
    '0',
    'tuple|2024,3,31,0,30,0,123456,0,flip|2024,3,31,0,30,0,6,91,0',
    'utctuple|2024,3,31,0,30,0,123456,0,flip|2024,3,30,23,30,0,5,90,0',
    'ts|2024,3,31,0,30,0,123456,0,flip|1711841400.123456',
    'iso|2024,10,6,2,59,0,0,1,other| |minutes|2024-10-06 02:59-05:00',
    'fmt|2024,10,6,2,59,0,0,1,other|%Y-%m-%d %H:%M:%S.%f %Z%z|2024-10-0' +
    '6 02:59:00.000000 E'#195#169'-0500',
    'str|2024,10,6,2,59,0,0,1,other|2024-10-06 02:59:00-05:00',
    'tuple|2024,10,6,2,59,0,0,1,other|2024,10,6,2,59,0,6,280,0',
    'utctuple|2024,10,6,2,59,0,0,1,other|2024,10,6,7,59,0,6,280,0',
    'ts|2024,10,6,2,59,0,0,1,other|1728201540.0',
    'iso|2024,4,7,7,59,0,0,0,NewYork|T|auto|2024-04-07T07:59:00-04:00',
    'fmt|2024,4,7,7,59,0,0,0,NewYork|%%z %:z %|%z -04:00 %',
    'str|2024,4,7,7,59,0,0,0,NewYork|2024-04-07 07:59:00-04:00',
    'tuple|2024,4,7,7,59,0,0,0,NewYork|2024,4,7,7,59,0,6,98,1',
    'utctuple|2024,4,7,7,59,0,0,0,NewYork|2024,4,7,11,59,0,6,98,0',
    'ts|2024,4,7,7,59,0,0,0,NewYork|1712491140.0',
    'iso|2024,4,7,1,59,5,123456,1,flip| |milliseconds|2024-04-07 01:59:' +
    '05.123+02:00',
    'fmt|2024,4,7,1,59,5,123456,1,flip|%a %-d %b %Z|Sun 7 Apr flip',
    'str|2024,4,7,1,59,5,123456,1,flip|2024-04-07 01:59:05.123456+02:00',
    'tuple|2024,4,7,1,59,5,123456,1,flip|2024,4,7,1,59,5,6,98,0',
    'utctuple|2024,4,7,1,59,5,123456,1,flip|2024,4,6,23,59,5,5,97,0',
    'ts|2024,4,7,1,59,5,123456,1,flip|1712447945.123456',
    'iso|2024,3,31,3,59,0,0,0,Same| |hours|2024-03-31 03+08:00',
    'fmt|2024,3,31,3,59,0,0,0,Same|%a %-d %b %Z|Sun 31 Mar SGT',
    'str|2024,3,31,3,59,0,0,0,Same|2024-03-31 03:59:00+08:00',
    'tuple|2024,3,31,3,59,0,0,0,Same|2024,3,31,3,59,0,6,91,0',
    'utctuple|2024,3,31,3,59,0,0,0,Same|2024,3,30,19,59,0,5,90,0',
    'ts|2024,3,31,3,59,0,0,0,Same|1711828740.0',
    'iso|2024,7,4,1,0,0,123456,1,-| |auto|2024-07-04 01:00:00.123456',
    'fmt|2024,7,4,1,0,0,123456,1,-|%a %-d %b %Z|Thu 4 Jul ',
    'str|2024,7,4,1,0,0,123456,1,-|2024-07-04 01:00:00.123456',
    'tuple|2024,7,4,1,0,0,123456,1,-|2024,7,4,1,0,0,3,186,-1',
    'utctuple|2024,7,4,1,0,0,123456,1,-|2024,7,4,1,0,0,3,186,0',
    'iso|2024,3,31,2,30,0,0,1,Pacific|T|hours|2024-03-31T02-07:00',
    'fmt|2024,3,31,2,30,0,0,1,Pacific|%Y-%m-%d %H:%M:%S.%f %Z%z|2024-03' +
    '-31 02:30:00.000000 PD-0700',
    'str|2024,3,31,2,30,0,0,1,Pacific|2024-03-31 02:30:00-07:00',
    'tuple|2024,3,31,2,30,0,0,1,Pacific|2024,3,31,2,30,0,6,91,1',
    'utctuple|2024,3,31,2,30,0,0,1,Pacific|2024,3,31,9,30,0,6,91,0',
    'ts|2024,3,31,2,30,0,0,1,Pacific|1711877400.0',
    'iso|2024,10,6,2,0,5,0,1,-|'#226#130#172'|auto|2024-10-06'#226#130#172 +
    '02:00:05',
    'fmt|2024,10,6,2,0,5,0,1,-|%%z %:z %|%z  %',
    'str|2024,10,6,2,0,5,0,1,-|2024-10-06 02:00:05',
    'tuple|2024,10,6,2,0,5,0,1,-|2024,10,6,2,0,5,6,280,-1',
    'utctuple|2024,10,6,2,0,5,0,1,-|2024,10,6,2,0,5,6,280,0',
    'iso|2024,10,27,2,59,5,0,1,other|T|milliseconds|2024-10-27T02:59:05' +
    '.000-05:00',
    'fmt|2024,10,27,2,59,5,0,1,other|%%z %:z %|%z -05:00 %',
    'str|2024,10,27,2,59,5,0,1,other|2024-10-27 02:59:05-05:00',
    'tuple|2024,10,27,2,59,5,0,1,other|2024,10,27,2,59,5,6,301,0',
    'utctuple|2024,10,27,2,59,5,0,1,other|2024,10,27,7,59,5,6,301,0',
    'ts|2024,10,27,2,59,5,0,1,other|1730015945.0',
    'iso|2024,10,6,1,59,5,123456,0,Same|T|seconds|2024-10-06T01:59:05+0' +
    '8:00',
    'fmt|2024,10,6,1,59,5,123456,0,Same|'#226#130#172'%Z%%|'#226#130#172 +
    'SGT%',
    'str|2024,10,6,1,59,5,123456,0,Same|2024-10-06 01:59:05.123456+08:0' +
    '0',
    'tuple|2024,10,6,1,59,5,123456,0,Same|2024,10,6,1,59,5,6,280,0',
    'utctuple|2024,10,6,1,59,5,123456,0,Same|2024,10,5,17,59,5,5,279,0',
    'ts|2024,10,6,1,59,5,123456,0,Same|1728151145.123456',
    'iso|2024,3,10,2,59,5,0,0,utc| |auto|2024-03-10 02:59:05+00:00',
    'fmt|2024,3,10,2,59,5,0,0,utc|'#226#130#172'%Z%%|'#226#130#172'UTC%',
    'str|2024,3,10,2,59,5,0,0,utc|2024-03-10 02:59:05+00:00',
    'tuple|2024,3,10,2,59,5,0,0,utc|2024,3,10,2,59,5,6,70,-1',
    'utctuple|2024,3,10,2,59,5,0,0,utc|2024,3,10,2,59,5,6,70,0',
    'ts|2024,3,10,2,59,5,0,0,utc|1710039545.0',
    'iso|2024,3,10,7,0,5,0,1,Same|'#226#130#172'|minutes|2024-03-10'#226 +
    #130#172'07:00+08:00',
    'fmt|2024,3,10,7,0,5,0,1,Same|%:x %Z|%:x SGT',
    'str|2024,3,10,7,0,5,0,1,Same|2024-03-10 07:00:05+08:00',
    'tuple|2024,3,10,7,0,5,0,1,Same|2024,3,10,7,0,5,6,70,0',
    'utctuple|2024,3,10,7,0,5,0,1,Same|2024,3,9,23,0,5,5,69,0',
    'ts|2024,3,10,7,0,5,0,1,Same|1710025205.0',
    'iso|2024,2,29,2,59,0,0,0,East|T|milliseconds|2024-02-29T02:59:00.0' +
    '00-05:00',
    'fmt|2024,2,29,2,59,0,0,0,East|%Y-%m-%d %H:%M:%S.%f %Z%z|2024-02-29' +
    ' 02:59:00.000000 ES-0500',
    'str|2024,2,29,2,59,0,0,0,East|2024-02-29 02:59:00-05:00',
    'tuple|2024,2,29,2,59,0,0,0,East|2024,2,29,2,59,0,3,60,0',
    'utctuple|2024,2,29,2,59,0,0,0,East|2024,2,29,7,59,0,3,60,0',
    'ts|2024,2,29,2,59,0,0,0,East|1709193540.0',
    'iso|2024,3,10,3,30,0,0,0,utc|T|days|!Unknown timespec value',
    'fmt|2024,3,10,3,30,0,0,0,utc|%%z %:z %|%z +00:00 %',
    'str|2024,3,10,3,30,0,0,0,utc|2024-03-10 03:30:00+00:00',
    'tuple|2024,3,10,3,30,0,0,0,utc|2024,3,10,3,30,0,6,70,-1',
    'utctuple|2024,3,10,3,30,0,0,0,utc|2024,3,10,3,30,0,6,70,0',
    'ts|2024,3,10,3,30,0,0,0,utc|1710041400.0',
    'iso|2024,10,6,1,59,5,7000,0,utc| |days|!Unknown timespec value',
    'fmt|2024,10,6,1,59,5,7000,0,utc|%Y-%m-%d %H:%M:%S.%f %Z%z|2024-10-' +
    '06 01:59:05.007000 UTC+0000',
    'str|2024,10,6,1,59,5,7000,0,utc|2024-10-06 01:59:05.007000+00:00',
    'tuple|2024,10,6,1,59,5,7000,0,utc|2024,10,6,1,59,5,6,280,-1',
    'utctuple|2024,10,6,1,59,5,7000,0,utc|2024,10,6,1,59,5,6,280,0',
    'ts|2024,10,6,1,59,5,7000,0,utc|1728179945.007',
    'iso|2024,10,27,1,30,5,0,1,-| |minutes|2024-10-27 01:30',
    'fmt|2024,10,27,1,30,5,0,1,-|%%z %:z %|%z  %',
    'str|2024,10,27,1,30,5,0,1,-|2024-10-27 01:30:05',
    'tuple|2024,10,27,1,30,5,0,1,-|2024,10,27,1,30,5,6,301,-1',
    'utctuple|2024,10,27,1,30,5,0,1,-|2024,10,27,1,30,5,6,301,0',
    'iso|2024,3,31,7,30,5,0,1,NewYork|'#226#130#172'|minutes|2024-03-31' +
    #226#130#172'07:30-04:00',
    'fmt|2024,3,31,7,30,5,0,1,NewYork|%:x %Z|%:x EDT',
    'str|2024,3,31,7,30,5,0,1,NewYork|2024-03-31 07:30:05-04:00',
    'tuple|2024,3,31,7,30,5,0,1,NewYork|2024,3,31,7,30,5,6,91,1',
    'utctuple|2024,3,31,7,30,5,0,1,NewYork|2024,3,31,11,30,5,6,91,0',
    'ts|2024,3,31,7,30,5,0,1,NewYork|1711884605.0',
    'iso|2024,4,7,12,59,5,0,0,Same|'#226#130#172'|milliseconds|2024-04-' +
    '07'#226#130#172'12:59:05.000+08:00',
    'fmt|2024,4,7,12,59,5,0,0,Same|%%z %:z %|%z +08:00 %',
    'str|2024,4,7,12,59,5,0,0,Same|2024-04-07 12:59:05+08:00',
    'tuple|2024,4,7,12,59,5,0,0,Same|2024,4,7,12,59,5,6,98,0',
    'utctuple|2024,4,7,12,59,5,0,0,Same|2024,4,7,4,59,5,6,98,0',
    'ts|2024,4,7,12,59,5,0,0,Same|1712465945.0',
    'iso|2024,10,27,2,0,0,0,0,tz:3600000000:CET|T|microseconds|2024-10-' +
    '27T02:00:00.000000+01:00',
    'fmt|2024,10,27,2,0,0,0,0,tz:3600000000:CET|%:x %Z|%:x CET',
    'str|2024,10,27,2,0,0,0,0,tz:3600000000:CET|2024-10-27 02:00:00+01:' +
    '00',
    'tuple|2024,10,27,2,0,0,0,0,tz:3600000000:CET|2024,10,27,2,0,0,6,30' +
    '1,-1',
    'utctuple|2024,10,27,2,0,0,0,0,tz:3600000000:CET|2024,10,27,1,0,0,6' +
    ',301,0',
    'ts|2024,10,27,2,0,0,0,0,tz:3600000000:CET|1729990800.0',
    'iso|2024,10,6,7,59,0,0,1,East|'#226#130#172'|seconds|2024-10-06'#226 +
    #130#172'07:59:00-04:00',
    'fmt|2024,10,6,7,59,0,0,1,East|%:x %Z|%:x ED',
    'str|2024,10,6,7,59,0,0,1,East|2024-10-06 07:59:00-04:00',
    'tuple|2024,10,6,7,59,0,0,1,East|2024,10,6,7,59,0,6,280,1',
    'utctuple|2024,10,6,7,59,0,0,1,East|2024,10,6,11,59,0,6,280,0',
    'ts|2024,10,6,7,59,0,0,1,East|1728215940.0',
    'iso|2024,10,6,2,0,0,123456,1,-|T|days|!Unknown timespec value',
    'fmt|2024,10,6,2,0,0,123456,1,-|%:|%:',
    'str|2024,10,6,2,0,0,123456,1,-|2024-10-06 02:00:00.123456',
    'tuple|2024,10,6,2,0,0,123456,1,-|2024,10,6,2,0,0,6,280,-1',
    'utctuple|2024,10,6,2,0,0,123456,1,-|2024,10,6,2,0,0,6,280,0',
    'iso|2025,1,1,0,0,0,123456,1,East|T|minutes|2025-01-01T00:00-05:00',
    'fmt|2025,1,1,0,0,0,123456,1,East|%:x %Z|%:x ES',
    'str|2025,1,1,0,0,0,123456,1,East|2025-01-01 00:00:00.123456-05:00',
    'tuple|2025,1,1,0,0,0,123456,1,East|2025,1,1,0,0,0,2,1,0',
    'utctuple|2025,1,1,0,0,0,123456,1,East|2025,1,1,5,0,0,2,1,0',
    'ts|2025,1,1,0,0,0,123456,1,East|1735707600.123456',
    'as|2024,10,27,6,0,0,123456,0,tz:0:|utc|2024-10-27T06:00:00.123456+' +
    '00:00 fold=0',
    'as|2025,1,1,0,0,0,7000,0,later|utc|2024-12-31T23:00:00.007000+00:0' +
    '0 fold=0',
    'as|2024,10,6,23,59,5,0,1,NewYork|most|2024-10-08T03:58:05+23:59 fo' +
    'ld=0',
    'as|2024,4,7,12,59,0,0,0,later|plus|2024-04-07T13:29:00+01:30 fold=' +
    '0',
    'as|2024,2,29,12,30,5,0,1,Rule|tz:-12345000006:it''s|2024-02-29T14:' +
    '04:19.999994-03:25:45.000006 fold=0',
    'as|2024,3,10,6,30,0,0,0,dstnone|tz:0|2024-03-10T05:30:00+00:00 fol' +
    'd=0',
    'as|2024,4,7,23,0,5,123456,1,East|flip|2024-04-08T04:00:05.123456+0' +
    '1:00 fold=0',
    'as|2024,10,27,2,59,5,0,1,East|tz:3600000000:CET|2024-10-27T07:59:0' +
    '5+01:00 fold=0',
    'as|2024,11,3,3,59,5,123456,0,tz:3600000000:CET|minus|!offset must ' +
    'be a timedelta strictly between -timedelta(hours=24) and timedelta' +
    '(hours=24).',
    'as|2024,10,27,1,59,5,7000,1,day|minus|!offset must be a timedelta ' +
    'strictly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,3,10,7,0,0,0,1,London|London|2024-03-10T07:00:00+00:00 fol' +
    'd=1',
    'as|2024,3,31,1,59,0,7000,1,tz:-12345000006:it''s|flip|2024-03-31T0' +
    '6:24:45.007006+01:00 fold=0',
    'as|2024,10,6,3,30,0,0,0,flip|Rule|2024-10-05T22:30:00-04:00 fold=0',
    'as|2024,4,7,1,30,0,123456,0,NewYork|Pacific|2024-04-06T22:30:00.12' +
    '3456-07:00 fold=0',
    'as|2024,4,7,7,59,0,0,0,tz:3600000000|none|!fromutc: non-None utcof' +
    'fset() result required',
    'as|2024,11,3,3,30,5,123456,0,London|tz:3600000000:CET|2024-11-03T0' +
    '4:30:05.123456+01:00 fold=0',
    'as|2024,11,3,2,0,0,0,1,badst|plus|2024-11-03T02:30:00+01:30 fold=0',
    'as|2024,10,27,3,59,0,0,1,plus|Lord|2024-10-27T13:29:00+11:00 fold=' +
    '0',
    'as|2024,3,31,1,30,0,0,0,badst|East|2024-03-30T20:30:00-04:00 fold=' +
    '0',
    'as|2024,11,3,1,0,0,0,0,tz:86399999999|tz:-12345000006:it''s|2024-1' +
    '1-01T21:34:14.999995-03:25:45.000006 fold=0',
    'as|2024,2,29,3,30,0,7000,1,tz:0:|Rule|2024-02-28T22:30:00.007000-0' +
    '5:00 fold=0',
    'as|2024,3,31,6,0,5,0,0,tz:-12345000006:it''s|Rule|2024-03-31T05:25' +
    ':50.000006-04:00 fold=0',
    'as|2024,7,4,1,59,0,0,0,tz:-12345000006:it''s|tz:3600000000:CET|202' +
    '4-07-04T06:24:45.000006+01:00 fold=0',
    'as|2024,4,7,7,59,0,123456,1,East|plus|2024-04-07T13:29:00.123456+0' +
    '1:30 fold=0',
    'as|2024,3,10,1,0,5,0,1,tz:0|Lord|2024-03-10T12:00:05+11:00 fold=0',
    'as|2024,4,7,0,30,5,0,0,Rule|East|2024-04-07T00:30:05-04:00 fold=0',
    'as|2024,3,10,0,0,5,0,1,tz:3600000000|most|2024-03-10T22:59:05+23:5' +
    '9 fold=0',
    'as|2024,4,7,0,59,0,0,0,tz:0|tz:-86399999999|2024-04-06T00:59:00.00' +
    '0001-23:59:59.999999 fold=0',
    'as|2024,11,3,7,30,5,0,0,Lord|tz:3600000000:CET|2024-11-02T21:30:05' +
    '+01:00 fold=0',
    'as|2024,11,3,6,30,5,0,1,none|none|2024-11-03T06:30:05 fold=1',
    'as|2024,2,29,1,0,5,7000,1,flip|tz:-12345000006:it''s|2024-02-28T19' +
    ':34:20.006994-03:25:45.000006 fold=0',
    'as|2024,10,27,12,59,0,0,1,London|flip|2024-10-27T13:59:00+01:00 fo' +
    'ld=0',
    'as|2024,3,31,6,30,0,123456,1,none|Rule|2024-03-31T02:30:00.123456-' +
    '04:00 fold=0',
    'as|2024,10,27,0,59,5,0,1,London|London|2024-10-27T00:59:05+01:00 f' +
    'old=1',
    'as|2024,2,29,2,30,0,7000,1,tz:0|most|2024-03-01T02:29:00.007000+23' +
    ':59 fold=0',
    'as|2024,7,4,23,0,5,7000,1,Pacific|flip|2024-07-05T07:00:05.007000+' +
    '01:00 fold=0',
    'as|2024,11,3,23,59,0,0,0,most|NewYork|2024-11-02T20:00:00-04:00 fo' +
    'ld=0',
    'as|2024,3,10,23,30,0,7000,1,tz:86399999999|London|2024-03-09T23:30' +
    ':00.007001+00:00 fold=0',
    'as|2025,1,1,2,59,0,0,0,London|most|2025-01-02T02:58:00+23:59 fold=' +
    '0',
    'as|2025,1,1,2,30,5,0,0,tz:0|summer|2025-01-01T04:30:05+02:00 fold=' +
    '0',
    'as|2024,7,4,6,0,0,0,0,plus|Rule|2024-07-04T00:30:00-04:00 fold=0',
    'as|2024,3,10,1,59,5,0,1,tz:0:|Lord|2024-03-10T12:59:05+11:00 fold=' +
    '0',
    'as|2024,4,7,1,59,0,0,1,summer|Rule|2024-04-06T19:59:00-04:00 fold=' +
    '0',
    'as|2024,10,27,0,59,5,0,1,most|most|2024-10-27T00:59:05+23:59 fold=' +
    '1',
    'as|2024,3,31,7,30,0,7000,0,flip|tz:-12345000006:it''s|2024-03-31T0' +
    '3:04:15.006994-03:25:45.000006 fold=0',
    'as|2024,3,31,6,0,5,0,0,tz:3600000000:CET|East|2024-03-31T01:00:05-' +
    '04:00 fold=0',
    'as|2024,10,27,23,59,0,0,0,tz:86399999999|other|2024-10-26T18:59:00' +
    '.000001-05:00 fold=0',
    'as|2024,3,31,7,0,0,0,1,later|flip|2024-03-31T07:00:00+01:00 fold=0',
    'as|2024,4,7,1,0,0,0,0,dstnone|London|2024-04-07T01:00:00+01:00 fol' +
    'd=0',
    'as|2024,3,31,0,30,0,123456,1,plus|Same|2024-03-31T07:00:00.123456+' +
    '08:00 fold=0',
    'as|2024,3,10,12,0,0,123456,0,summer|tz:-12345000006:it''s|2024-03-' +
    '10T06:34:15.123450-03:25:45.000006 fold=0',
    'as|2024,4,7,3,0,5,0,0,minus|London|!offset must be a timedelta str' +
    'ictly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2025,1,1,6,59,0,123456,0,tz:3600000000|Lord|2025-01-01T16:59:00' +
    '.123456+11:00 fold=0',
    'as|2024,11,3,2,59,0,123456,0,flip|most|2024-11-04T01:58:00.123456+' +
    '23:59 fold=0',
    'as|2024,7,4,2,30,5,0,1,Pacific|Rule|2024-07-04T05:30:05-04:00 fold' +
    '=0',
    'as|2024,10,27,1,0,0,0,1,minus|Lord|!offset must be a timedelta str' +
    'ictly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,11,3,12,0,0,123456,0,East|tz:-12345000006:it''s|2024-11-03' +
    'T13:34:15.123450-03:25:45.000006 fold=0',
    'as|2025,1,1,1,59,0,7000,1,minus|summer|!offset must be a timedelta' +
    ' strictly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,7,4,23,30,0,123456,1,badst|utc|2024-07-04T22:30:00.123456+' +
    '00:00 fold=0',
    'as|2024,10,6,2,59,0,0,0,Lord|NewYork|2024-10-05T11:59:00-04:00 fol' +
    'd=0',
    'as|2024,2,29,3,0,0,0,1,plus|utc|2024-02-29T01:30:00+00:00 fold=0',
    'as|2024,3,10,2,30,0,7000,1,dstnone|Same|2024-03-10T09:30:00.007000' +
    '+08:00 fold=0',
    'as|2024,10,6,7,59,0,123456,0,none|Rule|2024-10-06T03:59:00.123456-' +
    '04:00 fold=0',
    'as|2024,7,4,23,30,0,123456,0,tz:3600000000:CET|tz:3600000000:CET|2' +
    '024-07-04T23:30:00.123456+01:00 fold=0',
    'as|2024,3,31,12,0,5,123456,1,Lord|Same|2024-03-31T09:00:05.123456+' +
    '08:00 fold=0',
    'as|2024,10,27,1,30,0,7000,0,East|badst|!offset must be a timedelta' +
    ' strictly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,11,3,0,30,5,0,0,London|Rule|2024-11-02T20:30:05-04:00 fold' +
    '=0',
    'as|2025,1,1,6,59,5,0,1,other|summer|2025-01-01T13:59:05+02:00 fold' +
    '=0',
    'as|2024,4,7,7,0,0,0,0,day|tz:3600000000:CET|!offset must be a time' +
    'delta strictly between -timedelta(hours=24) and timedelta(hours=24' +
    ').',
    'as|2025,1,1,23,30,0,0,1,Pacific|Rule|2025-01-02T02:30:00-05:00 fol' +
    'd=0',
    'as|2024,10,27,1,0,0,123456,0,utc|London|2024-10-27T01:00:00.123456' +
    '+00:00 fold=1',
    'as|2024,11,3,12,30,0,0,0,badst|tz:3600000000:CET|2024-11-03T12:30:' +
    '00+01:00 fold=0',
    'as|2024,11,3,2,30,5,0,0,tz:0|other|2024-11-02T21:30:05-05:00 fold=' +
    '0',
    'as|2025,1,1,0,59,5,0,0,summer|summer|2025-01-01T00:59:05+02:00 fol' +
    'd=0',
    'as|2024,4,7,12,0,0,0,1,Same|East|2024-04-07T00:00:00-04:00 fold=0',
    'as|2024,10,6,23,30,0,0,0,later|most|2024-10-07T22:29:00+23:59 fold' +
    '=0',
    'as|2024,7,4,2,30,0,0,0,London|Rule|2024-07-03T21:30:00-04:00 fold=' +
    '0',
    'as|2024,4,7,2,30,0,7000,1,most|other|2024-04-05T21:31:00.007000-05' +
    ':00 fold=0',
    'as|2025,1,1,7,30,0,7000,0,none|summer|2025-01-01T09:30:00.007000+0' +
    '2:00 fold=0',
    'as|2025,1,1,1,0,0,123456,0,most|tz:3600000000:CET|2024-12-31T02:01' +
    ':00.123456+01:00 fold=0',
    'as|2024,7,4,0,30,0,0,0,bare|East|!a tzinfo subclass must implement' +
    ' utcoffset()',
    'as|2024,2,29,3,59,0,0,0,most|tz:3600000000:CET|2024-02-28T05:00:00' +
    '+01:00 fold=0',
    'as|2024,2,29,0,59,0,0,1,minus|flip|!offset must be a timedelta str' +
    'ictly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2025,1,1,2,30,0,0,0,tz:0:Z|East|2024-12-31T21:30:00-05:00 fold=' +
    '0',
    'as|2024,7,4,6,59,0,0,0,tz:-12345000006:it''s|utc|2024-07-04T10:24:' +
    '45.000006+00:00 fold=0',
    'as|2024,3,10,2,30,5,123456,1,tz:3600000000:CET|Same|2024-03-10T09:' +
    '30:05.123456+08:00 fold=0',
    'as|2024,3,10,7,30,0,0,1,NewYork|East|2024-03-10T07:30:00-04:00 fol' +
    'd=0',
    'as|2025,1,1,7,59,5,123456,1,Pacific|East|2025-01-01T10:59:05.12345' +
    '6-05:00 fold=0',
    'as|2024,4,7,2,59,0,0,1,East|Pacific|2024-04-06T23:59:00-07:00 fold' +
    '=0',
    'as|2024,2,29,6,0,0,123456,1,day|tz:-12345000006:it''s|!offset must' +
    ' be a timedelta strictly between -timedelta(hours=24) and timedelt' +
    'a(hours=24).',
    'as|2024,7,4,1,59,0,0,1,dstnone|utc|2024-07-04T00:59:00+00:00 fold=' +
    '0',
    'as|2024,10,27,6,0,0,123456,0,Rule|Pacific|2024-10-27T03:00:00.1234' +
    '56-07:00 fold=0',
    'as|2024,3,31,12,59,5,0,0,bare|summer|!a tzinfo subclass must imple' +
    'ment utcoffset()',
    'as|2025,1,1,0,59,0,0,1,most|minus|!offset must be a timedelta stri' +
    'ctly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,4,7,1,59,5,0,1,tz:86399999999|summer|2024-04-06T03:59:05.0' +
    '00001+02:00 fold=0',
    'as|2024,3,10,12,0,5,0,0,NewYork|Lord|2024-03-11T03:00:05+11:00 fol' +
    'd=0',
    'as|2024,10,6,6,0,0,0,0,none|tz:-12345000006:it''s|2024-10-06T02:34' +
    ':14.999994-03:25:45.000006 fold=0',
    'as|2024,2,29,3,30,0,7000,0,most|Same|2024-02-28T11:31:00.007000+08' +
    ':00 fold=0',
    'as|2025,1,1,2,59,0,0,0,most|London|2024-12-31T03:00:00+00:00 fold=' +
    '0',
    'as|2024,10,27,1,0,0,0,1,Same|other|2024-10-26T12:00:00-05:00 fold=' +
    '0',
    'as|2024,11,3,1,59,0,123456,1,badst|East|2024-11-02T20:59:00.123456' +
    '-04:00 fold=0',
    'as|2024,10,27,7,30,0,123456,0,tz:20700000000|NewYork|2024-10-26T21' +
    ':45:00.123456-04:00 fold=0',
    'as|2024,10,27,1,0,0,7000,1,tz:0:Z|tz:-12345000006:it''s|2024-10-26' +
    'T21:34:15.006994-03:25:45.000006 fold=0',
    'as|2024,4,7,0,0,0,7000,0,Same|tz:-12345000006:it''s|2024-04-06T12:' +
    '34:15.006994-03:25:45.000006 fold=0',
    'as|2024,11,3,0,0,0,123456,0,tz:20700000000|flip|2024-11-02T19:15:0' +
    '0.123456+01:00 fold=0',
    'as|2024,10,6,1,0,0,123456,0,Lord|flip|2024-10-05T15:30:00.123456+0' +
    '1:00 fold=0',
    'as|2024,7,4,2,0,0,123456,1,East|utc|2024-07-04T06:00:00.123456+00:' +
    '00 fold=0',
    'as|2025,1,1,12,59,0,123456,0,minus|flip|!offset must be a timedelt' +
    'a strictly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,11,3,3,0,0,0,1,Rule|East|2024-11-03T03:00:00-05:00 fold=0',
    'as|2024,11,3,3,59,0,0,1,badst|tz:3600000000:CET|2024-11-03T03:59:0' +
    '0+01:00 fold=0',
    'as|2024,3,10,7,30,0,0,0,none|London|2024-03-10T07:30:00+00:00 fold' +
    '=0',
    'as|2025,1,1,23,59,0,0,1,utc|day|!offset must be a timedelta strict' +
    'ly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,7,4,6,0,0,0,0,East|bare|!a tzinfo subclass must implement ' +
    'utcoffset()',
    'as|2024,3,10,2,30,5,0,0,NewYork|Same|2024-03-10T15:30:05+08:00 fol' +
    'd=0',
    'as|2024,3,31,23,59,5,7000,1,tz:-86399999999|NewYork|2024-04-01T19:' +
    '59:05.006999-04:00 fold=0',
    'as|2024,3,31,23,59,0,0,0,Lord|most|2024-04-01T12:58:00+23:59 fold=' +
    '0',
    'as|2024,3,10,3,0,5,123456,0,plus|flip|2024-03-10T02:30:05.123456+0' +
    '1:00 fold=0',
    'as|2024,4,7,7,30,5,0,1,tz:0:Z|utc|2024-04-07T07:30:05+00:00 fold=0',
    'as|2024,3,31,6,0,5,7000,0,tz:0|Rule|2024-03-31T02:00:05.007000-04:' +
    '00 fold=0',
    'as|2024,3,31,1,59,0,0,0,dstnone|other|2024-03-30T19:59:00-05:00 fo' +
    'ld=0',
    'as|2025,1,1,0,59,0,0,0,badst|utc|2024-12-31T23:59:00+00:00 fold=0',
    'as|2024,11,3,1,0,5,0,0,Lord|Rule|2024-11-02T10:00:05-04:00 fold=0',
    'as|2024,4,7,7,59,0,0,0,badst|utc|2024-04-07T06:59:00+00:00 fold=0',
    'as|2025,1,1,6,59,0,123456,1,tz:0:Z|NewYork|2025-01-01T01:59:00.123' +
    '456-05:00 fold=0',
    'as|2024,10,27,0,0,0,123456,1,tz:3600000000|other|2024-10-26T18:00:' +
    '00.123456-05:00 fold=0',
    'as|2024,11,3,23,59,0,0,0,tz:86399999999|East|2024-11-02T19:59:00.0' +
    '00001-04:00 fold=0',
    'as|2024,7,4,2,30,0,7000,1,tz:-12345000006:it''s|other|2024-07-04T0' +
    '0:55:45.007006-05:00 fold=0',
    'as|2024,4,7,2,30,5,7000,0,tz:20700000000|flip|2024-04-06T21:45:05.' +
    '007000+01:00 fold=0',
    'as|2025,1,1,23,0,0,0,0,tz:-12345000006:it''s|Lord|2025-01-02T13:25' +
    ':45.000006+11:00 fold=0',
    'as|2024,3,10,0,0,0,0,1,bare|London|!a tzinfo subclass must impleme' +
    'nt utcoffset()',
    'as|2024,7,4,0,59,0,123456,0,bare|Same|!a tzinfo subclass must impl' +
    'ement utcoffset()',
    'as|2025,1,1,6,59,0,7000,0,tz:20700000000|Pacific|2024-12-31T17:14:' +
    '00.007000-08:00 fold=0',
    'as|2024,3,31,12,59,5,7000,0,tz:0:Z|utc|2024-03-31T12:59:05.007000+' +
    '00:00 fold=0',
    'as|2024,4,7,2,30,0,7000,1,dstnone|Same|2024-04-07T09:30:00.007000+' +
    '08:00 fold=0',
    'as|2024,11,3,1,59,0,123456,0,tz:86399999999|utc|2024-11-02T01:59:0' +
    '0.123457+00:00 fold=0',
    'as|2025,1,1,2,0,0,0,0,Rule|other|2025-01-01T02:00:00-05:00 fold=0',
    'as|2024,7,4,23,30,0,0,1,tz:3600000000:CET|flip|2024-07-04T23:30:00' +
    '+01:00 fold=0',
    'as|2024,7,4,1,0,0,0,1,East|tz:3600000000:CET|2024-07-04T06:00:00+0' +
    '1:00 fold=0',
    'as|2024,10,6,3,59,0,0,1,tz:86399999999|Same|2024-10-05T11:59:00.00' +
    '0001+08:00 fold=0',
    'as|2024,2,29,23,0,0,0,0,tz:86399999999|utc|2024-02-28T23:00:00.000' +
    '001+00:00 fold=0',
    'as|2024,10,27,2,30,0,0,0,dstnone|NewYork|2024-10-26T21:30:00-04:00' +
    ' fold=0',
    'as|2024,3,10,2,0,5,7000,1,minus|Rule|!offset must be a timedelta s' +
    'trictly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,11,3,23,0,0,0,0,London|East|2024-11-03T18:00:00-05:00 fold' +
    '=0',
    'as|2024,3,31,1,59,0,123456,1,Same|plus|2024-03-30T19:29:00.123456+' +
    '01:30 fold=0',
    'as|2024,11,3,2,30,0,0,1,none|Rule|2024-11-02T22:30:00-04:00 fold=0',
    'as|2024,10,27,0,0,0,0,0,London|utc|2024-10-26T23:00:00+00:00 fold=' +
    '0',
    'as|2024,7,4,3,59,5,0,0,badst|Pacific|2024-07-03T19:59:05-07:00 fol' +
    'd=0',
    'as|2024,2,29,12,0,5,123456,0,NewYork|tz:0|2024-02-29T17:00:05.1234' +
    '56+00:00 fold=0',
    'as|2024,7,4,1,59,0,0,1,Lord|tz:3600000000:CET|2024-07-03T16:29:00+' +
    '01:00 fold=0',
    'as|2024,4,7,3,59,0,123456,0,other|tz:-12345000006:it''s|2024-04-07' +
    'T05:33:15.123450-03:25:45.000006 fold=0',
    'as|2025,1,1,23,30,0,7000,0,flip|utc|2025-01-01T22:30:00.007000+00:' +
    '00 fold=0',
    'as|2024,2,29,6,0,0,0,0,tz:3600000000:CET|bare|!a tzinfo subclass m' +
    'ust implement utcoffset()',
    'as|2024,4,7,12,0,0,123456,1,none|London|2024-04-07T13:00:00.123456' +
    '+01:00 fold=0',
    'as|2024,4,7,7,0,0,0,0,most|plus|2024-04-06T08:31:00+01:30 fold=0',
    'as|2024,3,31,6,59,5,0,0,day|London|!offset must be a timedelta str' +
    'ictly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,4,7,0,0,5,7000,0,tz:0:Z|NewYork|2024-04-06T20:00:05.007000' +
    '-04:00 fold=0',
    'as|2024,3,10,6,59,5,0,0,later|London|2024-03-10T05:59:05+00:00 fol' +
    'd=0',
    'as|2024,11,3,6,30,0,123456,0,tz:20700000000|Rule|2024-11-02T20:45:' +
    '00.123456-04:00 fold=0',
    'as|2024,11,3,7,30,5,0,0,day|tz:3600000000:CET|!offset must be a ti' +
    'medelta strictly between -timedelta(hours=24) and timedelta(hours=' +
    '24).',
    'as|2024,4,7,2,0,0,0,1,tz:0:|tz:-12345000006:it''s|2024-04-06T22:34' +
    ':14.999994-03:25:45.000006 fold=0',
    'as|2024,7,4,7,0,0,123456,0,later|summer|2024-07-04T08:00:00.123456' +
    '+02:00 fold=0',
    'as|2024,3,10,3,30,5,123456,0,summer|none|!fromutc: non-None utcoff' +
    'set() result required',
    'as|2024,7,4,1,59,0,0,1,other|utc|2024-07-04T06:59:00+00:00 fold=0',
    'as|2024,3,31,2,30,0,7000,1,tz:0:|day|!offset must be a timedelta s' +
    'trictly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,3,31,3,0,5,0,0,plus|Pacific|2024-03-30T18:30:05-07:00 fold' +
    '=0',
    'as|2024,11,3,7,0,0,0,0,tz:3600000000|utc|2024-11-03T06:00:00+00:00' +
    ' fold=0',
    'as|2024,11,3,7,0,0,7000,0,tz:0|utc|2024-11-03T07:00:00.007000+00:0' +
    '0 fold=0',
    'as|2024,7,4,1,30,5,7000,1,London|tz:-12345000006:it''s|2024-07-03T' +
    '21:04:20.006994-03:25:45.000006 fold=0',
    'as|2024,4,7,7,30,0,0,1,NewYork|Lord|2024-04-07T22:00:00+10:30 fold' +
    '=0',
    'as|2024,2,29,12,30,0,0,1,later|NewYork|2024-02-29T06:30:00-05:00 f' +
    'old=0',
    'as|2024,4,7,2,0,0,7000,0,London|plus|2024-04-07T02:30:00.007000+01' +
    ':30 fold=0',
    'as|2024,4,7,12,0,0,0,1,tz:20700000000|other|2024-04-07T01:15:00-05' +
    ':00 fold=0',
    'as|2024,11,3,1,0,0,0,1,later|Rule|2024-11-02T20:00:00-04:00 fold=0',
    'as|2024,3,10,1,0,5,123456,0,bare|plus|!a tzinfo subclass must impl' +
    'ement utcoffset()',
    'as|2024,2,29,23,59,5,0,1,badst|tz:-12345000006:it''s|2024-02-29T19' +
    ':33:19.999994-03:25:45.000006 fold=0',
    'as|2024,7,4,2,30,0,0,1,Same|Same|2024-07-04T02:30:00+08:00 fold=1',
    'as|2024,7,4,2,59,0,0,0,badst|Rule|2024-07-03T21:59:00-04:00 fold=0',
    'as|2025,1,1,1,0,0,7000,1,tz:0:|Rule|2024-12-31T20:00:00.007000-05:' +
    '00 fold=0',
    'as|2024,10,27,1,30,0,7000,1,tz:3600000000|utc|2024-10-27T00:30:00.' +
    '007000+00:00 fold=0',
    'as|2024,10,6,7,59,0,123456,1,tz:-86399999999|most|2024-10-08T07:58' +
    ':00.123455+23:59 fold=0',
    'as|2024,10,27,1,0,5,0,0,Lord|Pacific|2024-10-26T07:00:05-07:00 fol' +
    'd=0',
    'as|2024,3,10,2,30,0,0,0,badst|East|2024-03-09T20:30:00-05:00 fold=' +
    '0',
    'as|2024,4,7,12,0,0,0,0,tz:0|tz:0:Z|2024-04-07T12:00:00+00:00 fold=' +
    '0',
    'as|2025,1,1,1,59,0,0,0,day|Pacific|!offset must be a timedelta str' +
    'ictly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,3,31,7,30,0,0,1,most|tz:-12345000006:it''s|2024-03-30T04:0' +
    '5:14.999994-03:25:45.000006 fold=0',
    'as|2024,11,3,6,30,0,0,1,Rule|utc|2024-11-03T11:30:00+00:00 fold=0',
    'as|2024,10,6,0,59,0,0,1,tz:0:|tz:-12345000006:it''s|2024-10-05T21:' +
    '33:14.999994-03:25:45.000006 fold=0',
    'as|2024,3,10,6,59,0,123456,1,flip|NewYork|2024-03-09T23:59:00.1234' +
    '56-05:00 fold=0',
    'as|2024,10,27,23,30,0,7000,0,tz:3600000000:CET|Same|2024-10-28T06:' +
    '30:00.007000+08:00 fold=0',
    'as|2024,2,29,7,59,5,7000,0,Lord|Pacific|2024-02-28T12:59:05.007000' +
    '-08:00 fold=0',
    'as|2024,3,10,3,59,0,0,1,tz:3600000000|Same|2024-03-10T10:59:00+08:' +
    '00 fold=0',
    'as|2024,10,6,12,0,5,0,1,NewYork|dstnone|!fromutc: non-None dst() r' +
    'esult required',
    'as|2024,2,29,7,0,0,0,0,London|Same|2024-02-29T15:00:00+08:00 fold=' +
    '0',
    'as|2024,7,4,7,59,0,0,0,day|tz:3600000000:CET|!offset must be a tim' +
    'edelta strictly between -timedelta(hours=24) and timedelta(hours=2' +
    '4).',
    'as|2024,4,7,2,30,5,123456,0,tz:0:|plus|2024-04-07T04:00:05.123456+' +
    '01:30 fold=0',
    'as|2024,7,4,1,59,5,0,1,NewYork|Lord|2024-07-04T16:29:05+10:30 fold' +
    '=0',
    'as|2024,11,3,1,30,0,0,0,tz:20700000000|London|2024-11-02T19:45:00+' +
    '00:00 fold=0',
    'as|2024,10,27,6,0,0,7000,0,dstnone|Same|2024-10-27T13:00:00.007000' +
    '+08:00 fold=0',
    'as|2024,10,27,23,30,0,0,1,tz:-12345000006:it''s|flip|2024-10-28T03' +
    ':55:45.000006+01:00 fold=0',
    'as|2024,7,4,0,0,0,0,1,tz:20700000000|most|2024-07-04T18:14:00+23:5' +
    '9 fold=0',
    'as|2024,7,4,2,59,0,0,0,tz:-12345000006:it''s|flip|2024-07-04T07:24' +
    ':45.000006+01:00 fold=0',
    'as|2024,10,27,1,30,0,0,0,tz:-86399999999|London|2024-10-28T01:29:5' +
    '9.999999+00:00 fold=0',
    'as|2024,10,6,23,30,5,7000,1,flip|London|2024-10-06T22:30:05.007000' +
    '+01:00 fold=0',
    'as|2024,11,3,1,30,0,7000,0,flip|tz:3600000000:CET|2024-11-03T01:30' +
    ':00.007000+01:00 fold=0',
    'as|2024,2,29,0,59,0,0,1,NewYork|Pacific|2024-02-28T21:59:00-08:00 ' +
    'fold=0',
    'as|2024,2,29,7,30,0,7000,0,London|Rule|2024-02-29T02:30:00.007000-' +
    '05:00 fold=0',
    'as|2024,3,31,7,30,0,7000,1,tz:3600000000:CET|Lord|2024-03-31T17:30' +
    ':00.007000+11:00 fold=0',
    'as|2024,11,3,7,0,0,0,0,bare|most|!a tzinfo subclass must implement' +
    ' utcoffset()',
    'as|2024,2,29,3,0,5,123456,1,summer|plus|2024-02-29T02:30:05.123456' +
    '+01:30 fold=0',
    'as|2024,7,4,0,0,0,123456,1,tz:0:|East|2024-07-03T20:00:00.123456-0' +
    '4:00 fold=0',
    'as|2024,3,31,12,0,0,7000,1,tz:-86399999999|Pacific|2024-04-01T05:0' +
    '0:00.006999-07:00 fold=0',
    'as|2024,3,31,3,59,0,7000,1,London|NewYork|2024-03-30T22:59:00.0070' +
    '00-04:00 fold=0',
    'as|2024,4,7,12,0,0,123456,1,summer|Rule|2024-04-07T06:00:00.123456' +
    '-04:00 fold=0',
    'as|2024,4,7,23,30,0,123456,0,Pacific|Same|2024-04-08T14:30:00.1234' +
    '56+08:00 fold=0',
    'as|2024,10,6,7,0,0,0,1,later|Same|2024-10-06T14:00:00+08:00 fold=0',
    'as|2024,2,29,2,59,0,123456,0,plus|most|2024-03-01T01:28:00.123456+' +
    '23:59 fold=0',
    'as|2024,3,31,7,0,0,123456,0,minus|other|!offset must be a timedelt' +
    'a strictly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,2,29,23,59,5,0,1,tz:0:|utc|2024-02-29T23:59:05+00:00 fold=' +
    '0',
    'as|2024,4,7,23,30,0,123456,0,badst|tz:3600000000|2024-04-07T23:30:' +
    '00.123456+01:00 fold=0',
    'as|2025,1,1,7,0,5,123456,0,day|London|!offset must be a timedelta ' +
    'strictly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,3,31,3,0,0,7000,1,tz:0|other|2024-03-30T22:00:00.007000-05' +
    ':00 fold=0',
    'as|2024,7,4,6,30,0,7000,1,tz:3600000000:CET|tz:3600000000:CET|2024' +
    '-07-04T06:30:00.007000+01:00 fold=1',
    'as|2024,11,3,7,30,0,7000,0,tz:20700000000|badst|!offset must be a ' +
    'timedelta strictly between -timedelta(hours=24) and timedelta(hour' +
    's=24).',
    'as|2025,1,1,2,30,0,0,1,other|Rule|2025-01-01T02:30:00-05:00 fold=0',
    'as|2024,10,6,3,30,5,7000,0,tz:86399999999|tz:-12345000006:it''s|20' +
    '24-10-05T00:04:20.006995-03:25:45.000006 fold=0',
    'as|2025,1,1,1,30,0,123456,1,tz:0|dstnone|!fromutc: non-None dst() ' +
    'result required',
    'as|2024,3,10,1,59,5,0,1,East|tz:3600000000:CET|2024-03-10T07:59:05' +
    '+01:00 fold=0',
    'as|2024,3,31,2,59,0,0,0,minus|tz:3600000000:CET|!offset must be a ' +
    'timedelta strictly between -timedelta(hours=24) and timedelta(hour' +
    's=24).',
    'as|2024,10,27,2,59,0,0,1,summer|Pacific|2024-10-26T17:59:00-07:00 ' +
    'fold=0',
    'as|2024,2,29,2,59,0,7000,1,summer|other|2024-02-28T19:59:00.007000' +
    '-05:00 fold=0',
    'as|2024,7,4,1,30,0,0,0,London|London|2024-07-04T01:30:00+01:00 fol' +
    'd=0',
    'as|2024,2,29,1,30,5,0,0,plus|plus|2024-02-29T01:30:05+01:30 fold=0',
    'as|2025,1,1,7,59,0,0,0,tz:-86399999999|summer|2025-01-02T09:58:59.' +
    '999999+02:00 fold=0',
    'as|2025,1,1,0,0,0,0,1,tz:0|Pacific|2024-12-31T16:00:00-08:00 fold=' +
    '0',
    'as|2024,3,31,3,59,0,0,0,other|East|2024-03-31T04:59:00-04:00 fold=' +
    '0',
    'as|2025,1,1,1,0,0,0,0,bare|other|!a tzinfo subclass must implement' +
    ' utcoffset()',
    'as|2024,11,3,3,0,0,123456,1,most|minus|!offset must be a timedelta' +
    ' strictly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,10,27,2,30,0,0,0,Rule|most|2024-10-28T06:29:00+23:59 fold=' +
    '0',
    'as|2024,2,29,1,59,0,0,0,tz:3600000000|tz:3600000000:CET|2024-02-29' +
    'T01:59:00+01:00 fold=0',
    'as|2024,4,7,3,59,0,0,1,London|day|!offset must be a timedelta stri' +
    'ctly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,7,4,2,30,0,0,0,badst|NewYork|2024-07-03T21:30:00-04:00 fol' +
    'd=0',
    'as|2024,3,31,1,59,0,123456,0,Same|flip|2024-03-30T18:59:00.123456+' +
    '01:00 fold=0',
    'as|2024,3,31,7,0,0,0,0,badst|flip|2024-03-31T07:00:00+01:00 fold=0',
    'as|2024,10,27,23,59,0,0,0,badst|London|2024-10-27T22:59:00+00:00 f' +
    'old=0',
    'as|2024,11,3,0,0,5,0,0,utc|NewYork|2024-11-02T20:00:05-04:00 fold=' +
    '0',
    'as|2025,1,1,1,0,0,123456,0,Pacific|NewYork|2025-01-01T04:00:00.123' +
    '456-05:00 fold=0',
    'as|2024,4,7,12,30,5,0,0,Rule|NewYork|2024-04-07T12:30:05-04:00 fol' +
    'd=0',
    'as|2025,1,1,1,59,5,123456,0,day|East|!offset must be a timedelta s' +
    'trictly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,10,6,12,30,0,0,1,tz:-12345000006:it''s|tz:3600000000:CET|2' +
    '024-10-06T16:55:45.000006+01:00 fold=0',
    'as|2024,11,3,1,30,0,123456,0,badst|Lord|2024-11-03T11:30:00.123456' +
    '+11:00 fold=0',
    'as|2024,10,6,0,59,0,0,0,Lord|utc|2024-10-05T14:29:00+00:00 fold=0',
    'as|2024,3,31,3,30,5,0,0,minus|tz:0:Z|!offset must be a timedelta s' +
    'trictly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,11,3,2,0,5,0,0,tz:0|Lord|2024-11-03T13:00:05+11:00 fold=0',
    'as|2024,2,29,0,0,5,0,0,other|tz:3600000000:CET|2024-02-29T06:00:05' +
    '+01:00 fold=0',
    'as|2024,7,4,2,59,0,123456,0,Pacific|tz:-12345000006:it''s|2024-07-' +
    '04T06:33:15.123450-03:25:45.000006 fold=0',
    'as|2024,3,10,1,59,0,0,1,Pacific|summer|2024-03-10T11:59:00+02:00 f' +
    'old=0',
    'as|2024,11,3,2,0,0,0,0,dstnone|Lord|2024-11-03T12:00:00+11:00 fold' +
    '=0',
    'as|2024,3,10,1,30,0,123456,0,Rule|Pacific|2024-03-09T22:30:00.1234' +
    '56-08:00 fold=0',
    'as|2024,3,31,1,0,0,7000,0,tz:-86399999999|London|2024-04-01T02:00:' +
    '00.006999+01:00 fold=0',
    'as|2024,11,3,0,30,0,7000,0,Same|Pacific|2024-11-02T09:30:00.007000' +
    '-07:00 fold=0',
    'as|2024,3,10,1,59,0,123456,1,tz:0:Z|London|2024-03-10T01:59:00.123' +
    '456+00:00 fold=0',
    'as|2024,3,31,2,59,0,0,0,utc|summer|2024-03-31T04:59:00+02:00 fold=' +
    '0',
    'as|2024,7,4,12,59,5,123456,1,London|summer|2024-07-04T13:59:05.123' +
    '456+02:00 fold=0',
    'as|2024,7,4,12,59,0,7000,0,tz:86399999999|Pacific|2024-07-03T05:59' +
    ':00.007001-07:00 fold=0',
    'as|2024,10,6,23,59,0,123456,0,Pacific|other|2024-10-07T01:59:00.12' +
    '3456-05:00 fold=0',
    'as|2024,11,3,2,30,5,123456,1,plus|East|2024-11-02T21:00:05.123456-' +
    '04:00 fold=0',
    'as|2024,7,4,2,59,0,7000,0,dstnone|plus|2024-07-04T03:29:00.007000+' +
    '01:30 fold=0',
    'as|2024,11,3,6,30,5,7000,1,Rule|Lord|2024-11-03T22:30:05.007000+11' +
    ':00 fold=0',
    'as|2024,4,7,1,59,0,7000,0,badst|London|2024-04-07T01:59:00.007000+' +
    '01:00 fold=0',
    'as|2024,3,31,12,59,0,0,1,flip|summer|2024-03-31T12:59:00+02:00 fol' +
    'd=0',
    'as|2024,2,29,7,59,0,7000,0,Rule|summer|2024-02-29T14:59:00.007000+' +
    '02:00 fold=0',
    'as|2024,4,7,23,0,5,0,1,London|none|!fromutc: non-None utcoffset() ' +
    'result required',
    'as|2024,2,29,7,59,0,7000,0,tz:3600000000|Rule|2024-02-29T01:59:00.' +
    '007000-05:00 fold=0',
    'as|2024,3,10,0,0,0,0,0,Same|Rule|2024-03-09T11:00:00-05:00 fold=0',
    'as|2025,1,1,12,59,5,7000,0,tz:0:Z|utc|2025-01-01T12:59:05.007000+0' +
    '0:00 fold=0',
    'as|2024,11,3,1,59,0,0,1,none|London|2024-11-03T01:59:00+00:00 fold' +
    '=0',
    'as|2024,10,27,12,30,5,7000,0,badst|Pacific|2024-10-27T04:30:05.007' +
    '000-07:00 fold=0',
    'as|2025,1,1,0,0,5,0,1,tz:3600000000|London|2024-12-31T23:00:05+00:' +
    '00 fold=0',
    'as|2024,7,4,7,0,0,0,1,most|Pacific|2024-07-03T00:01:00-07:00 fold=' +
    '0',
    'as|2024,3,10,6,30,0,0,1,plus|NewYork|2024-03-10T00:00:00-05:00 fol' +
    'd=0',
    'as|2024,2,29,1,30,5,0,0,tz:0:Z|utc|2024-02-29T01:30:05+00:00 fold=' +
    '0',
    'as|2024,10,27,12,30,0,7000,1,flip|tz:-12345000006:it''s|2024-10-27' +
    'T07:04:15.006994-03:25:45.000006 fold=0',
    'as|2024,11,3,7,0,0,0,1,none|other|2024-11-03T02:00:00-05:00 fold=0',
    'as|2024,3,31,0,59,0,7000,0,tz:86399999999|Lord|2024-03-30T11:59:00' +
    '.007001+11:00 fold=0',
    'as|2024,10,27,1,0,5,7000,0,most|flip|2024-10-26T02:01:05.007000+01' +
    ':00 fold=0',
    'as|2024,4,7,1,30,5,7000,1,day|most|!offset must be a timedelta str' +
    'ictly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,4,7,2,0,0,7000,0,tz:0|London|2024-04-07T03:00:00.007000+01' +
    ':00 fold=0',
    'as|2024,10,27,12,0,5,0,1,Pacific|NewYork|2024-10-27T15:00:05-04:00' +
    ' fold=0',
    'as|2024,2,29,2,59,5,0,0,tz:20700000000|tz:3600000000:CET|2024-02-2' +
    '8T22:14:05+01:00 fold=0',
    'as|2024,3,10,7,0,0,7000,0,tz:20700000000|utc|2024-03-10T01:15:00.0' +
    '07000+00:00 fold=0',
    'as|2024,2,29,1,0,0,7000,1,NewYork|other|2024-02-29T01:00:00.007000' +
    '-05:00 fold=0',
    'as|2024,11,3,1,59,0,0,0,Rule|summer|2024-11-03T07:59:00+02:00 fold' +
    '=0',
    'as|2024,10,6,2,30,5,0,1,tz:-86399999999|Rule|2024-10-06T22:30:04.9' +
    '99999-04:00 fold=0',
    'as|2024,10,27,23,59,5,7000,0,flip|NewYork|2024-10-27T18:59:05.0070' +
    '00-04:00 fold=0',
    'as|2024,3,10,12,30,5,0,1,tz:3600000000|summer|2024-03-10T13:30:05+' +
    '02:00 fold=0',
    'as|2024,10,27,23,0,0,123456,1,tz:3600000000:CET|NewYork|2024-10-27' +
    'T18:00:00.123456-04:00 fold=0',
    'as|2024,10,27,23,0,0,0,0,tz:3600000000|summer|2024-10-28T00:00:00+' +
    '02:00 fold=0',
    'as|2024,10,27,1,0,0,0,1,tz:-86399999999|NewYork|2024-10-27T20:59:5' +
    '9.999999-04:00 fold=0',
    'as|2024,10,6,2,59,0,0,0,none|utc|2024-10-06T02:59:00+00:00 fold=0',
    'as|2024,4,7,7,30,0,0,1,tz:0|most|2024-04-08T07:29:00+23:59 fold=0',
    'as|2024,3,31,23,30,0,0,0,none|other|2024-03-31T18:30:00-05:00 fold' +
    '=0',
    'as|2024,11,3,1,0,5,123456,1,East|tz:-12345000006:it''s|2024-11-03T' +
    '02:34:20.123450-03:25:45.000006 fold=0',
    'as|2024,3,31,1,0,5,0,1,minus|flip|!offset must be a timedelta stri' +
    'ctly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,10,6,12,30,5,0,1,tz:20700000000|plus|2024-10-06T08:15:05+0' +
    '1:30 fold=0',
    'as|2024,10,6,23,59,0,123456,1,minus|Rule|!offset must be a timedel' +
    'ta strictly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,11,3,23,30,0,0,1,day|utc|!offset must be a timedelta stric' +
    'tly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,10,27,3,59,5,0,1,none|Pacific|2024-10-26T20:59:05-07:00 fo' +
    'ld=0',
    'as|2024,11,3,23,30,0,0,0,Rule|London|2024-11-04T04:30:00+00:00 fol' +
    'd=0',
    'as|2025,1,1,6,59,0,0,0,tz:-12345000006:it''s|Same|2025-01-01T18:24' +
    ':45.000006+08:00 fold=0',
    'as|2024,7,4,0,59,5,123456,1,dstnone|Rule|2024-07-03T19:59:05.12345' +
    '6-04:00 fold=0',
    'as|2024,2,29,3,0,0,0,0,most|London|2024-02-28T03:01:00+00:00 fold=' +
    '0',
    'as|2024,3,10,12,59,5,0,0,London|tz:0:Z|2024-03-10T12:59:05+00:00 f' +
    'old=0',
    'as|2024,10,6,2,0,0,123456,0,none|utc|2024-10-06T02:00:00.123456+00' +
    ':00 fold=0',
    'as|2024,10,27,2,30,0,123456,0,tz:3600000000|badst|!offset must be ' +
    'a timedelta strictly between -timedelta(hours=24) and timedelta(ho' +
    'urs=24).',
    'as|2024,4,7,1,30,0,123456,1,tz:0|NewYork|2024-04-06T21:30:00.12345' +
    '6-04:00 fold=0',
    'as|2024,4,7,6,59,5,7000,0,tz:20700000000|NewYork|2024-04-06T21:14:' +
    '05.007000-04:00 fold=0',
    'as|2024,4,7,7,59,0,7000,0,bare|London|!a tzinfo subclass must impl' +
    'ement utcoffset()',
    'as|2024,4,7,1,0,0,7000,0,tz:3600000000|London|2024-04-07T01:00:00.' +
    '007000+01:00 fold=0',
    'as|2024,11,3,2,59,0,0,1,later|London|2024-11-03T01:59:00+00:00 fol' +
    'd=0',
    'as|2024,3,31,7,59,0,0,1,London|tz:-12345000006:it''s|2024-03-31T03' +
    ':33:14.999994-03:25:45.000006 fold=0',
    'as|2024,3,10,12,30,5,7000,1,Same|plus|2024-03-10T06:00:05.007000+0' +
    '1:30 fold=0',
    'as|2025,1,1,6,0,0,0,0,tz:-86399999999|other|2025-01-02T00:59:59.99' +
    '9999-05:00 fold=0',
    'as|2025,1,1,2,30,5,7000,0,most|dstnone|!fromutc: non-None dst() re' +
    'sult required',
    'as|2024,10,27,3,0,0,123456,0,tz:0:Z|Lord|2024-10-27T14:00:00.12345' +
    '6+11:00 fold=0',
    'as|2024,4,7,1,30,0,0,1,most|East|2024-04-05T21:31:00-04:00 fold=0',
    'as|2024,10,27,6,0,0,7000,0,none|tz:-12345000006:it''s|2024-10-27T0' +
    '2:34:15.006994-03:25:45.000006 fold=0',
    'as|2024,7,4,23,59,0,0,1,Lord|summer|2024-07-04T15:29:00+02:00 fold' +
    '=0',
    'as|2025,1,1,23,0,5,0,1,other|summer|2025-01-02T06:00:05+02:00 fold' +
    '=0',
    'as|2024,3,10,1,30,0,0,1,none|Same|2024-03-10T09:30:00+08:00 fold=0',
    'as|2024,11,3,6,30,0,0,0,none|tz:-12345000006:it''s|2024-11-03T03:0' +
    '4:14.999994-03:25:45.000006 fold=0',
    'as|2025,1,1,23,30,5,0,1,utc|NewYork|2025-01-01T18:30:05-05:00 fold' +
    '=0',
    'as|2024,2,29,2,0,0,0,0,Pacific|utc|2024-02-29T10:00:00+00:00 fold=' +
    '0',
    'as|2024,7,4,1,59,0,7000,0,bare|minus|!a tzinfo subclass must imple' +
    'ment utcoffset()',
    'as|2024,11,3,0,59,0,123456,1,tz:-12345000006:it''s|tz:3600000000:C' +
    'ET|2024-11-03T05:24:45.123462+01:00 fold=0',
    'as|2024,7,4,3,0,0,7000,0,other|tz:3600000000:CET|2024-07-04T09:00:' +
    '00.007000+01:00 fold=0',
    'as|2024,10,6,23,59,0,7000,0,tz:86399999999|Same|2024-10-06T07:59:0' +
    '0.007001+08:00 fold=0',
    'as|2024,7,4,2,0,0,0,1,none|NewYork|2024-07-03T22:00:00-04:00 fold=' +
    '0',
    'as|2024,10,27,2,0,5,0,0,tz:86399999999|other|2024-10-25T21:00:05.0' +
    '00001-05:00 fold=0',
    'as|2024,3,31,12,0,5,0,1,badst|tz:20700000000|2024-03-31T16:45:05+0' +
    '5:45 fold=0',
    'as|2024,2,29,3,0,0,123456,1,Rule|tz:20700000000|2024-02-29T13:45:0' +
    '0.123456+05:45 fold=0',
    'as|2024,3,10,7,0,0,123456,0,tz:-86399999999|tz:-86399999999|2024-0' +
    '3-10T07:00:00.123456-23:59:59.999999 fold=0',
    'as|2024,3,10,0,59,5,0,0,tz:0:|plus|2024-03-10T02:29:05+01:30 fold=' +
    '0',
    'as|2024,7,4,2,30,0,7000,1,dstnone|tz:3600000000:CET|2024-07-04T02:' +
    '30:00.007000+01:00 fold=0',
    'as|2024,11,3,1,30,0,123456,1,bare|utc|!a tzinfo subclass must impl' +
    'ement utcoffset()',
    'as|2024,4,7,1,59,5,0,0,Pacific|London|2024-04-07T09:59:05+01:00 fo' +
    'ld=0',
    'as|2024,3,10,3,0,5,7000,0,Rule|other|2024-03-10T02:00:05.007000-05' +
    ':00 fold=0',
    'as|2024,7,4,23,0,0,123456,0,tz:-12345000006:it''s|flip|2024-07-05T' +
    '03:25:45.123462+01:00 fold=0',
    'as|2024,4,7,6,0,0,0,0,day|Rule|!offset must be a timedelta strictl' +
    'y between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,2,29,0,30,0,7000,1,Rule|tz:-12345000006:it''s|2024-02-29T0' +
    '2:04:15.006994-03:25:45.000006 fold=0',
    'as|2024,3,10,6,30,0,0,0,Same|dstnone|!fromutc: non-None dst() resu' +
    'lt required',
    'as|2024,11,3,2,59,0,0,1,tz:-12345000006:it''s|tz:-12345000006:it''' +
    's|2024-11-03T02:59:00-03:25:45.000006 fold=1',
    'as|2024,3,10,1,59,5,0,1,Rule|plus|2024-03-10T08:29:05+01:30 fold=0',
    'as|2024,3,10,1,30,0,123456,1,tz:-12345000006:it''s|Rule|2024-03-09' +
    'T23:55:45.123462-05:00 fold=0',
    'as|2025,1,1,2,0,0,0,1,tz:3600000000|dstnone|!fromutc: non-None dst' +
    '() result required',
    'as|2024,2,29,12,59,0,0,1,Pacific|most|2024-03-01T20:58:00+23:59 fo' +
    'ld=0',
    'as|2024,3,31,0,59,5,0,0,tz:86399999999|tz:-12345000006:it''s|2024-' +
    '03-29T21:33:19.999995-03:25:45.000006 fold=0',
    'as|2024,2,29,3,0,0,0,1,NewYork|tz:3600000000:CET|2024-02-29T09:00:' +
    '00+01:00 fold=0',
    'as|2024,10,6,1,0,0,123456,1,London|Pacific|2024-10-05T17:00:00.123' +
    '456-07:00 fold=0',
    'as|2024,4,7,12,59,0,0,1,tz:3600000000:CET|summer|2024-04-07T13:59:' +
    '00+02:00 fold=0',
    'as|2024,10,6,7,0,5,0,0,NewYork|flip|2024-10-06T12:00:05+01:00 fold' +
    '=0',
    'as|2024,3,31,23,59,0,0,1,tz:0|Rule|2024-03-31T19:59:00-04:00 fold=' +
    '0',
    'as|2024,3,10,3,0,0,123456,1,tz:3600000000|Pacific|2024-03-09T18:00' +
    ':00.123456-08:00 fold=0',
    'as|2024,2,29,3,59,0,7000,1,Pacific|NewYork|2024-02-29T06:59:00.007' +
    '000-05:00 fold=0',
    'as|2024,3,31,0,59,0,0,1,Pacific|plus|2024-03-31T09:29:00+01:30 fol' +
    'd=0',
    'as|2024,11,3,1,30,0,0,1,plus|utc|2024-11-03T00:00:00+00:00 fold=0',
    'as|2024,10,27,12,30,0,0,1,other|plus|2024-10-27T19:00:00+01:30 fol' +
    'd=0',
    'as|2024,10,27,1,0,0,123456,0,utc|Lord|2024-10-27T12:00:00.123456+1' +
    '1:00 fold=0',
    'as|2024,2,29,3,59,0,123456,1,tz:-12345000006:it''s|most|2024-03-01' +
    'T07:23:45.123462+23:59 fold=0',
    'as|2024,10,27,1,0,5,0,0,London|Rule|2024-10-26T20:00:05-04:00 fold' +
    '=0',
    'as|2024,3,10,23,30,0,0,1,bare|Rule|!a tzinfo subclass must impleme' +
    'nt utcoffset()',
    'as|2024,3,31,12,0,0,123456,0,later|tz:86399999999|2024-04-01T11:00' +
    ':00.123455+23:59:59.999999 fold=0',
    'as|2025,1,1,12,0,0,0,1,NewYork|Pacific|2025-01-01T09:00:00-08:00 f' +
    'old=0',
    'as|2025,1,1,0,59,0,0,1,tz:0:Z|other|2024-12-31T19:59:00-05:00 fold' +
    '=0',
    'as|2024,3,10,2,30,5,7000,1,London|utc|2024-03-10T02:30:05.007000+0' +
    '0:00 fold=0',
    'as|2024,3,10,2,30,5,0,1,later|NewYork|2024-03-09T20:30:05-05:00 fo' +
    'ld=0',
    'as|2024,10,6,7,59,0,0,0,summer|plus|2024-10-06T07:29:00+01:30 fold' +
    '=0',
    'as|2024,11,3,1,30,0,0,1,NewYork|tz:3600000000:CET|2024-11-03T07:30' +
    ':00+01:00 fold=0',
    'as|2024,11,3,0,0,5,0,0,other|tz:3600000000|2024-11-03T06:00:05+01:' +
    '00 fold=0',
    'as|2024,3,31,3,30,5,123456,1,tz:86399999999|London|2024-03-30T03:3' +
    '0:05.123457+00:00 fold=0',
    'as|2024,7,4,6,0,5,0,1,tz:-86399999999|NewYork|2024-07-05T02:00:04.' +
    '999999-04:00 fold=0',
    'as|2025,1,1,1,0,0,7000,1,tz:3600000000|Pacific|2024-12-31T16:00:00' +
    '.007000-08:00 fold=0',
    'as|2025,1,1,0,0,0,123456,1,tz:0:|East|2024-12-31T19:00:00.123456-0' +
    '5:00 fold=0',
    'as|2024,2,29,6,59,5,0,1,summer|tz:3600000000:CET|2024-02-29T05:59:' +
    '05+01:00 fold=0',
    'as|2024,10,6,12,59,0,0,1,Lord|East|2024-10-05T21:59:00-04:00 fold=' +
    '0',
    'as|2024,11,3,2,59,0,123456,0,tz:20700000000|Pacific|2024-11-02T14:' +
    '14:00.123456-07:00 fold=0',
    'as|2024,3,10,12,59,0,0,1,day|NewYork|!offset must be a timedelta s' +
    'trictly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,11,3,12,30,0,123456,1,utc|other|2024-11-03T07:30:00.123456' +
    '-05:00 fold=0',
    'as|2024,11,3,6,59,0,0,0,tz:0:Z|badst|!offset must be a timedelta s' +
    'trictly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,11,3,0,0,0,0,0,Same|Pacific|2024-11-02T09:00:00-07:00 fold' +
    '=0',
    'as|2024,10,6,2,0,5,0,0,summer|tz:3600000000:CET|2024-10-06T01:00:0' +
    '5+01:00 fold=0',
    'as|2024,3,31,2,30,0,0,0,tz:-12345000006:it''s|summer|2024-03-31T07' +
    ':55:45.000006+02:00 fold=0',
    'as|2024,4,7,0,0,5,123456,0,Lord|East|2024-04-06T09:00:05.123456-04' +
    ':00 fold=0',
    'as|2024,10,6,7,59,5,0,1,tz:-12345000006:it''s|plus|2024-10-06T12:5' +
    '4:50.000006+01:30 fold=0',
    'as|2024,4,7,23,30,5,0,1,plus|tz:3600000000:CET|2024-04-07T23:00:05' +
    '+01:00 fold=0',
    'as|2024,10,6,3,0,0,0,1,tz:3600000000|Lord|2024-10-06T13:00:00+11:0' +
    '0 fold=0',
    'as|2024,3,10,0,59,5,0,0,later|Rule|2024-03-09T18:59:05-05:00 fold=' +
    '0',
    'as|2025,1,1,2,0,0,123456,0,tz:86399999999|other|2024-12-30T21:00:0' +
    '0.123457-05:00 fold=0',
    'as|2024,2,29,2,59,0,0,1,badst|bare|!a tzinfo subclass must impleme' +
    'nt utcoffset()',
    'as|2024,4,7,1,0,0,7000,1,tz:0:|other|2024-04-06T20:00:00.007000-05' +
    ':00 fold=0',
    'as|2024,11,3,6,30,0,0,0,East|plus|2024-11-03T13:00:00+01:30 fold=0',
    'as|2024,3,31,6,59,0,0,1,minus|other|!offset must be a timedelta st' +
    'rictly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,4,7,12,30,5,0,1,Rule|most|2024-04-08T16:29:05+23:59 fold=0',
    'as|2024,3,31,1,0,0,123456,1,Pacific|Pacific|2024-03-31T01:00:00.12' +
    '3456-07:00 fold=1',
    'as|2024,2,29,0,0,5,0,1,Lord|plus|2024-02-28T14:30:05+01:30 fold=0',
    'as|2024,3,31,23,59,0,7000,0,Lord|plus|2024-03-31T14:29:00.007000+0' +
    '1:30 fold=0',
    'as|2024,11,3,1,59,0,123456,1,tz:0:Z|summer|2024-11-03T03:59:00.123' +
    '456+02:00 fold=0',
    'as|2024,7,4,6,0,0,0,0,none|Lord|2024-07-04T16:30:00+10:30 fold=0',
    'as|2024,10,27,1,0,5,123456,0,tz:3600000000|none|!fromutc: non-None' +
    ' utcoffset() result required',
    'as|2024,10,27,2,30,5,0,0,Same|Rule|2024-10-26T14:30:05-04:00 fold=' +
    '0',
    'as|2024,10,27,6,30,5,123456,1,plus|London|2024-10-27T05:00:05.1234' +
    '56+00:00 fold=0',
    'as|2024,10,6,0,59,5,123456,0,tz:-86399999999|tz:-12345000006:it''s' +
    '|2024-10-06T21:33:20.123449-03:25:45.000006 fold=0',
    'as|2024,10,6,2,30,5,0,0,tz:3600000000:CET|London|2024-10-06T02:30:' +
    '05+01:00 fold=0',
    'as|2024,3,31,2,30,5,0,0,Lord|NewYork|2024-03-30T11:30:05-04:00 fol' +
    'd=0',
    'as|2024,11,3,12,30,0,123456,0,London|utc|2024-11-03T12:30:00.12345' +
    '6+00:00 fold=0',
    'as|2024,3,10,7,30,5,7000,0,none|tz:3600000000:CET|2024-03-10T08:30' +
    ':05.007000+01:00 fold=0',
    'as|2024,11,3,6,0,0,0,0,day|other|!offset must be a timedelta stric' +
    'tly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,3,10,23,59,0,0,0,Same|flip|2024-03-10T16:59:00+01:00 fold=' +
    '0',
    'as|2024,10,6,2,59,0,0,0,tz:0:Z|Rule|2024-10-05T22:59:00-04:00 fold' +
    '=0',
    'as|2024,4,7,12,0,0,0,1,East|East|2024-04-07T12:00:00-04:00 fold=1',
    'as|2024,11,3,1,0,0,123456,0,later|Same|2024-11-03T08:00:00.123456+' +
    '08:00 fold=0',
    'as|2024,4,7,3,30,0,0,0,NewYork|plus|2024-04-07T09:00:00+01:30 fold' +
    '=0',
    'as|2024,7,4,23,59,5,0,0,tz:20700000000|most|2024-07-05T18:13:05+23' +
    ':59 fold=0',
    'as|2024,4,7,6,59,5,0,1,Pacific|tz:-12345000006:it''s|2024-04-07T10' +
    ':33:19.999994-03:25:45.000006 fold=0',
    'as|2025,1,1,1,59,5,0,0,Same|Rule|2024-12-31T12:59:05-05:00 fold=0',
    'as|2025,1,1,3,30,0,0,0,Pacific|flip|2025-01-01T12:30:00+01:00 fold' +
    '=0',
    'as|2024,10,27,12,59,5,0,0,tz:0:Z|tz:-86399999999|2024-10-26T12:59:' +
    '05.000001-23:59:59.999999 fold=0',
    'as|2025,1,1,3,0,0,0,1,day|plus|!offset must be a timedelta strictl' +
    'y between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,10,6,1,59,0,0,1,day|flip|!offset must be a timedelta stric' +
    'tly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,10,27,1,59,5,0,0,none|plus|2024-10-27T03:29:05+01:30 fold=' +
    '0',
    'as|2024,11,3,2,59,5,0,0,tz:-12345000006:it''s|London|2024-11-03T06' +
    ':24:50.000006+00:00 fold=0',
    'as|2024,11,3,2,0,0,7000,1,none|London|2024-11-03T02:00:00.007000+0' +
    '0:00 fold=0',
    'as|2024,4,7,2,30,0,0,1,badst|tz:20700000000|2024-04-07T07:15:00+05' +
    ':45 fold=0',
    'as|2024,4,7,2,59,5,0,1,tz:3600000000|Rule|2024-04-06T21:59:05-04:0' +
    '0 fold=0',
    'as|2024,2,29,1,0,5,0,0,Same|tz:-12345000006:it''s|2024-02-28T13:34' +
    ':19.999994-03:25:45.000006 fold=0',
    'as|2024,4,7,3,0,0,0,0,Lord|Same|2024-04-07T00:30:00+08:00 fold=0',
    'as|2024,10,6,1,30,0,0,1,badst|most|2024-10-07T00:29:00+23:59 fold=' +
    '0',
    'as|2024,4,7,1,59,5,0,0,none|plus|2024-04-07T03:29:05+01:30 fold=0',
    'as|2024,11,3,2,30,5,0,1,minus|tz:3600000000:CET|!offset must be a ' +
    'timedelta strictly between -timedelta(hours=24) and timedelta(hour' +
    's=24).',
    'as|2024,2,29,2,30,5,7000,1,summer|dstnone|!fromutc: non-None dst()' +
    ' result required',
    'as|2024,4,7,0,59,5,123456,1,tz:3600000000|Same|2024-04-07T07:59:05' +
    '.123456+08:00 fold=0',
    'as|2024,3,10,1,59,0,0,0,utc|tz:0|2024-03-10T01:59:00+00:00 fold=0',
    'as|2024,2,29,7,59,5,0,1,flip|flip|2024-02-29T07:59:05+02:00 fold=1',
    'as|2024,10,27,7,30,0,0,0,tz:0:|flip|2024-10-27T08:30:00+01:00 fold' +
    '=0',
    'as|2024,10,27,3,59,0,0,0,dstnone|summer|2024-10-27T04:59:00+02:00 ' +
    'fold=0',
    'as|2024,10,6,2,0,0,0,1,day|dstnone|!offset must be a timedelta str' +
    'ictly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,3,31,1,0,0,123456,1,Same|Same|2024-03-31T01:00:00.123456+0' +
    '8:00 fold=1',
    'as|2024,7,4,23,30,5,123456,0,NewYork|tz:-12345000006:it''s|2024-07' +
    '-05T00:04:20.123450-03:25:45.000006 fold=0',
    'as|2024,10,27,23,30,0,0,0,other|tz:3600000000:CET|2024-10-28T05:30' +
    ':00+01:00 fold=0',
    'as|2024,11,3,0,30,0,0,1,summer|tz:3600000000:CET|2024-11-02T23:30:' +
    '00+01:00 fold=0',
    'as|2024,11,3,12,30,0,0,0,day|London|!offset must be a timedelta st' +
    'rictly between -timedelta(hours=24) and timedelta(hours=24).',
    'as|2024,3,31,12,30,5,0,0,Pacific|tz:-12345000006:it''s|2024-03-31T' +
    '16:04:19.999994-03:25:45.000006 fold=0',
    'as|2024,7,4,1,59,0,0,0,East|tz:3600000000:CET|2024-07-04T06:59:00+' +
    '01:00 fold=0',
    'as|2024,3,31,7,59,0,0,0,other|tz:20700000000|2024-03-31T18:44:00+0' +
    '5:45 fold=0',
    'as|2024,2,29,12,59,0,7000,1,tz:3600000000|London|2024-02-29T11:59:' +
    '00.007000+00:00 fold=0',
    'as|2024,3,10,1,59,5,0,1,tz:0|Pacific|2024-03-09T17:59:05-08:00 fol' +
    'd=0',
    'as|2024,7,4,0,0,0,123456,1,Rule|tz:3600000000:CET|2024-07-04T05:00' +
    ':00.123456+01:00 fold=0',
    'as|2024,11,3,1,59,0,0,0,tz:3600000000:CET|Lord|2024-11-03T11:59:00' +
    '+11:00 fold=0',
    'as|2024,11,3,23,0,0,7000,0,Pacific|most|2024-11-05T06:59:00.007000' +
    '+23:59 fold=0',
    'as|2024,2,29,2,0,0,123456,0,Pacific|Rule|2024-02-29T05:00:00.12345' +
    '6-05:00 fold=0',
    'as|2024,4,7,2,0,5,0,1,tz:0:|utc|2024-04-07T02:00:05+00:00 fold=0',
    'as|2024,3,31,2,30,5,7000,1,summer|tz:-12345000006:it''s|2024-03-30' +
    'T21:04:20.006994-03:25:45.000006 fold=0',
    'as|2024,7,4,23,59,0,0,1,tz:3600000000:CET|Rule|2024-07-04T18:59:00' +
    '-04:00 fold=0',
    'as|2024,3,10,0,30,0,7000,1,most|Lord|2024-03-09T11:31:00.007000+11' +
    ':00 fold=0',
    'as|2024,3,31,7,59,0,123456,1,London|tz:3600000000:CET|2024-03-31T0' +
    '7:59:00.123456+01:00 fold=0',
    'as|2024,11,3,23,0,0,0,1,dstnone|flip|2024-11-03T23:00:00+01:00 fol' +
    'd=0',
    'as|2024,10,27,6,30,0,7000,1,tz:0:Z|flip|2024-10-27T07:30:00.007000' +
    '+01:00 fold=0',
    'as|2025,1,1,12,30,0,0,1,tz:20700000000|most|2025-01-02T06:44:00+23' +
    ':59 fold=0',
    'as|2024,7,4,3,30,0,0,1,East|utc|2024-07-04T07:30:00+00:00 fold=0',
    'as|2024,2,29,1,59,0,0,1,tz:3600000000|flip|2024-02-29T01:59:00+01:' +
    '00 fold=0',
    'as|2024,11,3,1,59,0,0,0,tz:0|Lord|2024-11-03T12:59:00+11:00 fold=0',
    'as|2024,3,10,6,0,5,123456,0,Pacific|plus|2024-03-10T14:30:05.12345' +
    '6+01:30 fold=0',
    'as|2024,11,3,6,0,5,0,1,other|flip|2024-11-03T12:00:05+01:00 fold=0',
    'as|2024,3,31,12,0,0,0,0,later|dstnone|!fromutc: non-None dst() res' +
    'ult required',
    'as|2024,10,27,0,59,5,0,1,Same|NewYork|2024-10-26T12:59:05-04:00 fo' +
    'ld=0',
    'as|2024,3,10,2,30,0,0,1,Lord|flip|2024-03-09T16:30:00+01:00 fold=0',
    'as|2024,3,10,3,0,5,123456,1,none|other|2024-03-09T22:00:05.123456-' +
    '05:00 fold=0',
    'as|2024,7,4,0,59,0,123456,1,tz:-12345000006:it''s|London|2024-07-0' +
    '4T05:24:45.123462+01:00 fold=0',
    'as|2024,3,31,0,59,0,123456,0,later|plus|2024-03-31T01:29:00.123456' +
    '+01:30 fold=0',
    'as|2024,11,3,1,30,0,0,0,bare|London|!a tzinfo subclass must implem' +
    'ent utcoffset()',
    'as|2024,4,7,2,59,5,0,0,tz:0|flip|2024-04-07T03:59:05+01:00 fold=0',
    'as|2024,4,7,2,30,5,0,0,NewYork|most|2024-04-08T06:29:05+23:59 fold' +
    '=0',
    'as|2024,4,7,2,0,0,0,0,tz:-86399999999|London|2024-04-08T02:59:59.9' +
    '99999+01:00 fold=0',
    'as|2024,10,27,2,59,0,0,0,tz:3600000000:CET|plus|2024-10-27T03:29:0' +
    '0+01:30 fold=0',
    'as|2024,11,3,23,0,5,0,0,Same|utc|2024-11-03T15:00:05+00:00 fold=0',
    'as|2024,3,10,12,30,5,7000,1,tz:86399999999|East|2024-03-09T07:30:0' +
    '5.007001-05:00 fold=0',
    'as|2024,3,10,12,0,0,0,0,bare|tz:3600000000:CET|!a tzinfo subclass ' +
    'must implement utcoffset()',
    'as|2024,4,7,7,30,0,0,0,NewYork|Pacific|2024-04-07T04:30:00-07:00 f' +
    'old=0',
    'as|2024,10,6,12,30,0,0,1,Pacific|Pacific|2024-10-06T12:30:00-07:00' +
    ' fold=1',
    'as|2024,3,10,2,30,5,123456,1,tz:86399999999|Same|2024-03-09T10:30:' +
    '05.123457+08:00 fold=0',
    'as|2024,3,31,2,30,0,7000,1,tz:20700000000|tz:-12345000006:it''s|20' +
    '24-03-30T17:19:15.006994-03:25:45.000006 fold=0',
    'as|2024,2,29,6,0,0,7000,0,Rule|summer|2024-02-29T13:00:00.007000+0' +
    '2:00 fold=0',
    'as|2024,2,29,2,59,5,0,0,East|Pacific|2024-02-28T23:59:05-08:00 fol' +
    'd=0',
    'as|2024,3,31,2,30,5,0,0,Rule|Lord|2024-03-31T17:30:05+11:00 fold=0',
    'as|2024,4,7,12,59,5,0,0,other|Rule|2024-04-07T13:59:05-04:00 fold=' +
    '0',
    'as|2024,3,10,7,30,0,0,1,most|tz:-12345000006:it''s|2024-03-09T04:0' +
    '5:14.999994-03:25:45.000006 fold=0',
    'as|2024,2,29,1,59,5,7000,0,Same|Same|2024-02-29T01:59:05.007000+08' +
    ':00 fold=0',
    'as|2024,3,31,1,30,0,0,0,NewYork|summer|2024-03-31T07:30:00+02:00 f' +
    'old=0',
    'as|2024,7,4,2,0,5,123456,1,NewYork|summer|2024-07-04T08:00:05.1234' +
    '56+02:00 fold=0',
    'as|2024,2,29,1,59,0,0,1,Same|utc|2024-02-28T17:59:00+00:00 fold=0',
    'as|2024,10,27,1,30,5,0,1,Same|East|2024-10-26T13:30:05-04:00 fold=' +
    '0',
    'cmp|2024,3,10,2,59,5,0,0,Rule|2024,3,10,2,59,5,0,0,East|False~0',
    'diff|2024,3,10,2,59,5,0,0,Rule|2024,3,10,2,59,5,0,0,East|0,0,0',
    'cmp|2024,2,29,7,0,0,0,1,plus|2024,3,10,12,30,5,7000,0,Rule|False~-' +
    '1',
    'diff|2024,2,29,7,0,0,0,1,plus|2024,3,10,12,30,5,7000,0,Rule|-11,46' +
    '794,993000',
    'cmp|2024,10,27,12,30,0,0,0,utc|2024,11,3,7,0,0,0,0,tz:0:Z|False~-1',
    'diff|2024,10,27,12,30,0,0,0,utc|2024,11,3,7,0,0,0,0,tz:0:Z|-7,1980' +
    '0,0',
    'cmp|2024,3,31,0,0,5,0,0,East|2024,3,31,0,0,5,0,0,East|True~0',
    'diff|2024,3,31,0,0,5,0,0,East|2024,3,31,0,0,5,0,0,East|0,0,0',
    'cmp|2024,7,4,2,59,5,123456,1,tz:0:Z|2024,10,27,12,0,0,7000,1,none|' +
    'False~!can''t compare offset-naive and offset-aware datetimes',
    'diff|2024,7,4,2,59,5,123456,1,tz:0:Z|2024,10,27,12,0,0,7000,1,none' +
    '|!can''t subtract offset-naive and offset-aware datetimes',
    'cmp|2024,2,29,6,0,0,0,0,NewYork|2024,10,6,2,59,0,0,1,tz:-180000000' +
    '00|False~-1',
    'diff|2024,2,29,6,0,0,0,0,NewYork|2024,10,6,2,59,0,0,1,tz:-18000000' +
    '000|-220,10860,0',
    'cmp|2024,10,6,6,59,0,7000,0,-|2024,10,07,06,59,00,006999,0,tz:8639' +
    '9999999|False~!can''t compare offset-naive and offset-aware dateti' +
    'mes',
    'diff|2024,10,6,6,59,0,7000,0,-|2024,10,07,06,59,00,006999,0,tz:863' +
    '99999999|!can''t subtract offset-naive and offset-aware datetimes',
    'cmp|2025,1,1,0,59,5,0,1,tz:3600000000:CET|2024,12,31,23,59,05,0000' +
    '00,0,utc|True~0',
    'diff|2025,1,1,0,59,5,0,1,tz:3600000000:CET|2024,12,31,23,59,05,000' +
    '000,0,utc|0,0,0',
    'cmp|2024,11,3,7,59,5,123456,1,East|2024,11,03,07,59,05,123456,0,Ne' +
    'wYork|True~0',
    'diff|2024,11,3,7,59,5,123456,1,East|2024,11,03,07,59,05,123456,0,N' +
    'ewYork|0,0,0',
    'cmp|2025,1,1,2,0,0,7000,1,tz:0:Z|2025,01,01,02,00,00,007000,0,Lond' +
    'on|True~0',
    'diff|2025,1,1,2,0,0,7000,1,tz:0:Z|2025,01,01,02,00,00,007000,0,Lon' +
    'don|0,0,0',
    'cmp|2024,3,10,0,30,0,123456,0,-|2024,3,10,0,30,0,123456,0,summer|F' +
    'alse~!can''t compare offset-naive and offset-aware datetimes',
    'diff|2024,3,10,0,30,0,123456,0,-|2024,3,10,0,30,0,123456,0,summer|' +
    '!can''t subtract offset-naive and offset-aware datetimes',
    'cmp|2024,11,3,2,59,5,0,0,Rule|2024,11,03,02,59,05,000000,0,tz:-180' +
    '00000000|True~0',
    'diff|2024,11,3,2,59,5,0,0,Rule|2024,11,03,02,59,05,000000,0,tz:-18' +
    '000000000|0,0,0',
    'cmp|2025,1,1,1,59,0,0,1,Rule|2024,10,27,3,0,0,0,1,NewYork|False~1',
    'diff|2025,1,1,1,59,0,0,1,Rule|2024,10,27,3,0,0,0,1,NewYork|65,8634' +
    '0,0',
    'cmp|2024,7,4,2,30,5,0,1,utc|2024,3,31,1,30,0,123456,1,tz:0:Z|False' +
    '~1',
    'diff|2024,7,4,2,30,5,0,1,utc|2024,3,31,1,30,0,123456,1,tz:0:Z|95,3' +
    '604,876544',
    'cmp|2024,11,3,3,30,0,123456,1,most|2024,11,3,3,30,0,123456,1,-|Fal' +
    'se~!can''t compare offset-naive and offset-aware datetimes',
    'diff|2024,11,3,3,30,0,123456,1,most|2024,11,3,3,30,0,123456,1,-|!c' +
    'an''t subtract offset-naive and offset-aware datetimes',
    'cmp|2024,2,29,3,30,5,0,0,London|2024,2,29,3,30,5,0,0,London|True~0',
    'diff|2024,2,29,3,30,5,0,0,London|2024,2,29,3,30,5,0,0,London|0,0,0',
    'cmp|2024,4,7,3,0,5,123456,0,tz:0:Z|2024,4,7,3,0,5,123456,0,tz:0:Z|' +
    'True~0',
    'diff|2024,4,7,3,0,5,123456,0,tz:0:Z|2024,4,7,3,0,5,123456,0,tz:0:Z' +
    '|0,0,0',
    'cmp|2024,10,27,12,59,5,0,0,tz:-18000000000|2024,10,27,12,59,5,0,0,' +
    'East|False~1',
    'diff|2024,10,27,12,59,5,0,0,tz:-18000000000|2024,10,27,12,59,5,0,0' +
    ',East|0,3600,0',
    'cmp|2024,3,10,23,30,0,0,0,London|2024,3,10,23,30,0,0,0,London|True' +
    '~0',
    'diff|2024,3,10,23,30,0,0,0,London|2024,3,10,23,30,0,0,0,London|0,0' +
    ',0',
    'cmp|2024,3,10,3,59,5,0,0,tz:0:Z|2024,11,3,7,59,5,123456,1,London|F' +
    'alse~-1',
    'diff|2024,3,10,3,59,5,0,0,tz:0:Z|2024,11,3,7,59,5,123456,1,London|' +
    '-239,71999,876544',
    'cmp|2024,2,29,6,0,0,123456,0,London|2024,02,29,06,00,00,123456,0,u' +
    'tc|True~0',
    'diff|2024,2,29,6,0,0,123456,0,London|2024,02,29,06,00,00,123456,0,' +
    'utc|0,0,0',
    'cmp|2024,3,31,2,0,0,7000,0,Rule|2025,1,1,2,30,0,0,0,NewYork|False~' +
    '-1',
    'diff|2024,3,31,2,0,0,7000,0,Rule|2025,1,1,2,30,0,0,0,NewYork|-277,' +
    '81000,7000',
    'cmp|2024,3,31,6,0,0,0,0,tz:-86399999999|2024,2,29,6,30,0,0,1,utc|F' +
    'alse~1',
    'diff|2024,3,31,6,0,0,0,0,tz:-86399999999|2024,2,29,6,30,0,0,1,utc|' +
    '31,84599,999999',
    'cmp|2024,11,3,3,59,5,7000,0,tz:0:Z|2024,11,03,03,59,05,007000,0,ut' +
    'c|True~0',
    'diff|2024,11,3,3,59,5,7000,0,tz:0:Z|2024,11,03,03,59,05,007000,0,u' +
    'tc|0,0,0',
    'cmp|2024,3,10,2,30,0,123456,0,East|2024,3,10,2,30,0,123456,0,Rule|' +
    'False~0',
    'diff|2024,3,10,2,30,0,123456,0,East|2024,3,10,2,30,0,123456,0,Rule' +
    '|0,0,0',
    'cmp|2024,10,6,3,30,0,0,1,tz:0:Z|2024,10,6,3,30,0,0,1,London|False~' +
    '1',
    'diff|2024,10,6,3,30,0,0,1,tz:0:Z|2024,10,6,3,30,0,0,1,London|0,360' +
    '0,0',
    'cmp|2024,10,27,23,30,5,0,1,tz:0:Z|2024,10,6,1,0,0,7000,0,day|!offs' +
    'et must be a timedelta strictly between -timedelta(hours=24) and t' +
    'imedelta(hours=24).~!offset must be a timedelta strictly between -' +
    'timedelta(hours=24) and timedelta(hours=24).',
    'diff|2024,10,27,23,30,5,0,1,tz:0:Z|2024,10,6,1,0,0,7000,0,day|!off' +
    'set must be a timedelta strictly between -timedelta(hours=24) and ' +
    'timedelta(hours=24).',
    'cmp|2024,10,6,0,59,5,0,0,tz:0:Z|2024,3,10,7,30,5,123456,0,utc|Fals' +
    'e~1',
    'diff|2024,10,6,0,59,5,0,0,tz:0:Z|2024,3,10,7,30,5,123456,0,utc|209' +
    ',62939,876544',
    'cmp|2024,11,3,2,59,0,0,1,utc|2024,11,3,2,59,0,0,1,utc|True~0',
    'diff|2024,11,3,2,59,0,0,1,utc|2024,11,3,2,59,0,0,1,utc|0,0,0',
    'cmp|2025,1,1,0,59,0,0,1,tz:0:Z|2025,01,01,00,59,00,000000,1,tz:0:Z' +
    '|True~0',
    'diff|2025,1,1,0,59,0,0,1,tz:0:Z|2025,01,01,00,59,00,000000,1,tz:0:' +
    'Z|0,0,0',
    'cmp|2024,7,4,1,59,0,0,1,tz:0:Z|2024,07,04,01,59,00,000000,0,utc|Tr' +
    'ue~0',
    'diff|2024,7,4,1,59,0,0,1,tz:0:Z|2024,07,04,01,59,00,000000,0,utc|0' +
    ',0,0',
    'cmp|2024,4,7,0,0,0,123456,1,utc|2024,7,4,23,59,0,0,0,utc|False~-1',
    'diff|2024,4,7,0,0,0,123456,1,utc|2024,7,4,23,59,0,0,0,utc|-89,60,1' +
    '23456',
    'cmp|2024,4,7,2,30,5,0,0,Pacific|2024,04,07,09,30,05,000000,0,tz:0|' +
    'True~0',
    'diff|2024,4,7,2,30,5,0,0,Pacific|2024,04,07,09,30,05,000000,0,tz:0' +
    '|0,0,0',
    'cmp|2024,11,3,1,59,0,0,0,utc|2024,2,29,23,30,5,123456,1,London|Fal' +
    'se~1',
    'diff|2024,11,3,1,59,0,0,0,utc|2024,2,29,23,30,5,123456,1,London|24' +
    '7,8934,876544',
    'cmp|2025,1,1,0,0,0,123456,1,tz:-18000000000|2024,3,10,1,30,0,0,0,N' +
    'ewYork|False~1',
    'diff|2025,1,1,0,0,0,123456,1,tz:-18000000000|2024,3,10,1,30,0,0,0,' +
    'NewYork|296,81000,123456',
    'cmp|2024,4,7,7,0,0,123456,0,tz:-18000000000|2024,2,29,3,30,5,12345' +
    '6,1,East|False~1',
    'diff|2024,4,7,7,0,0,123456,0,tz:-18000000000|2024,2,29,3,30,5,1234' +
    '56,1,East|38,12595,0',
    'cmp|2024,10,27,23,59,0,0,0,utc|2024,11,3,23,30,5,0,1,London|False~' +
    '-1',
    'diff|2024,10,27,23,59,0,0,0,utc|2024,11,3,23,30,5,0,1,London|-7,17' +
    '35,0',
    'cmp|2024,3,31,23,0,5,0,0,Rule|2024,10,27,23,0,0,123456,0,tz:-18000' +
    '000000|False~-1',
    'diff|2024,3,31,23,0,5,0,0,Rule|2024,10,27,23,0,0,123456,0,tz:-1800' +
    '0000000|-211,82804,876544',
    'cmp|2024,10,27,3,59,0,0,0,tz:0:|2024,10,27,05,59,00,000000,0,summe' +
    'r|True~0',
    'diff|2024,10,27,3,59,0,0,0,tz:0:|2024,10,27,05,59,00,000000,0,summ' +
    'er|0,0,0',
    'cmp|2024,3,10,23,30,0,0,1,badst|2024,3,10,1,30,5,0,1,dstnone|False' +
    '~1',
    'diff|2024,3,10,23,30,0,0,1,badst|2024,3,10,1,30,5,0,1,dstnone|0,79' +
    '195,0',
    'cmp|2025,1,1,2,0,5,0,1,London|2025,1,1,2,0,5,0,1,London|True~0',
    'diff|2025,1,1,2,0,5,0,1,London|2025,1,1,2,0,5,0,1,London|0,0,0',
    'cmp|2024,11,3,3,59,0,7000,1,Same|2024,10,27,0,0,0,0,1,tz:-86399999' +
    '999|False~1',
    'diff|2024,11,3,3,59,0,7000,1,Same|2024,10,27,0,0,0,0,1,tz:-8639999' +
    '9999|5,71940,7001',
    'cmp|2025,1,1,0,30,0,7000,1,Pacific|2024,3,10,3,59,0,0,0,tz:-123450' +
    '00006:it''s|False~1',
    'diff|2025,1,1,0,30,0,7000,1,Pacific|2024,3,10,3,59,0,0,0,tz:-12345' +
    '000006:it''s|297,3915,6994',
    'cmp|2025,1,1,6,30,0,0,1,minus|2024,4,7,0,0,0,7000,1,tz:0:Z|!offset' +
    ' must be a timedelta strictly between -timedelta(hours=24) and tim' +
    'edelta(hours=24).~!offset must be a timedelta strictly between -ti' +
    'medelta(hours=24) and timedelta(hours=24).',
    'diff|2025,1,1,6,30,0,0,1,minus|2024,4,7,0,0,0,7000,1,tz:0:Z|!offse' +
    't must be a timedelta strictly between -timedelta(hours=24) and ti' +
    'medelta(hours=24).',
    'cmp|2024,11,3,0,30,0,123456,1,tz:0:Z|2024,11,3,0,30,0,123456,1,Lon' +
    'don|True~0',
    'diff|2024,11,3,0,30,0,123456,1,tz:0:Z|2024,11,3,0,30,0,123456,1,Lo' +
    'ndon|0,0,0',
    'cmp|2024,4,7,2,0,0,0,1,utc|2024,4,7,2,0,0,0,1,London|False~1',
    'diff|2024,4,7,2,0,0,0,1,utc|2024,4,7,2,0,0,0,1,London|0,3600,0',
    'cmp|2024,10,27,3,0,0,0,1,later|2024,10,26,22,00,00,000000,0,Rule|T' +
    'rue~0',
    'diff|2024,10,27,3,0,0,0,1,later|2024,10,26,22,00,00,000000,0,Rule|' +
    '0,0,0',
    'cmp|2024,3,31,23,59,5,0,0,utc|2024,7,4,6,30,5,7000,1,tz:0:Z|False~' +
    '-1',
    'diff|2024,3,31,23,59,5,0,0,utc|2024,7,4,6,30,5,7000,1,tz:0:Z|-95,6' +
    '2939,993000',
    'cmp|2024,10,6,1,30,5,7000,1,NewYork|2024,10,6,1,30,5,7000,1,East|T' +
    'rue~0',
    'diff|2024,10,6,1,30,5,7000,1,NewYork|2024,10,6,1,30,5,7000,1,East|' +
    '0,0,0',
    'cmp|2024,10,27,3,0,5,0,1,utc|2024,10,27,3,0,5,0,1,utc|True~0',
    'diff|2024,10,27,3,0,5,0,1,utc|2024,10,27,3,0,5,0,1,utc|0,0,0',
    'cmp|2024,3,10,3,30,0,0,0,utc|2024,3,10,3,30,0,0,0,tz:0:Z|True~0',
    'diff|2024,3,10,3,30,0,0,0,utc|2024,3,10,3,30,0,0,0,tz:0:Z|0,0,0',
    'cmp|2024,10,6,2,30,0,0,0,tz:-18000000000|2024,10,27,1,59,0,0,0,New' +
    'York|False~-1',
    'diff|2024,10,6,2,30,0,0,0,tz:-18000000000|2024,10,27,1,59,0,0,0,Ne' +
    'wYork|-21,5460,0',
    'cmp|2024,11,3,23,0,5,7000,1,tz:-18000000000|2024,3,10,12,0,0,0,0,R' +
    'ule|False~1',
    'diff|2024,11,3,23,0,5,7000,1,tz:-18000000000|2024,3,10,12,0,0,0,0,' +
    'Rule|238,43205,7000',
    'cmp|2024,3,10,1,0,5,0,1,utc|2024,03,10,01,00,05,000000,0,London|Tr' +
    'ue~0',
    'diff|2024,3,10,1,0,5,0,1,utc|2024,03,10,01,00,05,000000,0,London|0' +
    ',0,0',
    'cmp|2025,1,1,6,30,0,7000,1,tz:-86399999999|2024,2,29,3,59,0,0,1,tz' +
    ':0:Z|False~1',
    'diff|2025,1,1,6,30,0,7000,1,tz:-86399999999|2024,2,29,3,59,0,0,1,t' +
    'z:0:Z|308,9060,6999',
    'cmp|2024,4,7,2,30,0,0,0,NewYork|2024,04,07,02,30,00,000000,0,East|' +
    'True~0',
    'diff|2024,4,7,2,30,0,0,0,NewYork|2024,04,07,02,30,00,000000,0,East' +
    '|0,0,0',
    'cmp|2025,1,1,6,59,5,7000,1,East|2024,3,10,1,30,0,123456,0,tz:-1800' +
    '0000000|False~1',
    'diff|2025,1,1,6,59,5,7000,1,East|2024,3,10,1,30,0,123456,0,tz:-180' +
    '00000000|297,19744,883544',
    'cmp|2024,10,27,1,0,5,0,0,London|2024,10,27,00,00,05,000000,0,utc|F' +
    'alse~0',
    'diff|2024,10,27,1,0,5,0,0,London|2024,10,27,00,00,05,000000,0,utc|' +
    '0,0,0',
    'cmp|2024,11,3,7,30,0,7000,0,London|2024,2,29,2,59,0,0,0,tz:0:Z|Fal' +
    'se~1',
    'diff|2024,11,3,7,30,0,7000,0,London|2024,2,29,2,59,0,0,0,tz:0:Z|24' +
    '8,16260,7000',
    'cmp|2024,7,4,3,0,0,7000,1,none|2024,11,3,2,59,5,123456,1,utc|False' +
    '~!can''t compare offset-naive and offset-aware datetimes',
    'diff|2024,7,4,3,0,0,7000,1,none|2024,11,3,2,59,5,123456,1,utc|!can' +
    '''t subtract offset-naive and offset-aware datetimes',
    'cmp|2024,10,27,6,0,5,0,1,later|2024,10,27,6,0,5,0,1,none|False~!ca' +
    'n''t compare offset-naive and offset-aware datetimes',
    'diff|2024,10,27,6,0,5,0,1,later|2024,10,27,6,0,5,0,1,none|!can''t ' +
    'subtract offset-naive and offset-aware datetimes',
    'cmp|2024,10,6,23,30,0,0,1,tz:0:Z|2024,10,06,23,30,00,000000,1,tz:0' +
    ':Z|True~0',
    'diff|2024,10,6,23,30,0,0,1,tz:0:Z|2024,10,06,23,30,00,000000,1,tz:' +
    '0:Z|0,0,0',
    'cmp|2024,3,10,6,59,0,0,0,NewYork|2024,3,10,6,59,0,0,1,NewYork|True' +
    '~0',
    'diff|2024,3,10,6,59,0,0,0,NewYork|2024,3,10,6,59,0,0,1,NewYork|0,0' +
    ',0',
    'cmp|2024,11,3,2,30,0,0,1,later|2024,10,6,23,59,5,0,0,minus|!offset' +
    ' must be a timedelta strictly between -timedelta(hours=24) and tim' +
    'edelta(hours=24).~!offset must be a timedelta strictly between -ti' +
    'medelta(hours=24) and timedelta(hours=24).',
    'diff|2024,11,3,2,30,0,0,1,later|2024,10,6,23,59,5,0,0,minus|!offse' +
    't must be a timedelta strictly between -timedelta(hours=24) and ti' +
    'medelta(hours=24).',
    'cmp|2024,3,10,7,30,0,123456,1,NewYork|2024,3,10,7,30,0,123456,1,Ru' +
    'le|True~0',
    'diff|2024,3,10,7,30,0,123456,1,NewYork|2024,3,10,7,30,0,123456,1,R' +
    'ule|0,0,0',
    'cmp|2024,3,31,23,0,0,123456,1,tz:-18000000000|2024,3,31,23,0,0,123' +
    '456,1,Rule|False~1',
    'diff|2024,3,31,23,0,0,123456,1,tz:-18000000000|2024,3,31,23,0,0,12' +
    '3456,1,Rule|0,3600,0',
    'cmp|2024,10,6,7,30,5,0,0,East|2024,4,7,2,30,0,0,0,East|False~1',
    'diff|2024,10,6,7,30,5,0,0,East|2024,4,7,2,30,0,0,0,East|182,18005,' +
    '0',
    'cmp|2024,4,7,23,59,0,123456,1,utc|2024,4,7,23,59,0,123456,1,day|!o' +
    'ffset must be a timedelta strictly between -timedelta(hours=24) an' +
    'd timedelta(hours=24).~!offset must be a timedelta strictly betwee' +
    'n -timedelta(hours=24) and timedelta(hours=24).',
    'diff|2024,4,7,23,59,0,123456,1,utc|2024,4,7,23,59,0,123456,1,day|!' +
    'offset must be a timedelta strictly between -timedelta(hours=24) a' +
    'nd timedelta(hours=24).',
    'cmp|2024,4,7,12,0,5,0,1,tz:0:Z|2024,04,07,13,00,05,000000,0,London' +
    '|True~0',
    'diff|2024,4,7,12,0,5,0,1,tz:0:Z|2024,04,07,13,00,05,000000,0,Londo' +
    'n|0,0,0',
    'cmp|2024,4,7,7,59,5,0,1,utc|2024,04,07,07,59,05,000000,1,utc|True~' +
    '0',
    'diff|2024,4,7,7,59,5,0,1,utc|2024,04,07,07,59,05,000000,1,utc|0,0,' +
    '0',
    'cmp|2024,2,29,6,59,5,0,0,tz:0:Z|2024,10,6,0,30,0,7000,1,tz:0:Z|Fal' +
    'se~-1',
    'diff|2024,2,29,6,59,5,0,0,tz:0:Z|2024,10,6,0,30,0,7000,1,tz:0:Z|-2' +
    '20,23344,993000',
    'cmp|2024,10,27,2,0,0,7000,0,Rule|2024,10,27,2,0,0,7000,0,day|!offs' +
    'et must be a timedelta strictly between -timedelta(hours=24) and t' +
    'imedelta(hours=24).~!offset must be a timedelta strictly between -' +
    'timedelta(hours=24) and timedelta(hours=24).',
    'diff|2024,10,27,2,0,0,7000,0,Rule|2024,10,27,2,0,0,7000,0,day|!off' +
    'set must be a timedelta strictly between -timedelta(hours=24) and ' +
    'timedelta(hours=24).',
    'cmp|2025,1,1,23,30,0,123456,1,London|2024,11,3,6,59,0,0,1,London|F' +
    'alse~1',
    'diff|2025,1,1,23,30,0,123456,1,London|2024,11,3,6,59,0,0,1,London|' +
    '59,59460,123456',
    'cmp|2024,10,27,2,59,0,0,0,tz:-18000000000|2024,4,7,2,0,0,0,0,East|' +
    'False~1',
    'diff|2024,10,27,2,59,0,0,0,tz:-18000000000|2024,4,7,2,0,0,0,0,East' +
    '|203,7140,0',
    'cmp|2024,7,4,12,59,5,0,0,other|2024,7,4,12,59,5,0,0,other|True~0',
    'diff|2024,7,4,12,59,5,0,0,other|2024,7,4,12,59,5,0,0,other|0,0,0',
    'cmp|2024,10,6,12,59,0,123456,1,tz:3600000000|2024,10,6,12,59,0,123' +
    '456,1,bare|!a tzinfo subclass must implement utcoffset()~!a tzinfo' +
    ' subclass must implement utcoffset()',
    'diff|2024,10,6,12,59,0,123456,1,tz:3600000000|2024,10,6,12,59,0,12' +
    '3456,1,bare|!a tzinfo subclass must implement utcoffset()',
    'cmp|2024,7,4,2,59,0,123456,1,Pacific|2024,3,31,1,30,0,0,0,tz:20700' +
    '000000|False~1',
    'diff|2024,7,4,2,59,0,123456,1,Pacific|2024,3,31,1,30,0,0,0,tz:2070' +
    '0000000|95,51240,123456',
    'cmp|2024,7,4,6,30,5,0,0,Rule|2024,07,04,05,30,05,000000,0,tz:-1800' +
    '0000000|True~0',
    'diff|2024,7,4,6,30,5,0,0,Rule|2024,07,04,05,30,05,000000,0,tz:-180' +
    '00000000|0,0,0',
    'cmp|2024,10,6,2,59,0,7000,1,East|2024,10,6,2,59,0,7000,1,tz:-18000' +
    '000000|False~-1',
    'diff|2024,10,6,2,59,0,7000,1,East|2024,10,6,2,59,0,7000,1,tz:-1800' +
    '0000000|-1,82800,0',
    'cmp|2024,10,6,7,30,5,123456,0,London|2024,11,3,12,59,0,123456,0,tz' +
    ':0:Z|False~-1',
    'diff|2024,10,6,7,30,5,123456,0,London|2024,11,3,12,59,0,123456,0,t' +
    'z:0:Z|-29,63065,0',
    'cmp|2024,4,7,2,30,0,7000,1,NewYork|2024,10,27,3,59,5,123456,0,Rule' +
    '|False~-1',
    'diff|2024,4,7,2,30,0,7000,1,NewYork|2024,10,27,3,59,5,123456,0,Rul' +
    'e|-204,81054,883544',
    'cmp|2024,7,4,23,30,0,0,0,dstnone|2024,7,4,23,30,0,0,0,minus|!offse' +
    't must be a timedelta strictly between -timedelta(hours=24) and ti' +
    'medelta(hours=24).~!offset must be a timedelta strictly between -t' +
    'imedelta(hours=24) and timedelta(hours=24).',
    'diff|2024,7,4,23,30,0,0,0,dstnone|2024,7,4,23,30,0,0,0,minus|!offs' +
    'et must be a timedelta strictly between -timedelta(hours=24) and t' +
    'imedelta(hours=24).',
    'cmp|2024,4,7,7,59,0,123456,0,utc|2024,4,7,7,59,0,123456,0,tz:0:Z|T' +
    'rue~0',
    'diff|2024,4,7,7,59,0,123456,0,utc|2024,4,7,7,59,0,123456,0,tz:0:Z|' +
    '0,0,0',
    'cmp|2024,2,29,7,59,5,123456,0,tz:0:Z|2025,1,1,23,30,5,7000,0,summe' +
    'r|False~-1',
    'diff|2024,2,29,7,59,5,123456,0,tz:0:Z|2025,1,1,23,30,5,7000,0,summ' +
    'er|-308,37740,116456',
    'cmp|2024,3,31,7,0,0,7000,1,London|2024,03,31,06,00,00,007000,0,tz:' +
    '0:Z|True~0',
    'diff|2024,3,31,7,0,0,7000,1,London|2024,03,31,06,00,00,007000,0,tz' +
    ':0:Z|0,0,0',
    'cmp|2024,10,6,2,30,5,0,0,tz:0:Z|2024,10,6,2,30,5,0,0,utc|True~0',
    'diff|2024,10,6,2,30,5,0,0,tz:0:Z|2024,10,6,2,30,5,0,0,utc|0,0,0',
    'cmp|2024,3,31,2,59,0,7000,0,Rule|2024,10,27,1,59,0,0,1,NewYork|Fal' +
    'se~-1',
    'diff|2024,3,31,2,59,0,7000,0,Rule|2024,10,27,1,59,0,0,1,NewYork|-2' +
    '10,3600,7000',
    'cmp|2025,1,1,1,30,0,0,1,tz:-18000000000|2025,1,1,1,30,0,0,1,East|T' +
    'rue~0',
    'diff|2025,1,1,1,30,0,0,1,tz:-18000000000|2025,1,1,1,30,0,0,1,East|' +
    '0,0,0',
    'cmp|2024,3,31,7,0,0,0,0,tz:-18000000000|2024,10,6,3,59,5,0,1,East|' +
    'False~-1',
    'diff|2024,3,31,7,0,0,0,0,tz:-18000000000|2024,10,6,3,59,5,0,1,East' +
    '|-189,14455,0',
    'cmp|2024,2,29,0,59,0,0,1,NewYork|2024,2,29,0,59,0,0,1,tz:-18000000' +
    '000|True~0',
    'diff|2024,2,29,0,59,0,0,1,NewYork|2024,2,29,0,59,0,0,1,tz:-1800000' +
    '0000|0,0,0',
    'cmp|2024,3,10,3,30,0,123456,1,minus|2024,11,3,23,59,0,0,1,NewYork|' +
    '!offset must be a timedelta strictly between -timedelta(hours=24) ' +
    'and timedelta(hours=24).~!offset must be a timedelta strictly betw' +
    'een -timedelta(hours=24) and timedelta(hours=24).',
    'diff|2024,3,10,3,30,0,123456,1,minus|2024,11,3,23,59,0,0,1,NewYork' +
    '|!offset must be a timedelta strictly between -timedelta(hours=24)' +
    ' and timedelta(hours=24).',
    'cmp|2024,3,10,2,0,0,7000,1,bare|2024,3,31,2,59,0,0,0,NewYork|!a tz' +
    'info subclass must implement utcoffset()~!a tzinfo subclass must i' +
    'mplement utcoffset()',
    'diff|2024,3,10,2,0,0,7000,1,bare|2024,3,31,2,59,0,0,0,NewYork|!a t' +
    'zinfo subclass must implement utcoffset()',
    'cmp|2024,10,6,7,59,5,0,1,East|2024,4,7,6,30,5,0,0,East|False~1',
    'diff|2024,10,6,7,59,5,0,1,East|2024,4,7,6,30,5,0,0,East|182,5340,0',
    'cmp|2025,1,1,7,59,0,123456,1,Lord|2024,12,31,12,59,00,123456,0,Pac' +
    'ific|True~0',
    'diff|2025,1,1,7,59,0,123456,1,Lord|2024,12,31,12,59,00,123456,0,Pa' +
    'cific|0,0,0',
    'cmp|2024,2,29,2,0,0,0,1,-|2024,3,31,12,0,0,123456,1,tz:3600000000:' +
    'CET|False~!can''t compare offset-naive and offset-aware datetimes',
    'diff|2024,2,29,2,0,0,0,1,-|2024,3,31,12,0,0,123456,1,tz:3600000000' +
    ':CET|!can''t subtract offset-naive and offset-aware datetimes',
    'cmp|2024,7,4,1,30,0,123456,1,summer|2024,7,4,12,59,5,0,0,London|Fa' +
    'lse~-1',
    'diff|2024,7,4,1,30,0,123456,1,summer|2024,7,4,12,59,5,0,0,London|-' +
    '1,41455,123456',
    'cmp|2024,3,31,23,0,0,0,0,tz:0:Z|2024,2,29,23,0,5,0,1,London|False~' +
    '1',
    'diff|2024,3,31,23,0,0,0,0,tz:0:Z|2024,2,29,23,0,5,0,1,London|30,86' +
    '395,0',
    'cmp|2024,7,4,1,59,0,0,0,NewYork|2024,7,4,1,59,0,0,0,East|True~0',
    'diff|2024,7,4,1,59,0,0,0,NewYork|2024,7,4,1,59,0,0,0,East|0,0,0',
    'cmp|2024,3,31,6,30,0,0,1,tz:0:Z|2024,10,6,0,59,0,0,1,utc|False~-1',
    'diff|2024,3,31,6,30,0,0,1,tz:0:Z|2024,10,6,0,59,0,0,1,utc|-189,198' +
    '60,0',
    'cmp|2024,7,4,7,0,0,7000,1,utc|2024,11,3,7,0,0,0,0,London|False~-1',
    'diff|2024,7,4,7,0,0,7000,1,utc|2024,11,3,7,0,0,0,0,London|-122,0,7' +
    '000',
    'cmp|2024,10,6,23,0,5,0,0,utc|2024,3,31,2,59,0,0,0,tz:0:Z|False~1',
    'diff|2024,10,6,23,0,5,0,0,utc|2024,3,31,2,59,0,0,0,tz:0:Z|189,7206' +
    '5,0',
    'cmp|2024,10,6,0,0,5,7000,0,minus|2024,2,29,3,59,0,0,0,East|!offset' +
    ' must be a timedelta strictly between -timedelta(hours=24) and tim' +
    'edelta(hours=24).~!offset must be a timedelta strictly between -ti' +
    'medelta(hours=24) and timedelta(hours=24).',
    'diff|2024,10,6,0,0,5,7000,0,minus|2024,2,29,3,59,0,0,0,East|!offse' +
    't must be a timedelta strictly between -timedelta(hours=24) and ti' +
    'medelta(hours=24).',
    'cmp|2024,7,4,2,0,5,123456,1,Rule|2024,7,4,2,0,5,123456,1,NewYork|T' +
    'rue~0',
    'diff|2024,7,4,2,0,5,123456,1,Rule|2024,7,4,2,0,5,123456,1,NewYork|' +
    '0,0,0',
    'cmp|2024,11,3,2,59,0,0,0,bare|2024,11,3,2,59,0,0,0,Lord|!a tzinfo ' +
    'subclass must implement utcoffset()~!a tzinfo subclass must implem' +
    'ent utcoffset()',
    'diff|2024,11,3,2,59,0,0,0,bare|2024,11,3,2,59,0,0,0,Lord|!a tzinfo' +
    ' subclass must implement utcoffset()',
    'cmp|2024,10,27,23,0,5,0,0,Rule|2024,10,27,23,00,05,000000,0,NewYor' +
    'k|True~0',
    'diff|2024,10,27,23,0,5,0,0,Rule|2024,10,27,23,00,05,000000,0,NewYo' +
    'rk|0,0,0',
    'cmp|2024,10,27,1,59,5,0,1,Rule|2024,10,27,13,59,05,000000,0,Same|T' +
    'rue~0',
    'diff|2024,10,27,1,59,5,0,1,Rule|2024,10,27,13,59,05,000000,0,Same|' +
    '0,0,0',
    'cmp|2024,10,27,3,30,0,0,1,tz:0:Z|2024,10,27,3,30,0,0,1,tz:0:Z|True' +
    '~0',
    'diff|2024,10,27,3,30,0,0,1,tz:0:Z|2024,10,27,3,30,0,0,1,tz:0:Z|0,0' +
    ',0',
    'cmp|2024,10,27,1,59,5,0,1,day|2024,11,3,12,0,0,123456,0,dstnone|!o' +
    'ffset must be a timedelta strictly between -timedelta(hours=24) an' +
    'd timedelta(hours=24).~!offset must be a timedelta strictly betwee' +
    'n -timedelta(hours=24) and timedelta(hours=24).',
    'diff|2024,10,27,1,59,5,0,1,day|2024,11,3,12,0,0,123456,0,dstnone|!' +
    'offset must be a timedelta strictly between -timedelta(hours=24) a' +
    'nd timedelta(hours=24).',
    'cmp|2024,10,6,2,59,0,123456,0,Rule|2024,3,10,2,59,0,0,1,Rule|False' +
    '~1',
    'diff|2024,10,6,2,59,0,123456,0,Rule|2024,3,10,2,59,0,0,1,Rule|210,' +
    '0,123456',
    'cmp|2024,10,6,7,0,0,0,1,tz:0:Z|2024,11,3,1,59,5,0,0,utc|False~-1',
    'diff|2024,10,6,7,0,0,0,1,tz:0:Z|2024,11,3,1,59,5,0,0,utc|-28,18055' +
    ',0',
    'cmp|2024,3,31,7,30,0,123456,0,tz:0:Z|2024,03,31,07,30,00,123456,0,' +
    'tz:0:Z|True~0',
    'diff|2024,3,31,7,30,0,123456,0,tz:0:Z|2024,03,31,07,30,00,123456,0' +
    ',tz:0:Z|0,0,0',
    'cmp|2024,2,29,1,0,5,0,1,utc|2024,10,27,2,30,5,0,1,tz:0:Z|False~-1',
    'diff|2024,2,29,1,0,5,0,1,utc|2024,10,27,2,30,5,0,1,tz:0:Z|-242,810' +
    '00,0',
    'cmp|2024,3,10,2,0,0,123456,1,East|2024,03,10,02,00,00,123456,1,Eas' +
    't|True~0',
    'diff|2024,3,10,2,0,0,123456,1,East|2024,03,10,02,00,00,123456,1,Ea' +
    'st|0,0,0',
    'cmp|2024,2,29,12,0,0,0,0,NewYork|2024,2,29,12,0,0,0,0,Rule|True~0',
    'diff|2024,2,29,12,0,0,0,0,NewYork|2024,2,29,12,0,0,0,0,Rule|0,0,0',
    'cmp|2024,10,27,1,0,0,7000,0,flip|2025,1,1,0,59,0,0,0,tz:-123450000' +
    '06:it''s|False~-1',
    'diff|2024,10,27,1,0,0,7000,0,flip|2025,1,1,0,59,0,0,0,tz:-12345000' +
    '006:it''s|-67,70515,6994',
    'cmp|2024,2,29,6,30,0,0,1,utc|2024,02,29,06,30,00,000000,1,utc|True' +
    '~0',
    'diff|2024,2,29,6,30,0,0,1,utc|2024,02,29,06,30,00,000000,1,utc|0,0' +
    ',0',
    'cmp|2024,10,27,2,30,5,0,0,tz:-12345000006:it''s|2024,10,27,2,30,5,' +
    '0,0,minus|!offset must be a timedelta strictly between -timedelta(' +
    'hours=24) and timedelta(hours=24).~!offset must be a timedelta str' +
    'ictly between -timedelta(hours=24) and timedelta(hours=24).',
    'diff|2024,10,27,2,30,5,0,0,tz:-12345000006:it''s|2024,10,27,2,30,5' +
    ',0,0,minus|!offset must be a timedelta strictly between -timedelta' +
    '(hours=24) and timedelta(hours=24).',
    'cmp|2024,3,31,3,59,0,0,0,utc|2024,03,31,03,59,00,000000,0,tz:0|Tru' +
    'e~0',
    'diff|2024,3,31,3,59,0,0,0,utc|2024,03,31,03,59,00,000000,0,tz:0|0,' +
    '0,0',
    'cmp|2024,11,3,6,30,0,7000,0,tz:-18000000000|2024,11,03,06,30,00,00' +
    '7000,0,NewYork|True~0',
    'diff|2024,11,3,6,30,0,7000,0,tz:-18000000000|2024,11,03,06,30,00,0' +
    '07000,0,NewYork|0,0,0',
    'cmp|2024,4,7,3,59,0,0,0,Rule|2024,3,10,23,59,0,0,1,Rule|False~1',
    'diff|2024,4,7,3,59,0,0,0,Rule|2024,3,10,23,59,0,0,1,Rule|27,14400,' +
    '0',
    'cmp|2025,1,1,1,30,0,0,1,tz:-86399999999|2025,1,1,12,0,0,0,1,badst|' +
    'False~1',
    'diff|2025,1,1,1,30,0,0,1,tz:-86399999999|2025,1,1,12,0,0,0,1,badst' +
    '|0,52199,999999',
    'cmp|2024,10,27,3,0,5,0,0,NewYork|2024,2,29,0,59,5,123456,0,Rule|Fa' +
    'lse~1',
    'diff|2024,10,27,3,0,5,0,0,NewYork|2024,2,29,0,59,5,123456,0,Rule|2' +
    '41,3659,876544',
    'cmp|2024,11,3,2,59,0,7000,0,tz:-18000000000|2024,11,03,02,59,00,00' +
    '7000,0,tz:-18000000000|True~0',
    'diff|2024,11,3,2,59,0,7000,0,tz:-18000000000|2024,11,03,02,59,00,0' +
    '07000,0,tz:-18000000000|0,0,0',
    'cmp|2024,7,4,6,30,0,123456,0,Rule|2024,07,04,05,30,00,123456,0,tz:' +
    '-18000000000|True~0',
    'diff|2024,7,4,6,30,0,123456,0,Rule|2024,07,04,05,30,00,123456,0,tz' +
    ':-18000000000|0,0,0',
    'cmp|2024,3,31,23,59,5,7000,1,tz:0|2024,03,30,23,59,05,007001,0,tz:' +
    '-86399999999|True~0',
    'diff|2024,3,31,23,59,5,7000,1,tz:0|2024,03,30,23,59,05,007001,0,tz' +
    ':-86399999999|0,0,0',
    'cmp|2024,3,10,6,0,5,0,1,Rule|2024,7,4,2,30,0,0,1,tz:-18000000000|F' +
    'alse~-1',
    'diff|2024,3,10,6,0,5,0,1,Rule|2024,7,4,2,30,0,0,1,tz:-18000000000|' +
    '-116,9005,0',
    'cmp|2024,3,10,23,59,0,0,0,tz:0|2024,3,10,23,59,0,0,0,summer|False~' +
    '1',
    'diff|2024,3,10,23,59,0,0,0,tz:0|2024,3,10,23,59,0,0,0,summer|0,720' +
    '0,0',
    'cmp|2024,3,31,23,0,5,0,0,tz:0:Z|2025,1,1,7,30,0,123456,0,utc|False' +
    '~-1',
    'diff|2024,3,31,23,0,5,0,0,tz:0:Z|2025,1,1,7,30,0,123456,0,utc|-276' +
    ',55804,876544',
    'cmp|2025,1,1,7,0,5,0,1,London|2024,4,7,0,30,0,123456,1,Rule|False~' +
    '1',
    'diff|2025,1,1,7,0,5,0,1,London|2024,4,7,0,30,0,123456,1,Rule|269,9' +
    '004,876544',
    'cmp|2024,10,27,1,0,5,0,1,plus|2024,10,27,1,0,5,0,1,other|False~-1',
    'diff|2024,10,27,1,0,5,0,1,plus|2024,10,27,1,0,5,0,1,other|-1,63000' +
    ',0',
    'cmp|2024,10,27,2,59,0,0,1,utc|2024,10,27,02,59,00,000000,0,tz:0:Z|' +
    'True~0',
    'diff|2024,10,27,2,59,0,0,1,utc|2024,10,27,02,59,00,000000,0,tz:0:Z' +
    '|0,0,0',
    'cmp|2024,2,29,2,30,5,0,0,London|2024,4,7,6,0,0,0,0,London|False~-1',
    'diff|2024,2,29,2,30,5,0,0,London|2024,4,7,6,0,0,0,0,London|-39,738' +
    '05,0',
    'cmp|2024,3,10,3,30,0,0,0,tz:0:Z|2024,4,7,1,30,0,0,1,utc|False~-1',
    'diff|2024,3,10,3,30,0,0,0,tz:0:Z|2024,4,7,1,30,0,0,1,utc|-28,7200,' +
    '0',
    'cmp|2024,7,4,2,30,0,123456,1,later|2025,1,1,12,59,0,0,0,Same|False' +
    '~-1',
    'diff|2024,7,4,2,30,0,123456,1,later|2025,1,1,12,59,0,0,0,Same|-182' +
    ',73860,123456',
    'cmp|2024,10,27,2,0,0,123456,0,tz:-18000000000|2024,4,7,2,30,5,0,1,' +
    'Rule|False~1',
    'diff|2024,10,27,2,0,0,123456,0,tz:-18000000000|2024,4,7,2,30,5,0,1' +
    ',Rule|203,1795,123456',
    'cmp|2024,7,4,3,30,5,0,1,utc|2025,1,1,7,0,0,7000,0,tz:0:Z|False~-1',
    'diff|2024,7,4,3,30,5,0,1,utc|2025,1,1,7,0,0,7000,0,tz:0:Z|-182,738' +
    '04,993000',
    'cmp|2024,2,29,7,0,0,7000,1,day|2024,2,29,7,0,0,7000,1,minus|!offse' +
    't must be a timedelta strictly between -timedelta(hours=24) and ti' +
    'medelta(hours=24).~!offset must be a timedelta strictly between -t' +
    'imedelta(hours=24) and timedelta(hours=24).',
    'diff|2024,2,29,7,0,0,7000,1,day|2024,2,29,7,0,0,7000,1,minus|!offs' +
    'et must be a timedelta strictly between -timedelta(hours=24) and t' +
    'imedelta(hours=24).',
    'cmp|2024,10,27,1,0,0,123456,1,East|2024,10,6,2,30,0,123456,0,Londo' +
    'n|False~1',
    'diff|2024,10,27,1,0,0,123456,1,East|2024,10,6,2,30,0,123456,0,Lond' +
    'on|21,12600,0',
    'cmp|2024,7,4,6,59,0,0,1,Rule|2024,7,4,2,30,0,0,1,Rule|False~1',
    'diff|2024,7,4,6,59,0,0,1,Rule|2024,7,4,2,30,0,0,1,Rule|0,16140,0',
    'cmp|2024,2,29,1,30,5,123456,0,later|2025,1,1,0,30,0,0,1,Rule|False' +
    '~-1',
    'diff|2024,2,29,1,30,5,123456,0,later|2025,1,1,0,30,0,0,1,Rule|-308' +
    ',68405,123456',
    'cmp|2024,2,29,2,0,5,0,0,East|2024,02,29,02,00,05,000000,0,Rule|Tru' +
    'e~0',
    'diff|2024,2,29,2,0,5,0,0,East|2024,02,29,02,00,05,000000,0,Rule|0,' +
    '0,0',
    'cmp|2024,4,7,3,30,0,0,1,tz:-18000000000|2024,2,29,12,0,5,0,0,East|' +
    'False~1',
    'diff|2024,4,7,3,30,0,0,1,tz:-18000000000|2024,2,29,12,0,5,0,0,East' +
    '|37,55795,0',
    'cmp|2024,3,10,1,30,0,7000,0,London|2024,11,3,7,0,0,7000,1,London|F' +
    'alse~-1',
    'diff|2024,3,10,1,30,0,7000,0,London|2024,11,3,7,0,0,7000,1,London|' +
    '-239,66600,0',
    'cmp|2025,1,1,3,30,5,7000,0,utc|2024,10,6,1,30,5,0,1,London|False~1',
    'diff|2025,1,1,3,30,5,7000,0,utc|2024,10,6,1,30,5,0,1,London|87,108' +
    '00,7000',
    'cmp|2024,7,4,1,30,5,7000,1,East|2024,7,4,1,30,5,7000,1,other|False' +
    '~-1',
    'diff|2024,7,4,1,30,5,7000,1,East|2024,7,4,1,30,5,7000,1,other|-1,8' +
    '2800,0',
    'cmp|2024,11,3,23,30,0,0,1,tz:0:Z|2024,11,3,23,30,0,0,1,London|True' +
    '~0',
    'diff|2024,11,3,23,30,0,0,1,tz:0:Z|2024,11,3,23,30,0,0,1,London|0,0' +
    ',0',
    'cmp|2024,11,3,3,0,5,0,1,none|2024,3,10,0,0,0,0,1,NewYork|False~!ca' +
    'n''t compare offset-naive and offset-aware datetimes',
    'diff|2024,11,3,3,0,5,0,1,none|2024,3,10,0,0,0,0,1,NewYork|!can''t ' +
    'subtract offset-naive and offset-aware datetimes',
    'cmp|2024,3,10,2,0,5,123456,1,tz:-18000000000|2024,3,10,2,0,5,12345' +
    '6,1,tz:-18000000000|True~0',
    'diff|2024,3,10,2,0,5,123456,1,tz:-18000000000|2024,3,10,2,0,5,1234' +
    '56,1,tz:-18000000000|0,0,0',
    'cmp|2024,3,10,0,30,5,0,1,tz:-18000000000|2024,3,10,0,30,5,0,1,NewY' +
    'ork|True~0',
    'diff|2024,3,10,0,30,5,0,1,tz:-18000000000|2024,3,10,0,30,5,0,1,New' +
    'York|0,0,0',
    'cmp|2024,4,7,6,0,5,0,0,utc|2024,4,7,6,0,5,0,0,tz:0:Z|True~0',
    'diff|2024,4,7,6,0,5,0,0,utc|2024,4,7,6,0,5,0,0,tz:0:Z|0,0,0',
    'cmp|2024,3,10,1,30,0,0,1,NewYork|2024,03,10,01,30,00,000000,1,NewY' +
    'ork|True~0',
    'diff|2024,3,10,1,30,0,0,1,NewYork|2024,03,10,01,30,00,000000,1,New' +
    'York|0,0,0',
    'cmp|2025,1,1,2,59,0,7000,1,tz:0:|2025,1,1,2,59,0,7000,1,later|Fals' +
    'e~1',
    'diff|2025,1,1,2,59,0,7000,1,tz:0:|2025,1,1,2,59,0,7000,1,later|0,3' +
    '600,0',
    'cmp|2024,10,6,1,59,0,0,1,tz:-12345000006:it''s|2024,10,6,1,59,0,0,' +
    '1,NewYork|False~-1',
    'diff|2024,10,6,1,59,0,0,1,tz:-12345000006:it''s|2024,10,6,1,59,0,0' +
    ',1,NewYork|-1,84345,6',
    'cmp|2024,2,29,7,30,0,0,0,NewYork|2024,2,29,7,30,0,0,0,NewYork|True' +
    '~0',
    'diff|2024,2,29,7,30,0,0,0,NewYork|2024,2,29,7,30,0,0,0,NewYork|0,0' +
    ',0',
    'cmp|2024,3,31,12,0,0,7000,0,NewYork|2024,10,6,23,0,0,7000,1,East|F' +
    'alse~-1',
    'diff|2024,3,31,12,0,0,7000,0,NewYork|2024,10,6,23,0,0,7000,1,East|' +
    '-190,46800,0',
    'cmp|2024,7,4,2,0,5,0,1,tz:86399999999|2024,7,4,2,0,5,0,1,East|Fals' +
    'e~-1',
    'diff|2024,7,4,2,0,5,0,1,tz:86399999999|2024,7,4,2,0,5,0,1,East|-2,' +
    '72000,1',
    'cmp|2024,10,6,0,59,0,123456,0,utc|2024,10,6,0,59,0,123456,0,tz:0:Z' +
    '|True~0',
    'diff|2024,10,6,0,59,0,123456,0,utc|2024,10,6,0,59,0,123456,0,tz:0:' +
    'Z|0,0,0',
    'cmp|2025,1,1,1,0,0,0,0,tz:-12345000006:it''s|2025,1,1,1,0,0,0,0,da' +
    'y|!offset must be a timedelta strictly between -timedelta(hours=24' +
    ') and timedelta(hours=24).~!offset must be a timedelta strictly be' +
    'tween -timedelta(hours=24) and timedelta(hours=24).',
    'diff|2025,1,1,1,0,0,0,0,tz:-12345000006:it''s|2025,1,1,1,0,0,0,0,d' +
    'ay|!offset must be a timedelta strictly between -timedelta(hours=2' +
    '4) and timedelta(hours=24).',
    'cmp|2024,11,3,2,59,5,7000,0,plus|2024,11,3,2,59,5,7000,0,tz:207000' +
    '00000|False~1',
    'diff|2024,11,3,2,59,5,7000,0,plus|2024,11,3,2,59,5,7000,0,tz:20700' +
    '000000|0,15300,0',
    'cmp|2024,4,7,0,30,0,7000,1,tz:0:Z|2024,04,07,00,30,00,007000,1,tz:' +
    '0:Z|True~0',
    'diff|2024,4,7,0,30,0,7000,1,tz:0:Z|2024,04,07,00,30,00,007000,1,tz' +
    ':0:Z|0,0,0',
    'cmp|2024,2,29,1,30,0,123456,0,tz:-18000000000|2024,2,29,1,30,0,123' +
    '456,0,Rule|True~0',
    'diff|2024,2,29,1,30,0,123456,0,tz:-18000000000|2024,2,29,1,30,0,12' +
    '3456,0,Rule|0,0,0',
    'cmp|2024,11,3,2,0,0,7000,1,utc|2024,10,6,12,30,5,7000,1,utc|False~' +
    '1',
    'diff|2024,11,3,2,0,0,7000,1,utc|2024,10,6,12,30,5,7000,1,utc|27,48' +
    '595,0',
    'cmp|2024,10,6,1,0,5,0,0,tz:0:|2024,4,7,1,30,0,0,0,East|False~1',
    'diff|2024,10,6,1,0,5,0,0,tz:0:|2024,4,7,1,30,0,0,0,East|181,70205,' +
    '0',
    'cmp|2024,7,4,2,0,5,0,0,utc|2024,11,3,6,59,0,0,1,utc|False~-1',
    'diff|2024,7,4,2,0,5,0,0,utc|2024,11,3,6,59,0,0,1,utc|-123,68465,0',
    'cmp|2024,2,29,2,30,5,0,0,East|2024,2,29,2,30,5,0,0,East|True~0',
    'diff|2024,2,29,2,30,5,0,0,East|2024,2,29,2,30,5,0,0,East|0,0,0',
    'cmp|2024,2,29,0,59,5,123456,1,tz:0:Z|2025,1,1,12,0,0,0,1,utc|False' +
    '~-1',
    'diff|2024,2,29,0,59,5,123456,1,tz:0:Z|2025,1,1,12,0,0,0,1,utc|-308' +
    ',46745,123456',
    'cmp|2024,2,29,1,30,0,123456,1,East|2024,02,29,01,30,00,123456,0,Ne' +
    'wYork|True~0',
    'diff|2024,2,29,1,30,0,123456,1,East|2024,02,29,01,30,00,123456,0,N' +
    'ewYork|0,0,0',
    'cmp|2024,3,31,23,30,0,0,1,none|2024,3,31,23,30,0,0,1,dstnone|False' +
    '~!can''t compare offset-naive and offset-aware datetimes',
    'diff|2024,3,31,23,30,0,0,1,none|2024,3,31,23,30,0,0,1,dstnone|!can' +
    '''t subtract offset-naive and offset-aware datetimes',
    'cmp|2024,11,3,6,0,0,0,1,London|2024,11,03,06,00,00,000000,1,London' +
    '|True~0',
    'diff|2024,11,3,6,0,0,0,1,London|2024,11,03,06,00,00,000000,1,Londo' +
    'n|0,0,0',
    'cmp|2024,10,6,12,30,5,0,0,East|2024,10,06,12,30,05,000000,0,East|T' +
    'rue~0',
    'diff|2024,10,6,12,30,5,0,0,East|2024,10,06,12,30,05,000000,0,East|' +
    '0,0,0',
    'cmp|2025,1,1,6,30,0,123456,1,tz:0:Z|2024,7,4,6,59,0,0,0,utc|False~' +
    '1',
    'diff|2025,1,1,6,30,0,123456,1,tz:0:Z|2024,7,4,6,59,0,0,0,utc|180,8' +
    '4660,123456',
    'cmp|2024,3,10,23,0,5,7000,1,Rule|2024,3,10,23,0,5,7000,1,NewYork|T' +
    'rue~0',
    'diff|2024,3,10,23,0,5,7000,1,Rule|2024,3,10,23,0,5,7000,1,NewYork|' +
    '0,0,0',
    'cmp|2025,1,1,1,30,0,0,0,East|2024,7,4,2,59,5,0,0,East|False~1',
    'diff|2025,1,1,1,30,0,0,0,East|2024,7,4,2,59,5,0,0,East|180,81055,0',
    'cmp|2024,7,4,6,59,0,0,0,London|2024,3,10,2,59,5,0,0,London|False~1',
    'diff|2024,7,4,6,59,0,0,0,London|2024,3,10,2,59,5,0,0,London|116,14' +
    '395,0',
    'cmp|2024,4,7,2,0,0,7000,0,tz:0:Z|2024,04,07,03,00,00,007000,0,Lond' +
    'on|True~0',
    'diff|2024,4,7,2,0,0,7000,0,tz:0:Z|2024,04,07,03,00,00,007000,0,Lon' +
    'don|0,0,0',
    'cmp|2024,3,10,0,0,5,0,0,tz:0:Z|2024,03,10,00,00,05,000000,0,London' +
    '|True~0',
    'diff|2024,3,10,0,0,5,0,0,tz:0:Z|2024,03,10,00,00,05,000000,0,Londo' +
    'n|0,0,0',
    'cmp|2024,10,27,2,0,5,0,0,London|2024,10,27,02,00,05,000000,0,tz:0:' +
    'Z|True~0',
    'diff|2024,10,27,2,0,5,0,0,London|2024,10,27,02,00,05,000000,0,tz:0' +
    ':Z|0,0,0',
    'cmp|2024,4,7,2,0,0,123456,1,tz:86399999999|2024,4,7,2,0,0,123456,1' +
    ',-|False~!can''t compare offset-naive and offset-aware datetimes',
    'diff|2024,4,7,2,0,0,123456,1,tz:86399999999|2024,4,7,2,0,0,123456,' +
    '1,-|!can''t subtract offset-naive and offset-aware datetimes',
    'cmp|2024,10,27,7,30,0,0,1,London|2024,10,27,07,30,00,000000,0,tz:0' +
    ':Z|True~0',
    'diff|2024,10,27,7,30,0,0,1,London|2024,10,27,07,30,00,000000,0,tz:' +
    '0:Z|0,0,0',
    'cmp|2024,3,31,1,30,0,123456,0,other|2024,10,6,12,0,5,0,0,Same|Fals' +
    'e~-1',
    'diff|2024,3,31,1,30,0,123456,0,other|2024,10,6,12,0,5,0,0,Same|-18' +
    '9,8995,123456',
    'cmp|2024,2,29,12,30,5,0,0,Same|2024,3,31,12,59,0,0,1,NewYork|False' +
    '~-1',
    'diff|2024,2,29,12,30,5,0,0,Same|2024,3,31,12,59,0,0,1,NewYork|-32,' +
    '41465,0',
    'cmp|2025,1,1,0,30,5,0,0,NewYork|2025,1,1,0,30,5,0,0,flip|False~1',
    'diff|2025,1,1,0,30,5,0,0,NewYork|2025,1,1,0,30,5,0,0,flip|0,21600,' +
    '0',
    'cmp|2024,10,6,7,59,0,0,0,London|2024,11,3,12,30,0,123456,1,London|' +
    'False~-1',
    'diff|2024,10,6,7,59,0,0,0,London|2024,11,3,12,30,0,123456,1,London' +
    '|-29,70139,876544',
    'cmp|2024,3,10,7,30,0,0,1,day|2024,3,10,7,30,0,0,1,bare|!offset mus' +
    't be a timedelta strictly between -timedelta(hours=24) and timedel' +
    'ta(hours=24).~!offset must be a timedelta strictly between -timede' +
    'lta(hours=24) and timedelta(hours=24).',
    'diff|2024,3,10,7,30,0,0,1,day|2024,3,10,7,30,0,0,1,bare|!offset mu' +
    'st be a timedelta strictly between -timedelta(hours=24) and timede' +
    'lta(hours=24).',
    'cmp|2024,11,3,2,59,5,7000,1,utc|2024,2,29,3,30,0,7000,1,utc|False~' +
    '1',
    'diff|2024,11,3,2,59,5,7000,1,utc|2024,2,29,3,30,0,7000,1,utc|247,8' +
    '4545,0',
    'cmp|2024,3,10,6,59,5,0,0,tz:0:Z|2024,3,10,6,59,5,0,0,day|!offset m' +
    'ust be a timedelta strictly between -timedelta(hours=24) and timed' +
    'elta(hours=24).~!offset must be a timedelta strictly between -time' +
    'delta(hours=24) and timedelta(hours=24).',
    'diff|2024,3,10,6,59,5,0,0,tz:0:Z|2024,3,10,6,59,5,0,0,day|!offset ' +
    'must be a timedelta strictly between -timedelta(hours=24) and time' +
    'delta(hours=24).',
    'cmp|2024,3,31,0,0,0,0,1,tz:0:Z|2024,3,31,0,0,0,0,1,London|True~0',
    'diff|2024,3,31,0,0,0,0,1,tz:0:Z|2024,3,31,0,0,0,0,1,London|0,0,0',
    'cmp|2024,4,7,23,30,0,7000,1,NewYork|2024,11,3,23,30,0,123456,0,Eas' +
    't|False~-1',
    'diff|2024,4,7,23,30,0,7000,1,NewYork|2024,11,3,23,30,0,123456,0,Ea' +
    'st|-211,82799,883544',
    'cmp|2024,11,3,6,30,5,0,1,East|2024,11,03,06,30,05,000000,0,NewYork' +
    '|True~0',
    'diff|2024,11,3,6,30,5,0,1,East|2024,11,03,06,30,05,000000,0,NewYor' +
    'k|0,0,0',
    'cmp|2024,4,7,1,0,5,7000,1,most|2024,4,7,1,0,5,7000,1,tz:0:Z|False~' +
    '-1',
    'diff|2024,4,7,1,0,5,7000,1,most|2024,4,7,1,0,5,7000,1,tz:0:Z|-1,60' +
    ',0',
    'cmp|2024,3,31,0,0,0,0,0,tz:-18000000000|2024,03,31,01,00,00,000000' +
    ',0,Rule|True~0',
    'diff|2024,3,31,0,0,0,0,0,tz:-18000000000|2024,03,31,01,00,00,00000' +
    '0,0,Rule|0,0,0',
    'cmp|2024,10,27,12,59,0,0,0,Rule|2024,10,27,12,59,00,000000,0,Rule|' +
    'True~0',
    'diff|2024,10,27,12,59,0,0,0,Rule|2024,10,27,12,59,00,000000,0,Rule' +
    '|0,0,0',
    'cmp|2024,10,6,2,0,0,0,1,none|2024,10,6,2,0,0,0,1,most|False~!can''' +
    't compare offset-naive and offset-aware datetimes',
    'diff|2024,10,6,2,0,0,0,1,none|2024,10,6,2,0,0,0,1,most|!can''t sub' +
    'tract offset-naive and offset-aware datetimes',
    'cmp|2024,7,4,12,0,0,123456,1,Rule|2024,07,04,12,00,00,123456,0,Eas' +
    't|True~0',
    'diff|2024,7,4,12,0,0,123456,1,Rule|2024,07,04,12,00,00,123456,0,Ea' +
    'st|0,0,0',
    'cmp|2024,7,4,6,0,0,0,0,summer|2024,07,04,05,00,00,000000,0,flip|Fa' +
    'lse~0',
    'diff|2024,7,4,6,0,0,0,0,summer|2024,07,04,05,00,00,000000,0,flip|0' +
    ',0,0',
    'cmp|2024,4,7,1,0,0,7000,0,tz:0:Z|2024,04,07,01,00,00,007000,0,utc|' +
    'True~0',
    'diff|2024,4,7,1,0,0,7000,0,tz:0:Z|2024,04,07,01,00,00,007000,0,utc' +
    '|0,0,0',
    'cmp|2024,3,10,1,30,5,7000,1,tz:0:Z|2024,3,31,2,30,5,0,1,utc|False~' +
    '-1',
    'diff|2024,3,10,1,30,5,7000,1,tz:0:Z|2024,3,31,2,30,5,0,1,utc|-22,8' +
    '2800,7000',
    'cmp|2024,3,31,3,0,0,0,0,tz:-86399999999|2024,04,01,03,59,59,999999' +
    ',0,London|True~0',
    'diff|2024,3,31,3,0,0,0,0,tz:-86399999999|2024,04,01,03,59,59,99999' +
    '9,0,London|0,0,0',
    'cmp|2024,10,6,1,0,0,0,0,London|2024,10,27,12,59,0,0,1,tz:0:Z|False' +
    '~-1',
    'diff|2024,10,6,1,0,0,0,0,London|2024,10,27,12,59,0,0,1,tz:0:Z|-22,' +
    '39660,0',
    'cmp|2024,10,6,2,30,5,0,0,tz:0:Z|2024,10,6,2,0,5,7000,0,tz:0:Z|Fals' +
    'e~1',
    'diff|2024,10,6,2,30,5,0,0,tz:0:Z|2024,10,6,2,0,5,7000,0,tz:0:Z|0,1' +
    '799,993000',
    'cmp|2024,3,10,23,59,0,123456,1,day|2024,10,27,2,0,0,123456,1,later' +
    '|!offset must be a timedelta strictly between -timedelta(hours=24)' +
    ' and timedelta(hours=24).~!offset must be a timedelta strictly bet' +
    'ween -timedelta(hours=24) and timedelta(hours=24).',
    'diff|2024,3,10,23,59,0,123456,1,day|2024,10,27,2,0,0,123456,1,late' +
    'r|!offset must be a timedelta strictly between -timedelta(hours=24' +
    ') and timedelta(hours=24).',
    'cmp|2024,7,4,2,59,5,7000,1,East|2024,11,3,6,0,5,0,1,East|False~-1',
    'diff|2024,7,4,2,59,5,7000,1,East|2024,11,3,6,0,5,0,1,East|-123,755' +
    '40,7000',
    'cmp|2024,4,7,1,0,0,123456,1,utc|2024,10,27,2,59,0,0,0,London|False' +
    '~-1',
    'diff|2024,4,7,1,0,0,123456,1,utc|2024,10,27,2,59,0,0,0,London|-204' +
    ',79260,123456',
    'cmp|2024,11,3,12,30,0,7000,1,tz:-86399999999|2024,10,6,6,0,0,12345' +
    '6,0,bare|!a tzinfo subclass must implement utcoffset()~!a tzinfo s' +
    'ubclass must implement utcoffset()',
    'diff|2024,11,3,12,30,0,7000,1,tz:-86399999999|2024,10,6,6,0,0,1234' +
    '56,0,bare|!a tzinfo subclass must implement utcoffset()',
    'cmp|2025,1,1,1,0,0,0,0,tz:0:Z|2025,1,1,1,0,0,0,0,utc|True~0',
    'diff|2025,1,1,1,0,0,0,0,tz:0:Z|2025,1,1,1,0,0,0,0,utc|0,0,0',
    'cmp|2024,4,7,12,30,0,0,0,utc|2024,4,7,12,30,0,0,0,tz:0:Z|True~0',
    'diff|2024,4,7,12,30,0,0,0,utc|2024,4,7,12,30,0,0,0,tz:0:Z|0,0,0',
    'cmp|2024,3,10,7,0,5,0,0,East|2024,2,29,6,30,5,7000,0,tz:-180000000' +
    '00|False~1',
    'diff|2024,3,10,7,0,5,0,0,East|2024,2,29,6,30,5,7000,0,tz:-18000000' +
    '000|9,84599,993000',
    'cmp|2024,10,27,1,30,5,123456,0,later|2024,10,27,1,30,5,123456,0,ot' +
    'her|False~-1',
    'diff|2024,10,27,1,30,5,123456,0,later|2024,10,27,1,30,5,123456,0,o' +
    'ther|-1,64800,0',
    'cmp|2024,10,27,7,30,5,0,1,East|2024,10,27,06,30,05,000000,0,tz:-18' +
    '000000000|True~0',
    'diff|2024,10,27,7,30,5,0,1,East|2024,10,27,06,30,05,000000,0,tz:-1' +
    '8000000000|0,0,0',
    'cmp|2025,1,1,0,59,5,0,0,NewYork|2024,3,31,6,0,5,0,1,tz:-1800000000' +
    '0|False~1',
    'diff|2025,1,1,0,59,5,0,0,NewYork|2024,3,31,6,0,5,0,1,tz:-180000000' +
    '00|275,68340,0',
    'cmp|2024,11,3,0,0,0,7000,0,London|2024,11,3,2,0,5,7000,0,London|Fa' +
    'lse~-1',
    'diff|2024,11,3,0,0,0,7000,0,London|2024,11,3,2,0,5,7000,0,London|-' +
    '1,79195,0',
    'cmp|2024,2,29,7,59,5,0,1,tz:-18000000000|2024,02,29,07,59,05,00000' +
    '0,0,East|True~0',
    'diff|2024,2,29,7,59,5,0,1,tz:-18000000000|2024,02,29,07,59,05,0000' +
    '00,0,East|0,0,0',
    'cmp|2024,4,7,0,30,0,0,0,tz:-18000000000|2024,4,7,0,30,0,0,0,NewYor' +
    'k|False~1',
    'diff|2024,4,7,0,30,0,0,0,tz:-18000000000|2024,4,7,0,30,0,0,0,NewYo' +
    'rk|0,3600,0',
    'cmp|2024,3,10,1,0,5,0,1,NewYork|2024,7,4,1,30,5,7000,0,East|False~' +
    '-1',
    'diff|2024,3,10,1,0,5,0,1,NewYork|2024,7,4,1,30,5,7000,0,East|-116,' +
    '1799,993000',
    'cmp|2024,10,27,2,59,0,0,0,East|2024,10,27,06,59,00,000000,0,tz:0|T' +
    'rue~0',
    'diff|2024,10,27,2,59,0,0,0,East|2024,10,27,06,59,00,000000,0,tz:0|' +
    '0,0,0',
    'cmp|2024,3,10,12,30,5,0,0,NewYork|2024,10,6,23,30,0,0,1,tz:-180000' +
    '00000|False~-1',
    'diff|2024,3,10,12,30,5,0,0,NewYork|2024,10,6,23,30,0,0,1,tz:-18000' +
    '000000|-211,43205,0',
    'cmp|2024,3,31,1,59,0,0,0,tz:0:Z|2024,03,31,01,59,00,000000,0,utc|T' +
    'rue~0',
    'diff|2024,3,31,1,59,0,0,0,tz:0:Z|2024,03,31,01,59,00,000000,0,utc|' +
    '0,0,0',
    'cmp|2024,2,29,0,0,0,0,1,tz:-86399999999|2024,2,29,0,0,0,0,1,NewYor' +
    'k|False~1',
    'diff|2024,2,29,0,0,0,0,1,tz:-86399999999|2024,2,29,0,0,0,0,1,NewYo' +
    'rk|0,68399,999999',
    'cmp|2024,10,6,12,59,0,0,1,London|2024,3,31,12,30,0,0,1,London|Fals' +
    'e~1',
    'diff|2024,10,6,12,59,0,0,1,London|2024,3,31,12,30,0,0,1,London|189' +
    ',1740,0',
    'cmp|2024,10,27,12,0,0,7000,0,East|2024,10,27,2,30,0,0,1,East|False' +
    '~1',
    'diff|2024,10,27,12,0,0,7000,0,East|2024,10,27,2,30,0,0,1,East|0,34' +
    '200,7000',
    'cmp|2024,2,29,0,59,0,123456,0,tz:0:Z|2024,3,10,12,30,5,7000,0,plus' +
    '|False~-1',
    'diff|2024,2,29,0,59,0,123456,0,tz:0:Z|2024,3,10,12,30,5,7000,0,plu' +
    's|-11,50335,116456',
    'cmp|2024,4,7,0,59,5,0,0,tz:0|2024,2,29,6,59,0,7000,1,flip|False~1',
    'diff|2024,4,7,0,59,5,0,0,tz:0|2024,2,29,6,59,0,7000,1,flip|37,7200' +
    '4,993000',
    'cmp|2024,10,27,12,0,0,123456,1,London|2024,10,27,12,0,0,123456,1,u' +
    'tc|True~0',
    'diff|2024,10,27,12,0,0,123456,1,London|2024,10,27,12,0,0,123456,1,' +
    'utc|0,0,0',
    'cmp|2024,3,10,3,0,0,123456,1,tz:-18000000000|2024,03,10,03,00,00,1' +
    '23456,1,tz:-18000000000|True~0',
    'diff|2024,3,10,3,0,0,123456,1,tz:-18000000000|2024,03,10,03,00,00,' +
    '123456,1,tz:-18000000000|0,0,0',
    'cmp|2024,10,6,1,30,0,0,1,tz:-18000000000|2024,10,06,02,30,00,00000' +
    '0,0,Rule|True~0',
    'diff|2024,10,6,1,30,0,0,1,tz:-18000000000|2024,10,06,02,30,00,0000' +
    '00,0,Rule|0,0,0',
    'cmp|2024,10,6,1,59,0,7000,1,summer|2024,11,3,3,59,0,0,0,tz:2070000' +
    '0000|False~-1',
    'diff|2024,10,6,1,59,0,7000,1,summer|2024,11,3,3,59,0,0,0,tz:207000' +
    '00000|-28,6300,7000',
    'cmp|2024,10,27,23,59,0,123456,1,East|2024,10,6,6,30,0,7000,0,NewYo' +
    'rk|False~1',
    'diff|2024,10,27,23,59,0,123456,1,East|2024,10,6,6,30,0,7000,0,NewY' +
    'ork|21,62940,116456',
    'cmp|2024,10,27,12,30,0,7000,0,bare|2024,10,27,12,30,0,7000,0,summe' +
    'r|!a tzinfo subclass must implement utcoffset()~!a tzinfo subclass' +
    ' must implement utcoffset()',
    'diff|2024,10,27,12,30,0,7000,0,bare|2024,10,27,12,30,0,7000,0,summ' +
    'er|!a tzinfo subclass must implement utcoffset()',
    'cmp|2024,3,31,3,30,5,7000,0,utc|2024,3,10,2,30,0,123456,0,tz:0:Z|F' +
    'alse~1',
    'diff|2024,3,31,3,30,5,7000,0,utc|2024,3,10,2,30,0,123456,0,tz:0:Z|' +
    '21,3604,883544',
    'cmp|2025,1,1,1,59,0,0,1,tz:0:Z|2025,1,1,1,59,0,0,1,tz:0:Z|True~0',
    'diff|2025,1,1,1,59,0,0,1,tz:0:Z|2025,1,1,1,59,0,0,1,tz:0:Z|0,0,0',
    'cmp|2024,7,4,6,0,0,0,0,tz:0:Z|2024,2,29,23,0,0,0,0,London|False~1',
    'diff|2024,7,4,6,0,0,0,0,tz:0:Z|2024,2,29,23,0,0,0,0,London|125,252' +
    '00,0',
    'cmp|2024,10,6,2,0,0,123456,0,tz:-18000000000|2024,4,7,2,0,0,7000,1' +
    ',East|False~1',
    'diff|2024,10,6,2,0,0,123456,0,tz:-18000000000|2024,4,7,2,0,0,7000,' +
    '1,East|182,3600,116456',
    'cmp|2025,1,1,2,0,0,0,1,utc|2024,4,7,2,0,0,7000,1,London|False~1',
    'diff|2025,1,1,2,0,0,0,1,utc|2024,4,7,2,0,0,7000,1,London|269,3599,' +
    '993000',
    'cmp|2024,10,6,0,59,0,0,1,NewYork|2024,10,6,0,59,0,0,1,Rule|True~0',
    'diff|2024,10,6,0,59,0,0,1,NewYork|2024,10,6,0,59,0,0,1,Rule|0,0,0',
    'cmp|2025,1,1,0,0,5,0,0,East|2025,01,01,00,00,05,000000,0,Rule|True' +
    '~0',
    'diff|2025,1,1,0,0,5,0,0,East|2025,01,01,00,00,05,000000,0,Rule|0,0' +
    ',0',
    'cmp|2024,3,10,3,0,5,0,0,none|2024,10,27,1,0,0,0,0,minus|!offset mu' +
    'st be a timedelta strictly between -timedelta(hours=24) and timede' +
    'lta(hours=24).~!offset must be a timedelta strictly between -timed' +
    'elta(hours=24) and timedelta(hours=24).',
    'diff|2024,3,10,3,0,5,0,0,none|2024,10,27,1,0,0,0,0,minus|!offset m' +
    'ust be a timedelta strictly between -timedelta(hours=24) and timed' +
    'elta(hours=24).',
    'cmp|2024,3,10,7,59,5,123456,1,tz:0:Z|2024,3,10,7,59,5,123456,1,tz:' +
    '0:Z|True~0',
    'diff|2024,3,10,7,59,5,123456,1,tz:0:Z|2024,3,10,7,59,5,123456,1,tz' +
    ':0:Z|0,0,0',
    'cmp|2025,1,1,0,0,0,7000,0,plus|2024,2,29,1,0,0,0,0,summer|False~1',
    'diff|2025,1,1,0,0,0,7000,0,plus|2024,2,29,1,0,0,0,0,summer|306,846' +
    '00,7000',
    'cmp|2024,2,29,23,30,0,0,0,later|2024,02,29,17,30,00,000000,0,NewYo' +
    'rk|True~0',
    'diff|2024,2,29,23,30,0,0,0,later|2024,02,29,17,30,00,000000,0,NewY' +
    'ork|0,0,0',
    'cmp|2024,7,4,1,30,0,0,0,utc|2024,7,4,1,30,0,0,0,tz:3600000000|Fals' +
    'e~1',
    'diff|2024,7,4,1,30,0,0,0,utc|2024,7,4,1,30,0,0,0,tz:3600000000|0,3' +
    '600,0',
    'cmp|2024,3,31,1,0,5,0,1,utc|2024,03,31,01,00,05,000000,0,tz:0:Z|Tr' +
    'ue~0',
    'diff|2024,3,31,1,0,5,0,1,utc|2024,03,31,01,00,05,000000,0,tz:0:Z|0' +
    ',0,0',
    'cmp|2024,7,4,1,59,5,0,0,Rule|2024,7,4,1,59,5,0,0,NewYork|True~0',
    'diff|2024,7,4,1,59,5,0,0,Rule|2024,7,4,1,59,5,0,0,NewYork|0,0,0',
    'cmp|2024,2,29,3,59,5,0,1,NewYork|2024,11,3,0,59,0,7000,1,East|Fals' +
    'e~-1',
    'diff|2024,2,29,3,59,5,0,1,NewYork|2024,11,3,0,59,0,7000,1,East|-24' +
    '8,14404,993000',
    'cmp|2024,3,31,1,0,0,7000,0,Pacific|2024,3,31,1,0,0,7000,0,tz:-1234' +
    '5000006:it''s|False~1',
    'diff|2024,3,31,1,0,0,7000,0,Pacific|2024,3,31,1,0,0,7000,0,tz:-123' +
    '45000006:it''s|0,12854,999994',
    'cmp|2024,4,7,0,30,5,7000,0,Rule|2024,4,7,0,30,5,7000,0,East|True~0',
    'diff|2024,4,7,0,30,5,7000,0,Rule|2024,4,7,0,30,5,7000,0,East|0,0,0',
    'cmp|2025,1,1,6,0,0,0,1,Rule|2024,2,29,1,59,0,0,1,tz:0|False~1',
    'diff|2025,1,1,6,0,0,0,1,Rule|2024,2,29,1,59,0,0,1,tz:0|307,32460,0',
    'cmp|2024,3,10,1,59,0,0,1,bare|2024,3,10,1,59,0,0,1,London|!a tzinf' +
    'o subclass must implement utcoffset()~!a tzinfo subclass must impl' +
    'ement utcoffset()',
    'diff|2024,3,10,1,59,0,0,1,bare|2024,3,10,1,59,0,0,1,London|!a tzin' +
    'fo subclass must implement utcoffset()',
    'cmp|2024,7,4,3,0,5,0,1,NewYork|2024,3,31,7,30,0,0,0,NewYork|False~' +
    '1',
    'diff|2024,7,4,3,0,5,0,1,NewYork|2024,3,31,7,30,0,0,0,NewYork|94,70' +
    '205,0',
    'cmp|2024,4,7,1,59,0,123456,0,tz:0:Z|2024,4,7,1,59,0,123456,0,tz:0:' +
    'Z|True~0',
    'diff|2024,4,7,1,59,0,123456,0,tz:0:Z|2024,4,7,1,59,0,123456,0,tz:0' +
    ':Z|0,0,0',
    'cmp|2025,1,1,6,30,5,7000,0,flip|2025,1,1,2,59,0,0,0,-|False~!can''' +
    't compare offset-naive and offset-aware datetimes',
    'diff|2025,1,1,6,30,5,7000,0,flip|2025,1,1,2,59,0,0,0,-|!can''t sub' +
    'tract offset-naive and offset-aware datetimes',
    'cmp|2024,2,29,6,59,5,0,0,London|2024,2,29,6,59,5,0,0,tz:0:Z|True~0',
    'diff|2024,2,29,6,59,5,0,0,London|2024,2,29,6,59,5,0,0,tz:0:Z|0,0,0',
    'cmp|2025,1,1,6,59,0,0,1,utc|2024,2,29,3,59,0,0,1,tz:0:Z|False~1',
    'diff|2025,1,1,6,59,0,0,1,utc|2024,2,29,3,59,0,0,1,tz:0:Z|307,10800' +
    ',0',
    'cmp|2024,10,6,1,59,0,123456,0,tz:0:Z|2024,10,27,1,30,0,0,1,tz:0:Z|' +
    'False~-1',
    'diff|2024,10,6,1,59,0,123456,0,tz:0:Z|2024,10,27,1,30,0,0,1,tz:0:Z' +
    '|-21,1740,123456',
    'cmp|2024,4,7,1,30,5,0,1,NewYork|2024,4,7,1,30,5,0,1,tz:-1800000000' +
    '0|False~-1',
    'diff|2024,4,7,1,30,5,0,1,NewYork|2024,4,7,1,30,5,0,1,tz:-180000000' +
    '00|-1,82800,0',
    'cmp|2025,1,1,23,59,0,0,0,utc|2024,10,27,23,0,0,0,1,tz:0:Z|False~1',
    'diff|2025,1,1,23,59,0,0,0,utc|2024,10,27,23,0,0,0,1,tz:0:Z|66,3540' +
    ',0',
    'cmp|2024,3,31,2,0,5,7000,1,utc|2024,11,3,7,0,0,0,0,utc|False~-1',
    'diff|2024,3,31,2,0,5,7000,1,utc|2024,11,3,7,0,0,0,0,utc|-218,68405' +
    ',7000',
    'cmp|2024,4,7,2,59,0,123456,1,tz:0:|2024,4,7,2,59,0,123456,1,most|F' +
    'alse~1',
    'diff|2024,4,7,2,59,0,123456,1,tz:0:|2024,4,7,2,59,0,123456,1,most|' +
    '0,86340,0',
    'cmp|2024,11,3,1,59,0,7000,1,tz:-18000000000|2024,7,4,23,30,0,12345' +
    '6,0,tz:-18000000000|False~1',
    'diff|2024,11,3,1,59,0,7000,1,tz:-18000000000|2024,7,4,23,30,0,1234' +
    '56,0,tz:-18000000000|121,8939,883544',
    'cmp|2024,10,6,1,30,0,0,1,day|2024,10,6,1,30,0,0,1,tz:3600000000|!o' +
    'ffset must be a timedelta strictly between -timedelta(hours=24) an' +
    'd timedelta(hours=24).~!offset must be a timedelta strictly betwee' +
    'n -timedelta(hours=24) and timedelta(hours=24).',
    'diff|2024,10,6,1,30,0,0,1,day|2024,10,6,1,30,0,0,1,tz:3600000000|!' +
    'offset must be a timedelta strictly between -timedelta(hours=24) a' +
    'nd timedelta(hours=24).',
    'cmp|2024,2,29,6,59,0,0,1,NewYork|2024,2,29,6,59,0,0,1,East|True~0',
    'diff|2024,2,29,6,59,0,0,1,NewYork|2024,2,29,6,59,0,0,1,East|0,0,0',
    'cmp|2024,2,29,1,59,5,0,0,utc|2024,02,29,01,59,05,000000,0,London|T' +
    'rue~0',
    'diff|2024,2,29,1,59,5,0,0,utc|2024,02,29,01,59,05,000000,0,London|' +
    '0,0,0',
    'cmp|2024,11,3,23,0,5,0,1,London|2024,11,3,23,0,5,0,1,utc|True~0',
    'diff|2024,11,3,23,0,5,0,1,London|2024,11,3,23,0,5,0,1,utc|0,0,0',
    'cmp|2025,1,1,1,30,0,0,0,London|2024,10,27,1,59,5,0,1,utc|False~1',
    'diff|2025,1,1,1,30,0,0,0,London|2024,10,27,1,59,5,0,1,utc|65,84655' +
    ',0',
    'cmp|2024,10,6,2,0,0,0,0,later|2024,10,27,7,30,0,7000,0,tz:86399999' +
    '999|False~-1',
    'diff|2024,10,6,2,0,0,0,0,later|2024,10,27,7,30,0,7000,0,tz:8639999' +
    '9999|-21,62999,992999',
    'cmp|2024,10,27,2,30,5,0,1,tz:0:Z|2024,11,3,2,30,5,123456,0,utc|Fal' +
    'se~-1',
    'diff|2024,10,27,2,30,5,0,1,tz:0:Z|2024,11,3,2,30,5,123456,0,utc|-8' +
    ',86399,876544',
    'cmp|2025,1,1,23,30,5,0,0,later|2024,7,4,1,30,0,7000,1,Pacific|Fals' +
    'e~1',
    'diff|2025,1,1,23,30,5,0,0,later|2024,7,4,1,30,0,7000,1,Pacific|181' +
    ',50404,993000',
    'cmp|2024,3,10,3,30,0,123456,1,tz:-18000000000|2024,10,6,1,59,0,700' +
    '0,1,tz:-18000000000|False~-1',
    'diff|2024,3,10,3,30,0,123456,1,tz:-18000000000|2024,10,6,1,59,0,70' +
    '00,1,tz:-18000000000|-210,5460,116456',
    'cmp|2025,1,1,23,59,5,0,0,London|2025,1,1,23,59,5,0,0,London|True~0',
    'diff|2025,1,1,23,59,5,0,0,London|2025,1,1,23,59,5,0,0,London|0,0,0',
    'cmp|2024,10,27,7,59,5,123456,0,tz:-18000000000|2024,2,29,6,0,5,123' +
    '456,1,East|False~1',
    'diff|2024,10,27,7,59,5,123456,0,tz:-18000000000|2024,2,29,6,0,5,12' +
    '3456,1,East|241,7140,0',
    'cmp|2024,4,7,7,59,0,0,1,Rule|2024,4,7,7,59,0,0,1,tz:-18000000000|F' +
    'alse~-1',
    'diff|2024,4,7,7,59,0,0,1,Rule|2024,4,7,7,59,0,0,1,tz:-18000000000|' +
    '-1,82800,0',
    'cmp|2024,10,27,0,0,5,0,1,tz:0:Z|2024,7,4,0,30,0,123456,1,East|Fals' +
    'e~1',
    'diff|2024,10,27,0,0,5,0,1,tz:0:Z|2024,7,4,0,30,0,123456,1,East|114' +
    ',70204,876544',
    'cmp|2024,11,3,6,30,0,0,1,Rule|2024,11,03,06,30,00,000000,0,NewYork' +
    '|True~0',
    'diff|2024,11,3,6,30,0,0,1,Rule|2024,11,03,06,30,00,000000,0,NewYor' +
    'k|0,0,0',
    'cmp|2024,7,4,7,30,5,123456,1,tz:0:Z|2024,3,31,1,59,5,0,0,utc|False' +
    '~1',
    'diff|2024,7,4,7,30,5,123456,1,tz:0:Z|2024,3,31,1,59,5,0,0,utc|95,1' +
    '9860,123456',
    'cmp|2024,4,7,6,59,5,0,0,tz:0:Z|2024,04,07,06,59,05,000000,0,tz:0:Z' +
    '|True~0',
    'diff|2024,4,7,6,59,5,0,0,tz:0:Z|2024,04,07,06,59,05,000000,0,tz:0:' +
    'Z|0,0,0',
    'cmp|2024,3,31,1,30,5,0,0,London|2024,3,31,1,30,5,0,0,London|True~0',
    'diff|2024,3,31,1,30,5,0,0,London|2024,3,31,1,30,5,0,0,London|0,0,0',
    'cmp|2025,1,1,1,59,5,123456,1,Rule|2024,3,10,3,59,5,123456,0,NewYor' +
    'k|False~1',
    'diff|2025,1,1,1,59,5,123456,1,Rule|2024,3,10,3,59,5,123456,0,NewYo' +
    'rk|296,82800,0',
    'cmp|2025,1,1,0,0,5,0,0,London|2025,01,01,00,00,05,000000,0,utc|Tru' +
    'e~0',
    'diff|2025,1,1,0,0,5,0,0,London|2025,01,01,00,00,05,000000,0,utc|0,' +
    '0,0',
    'cmp|2024,4,7,23,59,0,0,1,London|2024,10,27,3,0,0,0,0,tz:0:Z|False~' +
    '-1',
    'diff|2024,4,7,23,59,0,0,1,London|2024,10,27,3,0,0,0,0,tz:0:Z|-203,' +
    '71940,0',
    'cmp|2024,2,29,7,59,0,0,1,utc|2024,10,27,2,0,0,0,1,utc|False~-1',
    'diff|2024,2,29,7,59,0,0,1,utc|2024,10,27,2,0,0,0,1,utc|-241,21540,' +
    '0',
    'cmp|2024,11,3,1,0,0,123456,0,Rule|2024,11,3,1,0,0,123456,0,Rule|Tr' +
    'ue~0',
    'diff|2024,11,3,1,0,0,123456,0,Rule|2024,11,3,1,0,0,123456,0,Rule|0' +
    ',0,0',
    'cmp|2024,3,31,1,30,5,0,0,tz:-18000000000|2024,10,6,1,30,0,0,1,East' +
    '|False~-1',
    'diff|2024,3,31,1,30,5,0,0,tz:-18000000000|2024,10,6,1,30,0,0,1,Eas' +
    't|-189,3605,0',
    'cmp|2024,3,31,2,59,0,0,0,East|2024,03,31,02,59,00,000000,0,East|Tr' +
    'ue~0',
    'diff|2024,3,31,2,59,0,0,0,East|2024,03,31,02,59,00,000000,0,East|0' +
    ',0,0',
    'cmp|2024,7,4,2,0,0,0,1,London|2024,7,4,2,0,0,0,1,utc|False~-1',
    'diff|2024,7,4,2,0,0,0,1,London|2024,7,4,2,0,0,0,1,utc|-1,82800,0',
    'cmp|2024,10,27,0,30,0,7000,1,tz:-18000000000|2024,10,27,01,30,00,0' +
    '07000,0,East|True~0',
    'diff|2024,10,27,0,30,0,7000,1,tz:-18000000000|2024,10,27,01,30,00,' +
    '007000,0,East|0,0,0',
    'cmp|2024,11,3,7,0,0,0,0,tz:0|2024,7,4,12,0,0,7000,0,summer|False~1',
    'diff|2024,11,3,7,0,0,0,0,tz:0|2024,7,4,12,0,0,7000,0,summer|121,75' +
    '599,993000',
    'cmp|2024,7,4,3,0,0,0,1,London|2025,1,1,2,30,0,123456,1,London|Fals' +
    'e~-1',
    'diff|2024,7,4,3,0,0,0,1,London|2025,1,1,2,30,0,123456,1,London|-18' +
    '1,1799,876544',
    'cmp|2025,1,1,7,0,0,0,1,East|2025,1,1,7,0,0,0,1,East|True~0',
    'diff|2025,1,1,7,0,0,0,1,East|2025,1,1,7,0,0,0,1,East|0,0,0',
    'cmp|2024,10,6,1,0,0,0,1,East|2024,3,10,2,59,0,0,1,Rule|False~1',
    'diff|2024,10,6,1,0,0,0,1,East|2024,3,10,2,59,0,0,1,Rule|209,79260,' +
    '0',
    'cmp|2024,11,3,2,0,5,0,0,NewYork|2024,10,6,1,30,5,0,1,East|False~1',
    'diff|2024,11,3,2,0,5,0,0,NewYork|2024,10,6,1,30,5,0,1,East|28,5400' +
    ',0',
    'cmp|2024,10,27,1,59,0,7000,1,London|2024,10,27,01,59,00,007000,0,u' +
    'tc|False~0',
    'diff|2024,10,27,1,59,0,7000,1,London|2024,10,27,01,59,00,007000,0,' +
    'utc|0,0,0',
    'cmp|2024,3,10,6,0,0,0,1,tz:0:Z|2024,03,10,06,00,00,000000,0,utc|Tr' +
    'ue~0',
    'diff|2024,3,10,6,0,0,0,1,tz:0:Z|2024,03,10,06,00,00,000000,0,utc|0' +
    ',0,0',
    'cmp|2024,11,3,2,59,0,0,0,tz:-18000000000|2024,11,03,02,59,00,00000' +
    '0,0,NewYork|True~0',
    'diff|2024,11,3,2,59,0,0,0,tz:-18000000000|2024,11,03,02,59,00,0000' +
    '00,0,NewYork|0,0,0',
    'cmp|2024,2,29,2,30,0,0,1,East|2024,02,29,02,30,00,000000,0,NewYork' +
    '|True~0',
    'diff|2024,2,29,2,30,0,0,1,East|2024,02,29,02,30,00,000000,0,NewYor' +
    'k|0,0,0',
    'cmp|2024,2,29,1,30,0,0,1,tz:0|2024,2,29,1,30,0,0,1,minus|!offset m' +
    'ust be a timedelta strictly between -timedelta(hours=24) and timed' +
    'elta(hours=24).~!offset must be a timedelta strictly between -time' +
    'delta(hours=24) and timedelta(hours=24).',
    'diff|2024,2,29,1,30,0,0,1,tz:0|2024,2,29,1,30,0,0,1,minus|!offset ' +
    'must be a timedelta strictly between -timedelta(hours=24) and time' +
    'delta(hours=24).',
    'cmp|2024,11,3,23,59,0,7000,1,NewYork|2024,7,4,1,30,0,123456,1,NewY' +
    'ork|False~1',
    'diff|2024,11,3,23,59,0,7000,1,NewYork|2024,7,4,1,30,0,123456,1,New' +
    'York|122,80939,883544',
    'cmp|2025,1,1,2,59,0,123456,1,Rule|2024,7,4,0,30,0,123456,0,Rule|Fa' +
    'lse~1',
    'diff|2025,1,1,2,59,0,123456,1,Rule|2024,7,4,0,30,0,123456,0,Rule|1' +
    '81,8940,0',
    'cmp|2024,2,29,2,59,0,0,1,tz:0:Z|2024,2,29,2,59,0,0,1,tz:0:Z|True~0',
    'diff|2024,2,29,2,59,0,0,1,tz:0:Z|2024,2,29,2,59,0,0,1,tz:0:Z|0,0,0',
    'cmp|2024,3,10,2,30,5,0,0,bare|2024,10,6,2,30,0,123456,1,London|!a ' +
    'tzinfo subclass must implement utcoffset()~!a tzinfo subclass must' +
    ' implement utcoffset()',
    'diff|2024,3,10,2,30,5,0,0,bare|2024,10,6,2,30,0,123456,1,London|!a' +
    ' tzinfo subclass must implement utcoffset()',
    'cmp|2024,2,29,2,0,0,7000,1,utc|2024,2,29,2,0,0,7000,1,utc|True~0',
    'diff|2024,2,29,2,0,0,7000,1,utc|2024,2,29,2,0,0,7000,1,utc|0,0,0',
    'cmp|2024,10,6,1,59,0,0,1,tz:0:Z|2024,10,6,1,59,0,0,1,utc|True~0',
    'diff|2024,10,6,1,59,0,0,1,tz:0:Z|2024,10,6,1,59,0,0,1,utc|0,0,0',
    'cmp|2024,7,4,7,30,5,123456,1,East|2024,7,4,7,30,5,123456,1,tz:-180' +
    '00000000|False~-1',
    'diff|2024,7,4,7,30,5,123456,1,East|2024,7,4,7,30,5,123456,1,tz:-18' +
    '000000000|-1,82800,0',
    'cmp|2024,11,3,1,59,0,123456,0,tz:3600000000|2024,11,03,02,59,00,12' +
    '3456,0,summer|True~0',
    'diff|2024,11,3,1,59,0,123456,0,tz:3600000000|2024,11,03,02,59,00,1' +
    '23456,0,summer|0,0,0',
    'cmp|2024,3,10,6,0,5,0,1,tz:0:Z|2024,3,10,6,0,5,0,1,tz:86399999999|' +
    'False~1',
    'diff|2024,3,10,6,0,5,0,1,tz:0:Z|2024,3,10,6,0,5,0,1,tz:86399999999' +
    '|0,86399,999999',
    'cmp|2024,2,29,1,30,5,0,1,tz:0:|2024,7,4,0,0,0,7000,0,Same|False~-1',
    'diff|2024,2,29,1,30,5,0,1,tz:0:|2024,7,4,0,0,0,7000,0,Same|-126,34' +
    '204,993000',
    'cmp|2024,11,3,23,0,5,123456,0,tz:0:Z|2024,10,6,6,59,0,123456,0,mos' +
    't|False~1',
    'diff|2024,11,3,23,0,5,123456,0,tz:0:Z|2024,10,6,6,59,0,123456,0,mo' +
    'st|29,57605,0',
    'cmp|2024,3,10,1,0,0,123456,0,tz:-18000000000|2024,3,31,0,0,5,0,0,E' +
    'ast|False~-1',
    'diff|2024,3,10,1,0,0,123456,0,tz:-18000000000|2024,3,31,0,0,5,0,0,' +
    'East|-21,7195,123456',
    'cmp|2024,3,10,2,30,5,7000,1,utc|2024,03,10,02,30,05,007000,0,tz:0:' +
    'Z|True~0',
    'diff|2024,3,10,2,30,5,7000,1,utc|2024,03,10,02,30,05,007000,0,tz:0' +
    ':Z|0,0,0',
    'cmp|2025,1,1,7,59,0,0,1,NewYork|2025,1,1,7,59,0,0,1,Rule|True~0',
    'diff|2025,1,1,7,59,0,0,1,NewYork|2025,1,1,7,59,0,0,1,Rule|0,0,0',
    'cmp|2024,3,10,12,0,0,0,1,tz:0:Z|2024,2,29,2,59,0,0,0,utc|False~1',
    'diff|2024,3,10,12,0,0,0,1,tz:0:Z|2024,2,29,2,59,0,0,0,utc|10,32460' +
    ',0',
    'cmp|2025,1,1,6,59,0,0,1,London|2024,7,4,7,0,5,0,0,London|False~1',
    'diff|2025,1,1,6,59,0,0,1,London|2024,7,4,7,0,5,0,0,London|180,8633' +
    '5,0',
    'cmp|2024,2,29,12,0,0,7000,1,Rule|2024,7,4,2,59,0,123456,1,Rule|Fal' +
    'se~-1',
    'diff|2024,2,29,12,0,0,7000,1,Rule|2024,7,4,2,59,0,123456,1,Rule|-1' +
    '26,32459,883544',
    'cmp|2024,10,27,23,59,5,7000,0,London|2024,11,3,2,0,0,7000,1,utc|Fa' +
    'lse~-1',
    'diff|2024,10,27,23,59,5,7000,0,London|2024,11,3,2,0,0,7000,1,utc|-' +
    '7,79145,0',
    'cmp|2024,10,27,12,0,0,7000,1,tz:3600000000|2024,10,27,11,00,00,007' +
    '000,0,tz:0:Z|True~0',
    'diff|2024,10,27,12,0,0,7000,1,tz:3600000000|2024,10,27,11,00,00,00' +
    '7000,0,tz:0:Z|0,0,0',
    'cmp|2024,4,7,7,59,0,0,1,Pacific|2024,3,31,1,0,5,123456,1,tz:0:Z|Fa' +
    'lse~1',
    'diff|2024,4,7,7,59,0,0,1,Pacific|2024,3,31,1,0,5,123456,1,tz:0:Z|7' +
    ',50334,876544',
    'cmp|2025,1,1,6,0,0,0,1,Lord|2025,1,1,6,0,0,0,1,NewYork|False~-1',
    'diff|2025,1,1,6,0,0,0,1,Lord|2025,1,1,6,0,0,0,1,NewYork|-1,28800,0',
    'cmp|2024,4,7,6,30,0,123456,1,tz:0:|2024,3,31,7,0,0,0,1,tz:0|False~' +
    '1',
    'diff|2024,4,7,6,30,0,123456,1,tz:0:|2024,3,31,7,0,0,0,1,tz:0|6,846' +
    '00,123456',
    'cmp|2024,10,6,3,59,0,0,0,tz:0|2024,10,27,6,59,5,7000,0,tz:20700000' +
    '000|False~-1',
    'diff|2024,10,6,3,59,0,0,0,tz:0|2024,10,27,6,59,5,7000,0,tz:2070000' +
    '0000|-21,9894,993000',
    'cmp|2024,4,7,1,59,0,123456,0,most|2024,04,06,03,00,00,123456,0,tz:' +
    '3600000000:CET|True~0',
    'diff|2024,4,7,1,59,0,123456,0,most|2024,04,06,03,00,00,123456,0,tz' +
    ':3600000000:CET|0,0,0',
    'cmp|2025,1,1,1,30,5,0,1,utc|2025,01,01,01,30,05,000000,0,tz:0:Z|Tr' +
    'ue~0',
    'diff|2025,1,1,1,30,5,0,1,utc|2025,01,01,01,30,05,000000,0,tz:0:Z|0' +
    ',0,0',
    'cmp|2024,2,29,1,0,0,0,1,day|2024,10,27,3,59,0,0,1,dstnone|!offset ' +
    'must be a timedelta strictly between -timedelta(hours=24) and time' +
    'delta(hours=24).~!offset must be a timedelta strictly between -tim' +
    'edelta(hours=24) and timedelta(hours=24).',
    'diff|2024,2,29,1,0,0,0,1,day|2024,10,27,3,59,0,0,1,dstnone|!offset' +
    ' must be a timedelta strictly between -timedelta(hours=24) and tim' +
    'edelta(hours=24).',
    'cmp|2024,3,31,7,30,0,123456,1,London|2024,3,31,2,59,5,0,1,London|F' +
    'alse~1',
    'diff|2024,3,31,7,30,0,123456,1,London|2024,3,31,2,59,5,0,1,London|' +
    '0,16255,123456',
    'cmp|2024,2,29,1,0,0,7000,0,Rule|2024,02,29,01,00,00,007000,0,NewYo' +
    'rk|True~0',
    'diff|2024,2,29,1,0,0,7000,0,Rule|2024,02,29,01,00,00,007000,0,NewY' +
    'ork|0,0,0',
    'cmp|2024,11,3,3,30,0,0,1,Rule|2024,10,27,1,30,5,0,1,tz:-1800000000' +
    '0|False~1',
    'diff|2024,11,3,3,30,0,0,1,Rule|2024,10,27,1,30,5,0,1,tz:-180000000' +
    '00|7,7195,0',
    'cmp|2025,1,1,23,59,5,0,0,summer|2025,1,1,23,59,5,0,0,bare|!a tzinf' +
    'o subclass must implement utcoffset()~!a tzinfo subclass must impl' +
    'ement utcoffset()',
    'diff|2025,1,1,23,59,5,0,0,summer|2025,1,1,23,59,5,0,0,bare|!a tzin' +
    'fo subclass must implement utcoffset()',
    'cmp|2024,3,31,23,30,0,123456,0,East|2024,3,10,6,59,0,0,0,East|Fals' +
    'e~1',
    'diff|2024,3,31,23,30,0,123456,0,East|2024,3,10,6,59,0,0,0,East|21,' +
    '59460,123456',
    'cmp|2024,4,7,23,59,0,0,0,utc|2024,04,07,23,59,00,000000,0,tz:0:Z|T' +
    'rue~0',
    'diff|2024,4,7,23,59,0,0,0,utc|2024,04,07,23,59,00,000000,0,tz:0:Z|' +
    '0,0,0',
    'cmp|2024,7,4,3,0,0,7000,0,London|2024,10,27,6,59,0,0,1,London|Fals' +
    'e~-1',
    'diff|2024,7,4,3,0,0,7000,0,London|2024,10,27,6,59,0,0,1,London|-11' +
    '6,72060,7000',
    'cmp|2024,10,6,2,0,0,0,0,London|2024,10,06,02,00,00,000000,0,London' +
    '|True~0',
    'diff|2024,10,6,2,0,0,0,0,London|2024,10,06,02,00,00,000000,0,Londo' +
    'n|0,0,0',
    'cmp|2024,3,10,2,0,0,0,0,East|2024,3,10,1,59,0,0,0,tz:-18000000000|' +
    'False~1',
    'diff|2024,3,10,2,0,0,0,0,East|2024,3,10,1,59,0,0,0,tz:-18000000000' +
    '|0,60,0',
    'cmp|2024,3,10,12,30,0,0,0,utc|2024,2,29,2,30,0,7000,1,utc|False~1',
    'diff|2024,3,10,12,30,0,0,0,utc|2024,2,29,2,30,0,7000,1,utc|10,3599' +
    '9,993000',
    'cmp|2024,10,27,6,59,0,0,1,tz:0:Z|2024,10,27,06,59,00,000000,1,tz:0' +
    ':Z|True~0',
    'diff|2024,10,27,6,59,0,0,1,tz:0:Z|2024,10,27,06,59,00,000000,1,tz:' +
    '0:Z|0,0,0',
    'cmp|2024,2,29,1,59,5,0,1,utc|2024,02,29,01,59,05,000000,0,tz:0:Z|T' +
    'rue~0',
    'diff|2024,2,29,1,59,5,0,1,utc|2024,02,29,01,59,05,000000,0,tz:0:Z|' +
    '0,0,0',
    'cmp|2024,7,4,12,30,0,7000,1,London|2024,7,4,12,30,0,7000,1,tz:0:Z|' +
    'False~-1',
    'diff|2024,7,4,12,30,0,7000,1,London|2024,7,4,12,30,0,7000,1,tz:0:Z' +
    '|-1,82800,0',
    'cmp|2024,3,10,1,30,0,0,0,utc|2024,03,10,01,30,00,000000,0,London|T' +
    'rue~0',
    'diff|2024,3,10,1,30,0,0,0,utc|2024,03,10,01,30,00,000000,0,London|' +
    '0,0,0',
    'cmp|2025,1,1,1,0,5,7000,1,London|2025,1,1,1,0,5,7000,1,London|True' +
    '~0',
    'diff|2025,1,1,1,0,5,7000,1,London|2025,1,1,1,0,5,7000,1,London|0,0' +
    ',0',
    'cmp|2024,2,29,2,59,5,0,0,Rule|2024,02,29,02,59,05,000000,0,East|Tr' +
    'ue~0',
    'diff|2024,2,29,2,59,5,0,0,Rule|2024,02,29,02,59,05,000000,0,East|0' +
    ',0,0',
    'cmp|2024,7,4,23,0,5,0,1,East|2024,4,7,12,30,0,0,1,East|False~1',
    'diff|2024,7,4,23,0,5,0,1,East|2024,4,7,12,30,0,0,1,East|88,37805,0',
    'cmp|2024,7,4,0,59,0,0,0,tz:0:Z|2024,2,29,0,30,0,0,1,tz:0:Z|False~1',
    'diff|2024,7,4,0,59,0,0,0,tz:0:Z|2024,2,29,0,30,0,0,1,tz:0:Z|126,17' +
    '40,0',
    'cmp|2025,1,1,12,30,0,0,0,utc|2025,01,01,12,30,00,000000,0,tz:0:Z|T' +
    'rue~0',
    'diff|2025,1,1,12,30,0,0,0,utc|2025,01,01,12,30,00,000000,0,tz:0:Z|' +
    '0,0,0',
    'cmp|2024,10,27,0,59,0,7000,1,London|2024,10,27,0,59,0,7000,1,Londo' +
    'n|True~0',
    'diff|2024,10,27,0,59,0,7000,1,London|2024,10,27,0,59,0,7000,1,Lond' +
    'on|0,0,0',
    'cmp|2024,11,3,2,59,5,123456,1,tz:-12345000006:it''s|2024,11,3,2,59' +
    ',5,123456,1,Rule|False~-1',
    'diff|2024,11,3,2,59,5,123456,1,tz:-12345000006:it''s|2024,11,3,2,5' +
    '9,5,123456,1,Rule|-1,80745,6',
    'cmp|2024,4,7,7,30,0,0,1,utc|2024,3,31,0,59,5,7000,1,dstnone|False~' +
    '1',
    'diff|2024,4,7,7,30,0,0,1,utc|2024,3,31,0,59,5,7000,1,dstnone|7,270' +
    '54,993000',
    'cmp|2024,4,7,2,30,5,0,1,utc|2024,04,07,02,30,05,000000,0,tz:0:Z|Tr' +
    'ue~0',
    'diff|2024,4,7,2,30,5,0,1,utc|2024,04,07,02,30,05,000000,0,tz:0:Z|0' +
    ',0,0',
    'cmp|2025,1,1,2,0,0,123456,0,East|2025,01,01,02,00,00,123456,0,Rule' +
    '|True~0',
    'diff|2025,1,1,2,0,0,123456,0,East|2025,01,01,02,00,00,123456,0,Rul' +
    'e|0,0,0',
    'cmp|2024,3,10,0,59,5,0,0,day|2025,1,1,12,0,0,0,0,Rule|!offset must' +
    ' be a timedelta strictly between -timedelta(hours=24) and timedelt' +
    'a(hours=24).~!offset must be a timedelta strictly between -timedel' +
    'ta(hours=24) and timedelta(hours=24).',
    'diff|2024,3,10,0,59,5,0,0,day|2025,1,1,12,0,0,0,0,Rule|!offset mus' +
    't be a timedelta strictly between -timedelta(hours=24) and timedel' +
    'ta(hours=24).',
    'cmp|2025,1,1,1,0,5,123456,0,Rule|2025,1,1,1,0,5,123456,0,Rule|True' +
    '~0',
    'diff|2025,1,1,1,0,5,123456,0,Rule|2025,1,1,1,0,5,123456,0,Rule|0,0' +
    ',0',
    'cmp|2024,11,3,7,59,0,0,1,other|2024,3,10,7,0,0,0,0,plus|False~1',
    'diff|2024,11,3,7,59,0,0,1,other|2024,3,10,7,0,0,0,0,plus|238,26940' +
    ',0',
    'cmp|2024,10,6,2,30,0,0,0,later|2024,10,07,01,29,59,999999,0,tz:863' +
    '99999999|True~0',
    'diff|2024,10,6,2,30,0,0,0,later|2024,10,07,01,29,59,999999,0,tz:86' +
    '399999999|0,0,0',
    'cmp|2024,2,29,23,0,0,0,0,utc|2024,2,29,0,59,0,123456,0,utc|False~1',
    'diff|2024,2,29,23,0,0,0,0,utc|2024,2,29,0,59,0,123456,0,utc|0,7925' +
    '9,876544',
    'cmp|2024,11,3,6,59,0,123456,1,summer|2024,11,3,6,59,0,123456,1,dst' +
    'none|False~-1',
    'diff|2024,11,3,6,59,0,123456,1,summer|2024,11,3,6,59,0,123456,1,ds' +
    'tnone|-1,82800,0',
    'cmp|2024,7,4,6,30,5,123456,0,tz:0:Z|2024,07,04,07,30,05,123456,0,L' +
    'ondon|True~0',
    'diff|2024,7,4,6,30,5,123456,0,tz:0:Z|2024,07,04,07,30,05,123456,0,' +
    'London|0,0,0',
    'cmp|2024,7,4,6,0,0,7000,1,East|2024,7,4,6,0,0,7000,1,Rule|True~0',
    'diff|2024,7,4,6,0,0,7000,1,East|2024,7,4,6,0,0,7000,1,Rule|0,0,0',
    'cmp|2024,7,4,6,30,5,7000,0,tz:0:Z|2024,3,31,2,0,0,0,1,utc|False~1',
    'diff|2024,7,4,6,30,5,7000,0,tz:0:Z|2024,3,31,2,0,0,0,1,utc|95,1620' +
    '5,7000',
    'cmp|2024,4,7,2,59,0,0,1,London|2024,3,10,7,30,5,0,0,tz:0|False~1',
    'diff|2024,4,7,2,59,0,0,1,London|2024,3,10,7,30,5,0,0,tz:0|27,66535' +
    ',0',
    'cmp|2024,3,10,23,0,5,0,1,Rule|2024,11,3,2,59,5,123456,1,NewYork|Fa' +
    'lse~-1',
    'diff|2024,3,10,23,0,5,0,1,Rule|2024,11,3,2,59,5,123456,1,NewYork|-' +
    '238,68459,876544',
    'cmp|2024,4,7,1,59,5,0,1,utc|2024,04,07,02,59,05,000000,0,London|Tr' +
    'ue~0',
    'diff|2024,4,7,1,59,5,0,1,utc|2024,04,07,02,59,05,000000,0,London|0' +
    ',0,0',
    'cmp|2024,10,6,2,0,0,0,1,utc|2024,10,27,6,59,0,0,1,utc|False~-1',
    'diff|2024,10,6,2,0,0,0,1,utc|2024,10,27,6,59,0,0,1,utc|-22,68460,0',
    'cmp|2025,1,1,2,59,5,0,0,London|2025,1,1,2,59,5,0,0,London|True~0',
    'diff|2025,1,1,2,59,5,0,0,London|2025,1,1,2,59,5,0,0,London|0,0,0',
    'cmp|2024,10,6,6,30,0,0,0,tz:-86399999999|2025,1,1,23,59,0,0,1,most' +
    '|False~-1',
    'diff|2024,10,6,6,30,0,0,0,tz:-86399999999|2025,1,1,23,59,0,0,1,mos' +
    't|-86,23399,999999',
    'cmp|2024,2,29,2,30,0,123456,0,London|2024,3,10,12,30,0,0,1,flip|Fa' +
    'lse~-1',
    'diff|2024,2,29,2,30,0,123456,0,London|2024,3,10,12,30,0,0,1,flip|-' +
    '11,57600,123456',
    'cmp|2024,3,31,23,59,0,123456,0,tz:-18000000000|2024,04,01,00,59,00' +
    ',123456,0,Rule|True~0',
    'diff|2024,3,31,23,59,0,123456,0,tz:-18000000000|2024,04,01,00,59,0' +
    '0,123456,0,Rule|0,0,0',
    'cmp|2024,2,29,7,59,0,0,0,NewYork|2024,11,3,3,0,0,0,0,East|False~-1',
    'diff|2024,2,29,7,59,0,0,0,NewYork|2024,11,3,3,0,0,0,0,East|-248,17' +
    '940,0',
    'cmp|2024,11,3,1,59,5,0,1,tz:0:|2024,7,4,6,0,5,123456,1,tz:20700000' +
    '000|False~1',
    'diff|2024,11,3,1,59,5,0,1,tz:0:|2024,7,4,6,0,5,123456,1,tz:2070000' +
    '0000|122,6239,876544',
    'cmp|2024,2,29,2,59,5,7000,1,most|2024,2,29,2,59,5,7000,1,tz:360000' +
    '0000:CET|False~-1',
    'diff|2024,2,29,2,59,5,7000,1,most|2024,2,29,2,59,5,7000,1,tz:36000' +
    '00000:CET|-1,3660,0',
    'cmp|2024,4,7,23,0,0,123456,1,tz:3600000000|2024,4,7,23,0,0,123456,' +
    '1,dstnone|True~0',
    'diff|2024,4,7,23,0,0,123456,1,tz:3600000000|2024,4,7,23,0,0,123456' +
    ',1,dstnone|0,0,0',
    'cmp|2024,10,6,7,59,0,0,0,day|2024,10,6,0,0,0,7000,0,tz:-1234500000' +
    '6:it''s|!offset must be a timedelta strictly between -timedelta(ho' +
    'urs=24) and timedelta(hours=24).~!offset must be a timedelta stric' +
    'tly between -timedelta(hours=24) and timedelta(hours=24).',
    'diff|2024,10,6,7,59,0,0,0,day|2024,10,6,0,0,0,7000,0,tz:-123450000' +
    '06:it''s|!offset must be a timedelta strictly between -timedelta(h' +
    'ours=24) and timedelta(hours=24).',
    'cmp|2025,1,1,3,59,5,7000,1,East|2024,7,4,3,0,0,7000,0,tz:-18000000' +
    '000|False~1',
    'diff|2025,1,1,3,59,5,7000,1,East|2024,7,4,3,0,0,7000,0,tz:-1800000' +
    '0000|181,3545,0',
    'cmp|2024,3,31,2,0,0,123456,0,East|2024,3,31,2,0,0,123456,0,tz:-180' +
    '00000000|False~-1',
    'diff|2024,3,31,2,0,0,123456,0,East|2024,3,31,2,0,0,123456,0,tz:-18' +
    '000000000|-1,82800,0',
    'cmp|2024,7,4,1,59,5,7000,1,tz:-18000000000|2024,07,04,01,59,05,007' +
    '000,1,tz:-18000000000|True~0',
    'diff|2024,7,4,1,59,5,7000,1,tz:-18000000000|2024,07,04,01,59,05,00' +
    '7000,1,tz:-18000000000|0,0,0',
    'cmp|2024,10,6,2,59,0,0,1,tz:-18000000000|2024,4,7,1,0,0,0,1,NewYor' +
    'k|False~1',
    'diff|2024,10,6,2,59,0,0,1,tz:-18000000000|2024,4,7,1,0,0,0,1,NewYo' +
    'rk|182,10740,0',
    'cmp|2024,11,3,0,0,0,123456,1,tz:0:Z|2024,11,3,0,0,0,123456,1,tz:0:' +
    'Z|True~0',
    'diff|2024,11,3,0,0,0,123456,1,tz:0:Z|2024,11,3,0,0,0,123456,1,tz:0' +
    ':Z|0,0,0',
    'cmp|2025,1,1,6,30,0,0,1,utc|2025,1,1,6,30,0,0,1,tz:86399999999|Fal' +
    'se~1',
    'diff|2025,1,1,6,30,0,0,1,utc|2025,1,1,6,30,0,0,1,tz:86399999999|0,' +
    '86399,999999',
    'cmp|2024,3,31,2,59,5,7000,0,tz:0:Z|2024,03,31,02,59,05,007000,0,ut' +
    'c|True~0',
    'diff|2024,3,31,2,59,5,7000,0,tz:0:Z|2024,03,31,02,59,05,007000,0,u' +
    'tc|0,0,0',
    'cmp|2024,3,31,2,59,5,0,1,tz:0:Z|2024,3,31,6,30,0,7000,0,tz:0:Z|Fal' +
    'se~-1',
    'diff|2024,3,31,2,59,5,0,1,tz:0:Z|2024,3,31,6,30,0,7000,0,tz:0:Z|-1' +
    ',73744,993000',
    'cmp|2024,3,10,1,30,5,123456,0,minus|2024,10,27,6,59,0,123456,0,tz:' +
    '20700000000|!offset must be a timedelta strictly between -timedelt' +
    'a(hours=24) and timedelta(hours=24).~!offset must be a timedelta s' +
    'trictly between -timedelta(hours=24) and timedelta(hours=24).',
    'diff|2024,3,10,1,30,5,123456,0,minus|2024,10,27,6,59,0,123456,0,tz' +
    ':20700000000|!offset must be a timedelta strictly between -timedel' +
    'ta(hours=24) and timedelta(hours=24).',
    'cmp|2024,3,10,2,30,0,123456,0,East|2024,3,31,23,0,5,0,1,Rule|False' +
    '~-1',
    'diff|2024,3,10,2,30,0,123456,0,East|2024,3,31,23,0,5,0,1,Rule|-22,' +
    '16195,123456',
    'cmp|2024,10,6,3,59,0,0,0,East|2024,10,06,03,59,00,000000,0,Rule|Tr' +
    'ue~0',
    'diff|2024,10,6,3,59,0,0,0,East|2024,10,06,03,59,00,000000,0,Rule|0' +
    ',0,0',
    'cmp|2024,4,7,7,0,5,7000,0,minus|2025,1,1,2,59,0,0,1,Rule|!offset m' +
    'ust be a timedelta strictly between -timedelta(hours=24) and timed' +
    'elta(hours=24).~!offset must be a timedelta strictly between -time' +
    'delta(hours=24) and timedelta(hours=24).',
    'diff|2024,4,7,7,0,5,7000,0,minus|2025,1,1,2,59,0,0,1,Rule|!offset ' +
    'must be a timedelta strictly between -timedelta(hours=24) and time' +
    'delta(hours=24).',
    'cmp|2025,1,1,1,30,5,7000,0,East|2024,10,27,7,30,5,0,0,Rule|False~1',
    'diff|2025,1,1,1,30,5,7000,0,East|2024,10,27,7,30,5,0,0,Rule|65,684' +
    '00,7000',
    'cmp|2024,2,29,2,59,0,7000,1,utc|2024,10,27,6,30,5,0,0,utc|False~-1',
    'diff|2024,2,29,2,59,0,7000,1,utc|2024,10,27,6,30,5,0,0,utc|-242,73' +
    '735,7000',
    'cmp|2024,2,29,2,59,0,0,0,East|2024,7,4,6,0,5,7000,0,Rule|False~-1',
    'diff|2024,2,29,2,59,0,0,0,East|2024,7,4,6,0,5,7000,0,Rule|-127,791' +
    '34,993000',
    'cmp|2024,7,4,3,59,0,0,1,tz:-18000000000|2024,7,4,3,59,0,0,1,East|F' +
    'alse~1',
    'diff|2024,7,4,3,59,0,0,1,tz:-18000000000|2024,7,4,3,59,0,0,1,East|' +
    '0,3600,0',
    'cmp|2024,2,29,2,59,5,7000,0,East|2024,11,3,3,59,0,123456,1,Pacific' +
    '|False~-1',
    'diff|2024,2,29,2,59,5,7000,0,East|2024,11,3,3,59,0,123456,1,Pacifi' +
    'c|-249,72004,883544',
    'cmp|2024,2,29,23,59,5,0,1,NewYork|2025,1,1,3,59,0,0,0,East|False~-' +
    '1',
    'diff|2024,2,29,23,59,5,0,1,NewYork|2025,1,1,3,59,0,0,0,East|-307,7' +
    '2005,0',
    'cmp|2024,10,27,23,0,0,0,0,utc|2024,11,3,0,0,0,0,1,utc|False~-1',
    'diff|2024,10,27,23,0,0,0,0,utc|2024,11,3,0,0,0,0,1,utc|-7,82800,0',
    'cmp|2024,11,3,7,59,0,0,0,East|2024,7,4,0,0,5,123456,1,Rule|False~1',
    'diff|2024,11,3,7,59,0,0,0,East|2024,7,4,0,0,5,123456,1,Rule|122,32' +
    '334,876544',
    'cmp|2024,7,4,2,30,5,7000,1,utc|2024,7,4,2,30,5,7000,1,London|False' +
    '~1',
    'diff|2024,7,4,2,30,5,7000,1,utc|2024,7,4,2,30,5,7000,1,London|0,36' +
    '00,0',
    'cmp|2024,3,10,1,0,5,123456,0,none|2025,1,1,1,30,0,0,0,Pacific|Fals' +
    'e~!can''t compare offset-naive and offset-aware datetimes',
    'diff|2024,3,10,1,0,5,123456,0,none|2025,1,1,1,30,0,0,0,Pacific|!ca' +
    'n''t subtract offset-naive and offset-aware datetimes',
    'cmp|2025,1,1,2,59,0,0,1,plus|2025,1,1,2,59,0,0,1,East|False~-1',
    'diff|2025,1,1,2,59,0,0,1,plus|2025,1,1,2,59,0,0,1,East|-1,63000,0',
    'cmp|2024,10,27,0,30,0,0,0,utc|2024,10,27,0,30,0,0,0,tz:0:Z|True~0',
    'diff|2024,10,27,0,30,0,0,0,utc|2024,10,27,0,30,0,0,0,tz:0:Z|0,0,0',
    'cmp|2024,7,4,6,30,5,0,0,tz:-12345000006:it''s|2024,07,04,10,55,50,' +
    '000006,0,tz:3600000000:CET|True~0',
    'diff|2024,7,4,6,30,5,0,0,tz:-12345000006:it''s|2024,07,04,10,55,50' +
    ',000006,0,tz:3600000000:CET|0,0,0',
    'cmp|2024,10,6,1,0,0,0,0,Lord|2024,10,27,1,0,0,0,1,East|False~-1',
    'diff|2024,10,6,1,0,0,0,0,Lord|2024,10,27,1,0,0,0,1,East|-22,34200,' +
    '0',
    'cmp|2024,10,6,7,30,5,0,0,tz:0:Z|2024,10,27,1,30,0,0,0,London|False' +
    '~-1',
    'diff|2024,10,6,7,30,5,0,0,tz:0:Z|2024,10,27,1,30,0,0,0,London|-21,' +
    '25205,0',
    'cmp|2024,3,10,7,30,5,0,0,Rule|2024,03,10,06,30,05,000000,0,tz:-180' +
    '00000000|True~0',
    'diff|2024,3,10,7,30,5,0,0,Rule|2024,03,10,06,30,05,000000,0,tz:-18' +
    '000000000|0,0,0',
    'cmp|2024,10,6,2,0,5,0,0,tz:-18000000000|2024,10,6,2,0,5,0,0,Rule|F' +
    'alse~1',
    'diff|2024,10,6,2,0,5,0,0,tz:-18000000000|2024,10,6,2,0,5,0,0,Rule|' +
    '0,3600,0',
    'cmp|2024,3,31,6,59,0,7000,1,tz:0:Z|2024,03,31,06,59,00,007000,0,ut' +
    'c|True~0',
    'diff|2024,3,31,6,59,0,7000,1,tz:0:Z|2024,03,31,06,59,00,007000,0,u' +
    'tc|0,0,0',
    'cmp|2024,10,6,0,30,0,0,1,day|2024,3,10,12,59,0,0,1,Lord|!offset mu' +
    'st be a timedelta strictly between -timedelta(hours=24) and timede' +
    'lta(hours=24).~!offset must be a timedelta strictly between -timed' +
    'elta(hours=24) and timedelta(hours=24).',
    'diff|2024,10,6,0,30,0,0,1,day|2024,3,10,12,59,0,0,1,Lord|!offset m' +
    'ust be a timedelta strictly between -timedelta(hours=24) and timed' +
    'elta(hours=24).',
    'cmp|2024,11,3,1,30,0,123456,1,tz:0:Z|2024,11,03,09,30,00,123456,0,' +
    'Same|True~0',
    'diff|2024,11,3,1,30,0,123456,1,tz:0:Z|2024,11,03,09,30,00,123456,0' +
    ',Same|0,0,0',
    'cmp|2024,10,6,23,59,0,7000,0,utc|2024,10,27,12,30,5,0,0,utc|False~' +
    '-1',
    'diff|2024,10,6,23,59,0,7000,0,utc|2024,10,27,12,30,5,0,0,utc|-21,4' +
    '1335,7000',
    'cmp|2025,1,1,0,0,0,123456,1,tz:-18000000000|2025,01,01,00,00,00,12' +
    '3456,0,NewYork|True~0',
    'diff|2025,1,1,0,0,0,123456,1,tz:-18000000000|2025,01,01,00,00,00,1' +
    '23456,0,NewYork|0,0,0',
    'cmp|2025,1,1,1,59,5,7000,0,tz:0:Z|2024,10,27,12,30,0,0,1,tz:360000' +
    '0000:CET|False~1',
    'diff|2025,1,1,1,59,5,7000,0,tz:0:Z|2024,10,27,12,30,0,0,1,tz:36000' +
    '00000:CET|65,52145,7000',
    'cmp|2024,11,3,3,0,0,0,1,NewYork|2024,11,03,03,00,00,000000,0,tz:-1' +
    '8000000000|True~0',
    'diff|2024,11,3,3,0,0,0,1,NewYork|2024,11,03,03,00,00,000000,0,tz:-' +
    '18000000000|0,0,0',
    'cmp|2024,10,27,12,30,0,7000,0,London|2024,10,27,12,30,0,7000,0,utc' +
    '|True~0',
    'diff|2024,10,27,12,30,0,7000,0,London|2024,10,27,12,30,0,7000,0,ut' +
    'c|0,0,0',
    'cmp|2024,10,27,6,30,0,123456,1,badst|2024,10,27,6,30,0,123456,1,tz' +
    ':3600000000:CET|True~0',
    'diff|2024,10,27,6,30,0,123456,1,badst|2024,10,27,6,30,0,123456,1,t' +
    'z:3600000000:CET|0,0,0',
    'cmp|2024,3,10,6,0,0,123456,0,tz:0:Z|2024,3,10,6,0,0,123456,0,Londo' +
    'n|True~0',
    'diff|2024,3,10,6,0,0,123456,0,tz:0:Z|2024,3,10,6,0,0,123456,0,Lond' +
    'on|0,0,0',
    'cmp|2024,7,4,1,30,0,123456,0,East|2024,7,4,1,30,0,123456,0,tz:-180' +
    '00000000|False~-1',
    'diff|2024,7,4,1,30,0,123456,0,East|2024,7,4,1,30,0,123456,0,tz:-18' +
    '000000000|-1,82800,0',
    'cmp|2024,10,27,1,30,5,0,0,Rule|2024,4,7,1,0,5,0,0,Rule|False~1',
    'diff|2024,10,27,1,30,5,0,0,Rule|2024,4,7,1,0,5,0,0,Rule|203,1800,0',
    'cmp|2024,7,4,1,30,0,0,1,tz:0:Z|2024,07,04,01,30,00,000000,1,tz:0:Z' +
    '|True~0',
    'diff|2024,7,4,1,30,0,0,1,tz:0:Z|2024,07,04,01,30,00,000000,1,tz:0:' +
    'Z|0,0,0',
    'cmp|2024,10,27,12,0,0,123456,0,tz:-18000000000|2024,7,4,1,30,0,123' +
    '456,1,Rule|False~1',
    'diff|2024,10,27,12,0,0,123456,0,tz:-18000000000|2024,7,4,1,30,0,12' +
    '3456,1,Rule|115,41400,0',
    'cmp|2024,3,31,12,30,0,0,1,utc|2025,1,1,0,59,5,7000,0,utc|False~-1',
    'diff|2024,3,31,12,30,0,0,1,utc|2025,1,1,0,59,5,7000,0,utc|-276,414' +
    '54,993000',
    'cmp|2024,7,4,7,59,5,0,1,tz:0:Z|2024,4,7,6,30,5,123456,0,tz:0:Z|Fal' +
    'se~1',
    'diff|2024,7,4,7,59,5,0,1,tz:0:Z|2024,4,7,6,30,5,123456,0,tz:0:Z|88' +
    ',5339,876544',
    'cmp|2024,4,7,1,59,5,7000,1,tz:0:Z|2024,04,07,01,59,05,007000,0,utc' +
    '|True~0',
    'diff|2024,4,7,1,59,5,7000,1,tz:0:Z|2024,04,07,01,59,05,007000,0,ut' +
    'c|0,0,0',
    'cmp|2024,2,29,7,59,0,0,1,NewYork|2024,02,29,07,59,00,000000,0,East' +
    '|True~0',
    'diff|2024,2,29,7,59,0,0,1,NewYork|2024,02,29,07,59,00,000000,0,Eas' +
    't|0,0,0',
    'cmp|2024,10,27,7,59,0,123456,1,London|2024,10,27,7,59,0,123456,1,L' +
    'ondon|True~0',
    'diff|2024,10,27,7,59,0,123456,1,London|2024,10,27,7,59,0,123456,1,' +
    'London|0,0,0',
    'cmp|2024,11,3,3,0,0,7000,1,tz:0:Z|2024,4,7,2,0,5,0,0,utc|False~1',
    'diff|2024,11,3,3,0,0,7000,1,tz:0:Z|2024,4,7,2,0,5,0,0,utc|210,3595' +
    ',7000',
    'cmp|2024,10,6,1,59,0,123456,1,tz:20700000000|2024,10,6,1,59,0,1234' +
    '56,1,tz:20700000000|True~0',
    'diff|2024,10,6,1,59,0,123456,1,tz:20700000000|2024,10,6,1,59,0,123' +
    '456,1,tz:20700000000|0,0,0',
    'cmp|2024,3,31,0,30,0,0,0,utc|2024,03,31,00,30,00,000000,0,London|T' +
    'rue~0',
    'diff|2024,3,31,0,30,0,0,0,utc|2024,03,31,00,30,00,000000,0,London|' +
    '0,0,0',
    'cmp|2025,1,1,12,0,0,0,1,London|2025,1,1,12,0,0,0,1,London|True~0',
    'diff|2025,1,1,12,0,0,0,1,London|2025,1,1,12,0,0,0,1,London|0,0,0',
    'cmp|2024,11,3,3,30,0,0,1,summer|2024,11,02,18,30,00,000000,0,Pacif' +
    'ic|True~0',
    'diff|2024,11,3,3,30,0,0,1,summer|2024,11,02,18,30,00,000000,0,Paci' +
    'fic|0,0,0',
    'cmp|2024,4,7,1,59,5,0,0,London|2024,4,7,1,59,5,0,0,tz:0:Z|False~-1',
    'diff|2024,4,7,1,59,5,0,0,London|2024,4,7,1,59,5,0,0,tz:0:Z|-1,8280' +
    '0,0',
    'cmp|2024,11,3,23,30,0,0,1,East|2024,11,03,23,30,00,000000,0,NewYor' +
    'k|True~0',
    'diff|2024,11,3,23,30,0,0,1,East|2024,11,03,23,30,00,000000,0,NewYo' +
    'rk|0,0,0',
    'cmp|2024,10,27,7,0,0,0,0,utc|2024,7,4,2,30,0,0,1,tz:0:Z|False~1',
    'diff|2024,10,27,7,0,0,0,0,utc|2024,7,4,2,30,0,0,1,tz:0:Z|115,16200' +
    ',0',
    'cmp|2024,10,27,1,59,0,123456,1,London|2024,10,27,01,59,00,123456,0' +
    ',utc|False~0',
    'diff|2024,10,27,1,59,0,123456,1,London|2024,10,27,01,59,00,123456,' +
    '0,utc|0,0,0',
    'cmp|2024,10,27,2,30,0,7000,0,tz:-18000000000|2024,10,27,03,30,00,0' +
    '07000,0,Rule|True~0',
    'diff|2024,10,27,2,30,0,7000,0,tz:-18000000000|2024,10,27,03,30,00,' +
    '007000,0,Rule|0,0,0',
    'cmp|2024,11,3,12,59,0,0,1,Pacific|2024,11,3,12,59,0,0,1,Pacific|Tr' +
    'ue~0',
    'diff|2024,11,3,12,59,0,0,1,Pacific|2024,11,3,12,59,0,0,1,Pacific|0' +
    ',0,0',
    'cmp|2024,3,31,1,30,5,0,0,tz:3600000000|2024,3,10,6,59,0,123456,0,o' +
    'ther|False~1',
    'diff|2024,3,31,1,30,5,0,0,tz:3600000000|2024,3,10,6,59,0,123456,0,' +
    'other|20,45064,876544',
    'cmp|2024,4,7,12,30,0,7000,1,London|2024,04,07,12,30,00,007000,1,Lo' +
    'ndon|True~0',
    'diff|2024,4,7,12,30,0,7000,1,London|2024,04,07,12,30,00,007000,1,L' +
    'ondon|0,0,0',
    'cmp|2024,4,7,1,0,0,0,0,tz:-86399999999|2024,4,7,2,0,5,0,1,London|F' +
    'alse~1',
    'diff|2024,4,7,1,0,0,0,0,tz:-86399999999|2024,4,7,2,0,5,0,1,London|' +
    '0,86394,999999',
    'cmp|2024,7,4,23,59,0,0,0,tz:0:Z|2024,10,27,6,30,5,123456,0,tz:0:Z|' +
    'False~-1',
    'diff|2024,7,4,23,59,0,0,0,tz:0:Z|2024,10,27,6,30,5,123456,0,tz:0:Z' +
    '|-115,62934,876544',
    'cmp|2025,1,1,12,59,0,0,0,tz:-18000000000|2024,10,27,23,59,0,0,0,Ne' +
    'wYork|False~1',
    'diff|2025,1,1,12,59,0,0,0,tz:-18000000000|2024,10,27,23,59,0,0,0,N' +
    'ewYork|65,50400,0',
    'cmp|2024,3,31,12,59,0,7000,1,Same|2024,11,3,6,59,0,0,0,none|False~' +
    '!can''t compare offset-naive and offset-aware datetimes',
    'diff|2024,3,31,12,59,0,7000,1,Same|2024,11,3,6,59,0,0,0,none|!can''' +
    't subtract offset-naive and offset-aware datetimes',
    'cmp|2024,10,27,2,0,5,123456,1,utc|2024,7,4,6,30,5,7000,1,London|Fa' +
    'lse~1',
    'diff|2024,10,27,2,0,5,123456,1,utc|2024,7,4,6,30,5,7000,1,London|1' +
    '14,73800,116456',
    'cmp|2024,4,7,1,59,5,0,0,Same|2024,04,06,17,59,05,000000,0,tz:0|Tru' +
    'e~0',
    'diff|2024,4,7,1,59,5,0,0,Same|2024,04,06,17,59,05,000000,0,tz:0|0,' +
    '0,0',
    'cmp|2024,4,7,2,30,0,0,0,tz:0:Z|2024,4,7,1,30,5,0,1,utc|False~1',
    'diff|2024,4,7,2,30,0,0,0,tz:0:Z|2024,4,7,1,30,5,0,1,utc|0,3595,0',
    'cmp|2024,11,3,0,0,0,0,0,tz:-18000000000|2024,11,3,0,0,0,0,0,tz:-18' +
    '000000000|True~0',
    'diff|2024,11,3,0,0,0,0,0,tz:-18000000000|2024,11,3,0,0,0,0,0,tz:-1' +
    '8000000000|0,0,0',
    'cmp|2024,10,27,2,59,0,123456,1,tz:-18000000000|2024,10,27,2,59,0,1' +
    '23456,1,NewYork|False~1',
    'diff|2024,10,27,2,59,0,123456,1,tz:-18000000000|2024,10,27,2,59,0,' +
    '123456,1,NewYork|0,3600,0',
    'cmp|2024,7,4,23,30,0,0,0,London|2024,3,31,6,30,5,123456,1,London|F' +
    'alse~1',
    'diff|2024,7,4,23,30,0,0,0,London|2024,3,31,6,30,5,123456,1,London|' +
    '95,61194,876544',
    'cmp|2025,1,1,1,30,5,0,1,tz:-18000000000|2025,01,01,01,30,05,000000' +
    ',0,NewYork|True~0',
    'diff|2025,1,1,1,30,5,0,1,tz:-18000000000|2025,01,01,01,30,05,00000' +
    '0,0,NewYork|0,0,0',
    'cmp|2024,11,3,6,59,5,0,1,NewYork|2024,11,3,6,59,5,0,1,tz:-18000000' +
    '000|True~0',
    'diff|2024,11,3,6,59,5,0,1,NewYork|2024,11,3,6,59,5,0,1,tz:-1800000' +
    '0000|0,0,0',
    'cmp|2025,1,1,1,0,5,0,1,NewYork|2025,01,01,01,00,05,000000,0,East|T' +
    'rue~0',
    'diff|2025,1,1,1,0,5,0,1,NewYork|2025,01,01,01,00,05,000000,0,East|' +
    '0,0,0',
    'cmp|2024,10,6,6,30,0,0,0,tz:0:Z|2024,10,6,6,30,0,0,0,tz:0:Z|True~0',
    'diff|2024,10,6,6,30,0,0,0,tz:0:Z|2024,10,6,6,30,0,0,0,tz:0:Z|0,0,0',
    'cmp|2024,10,27,1,59,0,123456,0,utc|2024,10,27,01,59,00,123456,1,Lo' +
    'ndon|False~0',
    'diff|2024,10,27,1,59,0,123456,0,utc|2024,10,27,01,59,00,123456,1,L' +
    'ondon|0,0,0',
    'cmp|2024,2,29,23,30,5,0,0,utc|2024,02,29,23,30,05,000000,0,utc|Tru' +
    'e~0',
    'diff|2024,2,29,23,30,5,0,0,utc|2024,02,29,23,30,05,000000,0,utc|0,' +
    '0,0',
    'cmp|2024,10,6,1,0,0,0,1,minus|2024,10,6,12,59,5,7000,1,Same|!offse' +
    't must be a timedelta strictly between -timedelta(hours=24) and ti' +
    'medelta(hours=24).~!offset must be a timedelta strictly between -t' +
    'imedelta(hours=24) and timedelta(hours=24).',
    'diff|2024,10,6,1,0,0,0,1,minus|2024,10,6,12,59,5,7000,1,Same|!offs' +
    'et must be a timedelta strictly between -timedelta(hours=24) and t' +
    'imedelta(hours=24).',
    'cmp|2024,10,6,23,0,0,0,1,utc|2024,3,31,12,0,0,0,0,tz:0:|False~1',
    'diff|2024,10,6,23,0,0,0,1,utc|2024,3,31,12,0,0,0,0,tz:0:|189,39600' +
    ',0',
    'cmp|2024,3,10,0,0,0,0,1,Rule|2024,10,6,2,59,0,0,0,Rule|False~-1',
    'diff|2024,3,10,0,0,0,0,1,Rule|2024,10,6,2,59,0,0,0,Rule|-211,75660' +
    ',0',
    'cmp|2024,10,27,7,30,0,123456,1,utc|2024,4,7,12,30,5,0,1,London|Fal' +
    'se~1',
    'diff|2024,10,27,7,30,0,123456,1,utc|2024,4,7,12,30,5,0,1,London|20' +
    '2,71995,123456',
    'cmp|2024,10,6,2,59,5,123456,1,tz:3600000000|2024,10,6,2,59,5,12345' +
    '6,1,most|False~1',
    'diff|2024,10,6,2,59,5,123456,1,tz:3600000000|2024,10,6,2,59,5,1234' +
    '56,1,most|0,82740,0',
    'cmp|2024,3,10,2,0,0,123456,0,Lord|2024,03,09,16,00,00,123456,0,tz:' +
    '3600000000|True~0',
    'diff|2024,3,10,2,0,0,123456,0,Lord|2024,03,09,16,00,00,123456,0,tz' +
    ':3600000000|0,0,0',
    'cmp|2025,1,1,2,59,5,0,1,NewYork|2024,10,27,1,59,0,123456,1,tz:-180' +
    '00000000|False~1',
    'diff|2025,1,1,2,59,5,0,1,NewYork|2024,10,27,1,59,0,123456,1,tz:-18' +
    '000000000|66,3604,876544',
    'cmp|2024,11,3,12,30,5,7000,1,East|2024,11,3,12,30,5,7000,1,Rule|Tr' +
    'ue~0',
    'diff|2024,11,3,12,30,5,7000,1,East|2024,11,3,12,30,5,7000,1,Rule|0' +
    ',0,0',
    'cmp|2024,2,29,3,30,0,0,0,tz:-18000000000|2024,2,29,3,30,0,0,0,Rule' +
    '|True~0',
    'diff|2024,2,29,3,30,0,0,0,tz:-18000000000|2024,2,29,3,30,0,0,0,Rul' +
    'e|0,0,0',
    'cmp|2025,1,1,6,59,0,0,0,tz:0:Z|2025,1,1,6,59,0,0,0,utc|True~0',
    'diff|2025,1,1,6,59,0,0,0,tz:0:Z|2025,1,1,6,59,0,0,0,utc|0,0,0',
    'cmp|2024,10,27,23,0,5,0,1,Rule|2024,3,31,23,30,0,0,0,Rule|False~1',
    'diff|2024,10,27,23,0,5,0,1,Rule|2024,3,31,23,30,0,0,0,Rule|209,846' +
    '05,0',
    'cmp|2024,11,3,7,30,5,0,0,NewYork|2024,11,03,07,30,05,000000,0,East' +
    '|True~0',
    'diff|2024,11,3,7,30,5,0,0,NewYork|2024,11,03,07,30,05,000000,0,Eas' +
    't|0,0,0',
    'cmp|2024,10,27,0,0,0,7000,0,tz:-12345000006:it''s|2024,10,27,0,0,0' +
    ',7000,0,none|False~!can''t compare offset-naive and offset-aware d' +
    'atetimes',
    'diff|2024,10,27,0,0,0,7000,0,tz:-12345000006:it''s|2024,10,27,0,0,' +
    '0,7000,0,none|!can''t subtract offset-naive and offset-aware datet' +
    'imes',
    'cmp|2024,3,10,1,30,0,0,1,Rule|2025,1,1,6,59,0,7000,1,East|False~-1',
    'diff|2024,3,10,1,30,0,0,1,Rule|2025,1,1,6,59,0,7000,1,East|-298,66' +
    '659,993000',
    'cmp|2024,4,7,3,59,0,0,0,tz:-18000000000|2024,04,07,03,59,00,000000' +
    ',0,tz:-18000000000|True~0',
    'diff|2024,4,7,3,59,0,0,0,tz:-18000000000|2024,04,07,03,59,00,00000' +
    '0,0,tz:-18000000000|0,0,0',
    'cmp|2024,7,4,0,0,5,7000,1,Rule|2024,7,4,6,0,0,0,0,tz:-18000000000|' +
    'False~-1',
    'diff|2024,7,4,0,0,5,7000,1,Rule|2024,7,4,6,0,0,0,0,tz:-18000000000' +
    '|-1,61205,7000',
    'cmp|2024,3,31,2,30,0,123456,1,Rule|2024,3,31,2,30,0,123456,1,East|' +
    'True~0',
    'diff|2024,3,31,2,30,0,123456,1,Rule|2024,3,31,2,30,0,123456,1,East' +
    '|0,0,0',
    'cmp|2024,10,6,7,0,5,7000,0,tz:0:Z|2024,10,06,07,00,05,007000,0,utc' +
    '|True~0',
    'diff|2024,10,6,7,0,5,7000,0,tz:0:Z|2024,10,06,07,00,05,007000,0,ut' +
    'c|0,0,0',
    'cmp|2024,11,3,2,30,0,0,1,tz:3600000000|2024,10,27,6,0,0,7000,0,non' +
    'e|False~!can''t compare offset-naive and offset-aware datetimes',
    'diff|2024,11,3,2,30,0,0,1,tz:3600000000|2024,10,27,6,0,0,7000,0,no' +
    'ne|!can''t subtract offset-naive and offset-aware datetimes',
    'cmp|2024,10,27,7,30,0,0,1,tz:0:|2024,10,27,7,30,0,0,1,dstnone|Fals' +
    'e~1',
    'diff|2024,10,27,7,30,0,0,1,tz:0:|2024,10,27,7,30,0,0,1,dstnone|0,3' +
    '600,0',
    'cmp|2025,1,1,2,30,0,0,1,London|2024,3,10,2,0,5,0,1,dstnone|False~1',
    'diff|2025,1,1,2,30,0,0,1,London|2024,3,10,2,0,5,0,1,dstnone|297,53' +
    '95,0',
    'cmp|2024,4,7,6,59,0,0,1,Rule|2024,04,07,06,59,00,000000,0,NewYork|' +
    'True~0',
    'diff|2024,4,7,6,59,0,0,1,Rule|2024,04,07,06,59,00,000000,0,NewYork' +
    '|0,0,0',
    'cmp|2024,7,4,6,30,5,123456,0,utc|2024,10,27,2,0,5,123456,0,utc|Fal' +
    'se~-1',
    'diff|2024,7,4,6,30,5,123456,0,utc|2024,10,27,2,0,5,123456,0,utc|-1' +
    '15,16200,0',
    'cmp|2024,7,4,12,30,0,123456,0,tz:0:Z|2024,4,7,2,30,0,0,0,London|Fa' +
    'lse~1',
    'diff|2024,7,4,12,30,0,123456,0,tz:0:Z|2024,4,7,2,30,0,0,0,London|8' +
    '8,39600,123456',
    'cmp|2024,10,6,2,30,5,123456,1,utc|2025,1,1,3,59,5,0,0,tz:0:Z|False' +
    '~-1',
    'diff|2024,10,6,2,30,5,123456,1,utc|2025,1,1,3,59,5,0,0,tz:0:Z|-88,' +
    '81060,123456',
    'cmp|2024,10,27,1,59,5,0,1,bare|2024,11,3,0,0,0,123456,0,most|!a tz' +
    'info subclass must implement utcoffset()~!a tzinfo subclass must i' +
    'mplement utcoffset()',
    'diff|2024,10,27,1,59,5,0,1,bare|2024,11,3,0,0,0,123456,0,most|!a t' +
    'zinfo subclass must implement utcoffset()',
    'cmp|2024,10,27,1,59,5,123456,0,East|2024,10,27,1,59,5,123456,0,New' +
    'York|True~0',
    'diff|2024,10,27,1,59,5,123456,0,East|2024,10,27,1,59,5,123456,0,Ne' +
    'wYork|0,0,0',
    'cmp|2024,10,6,2,59,0,123456,0,most|2024,3,10,12,59,0,0,1,tz:360000' +
    '0000:CET|False~1',
    'diff|2024,10,6,2,59,0,123456,0,most|2024,3,10,12,59,0,0,1,tz:36000' +
    '00000:CET|208,54060,123456',
    'cmp|2025,1,1,23,0,5,0,0,tz:3600000000|2024,4,7,0,59,0,7000,0,other' +
    '|False~1',
    'diff|2025,1,1,23,0,5,0,0,tz:3600000000|2024,4,7,0,59,0,7000,0,othe' +
    'r|269,57664,993000',
    'cmp|2025,1,1,1,59,0,0,0,tz:-12345000006:it''s|2025,01,01,06,24,45,' +
    '000006,0,tz:3600000000:CET|True~0',
    'diff|2025,1,1,1,59,0,0,0,tz:-12345000006:it''s|2025,01,01,06,24,45' +
    ',000006,0,tz:3600000000:CET|0,0,0',
    'cmp|2024,3,31,6,30,5,7000,0,other|2024,3,31,6,30,5,7000,0,badst|Fa' +
    'lse~1',
    'diff|2024,3,31,6,30,5,7000,0,other|2024,3,31,6,30,5,7000,0,badst|0' +
    ',21600,0',
    'cmp|2024,7,4,23,0,0,7000,0,tz:0:Z|2024,07,04,23,00,00,007000,0,utc' +
    '|True~0',
    'diff|2024,7,4,23,0,0,7000,0,tz:0:Z|2024,07,04,23,00,00,007000,0,ut' +
    'c|0,0,0',
    'cmp|2024,7,4,7,0,5,0,0,tz:0:Z|2024,07,04,07,00,05,000000,0,utc|Tru' +
    'e~0',
    'diff|2024,7,4,7,0,5,0,0,tz:0:Z|2024,07,04,07,00,05,000000,0,utc|0,' +
    '0,0',
    'cmp|2024,10,27,1,59,5,0,1,East|2024,11,3,23,30,5,0,1,East|False~-1',
    'diff|2024,10,27,1,59,5,0,1,East|2024,11,3,23,30,5,0,1,East|-8,8940' +
    ',0',
    'cmp|2024,3,31,2,30,0,0,1,-|2024,3,31,2,30,0,0,1,dstnone|False~!can' +
    '''t compare offset-naive and offset-aware datetimes',
    'diff|2024,3,31,2,30,0,0,1,-|2024,3,31,2,30,0,0,1,dstnone|!can''t s' +
    'ubtract offset-naive and offset-aware datetimes',
    'cmp|2024,11,3,1,30,0,0,1,East|2024,11,3,1,30,0,0,1,tz:-18000000000' +
    '|False~0',
    'diff|2024,11,3,1,30,0,0,1,East|2024,11,3,1,30,0,0,1,tz:-1800000000' +
    '0|0,0,0',
    'cmp|2024,4,7,2,30,0,0,1,Lord|2024,3,10,0,59,0,7000,1,tz:3600000000' +
    ':CET|False~1',
    'diff|2024,4,7,2,30,0,0,1,Lord|2024,3,10,0,59,0,7000,1,tz:360000000' +
    '0:CET|27,57659,993000',
    'cmp|2024,2,29,0,30,0,0,0,London|2024,02,29,00,30,00,000000,0,tz:0:' +
    'Z|True~0',
    'diff|2024,2,29,0,30,0,0,0,London|2024,02,29,00,30,00,000000,0,tz:0' +
    ':Z|0,0,0',
    'cmp|2024,10,6,7,0,5,0,1,Rule|2024,3,10,2,0,0,7000,0,East|False~1',
    'diff|2024,10,6,7,0,5,0,1,Rule|2024,3,10,2,0,0,7000,0,East|210,1440' +
    '4,993000',
    'cmp|2024,3,10,7,59,5,0,1,London|2024,03,10,03,59,05,000000,0,NewYo' +
    'rk|True~0',
    'diff|2024,3,10,7,59,5,0,1,London|2024,03,10,03,59,05,000000,0,NewY' +
    'ork|0,0,0',
    'cmp|2025,1,1,12,0,5,0,0,tz:0|2024,12,31,12,00,05,000001,0,tz:-8639' +
    '9999999|True~0',
    'diff|2025,1,1,12,0,5,0,0,tz:0|2024,12,31,12,00,05,000001,0,tz:-863' +
    '99999999|0,0,0',
    'cmp|2025,1,1,1,30,0,7000,0,London|2025,01,01,01,30,00,007000,0,tz:' +
    '0:Z|True~0',
    'diff|2025,1,1,1,30,0,7000,0,London|2025,01,01,01,30,00,007000,0,tz' +
    ':0:Z|0,0,0',
    'cmp|2024,10,27,1,59,0,7000,0,badst|2024,10,27,1,59,0,7000,0,tz:-86' +
    '399999999|False~-1',
    'diff|2024,10,27,1,59,0,7000,0,badst|2024,10,27,1,59,0,7000,0,tz:-8' +
    '6399999999|-2,82800,1',
    'cmp|2024,3,10,7,59,5,0,0,East|2024,03,10,07,59,05,000000,0,NewYork' +
    '|True~0',
    'diff|2024,3,10,7,59,5,0,0,East|2024,03,10,07,59,05,000000,0,NewYor' +
    'k|0,0,0',
    'cmp|2024,7,4,0,59,5,7000,0,other|2024,3,31,1,0,0,7000,1,East|False' +
    '~1',
    'diff|2024,7,4,0,59,5,7000,0,other|2024,3,31,1,0,0,7000,1,East|95,3' +
    '545,0',
    'cmp|2024,10,27,2,59,0,0,0,bare|2024,10,27,2,59,0,0,0,minus|!a tzin' +
    'fo subclass must implement utcoffset()~!a tzinfo subclass must imp' +
    'lement utcoffset()',
    'diff|2024,10,27,2,59,0,0,0,bare|2024,10,27,2,59,0,0,0,minus|!a tzi' +
    'nfo subclass must implement utcoffset()',
    'cmp|2025,1,1,1,30,0,0,1,Rule|2024,2,29,23,30,0,0,1,East|False~1',
    'diff|2025,1,1,1,30,0,0,1,Rule|2024,2,29,23,30,0,0,1,East|306,7200,' +
    '0',
    'cmp|2025,1,1,7,0,0,0,1,summer|2024,2,29,1,30,0,0,1,other|False~1',
    'diff|2025,1,1,7,0,0,0,1,summer|2024,2,29,1,30,0,0,1,other|306,8100' +
    '0,0',
    'cmp|2024,2,29,6,30,0,0,0,London|2024,2,29,6,30,0,0,0,tz:0:Z|True~0',
    'diff|2024,2,29,6,30,0,0,0,London|2024,2,29,6,30,0,0,0,tz:0:Z|0,0,0',
    'cmp|2025,1,1,1,30,5,123456,1,day|2025,1,1,1,30,5,123456,1,badst|!o' +
    'ffset must be a timedelta strictly between -timedelta(hours=24) an' +
    'd timedelta(hours=24).~!offset must be a timedelta strictly betwee' +
    'n -timedelta(hours=24) and timedelta(hours=24).',
    'diff|2025,1,1,1,30,5,123456,1,day|2025,1,1,1,30,5,123456,1,badst|!' +
    'offset must be a timedelta strictly between -timedelta(hours=24) a' +
    'nd timedelta(hours=24).',
    'cmp|2024,10,27,0,30,0,0,0,London|2024,10,27,0,30,0,0,0,London|True' +
    '~0',
    'diff|2024,10,27,0,30,0,0,0,London|2024,10,27,0,30,0,0,0,London|0,0' +
    ',0',
    'cmp|2024,3,10,1,30,0,123456,1,NewYork|2024,2,29,1,30,0,0,1,East|Fa' +
    'lse~1',
    'diff|2024,3,10,1,30,0,123456,1,NewYork|2024,2,29,1,30,0,0,1,East|1' +
    '0,0,123456',
    'cmp|2024,7,4,2,30,0,123456,0,tz:-12345000006:it''s|2024,7,4,2,30,0' +
    ',123456,0,day|!offset must be a timedelta strictly between -timede' +
    'lta(hours=24) and timedelta(hours=24).~!offset must be a timedelta' +
    ' strictly between -timedelta(hours=24) and timedelta(hours=24).',
    'diff|2024,7,4,2,30,0,123456,0,tz:-12345000006:it''s|2024,7,4,2,30,' +
    '0,123456,0,day|!offset must be a timedelta strictly between -timed' +
    'elta(hours=24) and timedelta(hours=24).',
    'cmp|2025,1,1,23,30,0,0,0,other|2025,1,1,0,30,0,0,0,tz:-86399999999' +
    '|False~1',
    'diff|2025,1,1,23,30,0,0,0,other|2025,1,1,0,30,0,0,0,tz:-8639999999' +
    '9|0,14400,1',
    'cmp|2025,1,1,2,30,0,7000,0,flip|2024,10,6,3,59,5,7000,0,tz:0:Z|Fal' +
    'se~1',
    'diff|2025,1,1,2,30,0,7000,0,flip|2024,10,6,3,59,5,7000,0,tz:0:Z|86' +
    ',77455,0',
    'cmp|2025,1,1,1,0,0,0,1,none|2024,12,31,20,00,00,000000,0,other|Fal' +
    'se~!can''t compare offset-naive and offset-aware datetimes',
    'diff|2025,1,1,1,0,0,0,1,none|2024,12,31,20,00,00,000000,0,other|!c' +
    'an''t subtract offset-naive and offset-aware datetimes',
    'cmp|2024,10,27,2,30,5,123456,0,East|2024,4,7,12,0,5,123456,0,Rule|' +
    'False~1',
    'diff|2024,10,27,2,30,5,123456,0,East|2024,4,7,12,0,5,123456,0,Rule' +
    '|202,52200,0',
    'add|2025,1,1,2,30,0,123456,1,plus|1,-64768,999999|2025-01-01T08:30' +
    ':33.123455+01:30 fold=0',
    'sub|2025,1,1,2,30,0,123456,1,plus|1,-64768,999999|2024-12-31T20:29' +
    ':27.123457+01:30 fold=0',
    'add|2024,3,10,6,30,0,0,1,Lord|-999999999,57478,0|!date value out o' +
    'f range',
    'sub|2024,3,10,6,30,0,0,1,Lord|-999999999,57478,0|!date value out o' +
    'f range',
    'add|2025,1,1,23,30,0,0,0,Rule|1,-15332,-5|2025-01-02T19:14:27.9999' +
    '95-05:00 fold=0',
    'sub|2025,1,1,23,30,0,0,0,Rule|1,-15332,-5|2025-01-01T03:45:32.0000' +
    '05-05:00 fold=0',
    'add|2024,10,27,2,0,0,123456,0,Lord|12345,24314,-5|2058-08-15T08:45' +
    ':14.123451+10:30 fold=0',
    'sub|2024,10,27,2,0,0,123456,0,Lord|12345,24314,-5|1991-01-08T19:14' +
    ':46.123461+11:00 fold=0',
    'add|2024,7,4,7,59,5,0,1,London|0,16367,0|2024-07-04T12:31:52+01:00' +
    ' fold=0',
    'sub|2024,7,4,7,59,5,0,1,London|0,16367,0|2024-07-04T03:26:18+01:00' +
    ' fold=0',
    'add|2024,11,3,1,0,0,0,0,tz:-12345000006:it''s|1,79117,-5|2024-11-0' +
    '4T22:58:36.999995-03:25:45.000006 fold=0',
    'sub|2024,11,3,1,0,0,0,0,tz:-12345000006:it''s|1,79117,-5|2024-11-0' +
    '1T03:01:23.000005-03:25:45.000006 fold=0',
    'add|2024,2,29,7,59,0,0,0,Rule|0,7114,0|2024-02-29T09:57:34-05:00 f' +
    'old=0',
    'sub|2024,2,29,7,59,0,0,0,Rule|0,7114,0|2024-02-29T06:00:26-05:00 f' +
    'old=0',
    'add|2024,11,3,0,0,0,123456,1,Rule|-1,556,-5|2024-11-02T00:09:16.12' +
    '3451-04:00 fold=0',
    'sub|2024,11,3,0,0,0,123456,1,Rule|-1,556,-5|2024-11-03T23:50:44.12' +
    '3461-05:00 fold=0',
    'add|2024,2,29,1,59,0,123456,0,NewYork|12345,-54308,999999|2057-12-' +
    '16T10:53:53.123455-05:00 fold=0',
    'sub|2024,2,29,1,59,0,123456,0,NewYork|12345,-54308,999999|1990-05-' +
    '13T17:04:07.123457-04:00 fold=0',
    'add|2024,2,29,2,0,5,7000,0,Same|-1,89885,1|2024-02-29T02:58:10.007' +
    '001+08:00 fold=0',
    'sub|2024,2,29,2,0,5,7000,0,Same|-1,89885,1|2024-02-29T01:02:00.006' +
    '999+08:00 fold=0',
    'add|2025,1,1,2,59,0,0,1,Lord|-999999999,-61040,1|!days=-1000000000' +
    '; must have magnitude <= 999999999',
    'sub|2025,1,1,2,59,0,0,1,Lord|-999999999,-61040,1|!days=-1000000000' +
    '; must have magnitude <= 999999999',
    'add|2024,10,6,0,30,5,0,1,Pacific|12345,-32785,999999|2058-07-24T15' +
    ':23:40.999999-07:00 fold=0',
    'sub|2024,10,6,0,30,5,0,1,Pacific|12345,-32785,999999|1990-12-19T09' +
    ':36:29.000001-08:00 fold=0',
    'add|2025,1,1,1,59,5,0,0,Rule|12345,25931,999999|2058-10-20T09:11:1' +
    '6.999999-04:00 fold=0',
    'sub|2025,1,1,1,59,5,0,0,Rule|12345,25931,999999|1991-03-15T18:46:5' +
    '3.000001-04:00 fold=0',
    'add|2024,2,29,3,59,0,123456,1,most|1,-5104,1|2024-03-01T02:33:56.1' +
    '23457+23:59 fold=0',
    'sub|2024,2,29,3,59,0,123456,1,most|1,-5104,1|2024-02-28T05:24:04.1' +
    '23455+23:59 fold=0',
    'add|2024,7,4,1,0,5,0,0,NewYork|1,76394,0|2024-07-05T22:13:19-04:00' +
    ' fold=0',
    'sub|2024,7,4,1,0,5,0,0,NewYork|1,76394,0|2024-07-02T03:46:51-04:00' +
    ' fold=0',
    'add|2025,1,1,0,0,0,0,1,utc|-1,-45679,0|2024-12-30T11:18:41+00:00 f' +
    'old=0',
    'sub|2025,1,1,0,0,0,0,1,utc|-1,-45679,0|2025-01-02T12:41:19+00:00 f' +
    'old=0',
    'add|2024,7,4,23,0,0,7000,1,tz:-12345000006:it''s|-999999999,-28635' +
    ',0|!days=-1000000000; must have magnitude <= 999999999',
    'sub|2024,7,4,23,0,0,7000,1,tz:-12345000006:it''s|-999999999,-28635' +
    ',0|!days=-1000000000; must have magnitude <= 999999999',
    'add|2024,3,10,7,0,0,0,1,summer|999999999,56098,0|!date value out o' +
    'f range',
    'sub|2024,3,10,7,0,0,0,1,summer|999999999,56098,0|!date value out o' +
    'f range',
    'add|2024,2,29,23,59,0,0,1,Pacific|400,-89500,-5|2025-04-03T23:07:1' +
    '9.999995-07:00 fold=0',
    'sub|2024,2,29,23,59,0,0,1,Pacific|400,-89500,-5|2023-01-27T00:50:4' +
    '0.000005-08:00 fold=0',
    'add|2024,3,31,1,0,0,123456,1,tz:3600000000:CET|999999999,-37195,-5' +
    '|!date value out of range',
    'sub|2024,3,31,1,0,0,123456,1,tz:3600000000:CET|999999999,-37195,-5' +
    '|!date value out of range',
    'add|2025,1,1,1,30,5,0,1,most|-999999999,-52439,0|!days=-1000000000' +
    '; must have magnitude <= 999999999',
    'sub|2025,1,1,1,30,5,0,1,most|-999999999,-52439,0|!days=-1000000000' +
    '; must have magnitude <= 999999999',
    'add|2024,11,3,0,0,0,0,0,NewYork|-1,-81085,1|2024-11-01T01:28:35.00' +
    '0001-04:00 fold=0',
    'sub|2024,11,3,0,0,0,0,0,NewYork|-1,-81085,1|2024-11-04T22:31:24.99' +
    '9999-05:00 fold=0',
    'add|2024,2,29,2,59,0,0,0,East|12345,-5805,1|2057-12-17T01:22:15.00' +
    '0001-05:00 fold=0',
    'sub|2024,2,29,2,59,0,0,0,East|12345,-5805,1|1990-05-13T04:35:44.99' +
    '9999-04:00 fold=0',
    'add|2024,3,31,12,30,0,0,0,Same|0,-46217,-5|2024-03-30T23:39:42.999' +
    '995+08:00 fold=0',
    'sub|2024,3,31,12,30,0,0,0,Same|0,-46217,-5|2024-04-01T01:20:17.000' +
    '005+08:00 fold=0',
    'add|2024,2,29,2,0,0,0,0,Rule|400,51652,0|2025-04-04T16:20:52-04:00' +
    ' fold=0',
    'sub|2024,2,29,2,0,0,0,0,Rule|400,51652,0|2023-01-24T11:39:08-05:00' +
    ' fold=0',
    'add|2024,2,29,2,0,0,7000,0,East|-1,-43472,1|2024-02-27T13:55:28.00' +
    '7001-05:00 fold=0',
    'sub|2024,2,29,2,0,0,7000,0,East|-1,-43472,1|2024-03-01T14:04:32.00' +
    '6999-05:00 fold=0',
    'add|2024,3,10,0,0,5,0,1,NewYork|999999999,65135,-5|!date value out' +
    ' of range',
    'sub|2024,3,10,0,0,5,0,1,NewYork|999999999,65135,-5|!date value out' +
    ' of range',
    'add|2024,11,3,3,0,0,0,0,Rule|0,4925,-5|2024-11-03T04:22:04.999995-' +
    '05:00 fold=0',
    'sub|2024,11,3,3,0,0,0,0,Rule|0,4925,-5|2024-11-03T01:37:55.000005-' +
    '04:00 fold=0',
    'add|2025,1,1,7,59,5,0,0,Same|-999999999,87884,999999|!date value o' +
    'ut of range',
    'sub|2025,1,1,7,59,5,0,0,Same|-999999999,87884,999999|!date value o' +
    'ut of range',
    'add|2025,1,1,2,30,0,123456,1,summer|999999999,89692,1|!days=100000' +
    '0000; must have magnitude <= 999999999',
    'sub|2025,1,1,2,30,0,123456,1,summer|999999999,89692,1|!days=100000' +
    '0000; must have magnitude <= 999999999',
    'add|2024,10,27,1,0,0,123456,1,summer|400,87919,999999|2025-12-02T0' +
    '1:25:20.123455+02:00 fold=0',
    'sub|2024,10,27,1,0,0,123456,1,summer|400,87919,999999|2023-09-22T0' +
    '0:34:40.123457+02:00 fold=0',
    'add|2025,1,1,1,0,0,0,0,tz:-12345000006:it''s|1,-13523,999999|2025-' +
    '01-01T21:14:37.999999-03:25:45.000006 fold=0',
    'sub|2025,1,1,1,0,0,0,0,tz:-12345000006:it''s|1,-13523,999999|2024-' +
    '12-31T04:45:22.000001-03:25:45.000006 fold=0',
    'add|2024,4,7,6,0,0,0,1,utc|1,-29089,-5|2024-04-07T21:55:10.999995+' +
    '00:00 fold=0',
    'sub|2024,4,7,6,0,0,0,1,utc|1,-29089,-5|2024-04-06T14:04:49.000005+' +
    '00:00 fold=0',
    'add|2024,7,4,7,0,5,7000,1,Pacific|1,48315,999999|2024-07-05T20:25:' +
    '21.006999-07:00 fold=0',
    'sub|2024,7,4,7,0,5,7000,1,Pacific|1,48315,999999|2024-07-02T17:34:' +
    '49.007001-07:00 fold=0',
    'add|2024,3,10,6,59,0,7000,0,utc|-1,87985,-5|2024-03-10T07:25:25.00' +
    '6995+00:00 fold=0',
    'sub|2024,3,10,6,59,0,7000,0,utc|-1,87985,-5|2024-03-10T06:32:35.00' +
    '7005+00:00 fold=0',
    'add|2024,3,31,0,30,0,0,1,tz:3600000000:CET|0,65171,0|2024-03-31T18' +
    ':36:11+01:00 fold=0',
    'sub|2024,3,31,0,30,0,0,1,tz:3600000000:CET|0,65171,0|2024-03-30T06' +
    ':23:49+01:00 fold=0',
    'add|2024,3,10,3,59,0,123456,1,most|0,-46174,999999|2024-03-09T15:0' +
    '9:27.123455+23:59 fold=0',
    'sub|2024,3,10,3,59,0,123456,1,most|0,-46174,999999|2024-03-10T16:4' +
    '8:33.123457+23:59 fold=0',
    'add|2024,2,29,1,0,0,123456,1,utc|400,8003,-5|2025-04-04T03:13:23.1' +
    '23451+00:00 fold=0',
    'sub|2024,2,29,1,0,0,123456,1,utc|400,8003,-5|2023-01-24T22:46:37.1' +
    '23461+00:00 fold=0',
    'add|2024,11,3,0,0,0,0,1,East|999999999,10968,0|!date value out of ' +
    'range',
    'sub|2024,11,3,0,0,0,0,1,East|999999999,10968,0|!date value out of ' +
    'range',
    'add|2025,1,1,2,0,0,123456,1,utc|0,67533,1|2025-01-01T20:45:33.1234' +
    '57+00:00 fold=0',
    'sub|2025,1,1,2,0,0,123456,1,utc|0,67533,1|2024-12-31T07:14:27.1234' +
    '55+00:00 fold=0',
    'add|2025,1,1,6,59,0,7000,1,summer|0,-12038,1|2025-01-01T03:38:22.0' +
    '07001+02:00 fold=0',
    'sub|2025,1,1,6,59,0,7000,1,summer|0,-12038,1|2025-01-01T10:19:38.0' +
    '06999+02:00 fold=0',
    'add|2024,2,29,2,0,0,0,1,London|1,70215,1|2024-03-01T21:30:15.00000' +
    '1+00:00 fold=0',
    'sub|2024,2,29,2,0,0,0,1,London|1,70215,1|2024-02-27T06:29:44.99999' +
    '9+00:00 fold=0',
    'add|2024,3,31,12,30,0,7000,0,tz:3600000000:CET|999999999,-50621,-5' +
    '|!date value out of range',
    'sub|2024,3,31,12,30,0,7000,0,tz:3600000000:CET|999999999,-50621,-5' +
    '|!date value out of range',
    'add|2024,3,10,23,30,0,7000,1,utc|-1,12052,-5|2024-03-10T02:50:52.0' +
    '06995+00:00 fold=0',
    'sub|2024,3,10,23,30,0,7000,1,utc|-1,12052,-5|2024-03-11T20:09:08.0' +
    '07005+00:00 fold=0',
    'add|2024,3,10,1,0,0,123456,1,utc|0,-73790,1|2024-03-09T04:30:10.12' +
    '3457+00:00 fold=0',
    'sub|2024,3,10,1,0,0,123456,1,utc|0,-73790,1|2024-03-10T21:29:50.12' +
    '3455+00:00 fold=0',
    'add|2024,3,10,1,59,0,0,0,summer|0,4039,999999|2024-03-10T03:06:19.' +
    '999999+02:00 fold=0',
    'sub|2024,3,10,1,59,0,0,0,summer|0,4039,999999|2024-03-10T00:51:40.' +
    '000001+02:00 fold=0',
    'add|2024,10,27,2,59,0,0,0,most|-1,-77260,1|2024-10-25T05:31:20.000' +
    '001+23:59 fold=0',
    'sub|2024,10,27,2,59,0,0,0,most|-1,-77260,1|2024-10-29T00:26:39.999' +
    '999+23:59 fold=0',
    'add|2025,1,1,7,0,5,123456,0,East|-1,50941,999999|2024-12-31T21:09:' +
    '07.123455-05:00 fold=0',
    'sub|2025,1,1,7,0,5,123456,0,East|-1,50941,999999|2025-01-01T16:51:' +
    '03.123457-05:00 fold=0',
    'add|2024,10,27,2,0,5,0,1,Same|0,70367,-5|2024-10-27T21:32:51.99999' +
    '5+08:00 fold=0',
    'sub|2024,10,27,2,0,5,0,1,Same|0,70367,-5|2024-10-26T06:27:18.00000' +
    '5+08:00 fold=0',
    'add|2024,10,27,2,30,0,0,0,London|0,-42343,-5|2024-10-26T14:44:16.9' +
    '99995+01:00 fold=0',
    'sub|2024,10,27,2,30,0,0,0,London|0,-42343,-5|2024-10-27T14:15:43.0' +
    '00005+00:00 fold=0',
    'add|2024,3,10,23,59,0,0,1,tz:3600000000:CET|0,-89716,-5|2024-03-09' +
    'T23:03:43.999995+01:00 fold=0',
    'sub|2024,3,10,23,59,0,0,1,tz:3600000000:CET|0,-89716,-5|2024-03-12' +
    'T00:54:16.000005+01:00 fold=0',
    'add|2024,2,29,12,0,0,0,0,plus|400,27738,-5|2025-04-04T19:42:17.999' +
    '995+01:30 fold=0',
    'sub|2024,2,29,12,0,0,0,0,plus|400,27738,-5|2023-01-25T04:17:42.000' +
    '005+01:30 fold=0',
    'add|2024,4,7,23,30,0,123456,1,NewYork|12345,-9419,-5|2058-01-24T20' +
    ':53:01.123451-05:00 fold=0',
    'sub|2024,4,7,23,30,0,123456,1,NewYork|12345,-9419,-5|1990-06-21T02' +
    ':06:59.123461-04:00 fold=0',
    'add|2024,2,29,23,59,0,0,1,tz:3600000000:CET|-1,16889,0|2024-02-29T' +
    '04:40:29+01:00 fold=0',
    'sub|2024,2,29,23,59,0,0,1,tz:3600000000:CET|-1,16889,0|2024-03-01T' +
    '19:17:31+01:00 fold=0',
    'add|2024,7,4,0,0,0,7000,1,plus|-1,51611,999999|2024-07-03T14:20:12' +
    '.006999+01:30 fold=0',
    'sub|2024,7,4,0,0,0,7000,1,plus|-1,51611,999999|2024-07-04T09:39:48' +
    '.007001+01:30 fold=0',
    'add|2024,2,29,2,30,5,0,1,Lord|-999999999,-7626,-5|!days=-100000000' +
    '0; must have magnitude <= 999999999',
    'sub|2024,2,29,2,30,5,0,1,Lord|-999999999,-7626,-5|!days=-100000000' +
    '0; must have magnitude <= 999999999',
    'add|2024,10,27,2,30,0,123456,1,East|0,89434,999999|2024-10-28T03:2' +
    '0:35.123455-04:00 fold=0',
    'sub|2024,10,27,2,30,0,123456,1,East|0,89434,999999|2024-10-26T01:3' +
    '9:25.123457-04:00 fold=0',
    'add|2024,3,31,1,30,0,7000,0,Pacific|0,2144,0|2024-03-31T02:05:44.0' +
    '07000-07:00 fold=0',
    'sub|2024,3,31,1,30,0,7000,0,Pacific|0,2144,0|2024-03-31T00:54:16.0' +
    '07000-07:00 fold=0',
    'add|2024,3,10,23,59,5,0,0,other|1,43168,999999|2024-03-12T11:58:33' +
    '.999999-05:00 fold=0',
    'sub|2024,3,10,23,59,5,0,0,other|1,43168,999999|2024-03-09T11:59:36' +
    '.000001-05:00 fold=0',
    'add|2024,7,4,12,0,0,123456,0,London|-999999999,22645,1|!date value' +
    ' out of range',
    'sub|2024,7,4,12,0,0,123456,0,London|-999999999,22645,1|!date value' +
    ' out of range',
    'fromts|0|utc|1970-01-01T00:00:00+00:00 fold=0',
    'fromts|0|East|1969-12-31T19:00:00-05:00 fold=0',
    'fromts|0|Pacific|1969-12-31T16:00:00-08:00 fold=0',
    'fromts|0|Rule|1969-12-31T19:00:00-05:00 fold=0',
    'fromts|0|flip|1970-01-01T01:00:00+01:00 fold=0',
    'fromts|0|plus|1970-01-01T01:30:00+01:30 fold=0',
    'fromts|0|summer|1970-01-01T02:00:00+02:00 fold=0',
    'fromts|0|other|1969-12-31T19:00:00-05:00 fold=0',
    'fromts|0|most|1970-01-01T23:59:00+23:59 fold=0',
    'fromts|0|London|1970-01-01T00:00:00+00:00 fold=0',
    'fromts|0|NewYork|1969-12-31T19:00:00-05:00 fold=0',
    'fromts|0|Lord|1970-01-01T11:00:00+11:00 fold=0',
    'fromts|0|Same|1970-01-01T08:00:00+08:00 fold=0',
    'fromts|0|tz:3600000000:CET|1970-01-01T01:00:00+01:00 fold=0',
    'fromts|0|tz:-12345000006:it''s|1969-12-31T20:34:14.999994-03:25:45' +
    '.000006 fold=0',
    'fromts|1.5|utc|1970-01-01T00:00:01.500000+00:00 fold=0',
    'fromts|1.5|East|1969-12-31T19:00:01.500000-05:00 fold=0',
    'fromts|1.5|Pacific|1969-12-31T16:00:01.500000-08:00 fold=0',
    'fromts|1.5|Rule|1969-12-31T19:00:01.500000-05:00 fold=0',
    'fromts|1.5|flip|1970-01-01T01:00:01.500000+01:00 fold=0',
    'fromts|1.5|plus|1970-01-01T01:30:01.500000+01:30 fold=0',
    'fromts|1.5|summer|1970-01-01T02:00:01.500000+02:00 fold=0',
    'fromts|1.5|other|1969-12-31T19:00:01.500000-05:00 fold=0',
    'fromts|1.5|most|1970-01-01T23:59:01.500000+23:59 fold=0',
    'fromts|1.5|London|1970-01-01T00:00:01.500000+00:00 fold=0',
    'fromts|1.5|NewYork|1969-12-31T19:00:01.500000-05:00 fold=0',
    'fromts|1.5|Lord|1970-01-01T11:00:01.500000+11:00 fold=0',
    'fromts|1.5|Same|1970-01-01T08:00:01.500000+08:00 fold=0',
    'fromts|1.5|tz:3600000000:CET|1970-01-01T01:00:01.500000+01:00 fold' +
    '=0',
    'fromts|1.5|tz:-12345000006:it''s|1969-12-31T20:34:16.499994-03:25:' +
    '45.000006 fold=0',
    'fromts|1710054000.123456|utc|2024-03-10T07:00:00.123456+00:00 fold' +
    '=0',
    'fromts|1710054000.123456|East|2024-03-10T03:00:00.123456-04:00 fol' +
    'd=0',
    'fromts|1710054000.123456|Pacific|2024-03-09T23:00:00.123456-08:00 ' +
    'fold=0',
    'fromts|1710054000.123456|Rule|2024-03-10T02:00:00.123456-05:00 fol' +
    'd=0',
    'fromts|1710054000.123456|flip|2024-03-10T08:00:00.123456+01:00 fol' +
    'd=0',
    'fromts|1710054000.123456|plus|2024-03-10T08:30:00.123456+01:30 fol' +
    'd=0',
    'fromts|1710054000.123456|summer|2024-03-10T09:00:00.123456+02:00 f' +
    'old=0',
    'fromts|1710054000.123456|other|2024-03-10T02:00:00.123456-05:00 fo' +
    'ld=0',
    'fromts|1710054000.123456|most|2024-03-11T06:59:00.123456+23:59 fol' +
    'd=0',
    'fromts|1710054000.123456|London|2024-03-10T07:00:00.123456+00:00 f' +
    'old=0',
    'fromts|1710054000.123456|NewYork|2024-03-10T03:00:00.123456-04:00 ' +
    'fold=0',
    'fromts|1710054000.123456|Lord|2024-03-10T18:00:00.123456+11:00 fol' +
    'd=0',
    'fromts|1710054000.123456|Same|2024-03-10T15:00:00.123456+08:00 fol' +
    'd=0',
    'fromts|1710054000.123456|tz:3600000000:CET|2024-03-10T08:00:00.123' +
    '456+01:00 fold=0',
    'fromts|1710054000.123456|tz:-12345000006:it''s|2024-03-10T03:34:15' +
    '.123450-03:25:45.000006 fold=0',
    'fromts|1730611800|utc|2024-11-03T05:30:00+00:00 fold=0',
    'fromts|1730611800|East|2024-11-03T01:30:00-04:00 fold=0',
    'fromts|1730611800|Pacific|2024-11-02T22:30:00-07:00 fold=0',
    'fromts|1730611800|Rule|2024-11-03T01:30:00-04:00 fold=0',
    'fromts|1730611800|flip|2024-11-03T06:30:00+01:00 fold=0',
    'fromts|1730611800|plus|2024-11-03T07:00:00+01:30 fold=0',
    'fromts|1730611800|summer|2024-11-03T07:30:00+02:00 fold=0',
    'fromts|1730611800|other|2024-11-03T00:30:00-05:00 fold=0',
    'fromts|1730611800|most|2024-11-04T05:29:00+23:59 fold=0',
    'fromts|1730611800|London|2024-11-03T05:30:00+00:00 fold=0',
    'fromts|1730611800|NewYork|2024-11-03T01:30:00-04:00 fold=0',
    'fromts|1730611800|Lord|2024-11-03T16:30:00+11:00 fold=0',
    'fromts|1730611800|Same|2024-11-03T13:30:00+08:00 fold=0',
    'fromts|1730611800|tz:3600000000:CET|2024-11-03T06:30:00+01:00 fold' +
    '=0',
    'fromts|1730611800|tz:-12345000006:it''s|2024-11-03T02:04:14.999994' +
    '-03:25:45.000006 fold=0',
    'fromts|-1e9|utc|1938-04-24T22:13:20+00:00 fold=0',
    'fromts|-1e9|East|1938-04-24T18:13:20-04:00 fold=0',
    'fromts|-1e9|Pacific|1938-04-24T15:13:20-07:00 fold=0',
    'fromts|-1e9|Rule|1938-04-24T18:13:20-04:00 fold=0',
    'fromts|-1e9|flip|1938-04-24T23:13:20+01:00 fold=0',
    'fromts|-1e9|plus|1938-04-24T23:43:20+01:30 fold=0',
    'fromts|-1e9|summer|1938-04-25T00:13:20+02:00 fold=0',
    'fromts|-1e9|other|1938-04-24T17:13:20-05:00 fold=0',
    'fromts|-1e9|most|1938-04-25T22:12:20+23:59 fold=0',
    'fromts|-1e9|London|1938-04-24T23:13:20+01:00 fold=0',
    'fromts|-1e9|NewYork|1938-04-24T18:13:20-04:00 fold=0',
    'fromts|-1e9|Lord|1938-04-25T08:43:20+10:30 fold=0',
    'fromts|-1e9|Same|1938-04-25T06:13:20+08:00 fold=0',
    'fromts|-1e9|tz:3600000000:CET|1938-04-24T23:13:20+01:00 fold=0',
    'fromts|-1e9|tz:-12345000006:it''s|1938-04-24T18:47:34.999994-03:25' +
    ':45.000006 fold=0',
    'fromts|1730615400.25|utc|2024-11-03T06:30:00.250000+00:00 fold=0',
    'fromts|1730615400.25|East|2024-11-03T01:30:00.250000-05:00 fold=1',
    'fromts|1730615400.25|Pacific|2024-11-02T23:30:00.250000-07:00 fold' +
    '=0',
    'fromts|1730615400.25|Rule|2024-11-03T02:30:00.250000-05:00 fold=0',
    'fromts|1730615400.25|flip|2024-11-03T07:30:00.250000+01:00 fold=0',
    'fromts|1730615400.25|plus|2024-11-03T08:00:00.250000+01:30 fold=0',
    'fromts|1730615400.25|summer|2024-11-03T08:30:00.250000+02:00 fold=' +
    '0',
    'fromts|1730615400.25|other|2024-11-03T01:30:00.250000-05:00 fold=0',
    'fromts|1730615400.25|most|2024-11-04T06:29:00.250000+23:59 fold=0',
    'fromts|1730615400.25|London|2024-11-03T06:30:00.250000+00:00 fold=' +
    '0',
    'fromts|1730615400.25|NewYork|2024-11-03T01:30:00.250000-05:00 fold' +
    '=1',
    'fromts|1730615400.25|Lord|2024-11-03T17:30:00.250000+11:00 fold=0',
    'fromts|1730615400.25|Same|2024-11-03T14:30:00.250000+08:00 fold=0',
    'fromts|1730615400.25|tz:3600000000:CET|2024-11-03T07:30:00.250000+' +
    '01:00 fold=0',
    'fromts|1730615400.25|tz:-12345000006:it''s|2024-11-03T03:04:15.249' +
    '994-03:25:45.000006 fold=0',
    'fromts|1711846800|utc|2024-03-31T01:00:00+00:00 fold=0',
    'fromts|1711846800|East|2024-03-30T21:00:00-04:00 fold=0',
    'fromts|1711846800|Pacific|2024-03-30T18:00:00-07:00 fold=0',
    'fromts|1711846800|Rule|2024-03-30T21:00:00-04:00 fold=0',
    'fromts|1711846800|flip|2024-03-31T02:00:00+01:00 fold=0',
    'fromts|1711846800|plus|2024-03-31T02:30:00+01:30 fold=0',
    'fromts|1711846800|summer|2024-03-31T03:00:00+02:00 fold=0',
    'fromts|1711846800|other|2024-03-30T20:00:00-05:00 fold=0',
    'fromts|1711846800|most|2024-04-01T00:59:00+23:59 fold=0',
    'fromts|1711846800|London|2024-03-31T02:00:00+01:00 fold=0',
    'fromts|1711846800|NewYork|2024-03-30T21:00:00-04:00 fold=0',
    'fromts|1711846800|Lord|2024-03-31T12:00:00+11:00 fold=0',
    'fromts|1711846800|Same|2024-03-31T09:00:00+08:00 fold=0',
    'fromts|1711846800|tz:3600000000:CET|2024-03-31T02:00:00+01:00 fold' +
    '=0',
    'fromts|1711846800|tz:-12345000006:it''s|2024-03-30T21:34:14.999994' +
    '-03:25:45.000006 fold=0',
    'fromts|2e11|utc|8307-10-01T19:33:20+00:00 fold=0',
    'fromts|2e11|East|8307-10-01T15:33:20-04:00 fold=0',
    'fromts|2e11|Pacific|8307-10-01T12:33:20-07:00 fold=0',
    'fromts|2e11|Rule|8307-10-01T15:33:20-04:00 fold=0',
    'fromts|2e11|flip|8307-10-01T20:33:20+01:00 fold=0',
    'fromts|2e11|plus|8307-10-01T21:03:20+01:30 fold=0',
    'fromts|2e11|summer|8307-10-01T21:33:20+02:00 fold=0',
    'fromts|2e11|other|8307-10-01T14:33:20-05:00 fold=0',
    'fromts|2e11|most|8307-10-02T19:32:20+23:59 fold=0',
    'fromts|2e11|London|8307-10-01T20:33:20+01:00 fold=0',
    'fromts|2e11|NewYork|8307-10-01T15:33:20-04:00 fold=0',
    'fromts|2e11|Lord|8307-10-02T06:03:20+10:30 fold=0',
    'fromts|2e11|Same|8307-10-02T03:33:20+08:00 fold=0',
    'fromts|2e11|tz:3600000000:CET|8307-10-01T20:33:20+01:00 fold=0',
    'fromts|2e11|tz:-12345000006:it''s|8307-10-01T16:07:34.999994-03:25' +
    ':45.000006 fold=0',
    'fromts|3e11|utc|!year 11476 is out of range',
    'fromts|3e11|East|!year 11476 is out of range',
    'fromts|3e11|Pacific|!year 11476 is out of range',
    'fromts|3e11|Rule|!year 11476 is out of range',
    'fromts|3e11|flip|!year 11476 is out of range',
    'fromts|3e11|plus|!year 11476 is out of range',
    'fromts|3e11|summer|!year 11476 is out of range',
    'fromts|3e11|other|!year 11476 is out of range',
    'fromts|3e11|most|!year 11476 is out of range',
    'fromts|3e11|London|!year 11476 is out of range',
    'fromts|3e11|NewYork|!year 11476 is out of range',
    'fromts|3e11|Lord|!year 11476 is out of range',
    'fromts|3e11|Same|!year 11476 is out of range',
    'fromts|3e11|tz:3600000000:CET|!year 11476 is out of range',
    'fromts|3e11|tz:-12345000006:it''s|!year 11476 is out of range',
    'fromts|nan|utc|!Invalid value NaN (not a number)',
    'fromts|nan|East|!Invalid value NaN (not a number)',
    'fromts|nan|Pacific|!Invalid value NaN (not a number)',
    'fromts|nan|Rule|!Invalid value NaN (not a number)',
    'fromts|nan|flip|!Invalid value NaN (not a number)',
    'fromts|nan|plus|!Invalid value NaN (not a number)',
    'fromts|nan|summer|!Invalid value NaN (not a number)',
    'fromts|nan|other|!Invalid value NaN (not a number)',
    'fromts|nan|most|!Invalid value NaN (not a number)',
    'fromts|nan|London|!Invalid value NaN (not a number)',
    'fromts|nan|NewYork|!Invalid value NaN (not a number)',
    'fromts|nan|Lord|!Invalid value NaN (not a number)',
    'fromts|nan|Same|!Invalid value NaN (not a number)',
    'fromts|nan|tz:3600000000:CET|!Invalid value NaN (not a number)',
    'fromts|nan|tz:-12345000006:it''s|!Invalid value NaN (not a number)',
    'fromiso|2024-01-02|datetime.datetime(2024, 1, 2, 0, 0)',
    'fromiso|2024-01-02T03:04:05Z|datetime.datetime(2024, 1, 2, 3, 4, 5' +
    ', tzinfo=datetime.timezone.utc)',
    'tfromiso|03:04:05Z|datetime.time(3, 4, 5, tzinfo=datetime.timezone' +
    '.utc)',
    'fromiso|2024-01-02 03:04+00:00|datetime.datetime(2024, 1, 2, 3, 4,' +
    ' tzinfo=datetime.timezone.utc)',
    'fromiso|2024-01-02T03:04:05.5+01:30|datetime.datetime(2024, 1, 2, ' +
    '3, 4, 5, 500000, tzinfo=datetime.timezone(datetime.timedelta(secon' +
    'ds=5400)))',
    'tfromiso|03:04:05.5+01:30|datetime.time(3, 4, 5, 500000, tzinfo=da' +
    'tetime.timezone(datetime.timedelta(seconds=5400)))',
    'fromiso|20240102T030405-00:00:01|datetime.datetime(2024, 1, 2, 3, ' +
    '4, 5, tzinfo=datetime.timezone(datetime.timedelta(days=-1, seconds' +
    '=86399)))',
    'tfromiso|030405-00:00:01|datetime.time(3, 4, 5, tzinfo=datetime.ti' +
    'mezone(datetime.timedelta(days=-1, seconds=86399)))',
    'fromiso|2024-01-02T03:04:05-12:34:56.789012|datetime.datetime(2024' +
    ', 1, 2, 3, 4, 5, tzinfo=datetime.timezone(datetime.timedelta(days=' +
    '-1, seconds=41103, microseconds=210988)))',
    'tfromiso|03:04:05-12:34:56.789012|datetime.time(3, 4, 5, tzinfo=da' +
    'tetime.timezone(datetime.timedelta(days=-1, seconds=41103, microse' +
    'conds=210988)))',
    'fromiso|2024-01-02T03+24:00|!offset must be a timedelta strictly b' +
    'etween -timedelta(hours=24) and timedelta(hours=24), not datetime.' +
    'timedelta(days=1).',
    'tfromiso|03+24:00|!offset must be a timedelta strictly between -ti' +
    'medelta(hours=24) and timedelta(hours=24), not datetime.timedelta(' +
    'days=1).',
    'fromiso|2024-01-02T03:04:05+|!Invalid isoformat string: ''2024-01-' +
    '02T03:04:05+''',
    'tfromiso|03:04:05+|!Invalid isoformat string: ''03:04:05+''',
    'fromiso|x|!Invalid isoformat string: ''x''',
    'strp|2024 +0000|%Y %z|datetime.datetime(2024, 1, 1, 0, 0, tzinfo=d' +
    'atetime.timezone.utc)',
    'strp|2024 UTC|%Y %Z|datetime.datetime(2024, 1, 1, 0, 0)',
    'strp|2024 UTC +0100|%Y %Z %z|datetime.datetime(2024, 1, 1, 0, 0, t' +
    'zinfo=datetime.timezone(datetime.timedelta(seconds=3600), ''UTC'')' +
    ')',
    'strp|2024 GMT Z|%Y %Z %z|datetime.datetime(2024, 1, 1, 0, 0, tzinf' +
    'o=datetime.timezone(datetime.timedelta(0), ''GMT''))',
    'strp|2024 -01:02:03.4|%Y %z|datetime.datetime(2024, 1, 1, 0, 0, tz' +
    'info=datetime.timezone(datetime.timedelta(days=-1, seconds=82676, ' +
    'microseconds=600000)))',
    'strp|2024 +2400|%Y %z|!offset must be a timedelta strictly between' +
    ' -timedelta(hours=24) and timedelta(hours=24), not datetime.timede' +
    'lta(days=1).',
    'strp|2024|%Y|datetime.datetime(2024, 1, 1, 0, 0)',
    'strp|24|%Y|!time data ''24'' does not match format ''%Y''',
    'tinfo|9,30,0,0,0,tz:3600000000:CET|09:30:00+01:00~datetime.time(9,' +
    ' 30, tzinfo=datetime.timezone(datetime.timedelta(seconds=3600), ''' +
    'CET''))~0,3600,0~None~CET~09 +0100 +01:00 CET %Z 000000',
    'tiso|9,30,0,0,0,tz:3600000000:CET|auto|09:30:00+01:00',
    'tfmt|9,30,0,0,0,tz:3600000000:CET|%c %Z|Mon Jan  1 09:30:00 1900 C' +
    'ET',
    'combine|2024,7,4,0,0,0,0,0,-|9,30,0,0,0,tz:3600000000:CET|2024-07-' +
    '04T09:30:00+01:00 fold=0',
    'tinfo|21,0,0,5000,1,London|21:00:00.005000~datetime.time(21, 0, 0,' +
    ' 5000, tzinfo=zoneinfo.ZoneInfo(key=''London''), fold=1)~None~None' +
    '~None~21    %Z 005000',
    'tiso|21,0,0,5000,1,London|milliseconds|21:00:00.005',
    'tfmt|21,0,0,5000,1,London|%H%z|21',
    'combine|2024,7,4,0,0,0,0,0,-|21,0,0,5000,1,London|2024-07-04T21:00' +
    ':00.005000+01:00 fold=1',
    'tinfo|16,0,0,0,0,tz:-12345000006:it''s|16:00:00-03:25:45.000006~da' +
    'tetime.time(16, 0, tzinfo=datetime.timezone(datetime.timedelta(day' +
    's=-1, seconds=74054, microseconds=999994), "it''s"))~-1,74054,9999' +
    '94~None~it''s~16 -032545.000006 -03:25:45.000006 it''s %Z 000000',
    'tiso|16,0,0,0,0,tz:-12345000006:it''s|auto|16:00:00-03:25:45.00000' +
    '6',
    'tfmt|16,0,0,0,0,tz:-12345000006:it''s|%:z %j|-03:25:45.000006 001',
    'combine|2024,7,4,0,0,0,0,0,-|16,0,0,0,0,tz:-12345000006:it''s|2024' +
    '-07-04T16:00:00-03:25:45.000006 fold=0',
    'tinfo|13,0,0,0,0,Rule|13:00:00-05:00~datetime.time(13, 0, tzinfo=<' +
    'R>)~-1,68400,0~0,0,0~RS~13 -0500 -05:00 RS %Z 000000',
    'tiso|13,0,0,0,0,Rule|hours|13-05:00',
    'tfmt|13,0,0,0,0,Rule|%p%f|PM000000',
    'combine|2024,7,4,0,0,0,0,0,-|13,0,0,0,0,Rule|2024-07-04T13:00:00-0' +
    '4:00 fold=0',
    'tinfo|15,30,59,5000,0,minus|!offset must be a timedelta strictly b' +
    'etween -timedelta(hours=24) and timedelta(hours=24).~datetime.time' +
    '(15, 30, 59, 5000, tzinfo=<minus>)~!offset must be a timedelta str' +
    'ictly between -timedelta(hours=24) and timedelta(hours=24).~0,0,0~' +
    'minus~!offset must be a timedelta strictly between -timedelta(hour' +
    's=24) and timedelta(hours=24).',
    'tiso|15,30,59,5000,0,minus|milliseconds|!offset must be a timedelt' +
    'a strictly between -timedelta(hours=24) and timedelta(hours=24).',
    'tfmt|15,30,59,5000,0,minus|%c %Z|Mon Jan  1 15:30:59 1900 minus',
    'combine|2024,7,4,0,0,0,0,0,-|15,30,59,5000,0,minus|!offset must be' +
    ' a timedelta strictly between -timedelta(hours=24) and timedelta(h' +
    'ours=24).',
    'tinfo|0,30,0,5000,0,badst|00:30:00.005000+01:00~datetime.time(0, 3' +
    '0, 0, 5000, tzinfo=<badst>)~0,3600,0~!offset must be a timedelta s' +
    'trictly between -timedelta(hours=24) and timedelta(hours=24).~bads' +
    't~00 +0100 +01:00 badst %Z 005000',
    'tiso|0,30,0,5000,0,badst|x|!Unknown timespec value',
    'tfmt|0,30,0,5000,0,badst|%c %Z|Mon Jan  1 00:30:00 1900 badst',
    'combine|2024,7,4,0,0,0,0,0,-|0,30,0,5000,0,badst|2024-07-04T00:30:' +
    '00.005000+01:00 fold=0',
    'tinfo|16,30,59,0,0,utc|16:30:59+00:00~datetime.time(16, 30, 59, tz' +
    'info=datetime.timezone.utc)~0,0,0~None~UTC~16 +0000 +00:00 UTC %Z ' +
    '000000',
    'tiso|16,30,59,0,0,utc|x|!Unknown timespec value',
    'tfmt|16,30,59,0,0,utc|%:z %j|+00:00 001',
    'combine|2024,7,4,0,0,0,0,0,-|16,30,59,0,0,utc|2024-07-04T16:30:59+' +
    '00:00 fold=0',
    'tinfo|0,30,59,0,1,tz:20700000000|00:30:59+05:45~datetime.time(0, 3' +
    '0, 59, tzinfo=datetime.timezone(datetime.timedelta(seconds=20700))' +
    ', fold=1)~0,20700,0~None~UTC+05:45~00 +0545 +05:45 UTC+05:45 %Z 00' +
    '0000',
    'tiso|0,30,59,0,1,tz:20700000000|milliseconds|00:30:59.000+05:45',
    'tfmt|0,30,59,0,1,tz:20700000000|%:z %j|+05:45 001',
    'combine|2024,7,4,0,0,0,0,0,-|0,30,59,0,1,tz:20700000000|2024-07-04' +
    'T00:30:59+05:45 fold=1',
    'tinfo|17,0,59,0,0,flip|17:00:59+01:00~datetime.time(17, 0, 59, tzi' +
    'nfo=<flip>)~0,3600,0~0,0,0~flip~17 +0100 +01:00 flip %Z 000000',
    'tiso|17,0,59,0,0,flip|x|!Unknown timespec value',
    'tfmt|17,0,59,0,0,flip|%p%f|PM000000',
    'combine|2024,7,4,0,0,0,0,0,-|17,0,59,0,0,flip|2024-07-04T17:00:59+' +
    '01:00 fold=0',
    'tinfo|8,0,0,0,0,bare|!a tzinfo subclass must implement utcoffset()' +
    '~datetime.time(8, 0, tzinfo=<bare>)~!a tzinfo subclass must implem' +
    'ent utcoffset()~!a tzinfo subclass must implement dst()~!a tzinfo ' +
    'subclass must implement tzname()~!a tzinfo subclass must implement' +
    ' utcoffset()',
    'tiso|8,0,0,0,0,bare|x|!Unknown timespec value',
    'tfmt|8,0,0,0,0,bare|%:z %j|!a tzinfo subclass must implement utcof' +
    'fset()',
    'combine|2024,7,4,0,0,0,0,0,-|8,0,0,0,0,bare|!a tzinfo subclass mus' +
    't implement utcoffset()',
    'tinfo|18,0,59,0,1,summer|18:00:59+02:00~datetime.time(18, 0, 59, t' +
    'zinfo=<100%z>, fold=1)~0,7200,0~0,3600,0~100%z~18 +0200 +02:00 100' +
    '%z %Z 000000',
    'tiso|18,0,59,0,1,summer|milliseconds|18:00:59.000+02:00',
    'tfmt|18,0,59,0,1,summer|%c %Z|Mon Jan  1 18:00:59 1900 100%z',
    'combine|2024,7,4,0,0,0,0,0,-|18,0,59,0,1,summer|2024-07-04T18:00:5' +
    '9+02:00 fold=1',
    'tinfo|19,0,59,0,0,London|19:00:59~datetime.time(19, 0, 59, tzinfo=' +
    'zoneinfo.ZoneInfo(key=''London''))~None~None~None~19    %Z 000000',
    'tiso|19,0,59,0,0,London|x|!Unknown timespec value',
    'tfmt|19,0,59,0,0,London|%p%f|PM000000',
    'combine|2024,7,4,0,0,0,0,0,-|19,0,59,0,0,London|2024-07-04T19:00:5' +
    '9+01:00 fold=0',
    'tinfo|9,30,0,0,0,London|09:30:00~datetime.time(9, 30, tzinfo=zonei' +
    'nfo.ZoneInfo(key=''London''))~None~None~None~09    %Z 000000',
    'tiso|9,30,0,0,0,London|auto|09:30:00',
    'tfmt|9,30,0,0,0,London|%:z %j| 001',
    'combine|2024,7,4,0,0,0,0,0,-|9,30,0,0,0,London|2024-07-04T09:30:00' +
    '+01:00 fold=0',
    'tinfo|18,30,0,0,0,badst|18:30:00+01:00~datetime.time(18, 30, tzinf' +
    'o=<badst>)~0,3600,0~!offset must be a timedelta strictly between -' +
    'timedelta(hours=24) and timedelta(hours=24).~badst~18 +0100 +01:00' +
    ' badst %Z 000000',
    'tiso|18,30,0,0,0,badst|milliseconds|18:30:00.000+01:00',
    'tfmt|18,30,0,0,0,badst|%H%z|18+0100',
    'combine|2024,7,4,0,0,0,0,0,-|18,30,0,0,0,badst|2024-07-04T18:30:00' +
    '+01:00 fold=0',
    'tinfo|16,0,0,0,1,-|16:00:00~datetime.time(16, 0, fold=1)~None~None' +
    '~None~16    %Z 000000',
    'tiso|16,0,0,0,1,-|x|!Unknown timespec value',
    'tfmt|16,0,0,0,1,-|%p%f|PM000000',
    'combine|2024,7,4,0,0,0,0,0,-|16,0,0,0,1,-|2024-07-04T16:00:00 fold' +
    '=1',
    'tinfo|8,0,0,5000,0,other|08:00:00.005000-05:00~datetime.time(8, 0,' +
    ' 0, 5000, tzinfo=<E'#195#169'>)~-1,68400,0~0,0,0~E'#195#169'~08 -0' +
    '500 -05:00 E'#195#169' %Z 005000',
    'tiso|8,0,0,5000,0,other|hours|08-05:00',
    'tfmt|8,0,0,5000,0,other|%p%f|AM005000',
    'combine|2024,7,4,0,0,0,0,0,-|8,0,0,5000,0,other|2024-07-04T08:00:0' +
    '0.005000-05:00 fold=0',
    'tinfo|15,0,0,0,1,other|15:00:00-05:00~datetime.time(15, 0, tzinfo=' +
    '<E'#195#169'>, fold=1)~-1,68400,0~0,0,0~E'#195#169'~15 -0500 -05:0' +
    '0 E'#195#169' %Z 000000',
    'tiso|15,0,0,0,1,other|hours|15-05:00',
    'tfmt|15,0,0,0,1,other|%c %Z|Mon Jan  1 15:00:00 1900 E'#195#169,
    'combine|2024,7,4,0,0,0,0,0,-|15,0,0,0,1,other|2024-07-04T15:00:00-' +
    '05:00 fold=1',
    'tinfo|16,0,59,0,0,dstnone|16:00:59+01:00~datetime.time(16, 0, 59, ' +
    'tzinfo=<dstnone>)~0,3600,0~None~dstnone~16 +0100 +01:00 dstnone %Z' +
    ' 000000',
    'tiso|16,0,59,0,0,dstnone|milliseconds|16:00:59.000+01:00',
    'tfmt|16,0,59,0,0,dstnone|%c %Z|Mon Jan  1 16:00:59 1900 dstnone',
    'combine|2024,7,4,0,0,0,0,0,-|16,0,59,0,0,dstnone|2024-07-04T16:00:' +
    '59+01:00 fold=0',
    'tinfo|23,30,0,5000,0,plus|23:30:00.005000+01:30~datetime.time(23, ' +
    '30, 0, 5000, tzinfo=<plus>)~0,5400,0~0,0,0~plus~23 +0130 +01:30 pl' +
    'us %Z 005000',
    'tiso|23,30,0,5000,0,plus|hours|23+01:30',
    'tfmt|23,30,0,5000,0,plus|%:z %j|+01:30 001',
    'combine|2024,7,4,0,0,0,0,0,-|23,30,0,5000,0,plus|2024-07-04T23:30:' +
    '00.005000+01:30 fold=0',
    'tinfo|14,30,0,5000,0,day|!offset must be a timedelta strictly betw' +
    'een -timedelta(hours=24) and timedelta(hours=24).~datetime.time(14' +
    ', 30, 0, 5000, tzinfo=<day>)~!offset must be a timedelta strictly ' +
    'between -timedelta(hours=24) and timedelta(hours=24).~0,0,0~day~!o' +
    'ffset must be a timedelta strictly between -timedelta(hours=24) an' +
    'd timedelta(hours=24).',
    'tiso|14,30,0,5000,0,day|milliseconds|!offset must be a timedelta s' +
    'trictly between -timedelta(hours=24) and timedelta(hours=24).',
    'tfmt|14,30,0,5000,0,day|%p%f|PM005000',
    'combine|2024,7,4,0,0,0,0,0,-|14,30,0,5000,0,day|!offset must be a ' +
    'timedelta strictly between -timedelta(hours=24) and timedelta(hour' +
    's=24).',
    'tinfo|7,30,59,0,0,-|07:30:59~datetime.time(7, 30, 59)~None~None~No' +
    'ne~07    %Z 000000',
    'tiso|7,30,59,0,0,-|auto|07:30:59',
    'tfmt|7,30,59,0,0,-|%c %Z|Mon Jan  1 07:30:59 1900 ',
    'combine|2024,7,4,0,0,0,0,0,-|7,30,59,0,0,-|2024-07-04T07:30:59 fol' +
    'd=0',
    'tinfo|8,0,0,0,1,East|08:00:00-05:00~datetime.time(8, 0, tzinfo=<E>' +
    ', fold=1)~-1,68400,0~0,0,0~ES~08 -0500 -05:00 ES %Z 000000',
    'tiso|8,0,0,0,1,East|x|!Unknown timespec value',
    'tfmt|8,0,0,0,1,East|%H%z|08-0500',
    'combine|2024,7,4,0,0,0,0,0,-|8,0,0,0,1,East|2024-07-04T08:00:00-04' +
    ':00 fold=1',
    'tinfo|21,30,0,0,0,badst|21:30:00+01:00~datetime.time(21, 30, tzinf' +
    'o=<badst>)~0,3600,0~!offset must be a timedelta strictly between -' +
    'timedelta(hours=24) and timedelta(hours=24).~badst~21 +0100 +01:00' +
    ' badst %Z 000000',
    'tiso|21,30,0,0,0,badst|x|!Unknown timespec value',
    'tfmt|21,30,0,0,0,badst|%c %Z|Mon Jan  1 21:30:00 1900 badst',
    'combine|2024,7,4,0,0,0,0,0,-|21,30,0,0,0,badst|2024-07-04T21:30:00' +
    '+01:00 fold=0',
    'tinfo|0,0,59,5000,0,East|00:00:59.005000-05:00~datetime.time(0, 0,' +
    ' 59, 5000, tzinfo=<E>)~-1,68400,0~0,0,0~ES~00 -0500 -05:00 ES %Z 0' +
    '05000',
    'tiso|0,0,59,5000,0,East|auto|00:00:59.005000-05:00',
    'tfmt|0,0,59,5000,0,East|%c %Z|Mon Jan  1 00:00:59 1900 ES',
    'combine|2024,7,4,0,0,0,0,0,-|0,0,59,5000,0,East|2024-07-04T00:00:5' +
    '9.005000-04:00 fold=0',
    'tinfo|22,30,0,5000,0,tz:3600000000:CET|22:30:00.005000+01:00~datet' +
    'ime.time(22, 30, 0, 5000, tzinfo=datetime.timezone(datetime.timede' +
    'lta(seconds=3600), ''CET''))~0,3600,0~None~CET~22 +0100 +01:00 CET' +
    ' %Z 005000',
    'tiso|22,30,0,5000,0,tz:3600000000:CET|hours|22+01:00',
    'tfmt|22,30,0,5000,0,tz:3600000000:CET|%c %Z|Mon Jan  1 22:30:00 19' +
    '00 CET',
    'combine|2024,7,4,0,0,0,0,0,-|22,30,0,5000,0,tz:3600000000:CET|2024' +
    '-07-04T22:30:00.005000+01:00 fold=0',
    'tinfo|3,0,0,5000,1,Same|03:00:00.005000+08:00~datetime.time(3, 0, ' +
    '0, 5000, tzinfo=zoneinfo.ZoneInfo(key=''Same''), fold=1)~0,28800,0' +
    '~0,0,0~SGT~03 +0800 +08:00 SGT %Z 005000',
    'tiso|3,0,0,5000,1,Same|auto|03:00:00.005000+08:00',
    'tfmt|3,0,0,5000,1,Same|%c %Z|Mon Jan  1 03:00:00 1900 SGT',
    'combine|2024,7,4,0,0,0,0,0,-|3,0,0,5000,1,Same|2024-07-04T03:00:00' +
    '.005000+08:00 fold=1',
    'tinfo|21,30,0,0,0,summer|21:30:00+02:00~datetime.time(21, 30, tzin' +
    'fo=<100%z>)~0,7200,0~0,3600,0~100%z~21 +0200 +02:00 100%z %Z 00000' +
    '0',
    'tiso|21,30,0,0,0,summer|milliseconds|21:30:00.000+02:00',
    'tfmt|21,30,0,0,0,summer|%:z %j|+02:00 001',
    'combine|2024,7,4,0,0,0,0,0,-|21,30,0,0,0,summer|2024-07-04T21:30:0' +
    '0+02:00 fold=0',
    'tinfo|0,30,0,5000,1,tz:3600000000|00:30:00.005000+01:00~datetime.t' +
    'ime(0, 30, 0, 5000, tzinfo=datetime.timezone(datetime.timedelta(se' +
    'conds=3600)), fold=1)~0,3600,0~None~UTC+01:00~00 +0100 +01:00 UTC+' +
    '01:00 %Z 005000',
    'tiso|0,30,0,5000,1,tz:3600000000|x|!Unknown timespec value',
    'tfmt|0,30,0,5000,1,tz:3600000000|%:z %j|+01:00 001',
    'combine|2024,7,4,0,0,0,0,0,-|0,30,0,5000,1,tz:3600000000|2024-07-0' +
    '4T00:30:00.005000+01:00 fold=1',
    'tinfo|1,30,59,0,1,Pacific|01:30:59-08:00~datetime.time(1, 30, 59, ' +
    'tzinfo=<P>, fold=1)~-1,57600,0~0,0,0~PS~01 -0800 -08:00 PS %Z 0000' +
    '00',
    'tiso|1,30,59,0,1,Pacific|milliseconds|01:30:59.000-08:00',
    'tfmt|1,30,59,0,1,Pacific|%p%f|AM000000',
    'combine|2024,7,4,0,0,0,0,0,-|1,30,59,0,1,Pacific|2024-07-04T01:30:' +
    '59-07:00 fold=1',
    'tinfo|7,30,59,0,1,later|07:30:59+01:00~datetime.time(7, 30, 59, tz' +
    'info=<later>, fold=1)~0,3600,0~None~later~07 +0100 +01:00 later %Z' +
    ' 000000',
    'tiso|7,30,59,0,1,later|x|!Unknown timespec value',
    'tfmt|7,30,59,0,1,later|%H%z|07+0100',
    'combine|2024,7,4,0,0,0,0,0,-|7,30,59,0,1,later|2024-07-04T07:30:59' +
    '+01:00 fold=1',
    'tinfo|9,0,59,5000,1,London|09:00:59.005000~datetime.time(9, 0, 59,' +
    ' 5000, tzinfo=zoneinfo.ZoneInfo(key=''London''), fold=1)~None~None' +
    '~None~09    %Z 005000',
    'tiso|9,0,59,5000,1,London|x|!Unknown timespec value',
    'tfmt|9,0,59,5000,1,London|%p%f|AM005000',
    'combine|2024,7,4,0,0,0,0,0,-|9,0,59,5000,1,London|2024-07-04T09:00' +
    ':59.005000+01:00 fold=1',
    'tinfo|2,30,0,5000,1,tz:-12345000006:it''s|02:30:00.005000-03:25:45' +
    '.000006~datetime.time(2, 30, 0, 5000, tzinfo=datetime.timezone(dat' +
    'etime.timedelta(days=-1, seconds=74054, microseconds=999994), "it''' +
    's"), fold=1)~-1,74054,999994~None~it''s~02 -032545.000006 -03:25:4' +
    '5.000006 it''s %Z 005000',
    'tiso|2,30,0,5000,1,tz:-12345000006:it''s|milliseconds|02:30:00.005' +
    '-03:25:45.000006',
    'tfmt|2,30,0,5000,1,tz:-12345000006:it''s|%:z %j|-03:25:45.000006 0' +
    '01',
    'combine|2024,7,4,0,0,0,0,0,-|2,30,0,5000,1,tz:-12345000006:it''s|2' +
    '024-07-04T02:30:00.005000-03:25:45.000006 fold=1',
    'tinfo|6,0,59,0,0,tz:-86399999999|06:00:59-23:59:59.999999~datetime' +
    '.time(6, 0, 59, tzinfo=datetime.timezone(datetime.timedelta(days=-' +
    '1, microseconds=1)))~-1,0,1~None~UTC-23:59:59.999999~06 -235959.99' +
    '9999 -23:59:59.999999 UTC-23:59:59.999999 %Z 000000',
    'tiso|6,0,59,0,0,tz:-86399999999|hours|06-23:59:59.999999',
    'tfmt|6,0,59,0,0,tz:-86399999999|%p%f|AM000000',
    'combine|2024,7,4,0,0,0,0,0,-|6,0,59,0,0,tz:-86399999999|2024-07-04' +
    'T06:00:59-23:59:59.999999 fold=0',
    'tinfo|3,30,0,0,0,NewYork|03:30:00~datetime.time(3, 30, tzinfo=zone' +
    'info.ZoneInfo(key=''NewYork''))~None~None~None~03    %Z 000000',
    'tiso|3,30,0,0,0,NewYork|hours|03',
    'tfmt|3,30,0,0,0,NewYork|%:z %j| 001',
    'combine|2024,7,4,0,0,0,0,0,-|3,30,0,0,0,NewYork|2024-07-04T03:30:0' +
    '0-04:00 fold=0',
    'tinfo|6,30,59,0,0,most|06:30:59+23:59~datetime.time(6, 30, 59, tzi' +
    'nfo=<most>)~0,86340,0~0,0,0~most~06 +2359 +23:59 most %Z 000000',
    'tiso|6,30,59,0,0,most|hours|06+23:59',
    'tfmt|6,30,59,0,0,most|%c %Z|Mon Jan  1 06:30:59 1900 most',
    'combine|2024,7,4,0,0,0,0,0,-|6,30,59,0,0,most|2024-07-04T06:30:59+' +
    '23:59 fold=0',
    'tinfo|4,30,59,0,1,tz:86399999999|04:30:59+23:59:59.999999~datetime' +
    '.time(4, 30, 59, tzinfo=datetime.timezone(datetime.timedelta(secon' +
    'ds=86399, microseconds=999999)), fold=1)~0,86399,999999~None~UTC+2' +
    '3:59:59.999999~04 +235959.999999 +23:59:59.999999 UTC+23:59:59.999' +
    '999 %Z 000000',
    'tiso|4,30,59,0,1,tz:86399999999|milliseconds|04:30:59.000+23:59:59' +
    '.999999',
    'tfmt|4,30,59,0,1,tz:86399999999|%H%z|04+235959.999999',
    'combine|2024,7,4,0,0,0,0,0,-|4,30,59,0,1,tz:86399999999|2024-07-04' +
    'T04:30:59+23:59:59.999999 fold=1',
    'tinfo|5,0,59,0,1,Same|05:00:59+08:00~datetime.time(5, 0, 59, tzinf' +
    'o=zoneinfo.ZoneInfo(key=''Same''), fold=1)~0,28800,0~0,0,0~SGT~05 ' +
    '+0800 +08:00 SGT %Z 000000',
    'tiso|5,0,59,0,1,Same|hours|05+08:00',
    'tfmt|5,0,59,0,1,Same|%c %Z|Mon Jan  1 05:00:59 1900 SGT',
    'combine|2024,7,4,0,0,0,0,0,-|5,0,59,0,1,Same|2024-07-04T05:00:59+0' +
    '8:00 fold=1',
    'tinfo|1,30,59,0,1,most|01:30:59+23:59~datetime.time(1, 30, 59, tzi' +
    'nfo=<most>, fold=1)~0,86340,0~0,0,0~most~01 +2359 +23:59 most %Z 0' +
    '00000',
    'tiso|1,30,59,0,1,most|milliseconds|01:30:59.000+23:59',
    'tfmt|1,30,59,0,1,most|%:z %j|+23:59 001',
    'combine|2024,7,4,0,0,0,0,0,-|1,30,59,0,1,most|2024-07-04T01:30:59+' +
    '23:59 fold=1',
    'tinfo|21,0,59,5000,1,tz:0:Z|21:00:59.005000+00:00~datetime.time(21' +
    ', 0, 59, 5000, tzinfo=datetime.timezone(datetime.timedelta(0), ''Z' +
    '''), fold=1)~0,0,0~None~Z~21 +0000 +00:00 Z %Z 005000',
    'tiso|21,0,59,5000,1,tz:0:Z|hours|21+00:00',
    'tfmt|21,0,59,5000,1,tz:0:Z|%:z %j|+00:00 001',
    'combine|2024,7,4,0,0,0,0,0,-|21,0,59,5000,1,tz:0:Z|2024-07-04T21:0' +
    '0:59.005000+00:00 fold=1',
    'tinfo|14,30,59,0,0,bare|!a tzinfo subclass must implement utcoffse' +
    't()~datetime.time(14, 30, 59, tzinfo=<bare>)~!a tzinfo subclass mu' +
    'st implement utcoffset()~!a tzinfo subclass must implement dst()~!' +
    'a tzinfo subclass must implement tzname()~!a tzinfo subclass must ' +
    'implement utcoffset()',
    'tiso|14,30,59,0,0,bare|milliseconds|!a tzinfo subclass must implem' +
    'ent utcoffset()',
    'tfmt|14,30,59,0,0,bare|%c %Z|!a tzinfo subclass must implement tzn' +
    'ame()',
    'combine|2024,7,4,0,0,0,0,0,-|14,30,59,0,0,bare|!a tzinfo subclass ' +
    'must implement utcoffset()',
    'tinfo|3,0,59,0,0,minus|!offset must be a timedelta strictly betwee' +
    'n -timedelta(hours=24) and timedelta(hours=24).~datetime.time(3, 0' +
    ', 59, tzinfo=<minus>)~!offset must be a timedelta strictly between' +
    ' -timedelta(hours=24) and timedelta(hours=24).~0,0,0~minus~!offset' +
    ' must be a timedelta strictly between -timedelta(hours=24) and tim' +
    'edelta(hours=24).',
    'tiso|3,0,59,0,0,minus|hours|!offset must be a timedelta strictly b' +
    'etween -timedelta(hours=24) and timedelta(hours=24).',
    'tfmt|3,0,59,0,0,minus|%p%f|AM000000',
    'combine|2024,7,4,0,0,0,0,0,-|3,0,59,0,0,minus|!offset must be a ti' +
    'medelta strictly between -timedelta(hours=24) and timedelta(hours=' +
    '24).',
    'tinfo|10,30,0,0,0,-|10:30:00~datetime.time(10, 30)~None~None~None~' +
    '10    %Z 000000',
    'tiso|10,30,0,0,0,-|hours|10',
    'tfmt|10,30,0,0,0,-|%p%f|AM000000',
    'combine|2024,7,4,0,0,0,0,0,-|10,30,0,0,0,-|2024-07-04T10:30:00 fol' +
    'd=0',
    'tinfo|12,30,0,0,1,dstnone|12:30:00+01:00~datetime.time(12, 30, tzi' +
    'nfo=<dstnone>, fold=1)~0,3600,0~None~dstnone~12 +0100 +01:00 dstno' +
    'ne %Z 000000',
    'tiso|12,30,0,0,1,dstnone|milliseconds|12:30:00.000+01:00',
    'tfmt|12,30,0,0,1,dstnone|%H%z|12+0100',
    'combine|2024,7,4,0,0,0,0,0,-|12,30,0,0,1,dstnone|2024-07-04T12:30:' +
    '00+01:00 fold=1',
    'tinfo|3,30,59,5000,1,tz:20700000000|03:30:59.005000+05:45~datetime' +
    '.time(3, 30, 59, 5000, tzinfo=datetime.timezone(datetime.timedelta' +
    '(seconds=20700)), fold=1)~0,20700,0~None~UTC+05:45~03 +0545 +05:45' +
    ' UTC+05:45 %Z 005000',
    'tiso|3,30,59,5000,1,tz:20700000000|milliseconds|03:30:59.005+05:45',
    'tfmt|3,30,59,5000,1,tz:20700000000|%c %Z|Mon Jan  1 03:30:59 1900 ' +
    'UTC+05:45',
    'combine|2024,7,4,0,0,0,0,0,-|3,30,59,5000,1,tz:20700000000|2024-07' +
    '-04T03:30:59.005000+05:45 fold=1',
    'tinfo|3,0,59,0,1,dstnone|03:00:59+01:00~datetime.time(3, 0, 59, tz' +
    'info=<dstnone>, fold=1)~0,3600,0~None~dstnone~03 +0100 +01:00 dstn' +
    'one %Z 000000',
    'tiso|3,0,59,0,1,dstnone|milliseconds|03:00:59.000+01:00',
    'tfmt|3,0,59,0,1,dstnone|%:z %j|+01:00 001',
    'combine|2024,7,4,0,0,0,0,0,-|3,0,59,0,1,dstnone|2024-07-04T03:00:5' +
    '9+01:00 fold=1',
    'tinfo|10,0,0,0,1,badst|10:00:00+01:00~datetime.time(10, 0, tzinfo=' +
    '<badst>, fold=1)~0,3600,0~!offset must be a timedelta strictly bet' +
    'ween -timedelta(hours=24) and timedelta(hours=24).~badst~10 +0100 ' +
    '+01:00 badst %Z 000000',
    'tiso|10,0,0,0,1,badst|hours|10+01:00',
    'tfmt|10,0,0,0,1,badst|%:z %j|+01:00 001',
    'combine|2024,7,4,0,0,0,0,0,-|10,0,0,0,1,badst|2024-07-04T10:00:00+' +
    '01:00 fold=1',
    'tinfo|17,30,0,0,0,dstnone|17:30:00+01:00~datetime.time(17, 30, tzi' +
    'nfo=<dstnone>)~0,3600,0~None~dstnone~17 +0100 +01:00 dstnone %Z 00' +
    '0000',
    'tiso|17,30,0,0,0,dstnone|milliseconds|17:30:00.000+01:00',
    'tfmt|17,30,0,0,0,dstnone|%p%f|PM000000',
    'combine|2024,7,4,0,0,0,0,0,-|17,30,0,0,0,dstnone|2024-07-04T17:30:' +
    '00+01:00 fold=0',
    'tinfo|4,0,0,5000,1,summer|04:00:00.005000+02:00~datetime.time(4, 0' +
    ', 0, 5000, tzinfo=<100%z>, fold=1)~0,7200,0~0,3600,0~100%z~04 +020' +
    '0 +02:00 100%z %Z 005000',
    'tiso|4,0,0,5000,1,summer|x|!Unknown timespec value',
    'tfmt|4,0,0,5000,1,summer|%H%z|04+0200',
    'combine|2024,7,4,0,0,0,0,0,-|4,0,0,5000,1,summer|2024-07-04T04:00:' +
    '00.005000+02:00 fold=1',
    'tinfo|3,0,59,0,1,most|03:00:59+23:59~datetime.time(3, 0, 59, tzinf' +
    'o=<most>, fold=1)~0,86340,0~0,0,0~most~03 +2359 +23:59 most %Z 000' +
    '000',
    'tiso|3,0,59,0,1,most|x|!Unknown timespec value',
    'tfmt|3,0,59,0,1,most|%:z %j|+23:59 001',
    'combine|2024,7,4,0,0,0,0,0,-|3,0,59,0,1,most|2024-07-04T03:00:59+2' +
    '3:59 fold=1',
    'tinfo|7,30,0,0,0,tz:3600000000|07:30:00+01:00~datetime.time(7, 30,' +
    ' tzinfo=datetime.timezone(datetime.timedelta(seconds=3600)))~0,360' +
    '0,0~None~UTC+01:00~07 +0100 +01:00 UTC+01:00 %Z 000000',
    'tiso|7,30,0,0,0,tz:3600000000|x|!Unknown timespec value',
    'tfmt|7,30,0,0,0,tz:3600000000|%:z %j|+01:00 001',
    'combine|2024,7,4,0,0,0,0,0,-|7,30,0,0,0,tz:3600000000|2024-07-04T0' +
    '7:30:00+01:00 fold=0',
    'tinfo|12,0,59,0,1,badst|12:00:59+01:00~datetime.time(12, 0, 59, tz' +
    'info=<badst>, fold=1)~0,3600,0~!offset must be a timedelta strictl' +
    'y between -timedelta(hours=24) and timedelta(hours=24).~badst~12 +' +
    '0100 +01:00 badst %Z 000000',
    'tiso|12,0,59,0,1,badst|auto|12:00:59+01:00',
    'tfmt|12,0,59,0,1,badst|%:z %j|+01:00 001',
    'combine|2024,7,4,0,0,0,0,0,-|12,0,59,0,1,badst|2024-07-04T12:00:59' +
    '+01:00 fold=1',
    'tinfo|2,0,0,0,0,summer|02:00:00+02:00~datetime.time(2, 0, tzinfo=<' +
    '100%z>)~0,7200,0~0,3600,0~100%z~02 +0200 +02:00 100%z %Z 000000',
    'tiso|2,0,0,0,0,summer|x|!Unknown timespec value',
    'tfmt|2,0,0,0,0,summer|%:z %j|+02:00 001',
    'combine|2024,7,4,0,0,0,0,0,-|2,0,0,0,0,summer|2024-07-04T02:00:00+' +
    '02:00 fold=0',
    'tinfo|18,30,59,0,1,tz:3600000000:CET|18:30:59+01:00~datetime.time(' +
    '18, 30, 59, tzinfo=datetime.timezone(datetime.timedelta(seconds=36' +
    '00), ''CET''), fold=1)~0,3600,0~None~CET~18 +0100 +01:00 CET %Z 00' +
    '0000',
    'tiso|18,30,59,0,1,tz:3600000000:CET|auto|18:30:59+01:00',
    'tfmt|18,30,59,0,1,tz:3600000000:CET|%p%f|PM000000',
    'combine|2024,7,4,0,0,0,0,0,-|18,30,59,0,1,tz:3600000000:CET|2024-0' +
    '7-04T18:30:59+01:00 fold=1',
    'tinfo|13,0,0,0,1,minus|!offset must be a timedelta strictly betwee' +
    'n -timedelta(hours=24) and timedelta(hours=24).~datetime.time(13, ' +
    '0, tzinfo=<minus>, fold=1)~!offset must be a timedelta strictly be' +
    'tween -timedelta(hours=24) and timedelta(hours=24).~0,0,0~minus~!o' +
    'ffset must be a timedelta strictly between -timedelta(hours=24) an' +
    'd timedelta(hours=24).',
    'tiso|13,0,0,0,1,minus|hours|!offset must be a timedelta strictly b' +
    'etween -timedelta(hours=24) and timedelta(hours=24).',
    'tfmt|13,0,0,0,1,minus|%c %Z|Mon Jan  1 13:00:00 1900 minus',
    'combine|2024,7,4,0,0,0,0,0,-|13,0,0,0,1,minus|!offset must be a ti' +
    'medelta strictly between -timedelta(hours=24) and timedelta(hours=' +
    '24).',
    'tinfo|0,0,59,0,1,Pacific|00:00:59-08:00~datetime.time(0, 0, 59, tz' +
    'info=<P>, fold=1)~-1,57600,0~0,0,0~PS~00 -0800 -08:00 PS %Z 000000',
    'tiso|0,0,59,0,1,Pacific|hours|00-08:00',
    'tfmt|0,0,59,0,1,Pacific|%p%f|AM000000',
    'combine|2024,7,4,0,0,0,0,0,-|0,0,59,0,1,Pacific|2024-07-04T00:00:5' +
    '9-07:00 fold=1',
    'tinfo|5,30,59,0,1,most|05:30:59+23:59~datetime.time(5, 30, 59, tzi' +
    'nfo=<most>, fold=1)~0,86340,0~0,0,0~most~05 +2359 +23:59 most %Z 0' +
    '00000',
    'tiso|5,30,59,0,1,most|x|!Unknown timespec value',
    'tfmt|5,30,59,0,1,most|%c %Z|Mon Jan  1 05:30:59 1900 most',
    'combine|2024,7,4,0,0,0,0,0,-|5,30,59,0,1,most|2024-07-04T05:30:59+' +
    '23:59 fold=1',
    'tinfo|1,30,59,5000,1,tz:20700000000|01:30:59.005000+05:45~datetime' +
    '.time(1, 30, 59, 5000, tzinfo=datetime.timezone(datetime.timedelta' +
    '(seconds=20700)), fold=1)~0,20700,0~None~UTC+05:45~01 +0545 +05:45' +
    ' UTC+05:45 %Z 005000',
    'tiso|1,30,59,5000,1,tz:20700000000|x|!Unknown timespec value',
    'tfmt|1,30,59,5000,1,tz:20700000000|%H%z|01+0545',
    'combine|2024,7,4,0,0,0,0,0,-|1,30,59,5000,1,tz:20700000000|2024-07' +
    '-04T01:30:59.005000+05:45 fold=1',
    'tinfo|4,0,59,0,0,Lord|04:00:59~datetime.time(4, 0, 59, tzinfo=zone' +
    'info.ZoneInfo(key=''Lord''))~None~None~None~04    %Z 000000',
    'tiso|4,0,59,0,0,Lord|x|!Unknown timespec value',
    'tfmt|4,0,59,0,0,Lord|%:z %j| 001',
    'combine|2024,7,4,0,0,0,0,0,-|4,0,59,0,0,Lord|2024-07-04T04:00:59+1' +
    '0:30 fold=0',
    'tinfo|0,30,0,5000,1,other|00:30:00.005000-05:00~datetime.time(0, 3' +
    '0, 0, 5000, tzinfo=<E'#195#169'>, fold=1)~-1,68400,0~0,0,0~E'#195#169 +
    '~00 -0500 -05:00 E'#195#169' %Z 005000',
    'tiso|0,30,0,5000,1,other|auto|00:30:00.005000-05:00',
    'tfmt|0,30,0,5000,1,other|%H%z|00-0500',
    'combine|2024,7,4,0,0,0,0,0,-|0,30,0,5000,1,other|2024-07-04T00:30:' +
    '00.005000-05:00 fold=1',
    'tinfo|10,30,0,0,0,dstnone|10:30:00+01:00~datetime.time(10, 30, tzi' +
    'nfo=<dstnone>)~0,3600,0~None~dstnone~10 +0100 +01:00 dstnone %Z 00' +
    '0000',
    'tiso|10,30,0,0,0,dstnone|hours|10+01:00',
    'tfmt|10,30,0,0,0,dstnone|%p%f|AM000000',
    'combine|2024,7,4,0,0,0,0,0,-|10,30,0,0,0,dstnone|2024-07-04T10:30:' +
    '00+01:00 fold=0',
    'tcmp|20,30,0,0,0,-|20,30,0,0,0,tz:86399999999|False~!can''t compar' +
    'e offset-naive and offset-aware times',
    'tcmp|18,0,59,0,1,Same|23,0,0,5000,1,Same|False~-1',
    'tcmp|0,30,0,5000,0,bare|16,0,0,0,1,tz:0:|!a tzinfo subclass must i' +
    'mplement utcoffset()~!a tzinfo subclass must implement utcoffset()',
    'tcmp|5,0,59,5000,0,summer|18,0,59,5000,1,day|!offset must be a tim' +
    'edelta strictly between -timedelta(hours=24) and timedelta(hours=2' +
    '4).~!offset must be a timedelta strictly between -timedelta(hours=' +
    '24) and timedelta(hours=24).',
    'tcmp|6,30,0,0,0,none|5,0,0,0,1,later|False~!can''t compare offset-' +
    'naive and offset-aware times',
    'tcmp|12,0,0,5000,1,Rule|12,0,0,5000,1,tz:20700000000|False~1',
    'tcmp|18,30,0,5000,0,Same|18,30,0,5000,0,minus|!offset must be a ti' +
    'medelta strictly between -timedelta(hours=24) and timedelta(hours=' +
    '24).~!offset must be a timedelta strictly between -timedelta(hours' +
    '=24) and timedelta(hours=24).',
    'tcmp|11,30,59,5000,0,-|11,0,59,5000,1,Pacific|False~!can''t compar' +
    'e offset-naive and offset-aware times',
    'tcmp|13,0,59,5000,0,minus|18,0,59,5000,1,East|!offset must be a ti' +
    'medelta strictly between -timedelta(hours=24) and timedelta(hours=' +
    '24).~!offset must be a timedelta strictly between -timedelta(hours' +
    '=24) and timedelta(hours=24).',
    'tcmp|17,30,59,0,1,minus|17,30,59,0,1,tz:3600000000|!offset must be' +
    ' a timedelta strictly between -timedelta(hours=24) and timedelta(h' +
    'ours=24).~!offset must be a timedelta strictly between -timedelta(' +
    'hours=24) and timedelta(hours=24).',
    'tcmp|19,0,0,5000,1,flip|10,30,0,5000,1,tz:3600000000:CET|False~1',
    'tcmp|14,0,59,0,1,tz:86399999999|18,30,0,0,0,Rule|False~-1',
    'tcmp|16,0,59,5000,0,tz:3600000000|10,30,0,5000,0,badst|False~1',
    'tcmp|22,0,0,5000,0,most|22,0,0,5000,0,tz:-86399999999|False~-1',
    'tcmp|16,30,0,0,0,tz:3600000000:CET|16,30,0,0,0,Pacific|False~-1',
    'tcmp|12,30,0,0,1,later|4,30,0,5000,1,tz:0:|False~1',
    'tcmp|6,0,59,5000,1,tz:-12345000006:it''s|9,30,59,5000,0,summer|Fal' +
    'se~1',
    'tcmp|0,30,59,5000,0,most|0,30,59,5000,0,tz:86399999999|False~1',
    'tcmp|13,0,0,0,1,Pacific|13,0,0,0,1,NewYork|False~!can''t compare o' +
    'ffset-naive and offset-aware times',
    'tcmp|11,30,0,0,1,dstnone|11,30,0,0,1,later|True~0',
    'tcmp|22,30,59,5000,1,bare|22,30,59,5000,1,none|!a tzinfo subclass ' +
    'must implement utcoffset()~!a tzinfo subclass must implement utcof' +
    'fset()',
    'tcmp|0,30,0,0,1,flip|11,30,59,5000,0,tz:-86399999999|False~-1',
    'tcmp|12,30,59,5000,0,summer|8,0,0,5000,0,badst|False~1',
    'tcmp|20,30,59,5000,1,flip|20,30,59,5000,1,dstnone|True~0',
    'tcmp|8,30,59,0,0,none|14,0,59,0,0,tz:0|False~!can''t compare offse' +
    't-naive and offset-aware times',
    'tcmp|14,0,0,0,1,flip|19,0,59,0,1,East|False~-1',
    'tcmp|4,0,59,5000,0,dstnone|18,0,0,5000,0,Lord|False~!can''t compar' +
    'e offset-naive and offset-aware times',
    'tcmp|2,0,59,0,1,tz:0:|15,30,0,0,0,plus|False~-1',
    'tcmp|10,0,59,0,0,none|10,0,59,0,0,tz:3600000000|False~!can''t comp' +
    'are offset-naive and offset-aware times',
    'tcmp|1,30,59,0,0,tz:0|11,0,0,5000,1,tz:-86399999999|False~-1',
    'tcmp|0,0,0,0,0,plus|16,0,59,0,1,tz:0:Z|False~-1',
    'tcmp|6,30,59,5000,1,flip|6,30,59,5000,1,dstnone|True~0',
    'tcmp|6,30,0,0,1,dstnone|6,30,0,0,1,tz:0|False~-1',
    'tcmp|21,0,59,5000,0,tz:20700000000|21,0,59,5000,0,other|False~-1',
    'tcmp|6,0,0,5000,0,minus|2,0,0,0,1,summer|!offset must be a timedel' +
    'ta strictly between -timedelta(hours=24) and timedelta(hours=24).~' +
    '!offset must be a timedelta strictly between -timedelta(hours=24) ' +
    'and timedelta(hours=24).',
    'tcmp|4,0,0,0,0,Lord|4,0,0,0,0,later|False~!can''t compare offset-n' +
    'aive and offset-aware times',
    'tcmp|13,0,0,0,1,day|13,30,59,5000,1,tz:0:Z|!offset must be a timed' +
    'elta strictly between -timedelta(hours=24) and timedelta(hours=24)' +
    '.~!offset must be a timedelta strictly between -timedelta(hours=24' +
    ') and timedelta(hours=24).',
    'tcmp|6,30,59,0,1,none|3,30,59,5000,1,badst|False~!can''t compare o' +
    'ffset-naive and offset-aware times',
    'tcmp|3,0,59,5000,0,tz:86399999999|20,30,59,0,1,tz:3600000000|False' +
    '~-1',
    'tcmp|7,0,59,0,1,tz:0:|7,0,59,0,1,NewYork|False~!can''t compare off' +
    'set-naive and offset-aware times',
    'tcmp|21,30,59,5000,0,tz:86399999999|21,30,59,5000,0,London|False~!' +
    'can''t compare offset-naive and offset-aware times',
    'tcmp|23,30,0,5000,0,badst|3,0,0,5000,0,tz:-86399999999|False~-1',
    'tcmp|1,30,59,0,1,Same|1,30,59,0,1,-|False~!can''t compare offset-n' +
    'aive and offset-aware times',
    'tcmp|10,0,59,0,1,Same|10,0,59,0,1,tz:0|False~-1',
    'tcmp|11,0,59,0,1,Pacific|0,30,0,0,0,later|False~1',
    'tcmp|11,0,59,0,0,most|11,0,59,0,0,tz:3600000000|False~-1',
    'tcmp|18,0,0,0,0,dstnone|18,0,0,0,0,bare|!a tzinfo subclass must im' +
    'plement utcoffset()~!a tzinfo subclass must implement utcoffset()',
    'tcmp|10,0,59,0,1,Pacific|10,0,59,0,1,East|False~1',
    'tcmp|10,30,0,0,1,other|10,30,0,0,1,tz:-12345000006:it''s|False~1',
    'tcmp|7,30,59,5000,0,badst|7,30,59,5000,0,tz:20700000000|False~1',
    'tcmp|2,0,59,5000,1,flip|19,0,0,5000,0,badst|False~-1',
    'tcmp|4,0,0,5000,0,Same|19,30,59,0,0,none|False~!can''t compare off' +
    'set-naive and offset-aware times',
    'tcmp|5,30,0,0,1,minus|5,30,0,0,1,later|!offset must be a timedelta' +
    ' strictly between -timedelta(hours=24) and timedelta(hours=24).~!o' +
    'ffset must be a timedelta strictly between -timedelta(hours=24) an' +
    'd timedelta(hours=24).',
    'tcmp|9,30,0,0,1,Same|9,30,0,0,1,dstnone|False~-1',
    'tcmp|12,0,0,0,1,bare|16,30,0,0,1,London|!a tzinfo subclass must im' +
    'plement utcoffset()~!a tzinfo subclass must implement utcoffset()',
    'tcmp|7,0,59,0,0,none|5,0,59,0,0,badst|False~!can''t compare offset' +
    '-naive and offset-aware times',
    'tcmp|17,30,0,0,0,tz:20700000000|3,30,0,0,0,later|False~1',
    'tcmp|18,0,59,0,0,badst|18,0,59,0,0,day|!offset must be a timedelta' +
    ' strictly between -timedelta(hours=24) and timedelta(hours=24).~!o' +
    'ffset must be a timedelta strictly between -timedelta(hours=24) an' +
    'd timedelta(hours=24).',
    'tcmp|19,0,0,0,0,East|19,0,0,0,0,none|False~!can''t compare offset-' +
    'naive and offset-aware times',
    'tcmp|4,30,59,0,0,tz:3600000000:CET|22,0,59,5000,1,day|!offset must' +
    ' be a timedelta strictly between -timedelta(hours=24) and timedelt' +
    'a(hours=24).~!offset must be a timedelta strictly between -timedel' +
    'ta(hours=24) and timedelta(hours=24).',
    'tcmp|2,30,0,0,1,Same|2,30,0,0,1,flip|False~-1',
    'tcmp|21,0,59,0,0,summer|21,30,0,5000,1,utc|False~-1',
    'tcmp|13,0,59,0,0,other|2,30,59,0,1,tz:3600000000|False~1',
    'tcmp|6,0,59,5000,1,East|6,0,59,5000,1,tz:-12345000006:it''s|False~' +
    '1',
    'tcmp|0,0,59,5000,0,tz:3600000000:CET|8,30,0,5000,1,London|False~!c' +
    'an''t compare offset-naive and offset-aware times',
    'tcmp|7,30,0,0,1,flip|17,0,0,0,1,Pacific|False~-1',
    'tcmp|9,0,59,0,1,tz:0:|1,30,59,0,0,tz:86399999999|False~1',
    'tcmp|0,30,0,0,1,utc|0,30,0,0,1,Pacific|False~-1',
    'tcmp|12,0,0,5000,0,plus|12,0,0,5000,0,summer|False~1',
    'tcmp|19,0,59,0,1,flip|19,0,59,0,1,none|False~!can''t compare offse' +
    't-naive and offset-aware times',
    'tcmp|14,0,0,0,0,tz:3600000000|14,0,0,0,0,tz:0:Z|False~-1',
    'tcmp|6,0,59,5000,0,day|10,0,59,0,1,none|!offset must be a timedelt' +
    'a strictly between -timedelta(hours=24) and timedelta(hours=24).~!' +
    'offset must be a timedelta strictly between -timedelta(hours=24) a' +
    'nd timedelta(hours=24).',
    'tcmp|2,30,0,0,1,tz:-12345000006:it''s|3,0,0,0,0,tz:3600000000:CET|' +
    'False~1',
    'tcmp|10,0,0,0,1,East|10,0,0,0,1,Lord|False~!can''t compare offset-' +
    'naive and offset-aware times',
    'tcmp|18,0,0,0,1,tz:-12345000006:it''s|19,30,59,0,1,tz:0:|False~1',
    'tcmp|6,0,59,0,1,tz:0:Z|20,0,59,0,1,summer|False~-1',
    'tcmp|18,30,59,0,1,utc|18,30,59,0,1,Pacific|False~-1',
    'tcmp|12,30,0,0,0,other|20,0,59,5000,1,summer|False~-1',
    'tcmp|18,30,0,0,0,London|18,30,0,0,0,day|!offset must be a timedelt' +
    'a strictly between -timedelta(hours=24) and timedelta(hours=24).~!' +
    'offset must be a timedelta strictly between -timedelta(hours=24) a' +
    'nd timedelta(hours=24).',
    'tcmp|5,0,59,0,0,London|18,0,59,5000,0,tz:0:|False~!can''t compare ' +
    'offset-naive and offset-aware times',
    'tcmp|9,0,0,5000,1,most|1,30,59,0,0,badst|False~-1',
    'tcmp|15,30,59,0,1,tz:86399999999|15,30,59,0,1,NewYork|False~!can''' +
    't compare offset-naive and offset-aware times',
    'tcmp|21,0,59,0,1,bare|21,0,59,0,1,plus|!a tzinfo subclass must imp' +
    'lement utcoffset()~!a tzinfo subclass must implement utcoffset()',
    'tcmp|3,30,0,0,1,minus|3,30,0,0,1,dstnone|!offset must be a timedel' +
    'ta strictly between -timedelta(hours=24) and timedelta(hours=24).~' +
    '!offset must be a timedelta strictly between -timedelta(hours=24) ' +
    'and timedelta(hours=24).',
    'tcmp|8,30,59,0,1,bare|21,30,0,0,1,summer|!a tzinfo subclass must i' +
    'mplement utcoffset()~!a tzinfo subclass must implement utcoffset()',
    'tcmp|21,0,0,0,0,Lord|21,0,0,0,0,dstnone|False~!can''t compare offs' +
    'et-naive and offset-aware times',
    'tcmp|22,0,0,0,1,tz:0:|22,0,0,0,1,tz:3600000000|False~1',
    'tcmp|12,0,0,0,1,utc|13,0,59,5000,1,NewYork|False~!can''t compare o' +
    'ffset-naive and offset-aware times',
    'tcmp|12,0,0,0,1,tz:86399999999|12,0,0,0,1,tz:3600000000:CET|False~' +
    '-1',
    'tcmp|3,30,59,5000,0,tz:-86399999999|3,30,59,5000,0,tz:-86399999999' +
    '|True~0',
    'tcmp|13,30,59,5000,1,tz:20700000000|10,0,0,0,1,none|False~!can''t ' +
    'compare offset-naive and offset-aware times',
    'tcmp|1,0,59,0,1,day|1,0,59,0,1,NewYork|!offset must be a timedelta' +
    ' strictly between -timedelta(hours=24) and timedelta(hours=24).~!o' +
    'ffset must be a timedelta strictly between -timedelta(hours=24) an' +
    'd timedelta(hours=24).',
    'tcmp|16,0,59,5000,1,badst|9,30,0,5000,1,tz:0|False~1',
    'tcmp|1,0,59,0,1,East|22,30,0,0,0,summer|False~-1',
    'tcmp|21,0,59,0,1,none|21,0,59,0,1,tz:0:Z|False~!can''t compare off' +
    'set-naive and offset-aware times',
    'tcmp|10,0,0,0,1,flip|10,0,0,0,1,Pacific|False~-1',
    'tcmp|4,0,59,5000,0,Rule|5,0,59,5000,1,day|!offset must be a timede' +
    'lta strictly between -timedelta(hours=24) and timedelta(hours=24).' +
    '~!offset must be a timedelta strictly between -timedelta(hours=24)' +
    ' and timedelta(hours=24).',
    'tcmp|11,30,59,0,0,tz:20700000000|9,0,59,0,1,day|!offset must be a ' +
    'timedelta strictly between -timedelta(hours=24) and timedelta(hour' +
    's=24).~!offset must be a timedelta strictly between -timedelta(hou' +
    'rs=24) and timedelta(hours=24).',
    'tcmp|4,0,0,0,0,London|4,0,0,0,0,tz:-86399999999|False~!can''t comp' +
    'are offset-naive and offset-aware times',
    'tcmp|17,0,0,0,1,tz:-86399999999|17,0,0,0,1,Same|False~1',
    'tcmp|3,0,0,5000,0,tz:0|3,0,0,5000,0,utc|True~0',
    'tcmp|6,30,0,0,0,tz:86399999999|2,30,0,0,1,utc|False~-1',
    'tcmp|16,30,0,5000,1,tz:0:Z|16,30,0,5000,1,tz:3600000000|False~1',
    'tcmp|11,30,0,5000,0,NewYork|11,30,0,5000,0,tz:0|False~!can''t comp' +
    'are offset-naive and offset-aware times',
    'tcmp|11,0,0,5000,0,NewYork|20,30,59,0,1,-|False~-1',
    'tcmp|0,0,0,0,1,tz:3600000000:CET|0,0,0,0,1,-|False~!can''t compare' +
    ' offset-naive and offset-aware times',
    'tcmp|12,30,0,0,0,utc|18,0,59,5000,0,flip|False~-1',
    'tcmp|19,30,0,0,0,tz:-86399999999|19,30,0,0,0,summer|False~1',
    'tcmp|3,0,0,5000,0,most|3,0,0,5000,0,minus|!offset must be a timede' +
    'lta strictly between -timedelta(hours=24) and timedelta(hours=24).' +
    '~!offset must be a timedelta strictly between -timedelta(hours=24)' +
    ' and timedelta(hours=24).',
    'tcmp|14,0,59,0,1,Same|14,0,59,0,1,East|False~-1',
    'tcmp|18,30,0,0,1,minus|18,30,0,0,1,utc|!offset must be a timedelta' +
    ' strictly between -timedelta(hours=24) and timedelta(hours=24).~!o' +
    'ffset must be a timedelta strictly between -timedelta(hours=24) an' +
    'd timedelta(hours=24).',
    'tcmp|18,0,0,0,1,utc|4,30,0,5000,0,minus|!offset must be a timedelt' +
    'a strictly between -timedelta(hours=24) and timedelta(hours=24).~!' +
    'offset must be a timedelta strictly between -timedelta(hours=24) a' +
    'nd timedelta(hours=24).',
    'tcmp|2,30,0,0,1,none|8,30,0,0,0,none|False~-1',
    'tcmp|16,0,0,5000,1,later|11,0,59,0,1,tz:86399999999|False~1',
    'tcmp|9,30,0,5000,1,most|23,0,0,5000,1,-|False~!can''t compare offs' +
    'et-naive and offset-aware times',
    'tcmp|6,0,59,0,1,Pacific|9,0,0,5000,0,most|False~1',
    'tcmp|15,0,0,0,0,tz:0:|15,0,0,0,0,tz:0:Z|True~0',
    'tcmp|19,30,59,0,1,dstnone|19,30,59,0,1,-|False~!can''t compare off' +
    'set-naive and offset-aware times',
    'tcmp|3,0,59,5000,0,East|6,0,59,0,0,tz:-12345000006:it''s|False~-1',
    'tcmp|4,30,0,5000,0,other|4,30,0,5000,0,tz:0:|False~1',
    'tcmp|1,0,59,5000,0,tz:3600000000|6,0,0,5000,0,Rule|False~-1',
    'tcmp|21,30,59,0,0,utc|9,30,0,5000,1,other|False~1',
    'tcmp|6,30,59,0,1,East|2,30,0,5000,1,tz:3600000000:CET|False~1',
    'tcmp|11,0,59,0,1,East|13,0,0,0,1,badst|False~1',
    'tcmp|7,30,59,0,0,day|7,30,59,0,0,East|!offset must be a timedelta ' +
    'strictly between -timedelta(hours=24) and timedelta(hours=24).~!of' +
    'fset must be a timedelta strictly between -timedelta(hours=24) and' +
    ' timedelta(hours=24).',
    'tcmp|18,0,0,5000,0,Lord|19,0,0,0,0,plus|False~!can''t compare offs' +
    'et-naive and offset-aware times',
    'tcmp|8,30,0,5000,0,London|8,30,0,5000,0,London|True~0',
    'tcmp|10,30,59,5000,1,none|22,30,59,0,1,tz:20700000000|False~!can''' +
    't compare offset-naive and offset-aware times',
    'tcmp|2,30,0,0,0,tz:-86399999999|22,30,59,0,1,plus|False~1',
    'tcmp|6,30,0,0,0,day|6,30,0,0,0,tz:0:Z|!offset must be a timedelta ' +
    'strictly between -timedelta(hours=24) and timedelta(hours=24).~!of' +
    'fset must be a timedelta strictly between -timedelta(hours=24) and' +
    ' timedelta(hours=24).',
    'tcmp|2,30,0,0,0,most|5,0,59,0,0,East|False~-1',
    'tcmp|8,30,0,0,0,minus|1,30,0,0,0,plus|!offset must be a timedelta ' +
    'strictly between -timedelta(hours=24) and timedelta(hours=24).~!of' +
    'fset must be a timedelta strictly between -timedelta(hours=24) and' +
    ' timedelta(hours=24).',
    'tcmp|11,30,59,0,0,Lord|11,30,59,0,0,utc|False~!can''t compare offs' +
    'et-naive and offset-aware times',
    'tcmp|7,0,59,0,1,flip|1,0,59,0,0,-|False~!can''t compare offset-nai' +
    've and offset-aware times',
    'tcmp|11,0,59,0,0,tz:0:Z|11,0,59,0,0,other|False~-1',
    'tcmp|22,30,0,5000,0,Rule|22,30,0,5000,0,tz:0|False~1',
    'tcmp|11,0,0,0,0,tz:0|11,0,0,0,0,-|False~!can''t compare offset-nai' +
    've and offset-aware times',
    'tcmp|20,30,0,0,1,tz:3600000000:CET|20,30,0,0,1,Pacific|False~-1',
    'tcmp|11,30,0,0,0,day|11,30,0,0,0,other|!offset must be a timedelta' +
    ' strictly between -timedelta(hours=24) and timedelta(hours=24).~!o' +
    'ffset must be a timedelta strictly between -timedelta(hours=24) an' +
    'd timedelta(hours=24).',
    'tcmp|19,30,0,5000,0,tz:3600000000|19,30,0,5000,0,Rule|False~-1',
    'tcmp|14,0,0,5000,0,plus|5,30,59,0,0,London|False~!can''t compare o' +
    'ffset-naive and offset-aware times',
    'tcmp|14,0,59,5000,0,NewYork|8,0,59,0,1,tz:-86399999999|False~!can''' +
    't compare offset-naive and offset-aware times',
    'tcmp|2,0,0,5000,1,London|23,0,0,5000,0,other|False~!can''t compare' +
    ' offset-naive and offset-aware times',
    'tcmp|6,0,59,0,1,badst|6,0,59,0,1,Rule|False~-1',
    'tcmp|11,30,0,5000,1,Lord|11,30,0,5000,1,tz:0:Z|False~!can''t compa' +
    're offset-naive and offset-aware times',
    'tcmp|5,30,0,0,1,Pacific|5,30,0,0,1,tz:-12345000006:it''s|False~1',
    'tcmp|22,30,0,0,0,-|18,30,59,0,1,flip|False~!can''t compare offset-' +
    'naive and offset-aware times',
    'tcmp|7,0,59,0,1,Same|11,30,59,0,1,tz:20700000000|False~-1',
    'tcmp|4,30,0,0,0,badst|21,0,59,0,1,none|False~!can''t compare offse' +
    't-naive and offset-aware times',
    'tcmp|1,30,0,0,0,plus|5,30,0,0,0,NewYork|False~!can''t compare offs' +
    'et-naive and offset-aware times',
    'tcmp|16,30,0,5000,0,Lord|16,30,0,5000,0,Lord|True~0',
    'tcmp|2,30,59,5000,0,dstnone|15,30,59,0,1,later|False~-1',
    'tcmp|2,30,0,0,1,utc|2,30,0,0,1,tz:0:Z|True~0',
    'tcmp|18,0,59,0,1,tz:-86399999999|7,0,59,5000,0,later|False~1',
    'tcmp|0,0,59,5000,1,Pacific|12,0,59,5000,1,London|False~!can''t com' +
    'pare offset-naive and offset-aware times',
    'tcmp|6,30,59,5000,1,bare|6,30,59,5000,1,NewYork|!a tzinfo subclass' +
    ' must implement utcoffset()~!a tzinfo subclass must implement utco' +
    'ffset()',
    'tcmp|15,0,0,0,0,none|15,30,0,5000,1,none|False~-1',
    'tcmp|1,0,0,0,0,tz:20700000000|1,0,0,0,0,London|False~!can''t compa' +
    're offset-naive and offset-aware times',
    'tcmp|12,30,0,0,1,Same|22,30,0,0,0,other|False~-1',
    'tcmp|13,30,0,0,1,bare|13,30,0,0,1,dstnone|!a tzinfo subclass must ' +
    'implement utcoffset()~!a tzinfo subclass must implement utcoffset(' +
    ')',
    'tcmp|10,30,0,0,1,most|2,0,59,5000,1,London|False~!can''t compare o' +
    'ffset-naive and offset-aware times',
    'tcmp|1,0,0,0,0,Pacific|16,0,59,0,1,most|False~1',
    'tcmp|15,30,59,0,0,plus|15,30,59,0,0,utc|False~-1',
    'tcmp|11,30,0,5000,0,Pacific|14,0,59,0,0,most|False~1',
    'tcmp|7,0,0,5000,1,dstnone|7,0,0,5000,1,London|False~!can''t compar' +
    'e offset-naive and offset-aware times',
    'tcmp|7,0,59,0,1,NewYork|8,0,0,0,1,London|False~-1',
    'tcmp|8,30,0,5000,1,NewYork|12,0,59,5000,0,tz:-86399999999|False~!c' +
    'an''t compare offset-naive and offset-aware times',
    'tcmp|16,0,0,0,0,tz:3600000000|16,0,0,0,0,summer|False~1',
    'tcmp|13,0,0,0,1,Rule|10,0,59,0,0,day|!offset must be a timedelta s' +
    'trictly between -timedelta(hours=24) and timedelta(hours=24).~!off' +
    'set must be a timedelta strictly between -timedelta(hours=24) and ' +
    'timedelta(hours=24).',
    'tcmp|2,0,0,0,0,summer|2,0,0,0,0,minus|!offset must be a timedelta ' +
    'strictly between -timedelta(hours=24) and timedelta(hours=24).~!of' +
    'fset must be a timedelta strictly between -timedelta(hours=24) and' +
    ' timedelta(hours=24).',
    'tcmp|13,0,0,0,1,tz:-12345000006:it''s|6,0,0,0,0,summer|False~1',
    'tcmp|4,30,59,0,1,Lord|21,0,59,0,1,Same|False~!can''t compare offse' +
    't-naive and offset-aware times',
    'tcmp|2,0,59,5000,0,East|2,0,59,5000,0,tz:-86399999999|False~-1',
    'tcmp|23,0,59,0,0,tz:-86399999999|13,30,0,5000,0,tz:20700000000|Fal' +
    'se~1',
    'tcmp|10,30,0,5000,0,bare|10,30,0,5000,0,tz:-86399999999|!a tzinfo ' +
    'subclass must implement utcoffset()~!a tzinfo subclass must implem' +
    'ent utcoffset()',
    'tcmp|11,30,59,0,1,minus|11,30,59,0,1,tz:0|!offset must be a timede' +
    'lta strictly between -timedelta(hours=24) and timedelta(hours=24).' +
    '~!offset must be a timedelta strictly between -timedelta(hours=24)' +
    ' and timedelta(hours=24).',
    'tcmp|14,0,0,0,1,day|14,0,0,0,1,badst|!offset must be a timedelta s' +
    'trictly between -timedelta(hours=24) and timedelta(hours=24).~!off' +
    'set must be a timedelta strictly between -timedelta(hours=24) and ' +
    'timedelta(hours=24).',
    'tcmp|4,0,0,0,1,summer|22,30,59,5000,0,tz:86399999999|False~1',
    'tcmp|5,30,0,5000,0,tz:20700000000|5,30,0,0,1,tz:3600000000:CET|Fal' +
    'se~-1',
    'tcmp|1,0,0,0,1,Same|6,0,59,5000,1,London|False~!can''t compare off' +
    'set-naive and offset-aware times',
    'tcmp|14,30,59,0,1,badst|14,0,0,5000,0,plus|False~1',
    'tcmp|3,0,0,0,0,summer|3,0,0,0,0,NewYork|False~!can''t compare offs' +
    'et-naive and offset-aware times',
    'tcmp|13,30,59,0,1,tz:20700000000|23,0,0,5000,1,tz:-12345000006:it''' +
    's|False~-1',
    'tcmp|8,30,59,0,0,-|8,30,59,0,0,London|True~0',
    'tcmp|3,30,0,5000,1,Same|3,30,0,5000,1,London|False~!can''t compare' +
    ' offset-naive and offset-aware times',
    'tcmp|1,30,0,5000,1,day|22,0,0,5000,1,flip|!offset must be a timede' +
    'lta strictly between -timedelta(hours=24) and timedelta(hours=24).' +
    '~!offset must be a timedelta strictly between -timedelta(hours=24)' +
    ' and timedelta(hours=24).',
    'tcmp|5,30,0,0,0,tz:20700000000|5,30,0,0,0,plus|False~-1',
    'tcmp|19,0,59,5000,0,later|18,30,0,0,1,tz:20700000000|False~1',
    'tcmp|7,0,59,0,0,East|7,0,59,0,0,tz:0:|False~1',
    'tcmp|23,30,0,5000,1,badst|15,30,59,5000,1,utc|False~1',
    'tcmp|6,30,0,5000,1,London|11,30,0,0,0,flip|False~!can''t compare o' +
    'ffset-naive and offset-aware times',
    'tcmp|6,0,0,5000,0,London|6,0,0,5000,0,plus|False~!can''t compare o' +
    'ffset-naive and offset-aware times',
    'tcmp|12,0,0,0,1,summer|11,30,0,0,0,plus|True~0',
    'tcmp|12,30,59,5000,0,tz:-86399999999|18,30,59,0,1,utc|False~1',
    'tcmp|12,30,59,0,0,tz:3600000000|16,30,0,0,1,tz:-12345000006:it''s|' +
    'False~-1',
    'tcmp|22,0,59,5000,1,tz:0:Z|15,30,59,0,1,tz:0:Z|False~1',
    'tcmp|11,0,0,5000,0,tz:0|11,0,0,5000,0,-|False~!can''t compare offs' +
    'et-naive and offset-aware times',
    'tcmp|23,0,59,5000,0,-|9,0,0,5000,0,tz:3600000000|False~!can''t com' +
    'pare offset-naive and offset-aware times',
    'tcmp|22,30,59,0,1,tz:20700000000|8,30,0,5000,1,badst|False~1',
    'tcmp|4,0,59,5000,0,Same|2,30,0,5000,0,day|!offset must be a timede' +
    'lta strictly between -timedelta(hours=24) and timedelta(hours=24).' +
    '~!offset must be a timedelta strictly between -timedelta(hours=24)' +
    ' and timedelta(hours=24).',
    'info|2024,2,30,0,0,0,0,0,utc|!day is out of range for month',
    'as|2024,2,30,0,0,0,0,0,utc|utc|!day is out of range for month',
    'ts|2024,2,30,0,0,0,0,0,utc|!day is out of range for month',
    'utctuple|2024,2,30,0,0,0,0,0,utc|!day is out of range for month',
    'info|2024,1,1,24,0,0,0,0,-|!hour must be in 0..23',
    'as|2024,1,1,24,0,0,0,0,-|utc|!hour must be in 0..23',
    'ts|2024,1,1,24,0,0,0,0,utc|!hour must be in 0..23',
    'utctuple|2024,1,1,24,0,0,0,0,-|!hour must be in 0..23',
    'info|2024,1,1,0,0,0,0,2,utc|!fold must be either 0 or 1',
    'as|2024,1,1,0,0,0,0,2,utc|utc|!fold must be either 0 or 1',
    'ts|2024,1,1,0,0,0,0,2,utc|!fold must be either 0 or 1',
    'utctuple|2024,1,1,0,0,0,0,2,utc|!fold must be either 0 or 1',
    'info|1,1,1,0,0,0,0,0,plus|0001-01-01T00:00:00+01:30~datetime.datet' +
    'ime(1, 1, 1, 0, 0, tzinfo=<plus>)~0,5400,0~0,0,0~plus~00 +0130 +01' +
    ':30 plus %Z 000000',
    'as|1,1,1,0,0,0,0,0,plus|utc|!date value out of range',
    'ts|1,1,1,0,0,0,0,0,plus|-62135602200.0',
    'utctuple|1,1,1,0,0,0,0,0,plus|!date value out of range',
    'info|9999,12,31,23,59,59,999999,0,East|9999-12-31T23:59:59.999999-' +
    '05:00~datetime.datetime(9999, 12, 31, 23, 59, 59, 999999, tzinfo=<' +
    'E>)~-1,68400,0~0,0,0~ES~23 -0500 -05:00 ES %Z 999999',
    'as|9999,12,31,23,59,59,999999,0,East|utc|!date value out of range',
    'ts|9999,12,31,23,59,59,999999,0,East|253402318800.0',
    'utctuple|9999,12,31,23,59,59,999999,0,East|!date value out of rang' +
    'e',
    'dmake|-2.5|0.1|inf|inf|nan|0|1e10|!cannot convert float infinity t' +
    'o integer',
    'dmake|0|2.5|-0.3|1|0|0|0|0,2,501000',
    'dmake|1e10|0|0.1|-1|0|1.5|1e-7|!Python int too large to convert to' +
    ' C int',
    'dmake|0|nan|0|0|0|0|0|!cannot convert float NaN to integer',
    'dmake|0|0|1e10|1e3|1e3|0.1|0|0,70361,0',
    'dmake|0|0|0|1e3|0|1|-2.5|-18,46801,0',
    'dmake|0|0|0|1|-2.5|0|0|-1,86250,1000',
    'dmake|0|0|1e3|0|nan|inf|1e-7|!cannot convert float NaN to integer',
    'dmake|0|0|1e3|0|0|nan|0|!cannot convert float NaN to integer',
    'dmake|-0.3|0|0|0|0|inf|0.5|!cannot convert float infinity to integ' +
    'er',
    'dmake|0|inf|0|nan|0|0|0|!cannot convert float NaN to integer',
    'dmake|123456.789|inf|1.5|0|0|0.5|-2.5|!cannot convert float infini' +
    'ty to integer',
    'dmake|0|0.1|2.5|0|0|0|-2.5|-18,43200,100002',
    'dmake|0|0|0|0|0|0|inf|!cannot convert float infinity to integer',
    'dmake|0.5|-2.5|0|0|0|0|1e3|7000,43197,500000',
    'dmake|0|0|0|0|1e3|1e-7|0|0,60000,360',
    'dmake|-1|1|inf|0|0|0|0|!cannot convert float infinity to integer',
    'dmake|2.5|0|0|0|-2.5|0|123456.789|864200,1837,200003',
    'dmake|0|0|0.1|1e3|0|0|-1|-7,1,0',
    'dmake|0.1|0|0.5|123456.789|0|0|0|0,8763,456790',
    'dmake|0|0.5|0|0|0|1|0|0,3600,500000',
    'dmake|0|1e10|0.5|1|nan|0|0|!cannot convert float NaN to integer',
    'dmake|-1|0|0|1e-7|inf|2.5|0|!cannot convert float infinity to inte' +
    'ger',
    'dmake|0.1|1e-7|1|0|0|0.1|0|0,9000,1',
    'dmake|inf|0|-2.5|2.5|0|0|0|!cannot convert float infinity to integ' +
    'er',
    'dmake|0|123456.789|1|0|1e-7|-2.5|0|1,28056,789007',
    'dmake|0|0|0|0|0|0|1|7,0,0',
    'dmake|0|inf|0|0|0|0|0|!cannot convert float infinity to integer',
    'dmake|1|0|0|0|0|inf|1e-7|!cannot convert float infinity to integer',
    'dmake|0|0|0|-1|0|1e-7|0|-1,86399,999360',
    'dmake|0|inf|0|0|0|-1|0|!cannot convert float infinity to integer',
    'dmake|0|0.5|0|nan|0|0|1e3|!cannot convert float NaN to integer',
    'dmake|0|0|0|0|-1|0|inf|!cannot convert float infinity to integer',
    'dmake|0|1e10|0|0|1e-7|0|0|115740,64000,6',
    'dmake|0|-2.5|123456.789|0|1e3|-2.5|0|0,50997,623457',
    'dmake|0.1|0|0|0|0|0|inf|!cannot convert float infinity to integer',
    'dmake|0|nan|-1|0|1.5|-1|0.1|!cannot convert float NaN to integer',
    'dmake|0|-1|0|0|1e10|-0.3|0|6944444,37319,0',
    'dmake|1e-7|0|-2.5|0|0|0|0|0,0,8638',
    'dmake|123456.789|0|0|-1|0|0|1e10|!Python int too large to convert ' +
    'to C int',
    'dmake|0|-2.5|0|-1|0|inf|-0.3|!cannot convert float infinity to int' +
    'eger',
    'dmake|nan|0|1e3|0|-1|0|1e10|!cannot convert float NaN to integer',
    'dmake|inf|1e-7|-2.5|0|0|1e3|0|!cannot convert float infinity to in' +
    'teger',
    'dmake|1|123456.789|0|0|0|0.5|-1|-5,38856,789000',
    'dmake|0|0|0|123456.789|0|1e10|0|416666666,57723,456789',
    'dmake|0|0|nan|1|0|0.5|1|!cannot convert float NaN to integer',
    'dmake|0|0|0|1e10|0|0|0|115,64000,0',
    'dmake|0|0|123456.789|0|123456.789|0|1|92,63407,463457',
    'dmake|123456.789|0|inf|0|2.5|0|0|!cannot convert float infinity to' +
    ' integer',
    'dmake|1e10|0|0|0.1|0|0|1e-7|!Python int too large to convert to C ' +
    'int',
    'dmake|0.1|0|0|-1|0|0|0|0,8639,999000',
    'dmake|nan|0|2.5|0|0|0.1|0|!cannot convert float NaN to integer',
    'dmake|0|0|0|0|1e10|0|0|6944444,38400,0',
    'dmake|0|0|nan|0|nan|-1|123456.789|!cannot convert float NaN to int' +
    'eger',
    'dmake|0|0|0.5|0|123456.789|-0.3|0|85,62327,340001',
    'dmake|0|0|0|0|0|0|2.5|17,43200,0',
    'dmake|123456.789|0|0|0|0|123456.789|0|128600,71010,0',
    'dmake|0|0|0|0|0|0|0|0,0,0',
    'dmake|0|1e3|0|1.5|1e10|123456.789|0|6949588,42240,401500',
    'dmake|0|0|0|1.5|0|inf|0|!cannot convert float infinity to integer',
    'dmake|123456.789|nan|0|2.5|0|0|0|!cannot convert float NaN to inte' +
    'ger',
    'dmake|1e3|-2.5|0|123456.789|1.5|0|-0.3|997,77970,956789',
    'dmake|0.1|0|0|0|0|0|0|0,8640,0',
    'dmake|0|0|0|0|0.5|0|1e10|!Python int too large to convert to C int',
    'dmake|0.5|-2.5|0|0|-0.3|-1|0|0,39579,500000',
    'dmake|0|2.5|0|0|0|1|0|0,3602,500000',
    'dmake|0|0|0|0|inf|0|0|!cannot convert float infinity to integer',
    'dmake|1e10|0|1e-7|0|0|1e3|1e10|!Python int too large to convert to' +
    ' C int',
    'dmake|0|0|0|2.5|nan|0|0|!cannot convert float NaN to integer',
    'dmake|1.5|1e10|0|0|-2.5|0|0|115742,20650,0',
    'dmake|1.5|1e10|123456.789|0|0|1e10|0|416782408,78400,123457',
    'dmake|0|1|0|inf|0|0|0.5|!cannot convert float infinity to integer',
    'dmake|0|0|0|0|1|0|1e3|7000,60,0',
    'dmake|-1|0|0.1|-1|nan|0|0|!cannot convert float NaN to integer',
    'dmake|1e10|0|0|0|0|0|1e10|!Python int too large to convert to C in' +
    't',
    'dmake|0|1e3|0|0|0|0|1|7,1000,0',
    'dmake|0|0|0|0|0|123456.789|-2.5|5126,46040,400000',
    'dmake|nan|0.5|1.5|2.5|0|0|0|!cannot convert float NaN to integer',
    'dmake|0|0|nan|0|0|0|0|!cannot convert float NaN to integer',
    'dmake|-1|0|0|0|0|0|0|-1,0,0',
    'dmake|0|0|1|0|0|0|0|0,0,1',
    'dmake|inf|0|0|1.5|1e10|0|0|!cannot convert float infinity to integ' +
    'er',
    'dmake|0|-0.3|0|-0.3|0|0|1|6,86399,699700',
    'dmake|0|0|0.5|0|0|0|0|0,0,0',
    'dmake|-0.3|0|0|2.5|1.5|1e-7|0|-1,60570,2860',
    'dmake|0|0|1|0|-0.3|0|1e10|!Python int too large to convert to C in' +
    't',
    'dmake|-1|0|1.5|0|1e10|0|0|6944443,38400,2',
    'dmake|0|0|-1|1e-7|0|inf|0|!cannot convert float infinity to intege' +
    'r',
    'dmake|0|0|0|0|0|-0.3|0|-1,85320,0',
    'dmake|0|0|0|0|0|0|nan|!cannot convert float NaN to integer',
    'dmake|-2.5|0.5|1|0|1e10|0|0|6944441,81600,500001',
    'dmake|0.5|-2.5|0|-1|1|0|inf|!cannot convert float infinity to inte' +
    'ger',
    'dmake|0|0|2.5|1e10|0|-0.3|0|115,62920,2',
    'dmake|0|0|-0.3|1e-7|0|2.5|0|0,9000,0',
    'dmake|0|1e10|0.5|0.1|0|0|0|115740,64000,100',
    'dmake|-1|1e-7|0|123456.789|0|nan|inf|!cannot convert float NaN to ' +
    'integer',
    'dmake|1e-7|0|0|0|0|0|0|0,0,8640',
    'dmake|1e-7|0|1.5|0|0|-2.5|0|-1,77400,8642',
    'dmake|0|0.1|1.5|0|-2.5|0|0|-1,86250,100002',
    'dmake|0|1.5|1e10|0|0|0|-0.3|-2,1361,500000',
    'dmake|nan|0|0|0|-1|nan|0|!cannot convert float NaN to integer',
    'dmake|0|0|0|0|0|0|1e3|7000,0,0',
    'dmake|1e10|0|0.5|0|0|0|1|!Python int too large to convert to C int',
    'dmake|-1|-1|0|0|0|0|0|-2,86399,0',
    'dmake|1e3|0|0|0|nan|0|0|!cannot convert float NaN to integer',
    'dmake|0|0|0|123456.789|0|0|0|0,123,456789',
    'dmake|0|1e3|0.1|0|2.5|0|1.5|10,44350,0',
    'dmake|nan|-1|0|0|-2.5|1e3|-0.3|!cannot convert float NaN to intege' +
    'r',
    'dmake|0|0|1e10|2.5|-1|0|nan|!cannot convert float NaN to integer',
    'dmake|-1|inf|0|-1|inf|0|nan|!cannot convert float infinity to inte' +
    'ger',
    'dmake|1.5|0|-1|inf|inf|-1|1|!cannot convert float infinity to inte' +
    'ger',
    'dmake|0|0|1|0|1|0|0|0,60,1',
    'dmake|0|inf|0|0|0.1|0|1.5|!cannot convert float infinity to intege' +
    'r',
    'dmake|0|0|0|1e10|0|1e10|0|416666782,35200,0',
    'dmake|0|0|0|2.5|0|0|0|0,0,2500',
    'dmake|inf|-2.5|0|0|0|0|0|!cannot convert float infinity to integer',
    'dmake|0|123456.789|0|0|123456.789|0|0|87,14064,129000',
    'dmake|0|0|1e3|0|0.1|0|-0.3|-3,77766,1000',
    'dmake|0|0|0|-2.5|0|0|0|-1,86399,997500',
    'dmake|0|1e-7|0|1e10|nan|0|0|!cannot convert float NaN to integer',
    'dmake|0|0.5|0.5|0|0|1e-7|0|0,0,500360',
    'dmake|0|inf|0|0|1.5|0|0|!cannot convert float infinity to integer',
    'dmake|0|-0.3|0|1|1|0|123456.789|864197,45246,901003',
    'dmake|-0.3|1.5|0|0|-2.5|0|0|-1,60331,500000',
    'dmake|0|-2.5|0|1|0.5|0|0|0,27,501000',
    'dmake|0|0|inf|0|0.5|0|0|!cannot convert float infinity to integer',
    'dmake|-2.5|0|0|inf|123456.789|-2.5|0|!cannot convert float infinit' +
    'y to integer',
    'dmake|0|0|0|0|0|0.5|123456.789|864197,46987,200003',
    'dmake|123456.789|-1|2.5|0|inf|1.5|0|!cannot convert float infinity' +
    ' to integer',
    'dmake|2.5|-1|-2.5|0|0.1|0|0|2,43204,999998',
    'dmake|-2.5|0|0|0.1|1.5|0|0|-3,43290,100',
    'dmake|0|0|1|0|0|0.5|0|0,1800,1',
    'dmake|0|123456.789|-0.3|1e-7|1e-7|-1|0|1,33456,789006',
    'dmake|-1|1e10|0|0|1e10|0|0|7060184,16000,0',
    'dmake|-2.5|0|-2.5|-1|0|0|0|-3,43199,998998',
    'dmake|inf|2.5|0|0|0|2.5|1e3|!cannot convert float infinity to inte' +
    'ger',
    'dmake|0|0|1e10|0|0|nan|0|!cannot convert float NaN to integer',
    'dmake|0|nan|0|0|0|0|inf|!cannot convert float NaN to integer',
    'dmake|-1|0.5|0|nan|-1|0|2.5|!cannot convert float NaN to integer',
    'dmake|0|0|0|0|1e10|1e-7|0|6944444,38400,360',
    'dmake|0|0.1|0.5|inf|0|0|nan|!cannot convert float infinity to inte' +
    'ger',
    'dmake|1|0|0|0|0|0|0|1,0,0',
    'dmake|0|0|1e-7|1e3|0|0|1e10|!Python int too large to convert to C ' +
    'int',
    'dmake|123456.789|0|1.5|-0.3|2.5|-1|0|123456,64719,599702',
    'dmake|inf|0|0|0|1e-7|-2.5|0|!cannot convert float infinity to inte' +
    'ger',
    'dmake|-2.5|0|0|-2.5|0|nan|0|!cannot convert float NaN to integer',
    'dmake|0.1|0.5|0|0|0.5|0|0|0,8670,500000',
    'dmake|0|2.5|123456.789|0|0|nan|0|!cannot convert float NaN to inte' +
    'ger',
    'dmake|0.1|0|0|0|0|0|0.5|3,51840,0',
    'dmake|2.5|0|1.5|0|0|-1|1e-7|2,39600,60482',
    'dmake|0|0|-0.3|0|0.1|0|0|0,6,0',
    'dmake|0.5|0|0|0|0|0|0|0,43200,0',
    'dmake|0|0|0|0|1e-7|0|0|0,0,6',
    'dmake|1e10|-0.3|0|2.5|2.5|0|0|!Python int too large to convert to ' +
    'C int',
    'dmake|0|0|0|0|-1|-2.5|0|-1,77340,0',
    'dmake|0|0|1e-7|0|0|0|2.5|17,43200,0',
    'dmake|0|0|0|-0.3|-0.3|0|1|6,86381,999700',
    'dmake|-2.5|0.1|0|0|123456.789|nan|0|!cannot convert float NaN to i' +
    'nteger',
    'dmake|0|0|0|0.1|0|nan|0|!cannot convert float NaN to integer',
    'dmake|nan|1e10|0|0|0|0|0|!cannot convert float NaN to integer',
    'dmake|0|1|0|nan|0|0|0|!cannot convert float NaN to integer',
    'dmake|0|-1|0|-0.3|0.5|0|0|0,28,999700',
    'dmake|0|0|0|2.5|0|0.5|0|0,1800,2500',
    'dmake|0|0|0|0|1.5|0|1e-7|0,90,60480',
    'dmake|0|123456.789|0|0|0|2.5|1.5|12,2856,789000',
    'dmake|0|0|2.5|-0.3|0|0|0|-1,86399,999702',
    'dmake|0|0|0|123456.789|0|0|1|7,123,456789',
    'dmake|1.5|0|1e10|0|0|0|inf|!cannot convert float infinity to integ' +
    'er',
    'dmake|0|-1|0|0.1|0|0|1e10|!Python int too large to convert to C in' +
    't',
    'dmake|1e-7|0|0|0|1e-7|0|123456.789|864197,45187,208649',
    'dmake|1e-7|0|0|0.1|123456.789|0|0|85,63407,348740',
    'dmake|0|0.5|0|-0.3|1.5|2.5|0|0,9090,499700',
    'dmake|0|0|1|nan|0|1|0|!cannot convert float NaN to integer',
    'dmake|0.1|0|0|1e10|0|0|1e10|!Python int too large to convert to C ' +
    'int',
    'dmake|123456.789|0|nan|0|0|0|0|!cannot convert float NaN to intege' +
    'r',
    'dmake|1e3|0|0|0|0|0.1|0|1000,360,0',
    'dmake|0.5|inf|0|-0.3|0|0|0|!cannot convert float infinity to integ' +
    'er',
    'dmake|0|0|0|1.5|0|0.5|0|0,1800,1500',
    'dmake|0|0|-0.3|0|0|1e-7|0|0,0,360',
    'dmake|0|0|0|0.5|2.5|0|0|0,150,500',
    'dmake|0|1.5|0|0|0|0.5|0|0,1801,500000',
    'dmake|0|0|0|inf|0|0|-1|!cannot convert float infinity to integer',
    'dmake|0|1e10|1e-7|0|0|0|0|115740,64000,0',
    'dmake|0|0|0|0|0|nan|0|!cannot convert float NaN to integer',
    'dmake|1.5|0|0|0.5|1e3|nan|0|!cannot convert float NaN to integer',
    'dmake|-2.5|0|0|0.1|2.5|-0.3|1e-7|-3,42270,60580',
    'dmake|0|0|1e-7|0|-2.5|1e10|0|416666666,57450,0',
    'dmake|1e-7|1e-7|1|0|1e10|-2.5|0|6944444,29400,8641',
    'dmake|1e10|nan|0|0|0|0|0|!cannot convert float NaN to integer',
    'ddiv|999999999,-40936,-5|0|!integer division or modulo by zero',
    'dfloor|999999999,-40936,-5|1|999999998,45463,999995',
    'dmod|999999999,-40936,-5|1,14629,999999|0,1739,191521',
    'dtrue|999999999,-40936,-5|1,14629,999999|855191526.0172147',
    'dquot|999999999,-40936,-5|1,14629,999999|855191526',
    'ddiv|1,-51362,1|2|0,17519,0',
    'dfloor|1,-51362,1|3|0,11679,333333',
    'dmod|1,-51362,1|0,20020,1|0,15018,0',
    'dtrue|1,-51362,1|0,20020,1|1.7501498501123802',
    'dquot|1,-51362,1|0,20020,1|1',
    'ddiv|400,44488,999999|1000000000000|0,0,35',
    'dfloor|400,44488,999999|3|133,43629,666666',
    'dmod|400,44488,999999|400,21043,999999|0,23445,0',
    'dtrue|400,44488,999999|400,21043,999999|1.0006779725909953',
    'dquot|400,44488,999999|400,21043,999999|1',
    'ddiv|0,3463,999999|-7|-1,85905,142857',
    'dfloor|0,3463,999999|0|!integer division or modulo by zero',
    'dmod|0,3463,999999|0,30176,-5|0,3463,999999',
    'dtrue|0,3463,999999|0,30176,-5|0.1147932131354045',
    'dquot|0,3463,999999|0,30176,-5|0',
    'ddiv|-1,-80300,1|-7|0,23814,285714',
    'dfloor|-1,-80300,1|1000|-1,86233,300000',
    'dmod|-1,-80300,1|12345,-62799,1|12342,29701,2',
    'dtrue|-1,-80300,1|12345,-62799,1|-0.00015629904840666931',
    'dquot|-1,-80300,1|12345,-62799,1|-1',
    'ddiv|-999999999,-16650,-5|3|!days=-1000000000; must have magnitude' +
    ' <= 999999999',
    'dfloor|-999999999,-16650,-5|3|!days=-1000000000; must have magnitu' +
    'de <= 999999999',
    'dmod|-999999999,-16650,-5|-999999999,89492,999999|!days=-100000000' +
    '0; must have magnitude <= 999999999',
    'dtrue|-999999999,-16650,-5|-999999999,89492,999999|!days=-10000000' +
    '00; must have magnitude <= 999999999',
    'dquot|-999999999,-16650,-5|-999999999,89492,999999|!days=-10000000' +
    '00; must have magnitude <= 999999999',
    'ddiv|1,-39801,0|1000000000000|0,0,0',
    'dfloor|1,-39801,0|3|0,15533,0',
    'dmod|1,-39801,0|0,-51818,0|-1,81181,0',
    'dtrue|1,-39801,0|0,-51818,0|-0.8992821027442202',
    'dquot|1,-39801,0|0,-51818,0|-1',
    'ddiv|-999999999,-16188,0|-7|!days=-1000000000; must have magnitude' +
    ' <= 999999999',
    'dfloor|-999999999,-16188,0|0|!days=-1000000000; must have magnitud' +
    'e <= 999999999',
    'dmod|-999999999,-16188,0|-1,1759,999999|!days=-1000000000; must ha' +
    've magnitude <= 999999999',
    'dtrue|-999999999,-16188,0|-1,1759,999999|!days=-1000000000; must h' +
    'ave magnitude <= 999999999',
    'dquot|-999999999,-16188,0|-1,1759,999999|!days=-1000000000; must h' +
    'ave magnitude <= 999999999',
    'ddiv|1,2784,-5|1000|0,89,184000',
    'dfloor|1,2784,-5|-7|-1,73659,428572',
    'dmod|1,2784,-5|-999999999,-19024,999999|!days=-1000000000; must ha' +
    've magnitude <= 999999999',
    'dtrue|1,2784,-5|-999999999,-19024,999999|!days=-1000000000; must h' +
    'ave magnitude <= 999999999',
    'dquot|1,2784,-5|-999999999,-19024,999999|!days=-1000000000; must h' +
    'ave magnitude <= 999999999',
    'ddiv|0,-53135,-5|3|-1,68688,333332',
    'dfloor|0,-53135,-5|2|-1,59832,499997',
    'dmod|0,-53135,-5|1,-64892,1|0,11388,999998',
    'dtrue|0,-53135,-5|1,-64892,1|-2.470476102033175',
    'dquot|0,-53135,-5|1,-64892,1|-3',
    'ddiv|999999999,-32024,999999|0|!integer division or modulo by zero',
    'dfloor|999999999,-32024,999999|1|999999998,54376,999999',
    'dmod|999999999,-32024,999999|-1,-53722,0|-1,33438,999999',
    'dtrue|999999999,-32024,999999|-1,-53722,0|-616605528.6220365',
    'dquot|999999999,-32024,999999|-1,-53722,0|-616605529',
    'ddiv|12345,30678,999999|1000000000000|0,0,1067',
    'dfloor|12345,30678,999999|3|4115,10226,333333',
    'dmod|12345,30678,999999|999999999,-7524,1|12345,30678,999999',
    'dtrue|12345,30678,999999|999999999,-7524,1|1.2345355094438936e-05',
    'dquot|12345,30678,999999|999999999,-7524,1|0',
    'ddiv|0,6198,1|1000|0,6,198000',
    'dfloor|0,6198,1|3|0,2066,0',
    'dmod|0,6198,1|-999999999,88648,-5|-999999998,8445,999996',
    'dtrue|0,6198,1|-999999999,88648,-5|-7.173611126802388e-11',
    'dquot|0,6198,1|-999999999,88648,-5|-1',
    'ddiv|0,-54125,0|3|-1,68358,333333',
    'dfloor|0,-54125,0|1000|-1,86345,875000',
    'dmod|0,-54125,0|-1,-53476,999999|-1,32275,0',
    'dtrue|0,-54125,0|-1,-53476,999999|0.38695263627962856',
    'dquot|0,-54125,0|-1,-53476,999999|0',
    'ddiv|999999999,-68379,0|2|499999999,9010,500000',
    'dfloor|999999999,-68379,0|2|499999999,9010,500000',
    'dmod|999999999,-68379,0|999999999,-87389,999999|0,19009,1',
    'dtrue|999999999,-68379,0|999999999,-87389,999999|1.000000000220011' +
    '6',
    'dquot|999999999,-68379,0|999999999,-87389,999999|1',
    'ddiv|-999999999,-39446,-5|1|!days=-1000000000; must have magnitude' +
    ' <= 999999999',
    'dfloor|-999999999,-39446,-5|1000|!days=-1000000000; must have magn' +
    'itude <= 999999999',
    'dmod|-999999999,-39446,-5|-999999999,23521,0|!days=-1000000000; mu' +
    'st have magnitude <= 999999999',
    'dtrue|-999999999,-39446,-5|-999999999,23521,0|!days=-1000000000; m' +
    'ust have magnitude <= 999999999',
    'dquot|-999999999,-39446,-5|-999999999,23521,0|!days=-1000000000; m' +
    'ust have magnitude <= 999999999',
    'ddiv|-999999999,70628,-5|3|-333333333,23542,666665',
    'dfloor|-999999999,70628,-5|0|!integer division or modulo by zero',
    'dmod|-999999999,70628,-5|0,-10118,1|-1,79472,763007',
    'dtrue|-999999999,70628,-5|0,-10118,1|8539236988.684645',
    'dquot|-999999999,70628,-5|0,-10118,1|8539236988',
    'ddiv|12345,-22905,999999|3|4114,78765,333333',
    'dfloor|12345,-22905,999999|3|4114,78765,333333',
    'dmod|12345,-22905,999999|400,64969,0|322,15225,999999',
    'dtrue|12345,-22905,999999|400,64969,0|30.80392926849982',
    'dquot|12345,-22905,999999|400,64969,0|30',
    'ddiv|400,-15906,999999|0|!integer division or modulo by zero',
    'dfloor|400,-15906,999999|1|399,70494,999999',
    'dmod|400,-15906,999999|0,29512,-5|0,15055,5849',
    'dtrue|400,-15906,999999|0,29512,-5|1170.5101316702205',
    'dquot|400,-15906,999999|0,29512,-5|1170',
    'ddiv|-1,-42085,999999|2|-1,22158,0',
    'dfloor|-1,-42085,999999|-7|0,18354,857143',
    'dmod|-1,-42085,999999|0,-66588,999999|-1,24503,0',
    'dtrue|-1,-42085,999999|0,-66588,999999|1.9295658311542858',
    'dquot|-1,-42085,999999|0,-66588,999999|1',
    'ddiv|12345,3611,-5|3|4115,1203,666665',
    'dfloor|12345,3611,-5|3|4115,1203,666665',
    'dmod|12345,3611,-5|12345,-46728,1|0,50338,999994',
    'dtrue|12345,3611,-5|12345,-46728,1|1.000047197475959',
    'dquot|12345,3611,-5|12345,-46728,1|1',
    'ddiv|-999999999,76491,0|-7|142857142,50787,0',
    'dfloor|-999999999,76491,0|-7|142857142,50787,0',
    'dmod|-999999999,76491,0|0,-29478,0|-1,61365,0',
    'dtrue|-999999999,76491,0|0,-29478,0|2930999383.8492775',
    'dquot|-999999999,76491,0|0,-29478,0|2930999383',
    'ddiv|1,-71901,999999|0|!integer division or modulo by zero',
    'dfloor|1,-71901,999999|0|!integer division or modulo by zero',
    'dmod|1,-71901,999999|999999999,-27185,999999|0,14499,999999',
    'dtrue|1,-71901,999999|999999999,-27185,999999|1.678240742831265e-1' +
    '0',
    'dquot|1,-71901,999999|999999999,-27185,999999|0',
    'ddiv|0,37860,0|3|0,12620,0',
    'dfloor|0,37860,0|-7|-1,80991,428571',
    'dmod|0,37860,0|12345,-39219,999999|0,37860,0',
    'dtrue|0,37860,0|12345,-39219,999999|3.549700744944552e-05',
    'dquot|0,37860,0|12345,-39219,999999|0',
    'ddiv|1,-51963,-5|1|0,34436,999995',
    'dfloor|1,-51963,-5|-7|-1,81480,428572',
    'dmod|1,-51963,-5|1,-66894,1|0,14930,999994',
    'dtrue|1,-51963,-5|1,-66894,1|1.765456782181613',
    'dquot|1,-51963,-5|1,-66894,1|1',
    'ddiv|1,44576,1|1|1,44576,1',
    'dfloor|1,44576,1|-7|-1,67689,142857',
    'dmod|1,44576,1|999999999,-55151,0|1,44576,1',
    'dtrue|1,44576,1|999999999,-55151,0|1.5159259284210744e-09',
    'dquot|1,44576,1|999999999,-55151,0|0',
    'ddiv|400,-86355,0|1000|0,34473,645000',
    'dfloor|400,-86355,0|3|133,15,0',
    'dmod|400,-86355,0|999999999,54069,999999|399,45,0',
    'dtrue|400,-86355,0|999999999,54069,999999|3.9900052098263524e-07',
    'dquot|400,-86355,0|999999999,54069,999999|0',
    'ddiv|0,14695,999999|3|0,4898,666666',
    'dfloor|0,14695,999999|-7|-1,84300,571428',
    'dmod|0,14695,999999|0,6772,0|0,1151,999999',
    'dtrue|0,14695,999999|0,6772,0|2.1701122266686355',
    'dquot|0,14695,999999|0,6772,0|2',
    'ddiv|999999999,40286,-5|-7|-142857143,18930,571429',
    'dfloor|999999999,40286,-5|1000|999999,86353,885999',
    'dmod|999999999,40286,-5|-999999999,-62457,-5|!days=-1000000000; mu' +
    'st have magnitude <= 999999999',
    'dtrue|999999999,40286,-5|-999999999,-62457,-5|!days=-1000000000; m' +
    'ust have magnitude <= 999999999',
    'dquot|999999999,40286,-5|-999999999,-62457,-5|!days=-1000000000; m' +
    'ust have magnitude <= 999999999',
    'ddiv|999999999,20184,1|-7|-142857143,21802,285714',
    'dfloor|999999999,20184,1|0|!integer division or modulo by zero',
    'dmod|999999999,20184,1|12345,-84700,1|10965,24783,918991',
    'dtrue|999999999,20184,1|12345,-84700,1|81010.88830762902',
    'dquot|999999999,20184,1|12345,-84700,1|81010',
    'ddiv|1,-80607,1|1|0,5793,1',
    'dfloor|1,-80607,1|2|0,2896,500000',
    'dmod|1,-80607,1|999999999,-34667,0|0,5793,1',
    'dtrue|1,-80607,1|999999999,-34667,0|6.704861121663627e-11',
    'dquot|1,-80607,1|999999999,-34667,0|0',
    'ddiv|1,-74060,999999|1|0,12340,999999',
    'dfloor|1,-74060,999999|2|0,6170,499999',
    'dmod|1,-74060,999999|400,-56196,-5|0,12340,999999',
    'dtrue|1,-74060,999999|400,-56196,-5|0.0003576707078153408',
    'dquot|1,-74060,999999|400,-56196,-5|0',
    'ddiv|0,-30043,999999|3|-1,76386,0',
    'dfloor|0,-30043,999999|1|-1,56357,999999',
    'dmod|0,-30043,999999|0,-40173,1|-1,56357,999999',
    'dtrue|0,-30043,999999|0,-40173,1|0.7478156971535065',
    'dquot|0,-30043,999999|0,-40173,1|0',
    'ddiv|999999999,-9239,999999|3|333333332,83320,666666',
    'dfloor|999999999,-9239,999999|2|499999999,38580,999999',
    'dmod|999999999,-9239,999999|-999999999,37912,-5|-999999999,66585,9' +
    '99989',
    'dtrue|999999999,-9239,999999|-999999999,37912,-5|-1.00000000033187' +
    '5',
    'dquot|999999999,-9239,999999|-999999999,37912,-5|-2',
    'ddiv|999999999,30046,999999|0|!integer division or modulo by zero',
    'dfloor|999999999,30046,999999|1|999999999,30046,999999',
    'dmod|999999999,30046,999999|0,-37466,999999|-1,62020,847591',
    'dtrue|999999999,30046,999999|0,-37466,999999|-2306152407.349282',
    'dquot|999999999,30046,999999|0,-37466,999999|-2306152408',
    'ddiv|0,-12933,-5|1000|-1,86387,67000',
    'dfloor|0,-12933,-5|0|!integer division or modulo by zero',
    'dmod|0,-12933,-5|0,-65593,0|-1,73466,999995',
    'dtrue|0,-12933,-5|0,-65593,0|0.19717042984769717',
    'dquot|0,-12933,-5|0,-65593,0|0',
    'ddiv|0,-9881,0|3|-1,83106,333333',
    'dfloor|0,-9881,0|0|!integer division or modulo by zero',
    'dmod|0,-9881,0|12345,69916,0|12345,60035,0',
    'dtrue|0,-9881,0|12345,69916,0|-9.263339806502566e-06',
    'dquot|0,-9881,0|12345,69916,0|-1',
    'ddiv|1,-52400,0|-7|-1,81542,857143',
    'dfloor|1,-52400,0|0|!integer division or modulo by zero',
    'dmod|1,-52400,0|0,33793,1|0,206,999999',
    'dtrue|1,-52400,0|0,33793,1|1.0061255289259277',
    'dquot|1,-52400,0|0,33793,1|1',
    'ddiv|-999999999,20305,-5|1000|-1000000,106,705000',
    'dfloor|-999999999,20305,-5|0|!integer division or modulo by zero',
    'dmod|-999999999,20305,-5|12345,-13244,1|6654,5641,81001',
    'dtrue|-999999999,20305,-5|12345,-13244,1|-81005.46098437307',
    'dquot|-999999999,20305,-5|12345,-13244,1|-81006',
    'ddiv|12345,-29019,0|3|4114,76727,0',
    'dfloor|12345,-29019,0|1|12344,57381,0',
    'dmod|12345,-29019,0|0,-41374,0|-1,85035,0',
    'dtrue|12345,-29019,0|0,-41374,0|-25778.96700826606',
    'dquot|12345,-29019,0|0,-41374,0|-25779',
    'ddiv|12345,-7157,-5|3|4114,84014,333332',
    'dfloor|12345,-7157,-5|0|!integer division or modulo by zero',
    'dmod|12345,-7157,-5|400,-41247,0|359,20652,999995',
    'dtrue|12345,-7157,-5|400,-41247,0|30.899170749302414',
    'dquot|12345,-7157,-5|400,-41247,0|30',
    'ddiv|12345,-59160,999999|0|!integer division or modulo by zero',
    'dfloor|12345,-59160,999999|3|4114,66680,333333',
    'dmod|12345,-59160,999999|1,78606,1|1,28662,993536',
    'dtrue|12345,-59160,999999|1,78606,1|6463.697326118659',
    'dquot|12345,-59160,999999|1,78606,1|6463',
    'ddiv|-1,23126,-5|3|-1,65308,666665',
    'dfloor|-1,23126,-5|-7|0,9039,142857',
    'dmod|-1,23126,-5|-999999999,25180,0|-1,23125,999995',
    'dtrue|-1,23126,-5|-999999999,25180,0|7.323379639666004e-10',
    'dquot|-1,23126,-5|-999999999,25180,0|0',
    'ddiv|-1,77216,-5|2|-1,81807,999998',
    'dfloor|-1,77216,-5|0|!integer division or modulo by zero',
    'dmod|-1,77216,-5|400,60256,-5|400,51071,999990',
    'dtrue|-1,77216,-5|400,60256,-5|-0.00026527822339041416',
    'dquot|-1,77216,-5|400,60256,-5|-1',
    'ddiv|400,-3573,0|2|199,84613,500000',
    'dfloor|400,-3573,0|3|133,27609,0',
    'dmod|400,-3573,0|-999999999,8078,1|-999999599,4505,1',
    'dtrue|400,-3573,0|-999999999,8078,1|-3.9995864627068627e-07',
    'dquot|400,-3573,0|-999999999,8078,1|-1',
    'ddiv|12345,-49695,0|-7|-1764,44127,857143',
    'dfloor|12345,-49695,0|2|6172,18352,500000',
    'dmod|12345,-49695,0|0,-26476,999999|-1,72854,959714',
    'dtrue|12345,-49695,0|0,-26476,999999|-40285.48838374748',
    'dquot|12345,-49695,0|0,-26476,999999|-40286',
    'ddiv|0,58162,0|1000|0,58,162000',
    'dfloor|0,58162,0|3|0,19387,333333',
    'dmod|0,58162,0|0,-26961,1|-1,63679,3',
    'dtrue|0,58162,0|0,-26961,1|-2.1572641965118975',
    'dquot|0,58162,0|0,-26961,1|-3',
    'ddiv|-999999999,-2304,999999|0|!days=-1000000000; must have magnit' +
    'ude <= 999999999',
    'dfloor|-999999999,-2304,999999|2|!days=-1000000000; must have magn' +
    'itude <= 999999999',
    'dmod|-999999999,-2304,999999|1,-72133,-5|!days=-1000000000; must h' +
    'ave magnitude <= 999999999',
    'dtrue|-999999999,-2304,999999|1,-72133,-5|!days=-1000000000; must ' +
    'have magnitude <= 999999999',
    'dquot|-999999999,-2304,999999|1,-72133,-5|!days=-1000000000; must ' +
    'have magnitude <= 999999999',
    'ddiv|0,30166,-5|0|!integer division or modulo by zero',
    'dfloor|0,30166,-5|1000|0,30,165999',
    'dmod|0,30166,-5|400,-59216,999999|0,30165,999995',
    'dtrue|0,30166,-5|400,-59216,999999|0.0008743569166614868',
    'dquot|0,30166,-5|400,-59216,999999|0',
    'ddiv|-999999999,85112,999999|1000|-1000000,171,513000',
    'dfloor|-999999999,85112,999999|2|-500000000,85756,499999',
    'dmod|-999999999,85112,999999|999999999,13727,-5|1,12439,999994',
    'dtrue|-999999999,85112,999999|999999999,13727,-5|-0.99999999885601' +
    '85',
    'dquot|-999999999,85112,999999|999999999,13727,-5|-1',
    'ddiv|-999999999,13053,0|-7|142857142,59849,571429',
    'dfloor|-999999999,13053,0|3|-333333333,4351,0',
    'dmod|-999999999,13053,0|1,31098,1|0,74358,331665',
    'dtrue|-999999999,13053,0|1,31098,1|-735331664.3671523',
    'dquot|-999999999,13053,0|1,31098,1|-735331665',
    'ddiv|1,77837,0|-7|-1,62937,571429',
    'dfloor|1,77837,0|1|1,77837,0',
    'dmod|1,77837,0|-999999999,44456,-5|-999999997,35892,999995',
    'dtrue|1,77837,0|-999999999,44456,-5|-1.900891206582674e-09',
    'dquot|1,77837,0|-999999999,44456,-5|-1',
    'ddiv|1,7675,-5|0|!integer division or modulo by zero',
    'dfloor|1,7675,-5|2|0,47037,499997',
    'dmod|1,7675,-5|-1,83011,0|-1,85582,999995',
    'dtrue|1,7675,-5|-1,83011,0|-27.758925935379168',
    'dquot|1,7675,-5|-1,83011,0|-28',
    'ddiv|1,23028,999999|1|1,23028,999999',
    'dfloor|1,23028,999999|-7|-1,70767,285714',
    'dmod|1,23028,999999|0,41616,999999|0,26195,1',
    'dtrue|1,23028,999999|0,41616,999999|2.62943028093398',
    'dquot|1,23028,999999|0,41616,999999|2',
    'ddiv|999999999,27590,-5|1000|999999,86341,190000',
    'dfloor|999999999,27590,-5|1|999999999,27589,999995',
    'dmod|999999999,27590,-5|12345,63714,1|7613,15703,918996',
    'dtrue|999999999,27590,-5|12345,63714,1|80999.61666480445',
    'dquot|999999999,27590,-5|12345,63714,1|80999',
    'ddiv|400,7699,999999|2|200,3850,0',
    'dfloor|400,7699,999999|1000|0,34567,699999',
    'dmod|400,7699,999999|12345,47921,999999|400,7699,999999',
    'dtrue|400,7699,999999|12345,47921,999999|0.03240754519525279',
    'dquot|400,7699,999999|12345,47921,999999|0',
    'ddiv|1,34206,1|1000|0,120,606000',
    'dfloor|1,34206,1|3|0,40202,0',
    'dmod|1,34206,1|999999999,-75429,-5|1,34206,1',
    'dtrue|1,34206,1|999999999,-75429,-5|1.3959027804039068e-09',
    'dquot|1,34206,1|999999999,-75429,-5|0',
    'ddiv|0,-69347,-5|1000000000000|0,0,0',
    'dfloor|0,-69347,-5|-7|0,9906,714286',
    'dmod|0,-69347,-5|0,210,999999|0,71,999666',
    'dtrue|0,-69347,-5|0,210,999999|-328.658769353833',
    'dquot|0,-69347,-5|0,210,999999|-329',
    'ddiv|400,44061,-5|1|400,44060,999995',
    'dfloor|400,44061,-5|2|200,22030,499997',
    'dmod|400,44061,-5|-999999999,24246,1|-999999599,68306,999996',
    'dtrue|400,44061,-5|-999999999,24246,1|-4.00509965790623e-07',
    'dquot|400,44061,-5|-999999999,24246,1|-1',
    'ddiv|400,46795,0|1000|0,34606,795000',
    'dfloor|400,46795,0|2|200,23397,500000',
    'dmod|400,46795,0|12345,77471,999999|400,46795,0',
    'dtrue|400,46795,0|12345,77471,999999|0.032443298337150345',
    'dquot|400,46795,0|12345,77471,999999|0',
    'ddiv|0,44269,0|1000|0,44,269000',
    'dfloor|0,44269,0|2|0,22134,500000',
    'dmod|0,44269,0|12345,-65154,0|0,44269,0',
    'dtrue|0,44269,0|12345,-65154,0|4.150700571104857e-05',
    'dquot|0,44269,0|12345,-65154,0|0',
    'ddiv|400,-26650,999999|0|!integer division or modulo by zero',
    'dfloor|400,-26650,999999|3|133,19916,999999',
    'dmod|400,-26650,999999|0,68086,-5|0,13749,2534',
    'dtrue|400,-26650,999999|0,68086,-5|507.20193582432523',
    'dquot|400,-26650,999999|0,68086,-5|507',
    'ddiv|1,12927,1|0|!integer division or modulo by zero',
    'dfloor|1,12927,1|1000|0,99,327000',
    'dmod|1,12927,1|999999999,18121,-5|1,12927,1',
    'dtrue|1,12927,1|999999999,18121,-5|1.1496180564756339e-09',
    'dquot|1,12927,1|999999999,18121,-5|0',
    'ddiv|-999999999,15088,1|3|-333333333,5029,333334',
    'dfloor|-999999999,15088,1|-7|142857142,59558,857142',
    'dmod|-999999999,15088,1|-999999999,-28608,-5|!days=-1000000000; mu' +
    'st have magnitude <= 999999999',
    'dtrue|-999999999,15088,1|-999999999,-28608,-5|!days=-1000000000; m' +
    'ust have magnitude <= 999999999',
    'dquot|-999999999,15088,1|-999999999,-28608,-5|!days=-1000000000; m' +
    'ust have magnitude <= 999999999',
    'ddiv|0,5310,0|-7|-1,85641,428571',
    'dfloor|0,5310,0|0|!integer division or modulo by zero',
    'dmod|0,5310,0|-999999999,-47448,0|!days=-1000000000; must have mag' +
    'nitude <= 999999999',
    'dtrue|0,5310,0|-999999999,-47448,0|!days=-1000000000; must have ma' +
    'gnitude <= 999999999',
    'dquot|0,5310,0|-999999999,-47448,0|!days=-1000000000; must have ma' +
    'gnitude <= 999999999',
    'ddiv|1,-73729,1|1000|0,12,671000',
    'dfloor|1,-73729,1|3|0,4223,666667',
    'dmod|1,-73729,1|-999999999,27120,-5|-999999999,39790,999996',
    'dtrue|1,-73729,1|-999999999,27120,-5|-1.4665509279685516e-10',
    'dquot|1,-73729,1|-999999999,27120,-5|-1',
    'ddiv|12345,26545,1|3|4115,8848,333334',
    'dfloor|12345,26545,1|-7|-1764,33236,428571',
    'dmod|12345,26545,1|-999999999,19027,-5|-999987654,45571,999996',
    'dtrue|12345,26545,1|-999999999,19027,-5|-1.2345307248860297e-05',
    'dquot|12345,26545,1|-999999999,19027,-5|-1',
    'ddiv|-999999999,89228,0|1000|-1000000,175,628000',
    'dfloor|-999999999,89228,0|1000|-1000000,175,628000',
    'dmod|-999999999,89228,0|999999999,82581,0|1,85409,0',
    'dtrue|-999999999,89228,0|999999999,82581,0|-0.9999999980114699',
    'dquot|-999999999,89228,0|999999999,82581,0|-1',
    'ddiv|-1,-17995,0|1000|-1,86295,605000',
    'dfloor|-1,-17995,0|2|-1,34202,500000',
    'dmod|-1,-17995,0|-999999999,-29447,0|!days=-1000000000; must have ' +
    'magnitude <= 999999999',
    'dtrue|-1,-17995,0|-999999999,-29447,0|!days=-1000000000; must have' +
    ' magnitude <= 999999999',
    'dquot|-1,-17995,0|-999999999,-29447,0|!days=-1000000000; must have' +
    ' magnitude <= 999999999',
    'ddiv|0,25584,-5|1|0,25583,999995',
    'dfloor|0,25584,-5|0|!integer division or modulo by zero',
    'dmod|0,25584,-5|12345,72466,999999|0,25583,999995',
    'dtrue|0,25584,-5|12345,72466,999999|2.3984689685894495e-05',
    'dquot|0,25584,-5|12345,72466,999999|0',
    'ddiv|999999999,-46998,999999|0|!integer division or modulo by zero',
    'dfloor|999999999,-46998,999999|1|999999998,39402,999999',
    'dmod|999999999,-46998,999999|400,-58500,1|376,23200,495761',
    'dtrue|999999999,-46998,999999|400,-58500,1|2504238.942266293',
    'dquot|999999999,-46998,999999|400,-58500,1|2504238',
    'ddiv|1,61956,0|1000|0,148,356000',
    'dfloor|1,61956,0|-7|-1,65206,285714',
    'dmod|1,61956,0|1,-22178,0|0,19912,0',
    'dtrue|1,61956,0|1,-22178,0|2.310049515742269',
    'dquot|1,61956,0|1,-22178,0|2',
    'ddiv|-1,36839,1|-7|0,7080,142857',
    'dfloor|-1,36839,1|2|-1,61619,500000',
    'dmod|-1,36839,1|400,36354,999999|399,73194,0',
    'dtrue|-1,36839,1|400,36354,999999|-0.0014325497584644809',
    'dquot|-1,36839,1|400,36354,999999|-1',
    'ddiv|1,-33065,0|2|0,26667,500000',
    'dfloor|1,-33065,0|2|0,26667,500000',
    'dmod|1,-33065,0|1,-41189,0|0,8124,0',
    'dtrue|1,-33065,0|1,-41189,0|1.1796907832164738',
    'dquot|1,-33065,0|1,-41189,0|1',
    'ddiv|0,-35303,1|2|-1,68748,500000',
    'dfloor|0,-35303,1|3|-1,74632,333333',
    'dmod|0,-35303,1|0,67726,999999|0,32424,0',
    'dtrue|0,-35303,1|0,67726,999999|-0.5212544479974198',
    'dquot|0,-35303,1|0,67726,999999|-1',
    'ddiv|0,31013,1|1000000000000|0,0,0',
    'dfloor|0,31013,1|3|0,10337,666667',
    'dmod|0,31013,1|12345,-74374,999999|0,31013,1',
    'dtrue|0,31013,1|12345,-74374,999999|2.90783142845997e-05',
    'dquot|0,31013,1|12345,-74374,999999|0',
    'ddiv|999999999,-75292,999999|-7|-142857143,35441,571429',
    'dfloor|999999999,-75292,999999|2|499999999,5554,499999',
    'dmod|999999999,-75292,999999|400,-1455,999999|71,56581,500104',
    'dtrue|999999999,-75292,999999|400,-1455,999999|2500105.179144733',
    'dquot|999999999,-75292,999999|400,-1455,999999|2500105',
    'ddiv|0,49095,1|3|0,16365,0',
    'dfloor|0,49095,1|-7|-1,79386,428571',
    'dmod|0,49095,1|0,-8556,-5|-1,84158,999971',
    'dtrue|0,49095,1|0,-8556,-5|-5.738078538138103',
    'dquot|0,49095,1|0,-8556,-5|-6',
    'ddiv|12345,6172,1|1000|12,29814,172000',
    'dfloor|12345,6172,1|0|!integer division or modulo by zero',
    'dmod|12345,6172,1|0,-22532,999999|-1,83031,952661',
    'dtrue|12345,6172,1|0,-22532,999999|-47339.850514964324',
    'dquot|12345,6172,1|0,-22532,999999|-47340',
    'ddiv|999999999,-51543,0|1|999999998,34857,0',
    'dfloor|999999999,-51543,0|2|499999999,17428,500000',
    'dmod|999999999,-51543,0|-999999999,-75843,0|!days=-1000000000; mus' +
    't have magnitude <= 999999999',
    'dtrue|999999999,-51543,0|-999999999,-75843,0|!days=-1000000000; mu' +
    'st have magnitude <= 999999999',
    'dquot|999999999,-51543,0|-999999999,-75843,0|!days=-1000000000; mu' +
    'st have magnitude <= 999999999',
    'ddiv|999999999,-44183,-5|1000000000000|0,86,400000',
    'dfloor|999999999,-44183,-5|1|999999998,42216,999995',
    'dmod|999999999,-44183,-5|0,84527,999999|0,11271,146501',
    'dtrue|999999999,-44183,-5|0,84527,999999|1022146506.1333421',
    'dquot|999999999,-44183,-5|0,84527,999999|1022146506',
    'ddiv|1,30281,0|-7|-1,69731,285714',
    'dfloor|1,30281,0|3|0,38893,666666',
    'dmod|1,30281,0|-999999999,-85354,0|!days=-1000000000; must have ma' +
    'gnitude <= 999999999',
    'dtrue|1,30281,0|-999999999,-85354,0|!days=-1000000000; must have m' +
    'agnitude <= 999999999',
    'dquot|1,30281,0|-999999999,-85354,0|!days=-1000000000; must have m' +
    'agnitude <= 999999999',
    'ddiv|999999999,71151,0|1000|999999,86384,751000',
    'dfloor|999999999,71151,0|0|!integer division or modulo by zero',
    'dmod|999999999,71151,0|999999999,-141,0|0,71292,0',
    'dtrue|999999999,71151,0|999999999,-141,0|1.0000000008251388',
    'dquot|999999999,71151,0|999999999,-141,0|1',
    'ddiv|0,44840,0|1000|0,44,840000',
    'dfloor|0,44840,0|0|!integer division or modulo by zero',
    'dmod|0,44840,0|1,65301,0|0,44840,0',
    'dtrue|0,44840,0|1,65301,0|0.29558143980593404',
    'dquot|0,44840,0|1,65301,0|0',
    'ddiv|12345,49979,0|1000000000000|0,0,1067',
    'dfloor|12345,49979,0|1|12345,49979,0',
    'dmod|12345,49979,0|12345,-40780,-5|1,4359,5',
    'dtrue|12345,49979,0|12345,-40780,-5|1.000085094495971',
    'dquot|12345,49979,0|12345,-40780,-5|1',
    'ddiv|400,-55653,1|0|!integer division or modulo by zero',
    'dfloor|400,-55653,1|-7|-58,82007,571428',
    'dmod|400,-55653,1|400,8431,999999|399,30747,1',
    'dtrue|400,-55653,1|400,8431,999999|0.9981461409647391',
    'dquot|400,-55653,1|400,8431,999999|0',
    'ddiv|0,-82429,0|3|-1,58923,666667',
    'dfloor|0,-82429,0|3|-1,58923,666666',
    'dmod|0,-82429,0|12345,-22571,-5|12343,67799,999995',
    'dtrue|0,-82429,0|12345,-22571,-5|-7.72830734030217e-05',
    'dquot|0,-82429,0|12345,-22571,-5|-1',
    'ddiv|0,42338,0|0|!integer division or modulo by zero',
    'dfloor|0,42338,0|1|0,42338,0',
    'dmod|0,42338,0|999999999,63010,999999|0,42338,0',
    'dtrue|0,42338,0|999999999,63010,999999|4.900231482808003e-10',
    'dquot|0,42338,0|999999999,63010,999999|0',
    'ddiv|999999999,9111,0|1000|999999,86322,711000',
    'dfloor|999999999,9111,0|1000|999999,86322,711000',
    'dmod|999999999,9111,0|400,83246,999999|220,42689,493992',
    'dtrue|999999999,9111,0|400,83246,999999|2493992.5499106217',
    'dquot|999999999,9111,0|400,83246,999999|2493992',
    'ddiv|0,-76043,0|-7|0,10863,285714',
    'dfloor|0,-76043,0|2|-1,48378,500000',
    'dmod|0,-76043,0|999999999,41982,-5|999999998,52338,999995',
    'dtrue|0,-76043,0|999999999,41982,-5|-8.801273152672858e-10',
    'dquot|0,-76043,0|999999999,41982,-5|-1',
    'ddiv|1,80023,1|1000|0,166,423000',
    'dfloor|1,80023,1|1|1,80023,1',
    'dmod|1,80023,1|-1,42872,1|-1,78711,5',
    'dtrue|1,80023,1|-1,42872,1|-3.8233550818972466',
    'dquot|1,80023,1|-1,42872,1|-4',
    'ddiv|-1,-23098,1|-7|0,15642,571428',
    'dfloor|-1,-23098,1|1000|-1,86290,502000',
    'dmod|-1,-23098,1|12345,22123,-5|12343,85424,999996',
    'dtrue|-1,-23098,1|12345,22123,-5|-0.00010265789202636322',
    'dquot|-1,-23098,1|12345,22123,-5|-1',
    'ddiv|999999999,78362,-5|1000|999999,86391,962000',
    'dfloor|999999999,78362,-5|-7|-142857143,13491,142857',
    'dmod|999999999,78362,-5|-999999999,74105,999999|-999999997,53773,9' +
    '99993',
    'dtrue|999999999,78362,-5|-999999999,74105,999999|-1.00000000176467' +
    '6',
    'dquot|999999999,78362,-5|-999999999,74105,999999|-2',
    'ddiv|0,74725,999999|1000000000000|0,0,0',
    'dfloor|0,74725,999999|3|0,24908,666666',
    'dmod|0,74725,999999|12345,-85185,-5|0,74725,999999',
    'dtrue|0,74725,999999|12345,-85185,-5|7.006507404063395e-05',
    'dquot|0,74725,999999|12345,-85185,-5|0',
    'ddiv|-999999999,10066,999999|1000000000000|-1,86313,600000',
    'dfloor|-999999999,10066,999999|1|-999999999,10066,999999',
    'dmod|-999999999,10066,999999|400,-79660,1|98,73109,505775',
    'dtrue|-999999999,10066,999999|400,-79660,1|-2505775.7523136516',
    'dquot|-999999999,10066,999999|400,-79660,1|-2505776',
    'ddiv|12345,-38349,999999|1000|12,29769,652000',
    'dfloor|12345,-38349,999999|3|4114,73617,333333',
    'dmod|12345,-38349,999999|-999999999,79383,0|-999987654,41034,99999' +
    '9',
    'dtrue|12345,-38349,999999|-999999999,79383,0|-1.2344556181093942e-' +
    '05',
    'dquot|12345,-38349,999999|-999999999,79383,0|-1',
    'ddiv|400,56315,0|3|133,47571,666667',
    'dfloor|400,56315,0|1000|0,34616,315000',
    'dmod|400,56315,0|-999999999,-47197,0|!days=-1000000000; must have ' +
    'magnitude <= 999999999',
    'dtrue|400,56315,0|-999999999,-47197,0|!days=-1000000000; must have' +
    ' magnitude <= 999999999',
    'dquot|400,56315,0|-999999999,-47197,0|!days=-1000000000; must have' +
    ' magnitude <= 999999999',
    'ddiv|400,-4727,999999|1000000000000|0,0,35',
    'dfloor|400,-4727,999999|0|!integer division or modulo by zero',
    'dmod|400,-4727,999999|1,-37365,999999|0,33930,703',
    'dtrue|400,-4727,999999|1,-37365,999999|704.6919406294088',
    'dquot|400,-4727,999999|1,-37365,999999|704',
    'ddiv|1,36468,0|-7|-1,68847,428571',
    'dfloor|1,36468,0|3|0,40956,0',
    'dmod|1,36468,0|400,-54671,999999|1,36468,0',
    'dtrue|1,36468,0|400,-54671,999999|0.003560841180188787',
    'dquot|1,36468,0|400,-54671,999999|0',
    'ddiv|12345,-26806,0|2|6172,29797,0',
    'dfloor|12345,-26806,0|2|6172,29797,0',
    'dmod|12345,-26806,0|999999999,2182,1|12344,59594,0',
    'dtrue|12345,-26806,0|999999999,2182,1|1.23446897574033e-05',
    'dquot|12345,-26806,0|999999999,2182,1|0',
    'ddiv|999999999,-8261,0|1000|999999,86305,339000',
    'dfloor|999999999,-8261,0|1000|999999,86305,339000',
    'dmod|999999999,-8261,0|-1,-968,-5|-1,33290,397860',
    'dtrue|999999999,-8261,0|-1,-968,-5|-988920427.3921161',
    'dquot|999999999,-8261,0|-1,-968,-5|-988920428',
    'ddiv|1,-25670,0|2|0,30365,0',
    'dfloor|1,-25670,0|0|!integer division or modulo by zero',
    'dmod|1,-25670,0|999999999,18600,999999|0,60730,0',
    'dtrue|1,-25670,0|999999999,18600,999999|7.028935190700866e-10',
    'dquot|1,-25670,0|999999999,18600,999999|0',
    'ddiv|12345,-82554,0|3|4114,58882,0',
    'dfloor|12345,-82554,0|1|12344,3846,0',
    'dmod|12345,-82554,0|0,7521,-5|0,2520,709030',
    'dtrue|12345,-82554,0|0,7521,-5|141806.33515610048',
    'dquot|12345,-82554,0|0,7521,-5|141806',
    'ddiv|1,83159,-5|-7|-1,62177,285715',
    'dfloor|1,83159,-5|1|1,83158,999995',
    'dmod|1,83159,-5|0,-4056,999999|-1,85648,999953',
    'dtrue|1,83159,-5|0,-4056,999999|-41.8147965359273',
    'dquot|1,83159,-5|0,-4056,999999|-42',
    'ddiv|0,31557,1|1000|0,31,557000',
    'dfloor|0,31557,1|1|0,31557,1',
    'dmod|0,31557,1|0,45381,1|0,31557,1',
    'dtrue|0,31557,1|0,45381,1|0.6953791234284088',
    'dquot|0,31557,1|0,45381,1|0',
    'ddiv|-999999999,56747,-5|2|-500000000,71573,499998',
    'dfloor|-999999999,56747,-5|1|-999999999,56746,999995',
    'dmod|-999999999,56747,-5|1,-62828,-5|0,4496,171580',
    'dtrue|-999999999,56747,-5|1,-62828,-5|-3665365682.809258',
    'dquot|-999999999,56747,-5|1,-62828,-5|-3665365683',
    'ddiv|400,-49451,1|1000|0,34510,549000',
    'dfloor|400,-49451,1|0|!integer division or modulo by zero',
    'dmod|400,-49451,1|0,-18511,999999|-1,75798,998136',
    'dtrue|400,-49451,1|0,-18511,999999|-1864.4272824493016',
    'dquot|400,-49451,1|0,-18511,999999|-1865',
    'ddiv|12345,-56162,1|3|4114,67679,333334',
    'dfloor|12345,-56162,1|1000|12,29751,838000',
    'dmod|12345,-56162,1|-999999999,77690,0|-999987654,21528,1',
    'dtrue|12345,-56162,1|-999999999,77690,0|-1.2344350000296128e-05',
    'dquot|12345,-56162,1|-999999999,77690,0|-1',
    'ddiv|-1,-55184,-5|-7|0,20226,285715',
    'dfloor|-1,-55184,-5|0|!integer division or modulo by zero',
    'dmod|-1,-55184,-5|-1,16112,0|-1,85391,999995',
    'dtrue|-1,-55184,-5|-1,16112,0|2.0143409971118826',
    'dquot|-1,-55184,-5|-1,16112,0|2',
    'ddiv|-1,88843,1|2|0,1221,500000',
    'dfloor|-1,88843,1|-7|-1,86050,999999',
    'dmod|-1,88843,1|-999999999,-85530,999999|!days=-1000000000; must h' +
    'ave magnitude <= 999999999',
    'dtrue|-1,88843,1|-999999999,-85530,999999|!days=-1000000000; must ' +
    'have magnitude <= 999999999',
    'dquot|-1,88843,1|-999999999,-85530,999999|!days=-1000000000; must ' +
    'have magnitude <= 999999999',
    'ddiv|1,29881,-5|1000000000000|0,0,0',
    'dfloor|1,29881,-5|-7|-1,69788,428572',
    'dmod|1,29881,-5|999999999,15922,999999|1,29880,999995',
    'dtrue|1,29881,-5|999999999,15922,999999|1.345844908447351e-09',
    'dquot|1,29881,-5|999999999,15922,999999|0',
    'ddiv|400,-34307,-5|1|399,52092,999995',
    'dfloor|400,-34307,-5|2|199,69246,499997',
    'dmod|400,-34307,-5|400,-18838,-5|399,52092,999995',
    'dtrue|400,-34307,-5|400,-18838,-5|0.9995521575099297',
    'dquot|400,-34307,-5|400,-18838,-5|0',
    'ddiv|1,-68086,1|-7|-1,83783,714286',
    'dfloor|1,-68086,1|1|0,18314,1',
    'dmod|1,-68086,1|0,19145,-5|0,18314,1',
    'dtrue|1,-68086,1|0,19145,-5|0.9565944113754491',
    'dquot|1,-68086,1|0,19145,-5|0',
    'ddiv|-1,-50382,1|1000|-1,86263,218000',
    'dfloor|-1,-50382,1|2|-1,18009,0',
    'dmod|-1,-50382,1|12345,27019,999999|12343,63038,0',
    'dtrue|-1,-50382,1|12345,27019,999999|-0.00012823692962846855',
    'dquot|-1,-50382,1|12345,27019,999999|-1',
    'ddiv|0,-46539,-5|2|-1,63130,499998',
    'dfloor|0,-46539,-5|2|-1,63130,499997',
    'dmod|0,-46539,-5|1,-85428,0|0,116,999995',
    'dtrue|0,-46539,-5|1,-85428,0|-47.879629634773664',
    'dquot|0,-46539,-5|1,-85428,0|-48',
    'ddiv|0,45332,-5|2|0,22665,999998',
    'dfloor|0,45332,-5|-7|-1,79924,0',
    'dmod|0,45332,-5|0,54566,-5|0,45331,999995',
    'dtrue|0,45332,-5|0,54566,-5|0.830773741875048',
    'dquot|0,45332,-5|0,54566,-5|0',
    'ddiv|400,-41592,1|3|133,14936,0',
    'dfloor|400,-41592,1|1|399,44808,1',
    'dmod|400,-41592,1|999999999,30044,1|399,44808,1',
    'dtrue|400,-41592,1|999999999,30044,1|3.995186113717161e-07',
    'dquot|400,-41592,1|999999999,30044,1|0',
    'ddiv|400,75733,999999|3|133,54044,666666',
    'dfloor|400,75733,999999|-7|-58,63238,0',
    'dmod|400,75733,999999|-1,-43150,999999|-1,3001,999731',
    'dtrue|400,75733,999999|-1,-43150,999999|-267.35624358143747',
    'dquot|400,75733,999999|-1,-43150,999999|-268',
    'ddiv|12345,-70481,0|1000|12,29737,519000',
    'dfloor|12345,-70481,0|-7|-1764,47097,285714',
    'dmod|12345,-70481,0|999999999,26708,1|12344,15919,0',
    'dtrue|12345,-70481,0|999999999,26708,1|1.234418425621353e-05',
    'dquot|12345,-70481,0|999999999,26708,1|0',
    'ddiv|-999999999,-4139,-5|1|!days=-1000000000; must have magnitude ' +
    '<= 999999999',
    'dfloor|-999999999,-4139,-5|3|!days=-1000000000; must have magnitud' +
    'e <= 999999999',
    'dmod|-999999999,-4139,-5|1,-39425,-5|!days=-1000000000; must have ' +
    'magnitude <= 999999999',
    'dtrue|-999999999,-4139,-5|1,-39425,-5|!days=-1000000000; must have' +
    ' magnitude <= 999999999',
    'dquot|-999999999,-4139,-5|1,-39425,-5|!days=-1000000000; must have' +
    ' magnitude <= 999999999',
    'ddiv|-999999999,52640,999999|2|-500000000,69520,500000',
    'dfloor|-999999999,52640,999999|0|!integer division or modulo by ze' +
    'ro',
    'dmod|-999999999,52640,999999|999999999,19831,1|0,72472,0',
    'dtrue|-999999999,52640,999999|999999999,19831,1|-0.999999999161203' +
    '7',
    'dquot|-999999999,52640,999999|999999999,19831,1|-1',
    'ddiv|-1,70890,1|1000000000000|0,0,0',
    'dfloor|-1,70890,1|0|!integer division or modulo by zero',
    'dmod|-1,70890,1|999999999,45625,-5|999999999,30114,999996',
    'dtrue|-1,70890,1|999999999,45625,-5|-1.7951388896203331e-10',
    'dquot|-1,70890,1|999999999,45625,-5|-1',
    'ddiv|0,75286,999999|0|!integer division or modulo by zero',
    'dfloor|0,75286,999999|0|!integer division or modulo by zero',
    'dmod|0,75286,999999|12345,-4320,0|0,75286,999999',
    'dtrue|0,75286,999999|12345,-4320,0|7.058573058645363e-05',
    'dquot|0,75286,999999|12345,-4320,0|0',
    'ddiv|999999999,48268,999999|-7|-142857143,17790,142857',
    'dfloor|999999999,48268,999999|1|999999999,48268,999999',
    'dmod|999999999,48268,999999|1,70121,1|0,67590,997393',
    'dtrue|999999999,48268,999999|1,70121,1|552002606.4318334',
    'dquot|999999999,48268,999999|1,70121,1|552002606',
    'ddiv|-999999999,37787,-5|0|!integer division or modulo by zero',
    'dfloor|-999999999,37787,-5|-7|142857142,56316,142857',
    'dmod|-999999999,37787,-5|0,-65680,1|-1,57111,531057',
    'dtrue|-999999999,37787,-5|0,-65680,1|1315468938.4459267',
    'dquot|-999999999,37787,-5|0,-65680,1|1315468938',
    'ddiv|-999999999,-86874,-5|0|!days=-1000000001; must have magnitude' +
    ' <= 999999999',
    'dfloor|-999999999,-86874,-5|3|!days=-1000000001; must have magnitu' +
    'de <= 999999999',
    'dmod|-999999999,-86874,-5|999999999,-9146,-5|!days=-1000000001; mu' +
    'st have magnitude <= 999999999',
    'dtrue|-999999999,-86874,-5|999999999,-9146,-5|!days=-1000000001; m' +
    'ust have magnitude <= 999999999',
    'dquot|-999999999,-86874,-5|999999999,-9146,-5|!days=-1000000001; m' +
    'ust have magnitude <= 999999999',
    'ddiv|999999999,16111,0|-7|-142857143,22384,142857',
    'dfloor|999999999,16111,0|2|499999999,51255,500000',
    'dmod|999999999,16111,0|-1,-71850,1|-1,13656,971564',
    'dtrue|999999999,16111,0|-1,-71850,1|-545971563.5403284',
    'dquot|999999999,16111,0|-1,-71850,1|-545971564',
    'ddiv|-1,-796,999999|-7|0,12456,428572',
    'dfloor|-1,-796,999999|1000|-1,86312,804999',
    'dmod|-1,-796,999999|1,37853,0|0,37057,999999',
    'dtrue|-1,-796,999999|1,37853,0|-0.7017536799996781',
    'dquot|-1,-796,999999|1,37853,0|-1',
    'ddiv|1,20059,999999|1000|0,106,460000',
    'dfloor|1,20059,999999|2|0,53229,999999',
    'dmod|1,20059,999999|12345,12665,-5|1,20059,999999',
    'dtrue|1,20059,999999|12345,12665,-5|9.981055448517913e-05',
    'dquot|1,20059,999999|12345,12665,-5|0',
    'ddiv|400,-59303,0|-7|-58,82529,0',
    'dfloor|400,-59303,0|-7|-58,82529,0',
    'dmod|400,-59303,0|-1,-12736,0|-2,75033,0',
    'dtrue|400,-59303,0|-1,-12736,0|-348.01380931245967',
    'dquot|400,-59303,0|-1,-12736,0|-349',
    'ddiv|-1,24261,0|1000000000000|0,0,0',
    'dfloor|-1,24261,0|2|-1,55330,500000',
    'dmod|-1,24261,0|0,-35349,1|-1,59609,999999',
    'dtrue|-1,24261,0|0,-35349,1|1.7578715098519866',
    'dquot|-1,24261,0|0,-35349,1|1',
    'ddiv|400,2205,1|1000|0,34562,205000',
    'dfloor|400,2205,1|2|200,1102,500000',
    'dmod|400,2205,1|999999999,18769,999999|400,2205,1',
    'dtrue|400,2205,1|999999999,18769,999999|4.0002552114646673e-07',
    'dquot|400,2205,1|999999999,18769,999999|0',
    'ddiv|12345,-54421,1|2|6172,15989,500000',
    'dfloor|12345,-54421,1|1000|12,29753,579000',
    'dmod|12345,-54421,1|-999999999,-9284,0|!days=-1000000000; must hav' +
    'e magnitude <= 999999999',
    'dtrue|12345,-54421,1|-999999999,-9284,0|!days=-1000000000; must ha' +
    've magnitude <= 999999999',
    'dquot|12345,-54421,1|-999999999,-9284,0|!days=-1000000000; must ha' +
    've magnitude <= 999999999',
    'ddiv|-1,41136,0|2|-1,63768,0',
    'dfloor|-1,41136,0|1000|-1,86354,736000',
    'dmod|-1,41136,0|-999999999,33381,-5|-1,41136,0',
    'dtrue|-1,41136,0|-999999999,33381,-5|5.238888896151845e-10',
    'dquot|-1,41136,0|-999999999,33381,-5|0',
    'ddiv|-999999999,88453,0|2|-499999999,1026,500000',
    'dfloor|-999999999,88453,0|1000|-1000000,174,853000',
    'dmod|-999999999,88453,0|0,84551,999999|0,54623,143629',
    'dtrue|-999999999,88453,0|0,84551,999999|-1021856370.3539698',
    'dquot|-999999999,88453,0|0,84551,999999|-1021856371',
    'ddiv|400,42795,1|0|!integer division or modulo by zero',
    'dfloor|400,42795,1|-7|-58,67943,571428',
    'dmod|400,42795,1|-1,34975,0|-1,80170,1',
    'dtrue|400,42795,1|-1,34975,0|-672.8788526981235',
    'dquot|400,42795,1|-1,34975,0|-673',
    'ddiv|-999999999,39948,0|1000|-1000000,126,348000',
    'dfloor|-999999999,39948,0|2|-500000000,63174,0',
    'dmod|-999999999,39948,0|999999999,-20054,-5|0,19893,999995',
    'dtrue|-999999999,39948,0|999999999,-20054,-5|-0.9999999997697454',
    'dquot|-999999999,39948,0|999999999,-20054,-5|-1',
    'ddiv|-999999999,-46664,1|2|!days=-1000000000; must have magnitude ' +
    '<= 999999999',
    'dfloor|-999999999,-46664,1|0|!days=-1000000000; must have magnitud' +
    'e <= 999999999',
    'dmod|-999999999,-46664,1|400,52674,1|!days=-1000000000; must have ' +
    'magnitude <= 999999999',
    'dtrue|-999999999,-46664,1|400,52674,1|!days=-1000000000; must have' +
    ' magnitude <= 999999999',
    'dquot|-999999999,-46664,1|400,52674,1|!days=-1000000000; must have' +
    ' magnitude <= 999999999',
    'ddiv|0,-76834,0|3|-1,60788,666667',
    'dfloor|0,-76834,0|1|-1,9566,0',
    'dmod|0,-76834,0|-1,-61830,-5|-1,9566,0',
    'dtrue|0,-76834,0|-1,-61830,-5|0.5183431154112412',
    'dquot|0,-76834,0|-1,-61830,-5|0',
    'ddiv|1,-6033,999999|0|!integer division or modulo by zero',
    'dfloor|1,-6033,999999|3|0,26789,333333',
    'dmod|1,-6033,999999|400,59073,1|0,80367,999999',
    'dtrue|1,-6033,999999|400,59073,1|0.0023214948591777046',
    'dquot|1,-6033,999999|400,59073,1|0',
    'ddiv|999999999,83949,0|3|333333333,27983,0',
    'dfloor|999999999,83949,0|1000|999999,86397,549000',
    'dmod|999999999,83949,0|-999999999,-46946,0|!days=-1000000000; must' +
    ' have magnitude <= 999999999',
    'dtrue|999999999,83949,0|-999999999,-46946,0|!days=-1000000000; mus' +
    't have magnitude <= 999999999',
    'dquot|999999999,83949,0|-999999999,-46946,0|!days=-1000000000; mus' +
    't have magnitude <= 999999999',
    'ddiv|-999999999,-53410,1|1000000000000|!days=-1000000000; must hav' +
    'e magnitude <= 999999999',
    'dfloor|-999999999,-53410,1|-7|!days=-1000000000; must have magnitu' +
    'de <= 999999999',
    'dmod|-999999999,-53410,1|12345,-6133,0|!days=-1000000000; must hav' +
    'e magnitude <= 999999999',
    'dtrue|-999999999,-53410,1|12345,-6133,0|!days=-1000000000; must ha' +
    've magnitude <= 999999999',
    'dquot|-999999999,-53410,1|12345,-6133,0|!days=-1000000000; must ha' +
    've magnitude <= 999999999',
    'ddiv|-1,74889,-5|1|-1,74888,999995',
    'dfloor|-1,74889,-5|2|-1,80644,499997',
    'dmod|-1,74889,-5|0,-66688,999999|-1,74888,999995',
    'dtrue|-1,74889,-5|0,-66688,999999|0.17261235330465288',
    'dquot|-1,74889,-5|0,-66688,999999|0',
    'ddiv|1,42373,0|3|0,42924,333333',
    'dfloor|1,42373,0|2|0,64386,500000',
    'dmod|1,42373,0|400,4398,999999|1,42373,0',
    'dtrue|1,42373,0|400,4398,999999|0.0037255963860388175',
    'dquot|1,42373,0|400,4398,999999|0',
    'ddiv|0,49185,-5|3|0,16394,999998',
    'dfloor|0,49185,-5|-7|-1,79373,571429',
    'dmod|0,49185,-5|400,27504,0|0,49184,999995',
    'dtrue|0,49185,-5|400,27504,0|0.0014220453720800437',
    'dquot|0,49185,-5|400,27504,0|0',
    'ddiv|0,-24149,1|2|-1,74325,500000',
    'dfloor|0,-24149,1|-7|0,3449,857142',
    'dmod|0,-24149,1|400,37031,999999|400,12883,0',
    'dtrue|0,-24149,1|400,37031,999999|-0.000698007852205377',
    'dquot|0,-24149,1|400,37031,999999|-1',
    'ddiv|-1,-117,999999|-7|0,12359,428572',
    'dfloor|-1,-117,999999|1000|-1,86313,483999',
    'dmod|-1,-117,999999|999999999,6130,999999|999999998,6014,999998',
    'dtrue|-1,-117,999999|999999999,6130,999999|-1.0013425935344534e-09',
    'dquot|-1,-117,999999|999999999,6130,999999|-1',
    'ddiv|-1,-81894,0|-7|0,24042,0',
    'dfloor|-1,-81894,0|0|!integer division or modulo by zero',
    'dmod|-1,-81894,0|1,67072,999999|1,52251,999998',
    'dtrue|-1,-81894,0|1,67072,999999|-1.096570732318366',
    'dquot|-1,-81894,0|1,67072,999999|-2',
    'ddiv|1,-10678,999999|0|!integer division or modulo by zero',
    'dfloor|1,-10678,999999|0|!integer division or modulo by zero',
    'dmod|1,-10678,999999|0,28038,0|0,19646,999999',
    'dtrue|1,-10678,999999|0,28038,0|2.7007275839574865',
    'dquot|1,-10678,999999|0,28038,0|2',
    'ddiv|400,32456,0|3|133,39618,666667',
    'dfloor|400,32456,0|-7|-58,69420,571428',
    'dmod|400,32456,0|400,-38719,1|0,71174,999999',
    'dtrue|400,32456,0|400,-38719,1|1.002061771693785',
    'dquot|400,32456,0|400,-38719,1|1',
    'dquot|1,2,3|0,0,0|!integer division or modulo by zero',
    'dtrue|1,2,3|0,0,0|!division by zero',
    'zhash|utc|3010437511937009226',
    'zhash|tz:0|3010437511937009226',
    'zhash|tz:3600000000|-7960080502285226765',
    'zhash|tz:3600000000:CET|-7960080502285226765',
    'zhash|tz:0:Z|3010437511937009226',
    'zhash|tz:-12345000006:it''s|7258331324390008747',
    'zhash|tz:-86399999999|5003556802939907908',
    'zhash|tz:86399999999|3524797273086262317',
    'zhash|tz:0:|3010437511937009226',
    'zhash|tz:20700000000|-2537588201183902936',
    'hash|2024,7,4,7,30,5,0,1,day|!offset must be a timedelta strictly ' +
    'between -timedelta(hours=24) and timedelta(hours=24).',
    'datehash|2024,7,4,7,30,5,0,1,day|-983908013376108055',
    'hash|2024,10,27,3,30,5,0,0,tz:0:|-6735277157502122028',
    'datehash|2024,10,27,3,30,5,0,0,tz:0:|4775668985519556459',
    'hash|2024,3,10,12,30,0,0,0,Rule|-2620510106766785495',
    'datehash|2024,3,10,12,30,0,0,0,Rule|7884174645209996658',
    'hash|2024,11,3,6,30,5,0,0,flip|-6340913070574806835',
    'datehash|2024,11,3,6,30,5,0,0,flip|-7180984855950758992',
    'hash|2024,3,31,1,30,5,0,0,tz:0|-7195183928394500914',
    'datehash|2024,3,31,1,30,5,0,0,tz:0|-7743508861378392921',
    'hash|2024,7,4,2,59,5,0,1,summer|-5601052422958536322',
    'datehash|2024,7,4,2,59,5,0,1,summer|-983908013376108055',
    'hash|2025,1,1,1,30,0,7000,0,tz:0:Z|-4612867789911024226',
    'datehash|2025,1,1,1,30,0,7000,0,tz:0:Z|-5146627428692204290',
    'hash|2024,3,31,2,0,5,7000,1,badst|-4267156634139479679',
    'datehash|2024,3,31,2,0,5,7000,1,badst|-7743508861378392921',
    'hash|2024,7,4,3,59,0,0,0,tz:0:Z|-8338102494647307999',
    'datehash|2024,7,4,3,59,0,0,0,tz:0:Z|-983908013376108055',
    'hash|2024,3,31,12,30,5,0,1,day|!offset must be a timedelta strictl' +
    'y between -timedelta(hours=24) and timedelta(hours=24).',
    'datehash|2024,3,31,12,30,5,0,1,day|-7743508861378392921',
    'hash|2024,3,31,1,0,0,0,1,later|-3136912532767396178',
    'datehash|2024,3,31,1,0,0,0,1,later|-7743508861378392921',
    'hash|2024,11,3,1,0,0,123456,1,none|-3246851954663704722',
    'datehash|2024,11,3,1,0,0,123456,1,none|-7180984855950758992',
    'hash|2024,4,7,6,59,0,7000,1,tz:-86399999999|3556272320116578739',
    'datehash|2024,4,7,6,59,0,7000,1,tz:-86399999999|-56322223860410068' +
    '3',
    'hash|2024,10,6,1,59,5,0,0,Lord|-1709880352136056265',
    'datehash|2024,10,6,1,59,5,0,0,Lord|-7875787573260097525',
    'hash|2024,10,6,2,59,0,0,1,tz:3600000000:CET|-1253346036163616968',
    'datehash|2024,10,6,2,59,0,0,1,tz:3600000000:CET|-78757875732600975' +
    '25',
    'hash|2024,10,27,6,0,5,123456,1,tz:-12345000006:it''s|-470931054824' +
    '9992892',
    'datehash|2024,10,27,6,0,5,123456,1,tz:-12345000006:it''s|477566898' +
    '5519556459',
    'hash|2024,7,4,1,59,0,0,0,utc|-4843810539912387633',
    'datehash|2024,7,4,1,59,0,0,0,utc|-983908013376108055',
    'hash|2024,10,6,3,30,0,123456,1,tz:0:Z|855910017717391446',
    'datehash|2024,10,6,3,30,0,123456,1,tz:0:Z|-7875787573260097525',
    'hash|2024,10,27,23,59,5,0,1,tz:-86399999999|-5642553198521259226',
    'datehash|2024,10,27,23,59,5,0,1,tz:-86399999999|477566898551955645' +
    '9',
    'hash|2024,10,27,23,30,0,123456,1,East|-7214903748330734380',
    'datehash|2024,10,27,23,30,0,123456,1,East|4775668985519556459',
    'hash|2025,1,1,1,59,5,0,1,minus|!offset must be a timedelta strictl' +
    'y between -timedelta(hours=24) and timedelta(hours=24).',
    'datehash|2025,1,1,1,59,5,0,1,minus|-5146627428692204290',
    'hash|2024,3,31,2,0,0,0,1,other|-3104330931872037808',
    'datehash|2024,3,31,2,0,0,0,1,other|-7743508861378392921',
    'hash|2024,3,31,2,59,5,0,0,East|-888993408419183904',
    'datehash|2024,3,31,2,59,5,0,0,East|-7743508861378392921',
    'hash|2024,10,27,23,59,0,0,0,NewYork|-1417736971871968369',
    'datehash|2024,10,27,23,59,0,0,0,NewYork|4775668985519556459',
    'hash|2024,3,31,3,59,0,0,0,other|-4942731964590353335',
    'datehash|2024,3,31,3,59,0,0,0,other|-7743508861378392921',
    'hash|2024,2,29,7,0,5,123456,1,day|!offset must be a timedelta stri' +
    'ctly between -timedelta(hours=24) and timedelta(hours=24).',
    'datehash|2024,2,29,7,0,5,123456,1,day|7258198328644207850',
    'hash|2024,10,27,0,59,0,0,1,tz:0:|6437537505009394364',
    'datehash|2024,10,27,0,59,0,0,1,tz:0:|4775668985519556459',
    'hash|2025,1,1,23,59,5,7000,0,Pacific|-4775530672754667970',
    'datehash|2025,1,1,23,59,5,7000,0,Pacific|-5146627428692204290',
    'hash|2024,3,31,12,30,0,0,1,Rule|5500570205258684637',
    'datehash|2024,3,31,12,30,0,0,1,Rule|-7743508861378392921',
    'hash|2024,4,7,2,30,0,7000,1,tz:3600000000:CET|4091556391199404292',
    'datehash|2024,4,7,2,30,0,7000,1,tz:3600000000:CET|-563222238604100' +
    '683',
    'hash|2024,10,27,12,30,0,0,0,Pacific|7706127837830556446',
    'datehash|2024,10,27,12,30,0,0,0,Pacific|4775668985519556459',
    'hash|2024,2,29,23,0,0,123456,0,day|!offset must be a timedelta str' +
    'ictly between -timedelta(hours=24) and timedelta(hours=24).',
    'datehash|2024,2,29,23,0,0,123456,0,day|7258198328644207850',
    'hash|2024,10,6,1,30,5,123456,0,dstnone|3592960089406163123',
    'datehash|2024,10,6,1,30,5,123456,0,dstnone|-7875787573260097525',
    'hash|2025,1,1,2,59,0,0,1,tz:86399999999|-2968018296678677225',
    'datehash|2025,1,1,2,59,0,0,1,tz:86399999999|-5146627428692204290',
    'hash|2024,2,29,0,30,0,0,0,East|-3655217818480826641',
    'datehash|2024,2,29,0,30,0,0,0,East|7258198328644207850',
    'hash|2024,10,27,3,59,0,7000,0,-|-5937670149100236322',
    'datehash|2024,10,27,3,59,0,7000,0,-|4775668985519556459',
    'hash|2024,3,31,2,30,5,123456,0,dstnone|-127773046260567983',
    'datehash|2024,3,31,2,30,5,123456,0,dstnone|-7743508861378392921',
    'hash|2024,3,31,7,0,0,0,1,tz:-86399999999|1714808462539746569',
    'datehash|2024,3,31,7,0,0,0,1,tz:-86399999999|-7743508861378392921',
    'hash|2024,10,27,12,0,5,123456,1,dstnone|8919461147143024540',
    'datehash|2024,10,27,12,0,5,123456,1,dstnone|4775668985519556459',
    'hash|2024,7,4,2,59,5,7000,1,plus|4803200930783800538',
    'datehash|2024,7,4,2,59,5,7000,1,plus|-983908013376108055',
    'hash|2024,2,29,3,59,0,7000,0,day|!offset must be a timedelta stric' +
    'tly between -timedelta(hours=24) and timedelta(hours=24).',
    'datehash|2024,2,29,3,59,0,7000,0,day|7258198328644207850',
    'hash|2024,3,31,2,0,0,7000,0,flip|-8338468904930157918',
    'datehash|2024,3,31,2,0,0,7000,0,flip|-7743508861378392921',
    'hash|2024,3,10,12,30,5,0,0,other|1880998934876351544',
    'datehash|2024,3,10,12,30,5,0,0,other|7884174645209996658',
    'hash|2024,3,10,3,59,5,123456,1,tz:-12345000006:it''s|6383374987361' +
    '219376',
    'datehash|2024,3,10,3,59,5,123456,1,tz:-12345000006:it''s|788417464' +
    '5209996658',
    'hash|2024,7,4,1,59,0,0,1,tz:0:|-4843810539912387633',
    'datehash|2024,7,4,1,59,0,0,1,tz:0:|-983908013376108055',
    'hash|2024,4,7,2,59,0,0,1,dstnone|-9010257143310802064',
    'datehash|2024,4,7,2,59,0,0,1,dstnone|-563222238604100683',
    'hash|2024,2,29,2,30,0,0,1,tz:0:|-591122634598365075',
    'datehash|2024,2,29,2,30,0,0,1,tz:0:|7258198328644207850',
    'hash|2024,10,27,2,30,5,0,1,none|6140160946960837550',
    'datehash|2024,10,27,2,30,5,0,1,none|4775668985519556459',
    'hash|2024,4,7,6,0,5,123456,1,minus|!offset must be a timedelta str' +
    'ictly between -timedelta(hours=24) and timedelta(hours=24).',
    'datehash|2024,4,7,6,0,5,123456,1,minus|-563222238604100683',
    'hash|2024,3,31,7,0,0,123456,1,summer|4374468612839481484',
    'datehash|2024,3,31,7,0,0,123456,1,summer|-7743508861378392921',
    'hash|2024,3,31,7,59,0,7000,1,badst|-2681835769886285381',
    'datehash|2024,3,31,7,59,0,7000,1,badst|-7743508861378392921',
    'hash|2024,10,6,1,0,5,7000,1,London|-546423498472748573',
    'datehash|2024,10,6,1,0,5,7000,1,London|-7875787573260097525',
    'hash|2024,10,27,6,30,0,0,1,East|-1548330684231610472',
    'datehash|2024,10,27,6,30,0,0,1,East|4775668985519556459',
    'hash|2024,10,6,1,30,0,123456,0,NewYork|8762332848057165871',
    'datehash|2024,10,6,1,30,0,123456,0,NewYork|-7875787573260097525',
    'hash|2024,4,7,0,30,0,7000,1,Same|2804700631948249505',
    'datehash|2024,4,7,0,30,0,7000,1,Same|-563222238604100683',
    'hash|2024,10,27,6,0,5,123456,0,-|6256509540749132636',
    'datehash|2024,10,27,6,0,5,123456,0,-|4775668985519556459',
    'hash|2024,4,7,12,59,5,0,1,most|7424703848599318067',
    'datehash|2024,4,7,12,59,5,0,1,most|-563222238604100683',
    'hash|2024,10,6,2,0,5,7000,0,none|5227634151707981245',
    'datehash|2024,10,6,2,0,5,7000,0,none|-7875787573260097525',
    'hash|2024,2,29,6,59,0,123456,1,most|4472146073218592610',
    'datehash|2024,2,29,6,59,0,123456,1,most|7258198328644207850',
    'hash|2024,2,29,1,30,0,0,0,flip|4218623410963589414',
    'datehash|2024,2,29,1,30,0,0,0,flip|7258198328644207850',
    'hash|2024,3,31,2,0,0,123456,1,tz:20700000000|4747531664016240940',
    'datehash|2024,3,31,2,0,0,123456,1,tz:20700000000|-7743508861378392' +
    '921',
    'hash|2025,1,1,7,0,5,7000,1,NewYork|2823402801595963169',
    'datehash|2025,1,1,7,0,5,7000,1,NewYork|-5146627428692204290',
    'hash|2024,3,31,2,59,5,123456,0,badst|-3062267555726931960',
    'datehash|2024,3,31,2,59,5,123456,0,badst|-7743508861378392921',
    'hash|2024,2,29,1,0,5,0,0,Rule|7655386183098672742',
    'datehash|2024,2,29,1,0,5,0,0,Rule|7258198328644207850',
    'hash|2024,4,7,12,0,0,0,1,London|2100176126089189189',
    'datehash|2024,4,7,12,0,0,0,1,London|-563222238604100683',
    'hash|2024,10,6,6,30,5,7000,0,most|-2408057111707991352',
    'datehash|2024,10,6,6,30,5,7000,0,most|-7875787573260097525',
    'hash|2024,11,3,12,30,0,123456,0,tz:0|-8553410068405970693',
    'datehash|2024,11,3,12,30,0,123456,0,tz:0|-7180984855950758992',
    'hash|2024,11,3,3,0,5,123456,0,tz:0:|-4769187441828654113',
    'datehash|2024,11,3,3,0,5,123456,0,tz:0:|-7180984855950758992',
    'hash|2025,1,1,1,0,0,0,0,day|!offset must be a timedelta strictly b' +
    'etween -timedelta(hours=24) and timedelta(hours=24).',
    'datehash|2025,1,1,1,0,0,0,0,day|-5146627428692204290',
    'hash|2024,11,3,2,0,0,7000,0,Pacific|3517667174351766891',
    'datehash|2024,11,3,2,0,0,7000,0,Pacific|-7180984855950758992',
    'hash|2024,7,4,23,30,5,0,1,minus|!offset must be a timedelta strict' +
    'ly between -timedelta(hours=24) and timedelta(hours=24).',
    'datehash|2024,7,4,23,30,5,0,1,minus|-983908013376108055',
    'hash|2024,10,6,23,30,5,0,1,none|-5731551821723575854',
    'datehash|2024,10,6,23,30,5,0,1,none|-7875787573260097525',
    'hash|2024,4,7,7,30,5,7000,1,London|2936699338196155173',
    'datehash|2024,4,7,7,30,5,7000,1,London|-563222238604100683',
    'hash|2024,3,31,2,30,0,7000,1,other|2901565038885930924',
    'datehash|2024,3,31,2,30,0,7000,1,other|-7743508861378392921',
    'hash|2024,4,7,6,59,0,123456,1,flip|-1929072768556383202',
    'datehash|2024,4,7,6,59,0,123456,1,flip|-563222238604100683',
    'hash|2024,3,31,0,59,0,7000,1,summer|-9208634345551853457',
    'datehash|2024,3,31,0,59,0,7000,1,summer|-7743508861378392921',
    'hash|2024,10,6,2,59,0,7000,0,bare|!a tzinfo subclass must implemen' +
    't utcoffset()',
    'datehash|2024,10,6,2,59,0,7000,0,bare|-7875787573260097525',
    'hash|2024,4,7,1,0,0,0,0,most|8223306193514058551',
    'datehash|2024,4,7,1,0,0,0,0,most|-563222238604100683',
    'hash|2024,10,6,23,0,5,123456,1,other|-7043026266565900094',
    'datehash|2024,10,6,23,0,5,123456,1,other|-7875787573260097525',
    'hash|2024,2,29,23,0,0,0,1,most|658900945659743685',
    'datehash|2024,2,29,23,0,0,0,1,most|7258198328644207850',
    'hash|2024,2,29,3,0,5,0,0,East|-2884935060271104449',
    'datehash|2024,2,29,3,0,5,0,0,East|7258198328644207850',
    'hash|2024,11,3,1,59,0,0,0,tz:0|7733922635907705331',
    'datehash|2024,11,3,1,59,0,0,0,tz:0|-7180984855950758992',
    'hash|2024,4,7,2,59,0,0,0,Same|2007667310762185702',
    'datehash|2024,4,7,2,59,0,0,0,Same|-563222238604100683',
    'hash|2024,3,31,0,30,5,0,0,tz:86399999999|2357985259026905755',
    'datehash|2024,3,31,0,30,5,0,0,tz:86399999999|-7743508861378392921',
    'hash|2024,3,31,23,0,0,0,0,badst|-2136336695487236937',
    'datehash|2024,3,31,23,0,0,0,0,badst|-7743508861378392921',
    'hash|2024,7,4,12,0,0,7000,0,tz:86399999999|-1684500284299442016',
    'datehash|2024,7,4,12,0,0,7000,0,tz:86399999999|-983908013376108055',
    'hash|2024,10,27,23,59,0,0,0,minus|!offset must be a timedelta stri' +
    'ctly between -timedelta(hours=24) and timedelta(hours=24).',
    'datehash|2024,10,27,23,59,0,0,0,minus|4775668985519556459',
    'hash|2024,10,27,1,59,5,0,1,tz:3600000000|6110492392815704475',
    'datehash|2024,10,27,1,59,5,0,1,tz:3600000000|4775668985519556459',
    'hash|2024,3,10,2,0,0,7000,1,tz:86399999999|-4730532397002269658',
    'datehash|2024,3,10,2,0,0,7000,1,tz:86399999999|7884174645209996658',
    'hash|2024,3,10,3,59,5,0,0,-|-288994248561655783',
    'datehash|2024,3,10,3,59,5,0,0,-|7884174645209996658',
    'hash|2024,4,7,1,59,0,123456,1,Lord|2912261839957385143',
    'datehash|2024,4,7,1,59,0,123456,1,Lord|-563222238604100683',
    'hash|2024,11,3,7,30,0,0,0,tz:20700000000|2199403375009792721',
    'datehash|2024,11,3,7,30,0,0,0,tz:20700000000|-7180984855950758992',
    'hash|2024,10,6,1,0,5,0,0,tz:86399999999|-1558585431524242028',
    'datehash|2024,10,6,1,0,5,0,0,tz:86399999999|-7875787573260097525',
    'hash|2024,11,3,12,59,0,0,1,bare|!a tzinfo subclass must implement ' +
    'utcoffset()',
    'datehash|2024,11,3,12,59,0,0,1,bare|-7180984855950758992',
    'hash|2024,3,31,0,30,0,7000,0,Rule|235085024960569788',
    'datehash|2024,3,31,0,30,0,7000,0,Rule|-7743508861378392921',
    'hash|2024,4,7,7,59,5,7000,0,tz:3600000000:CET|5672344415996663285',
    'datehash|2024,4,7,7,59,5,7000,0,tz:3600000000:CET|-563222238604100' +
    '683',
    'hash|2024,2,29,6,30,0,123456,0,summer|-1416361090183720638',
    'datehash|2024,2,29,6,30,0,123456,0,summer|7258198328644207850',
    'hash|2024,2,29,6,59,0,0,1,tz:0:|5713833491721588304',
    'datehash|2024,2,29,6,59,0,0,1,tz:0:|7258198328644207850',
    'hash|2025,1,1,2,59,0,0,0,tz:86399999999|-2968018296678677225',
    'datehash|2025,1,1,2,59,0,0,0,tz:86399999999|-5146627428692204290',
    'hash|2024,11,3,1,59,0,0,1,most|1604472189801751306',
    'datehash|2024,11,3,1,59,0,0,1,most|-7180984855950758992',
    'hash|2024,4,7,1,0,0,0,1,tz:3600000000|-6742893733395391368',
    'datehash|2024,4,7,1,0,0,0,1,tz:3600000000|-563222238604100683',
    'hash|2024,10,27,1,30,0,7000,0,tz:0|4170475642312996601',
    'datehash|2024,10,27,1,30,0,7000,0,tz:0|4775668985519556459',
    'hash|2025,1,1,1,0,0,0,1,tz:0|-3572734472034136133',
    'datehash|2025,1,1,1,0,0,0,1,tz:0|-5146627428692204290',
    'hash|2024,4,7,6,59,0,0,0,East|-7644647736968900763',
    'datehash|2024,4,7,6,59,0,0,0,East|-563222238604100683',
    'hash|2024,3,10,2,0,5,0,1,tz:-86399999999|-5019013307239915268',
    'datehash|2024,3,10,2,0,5,0,1,tz:-86399999999|7884174645209996658',
    'hash|2024,10,6,7,30,0,123456,1,tz:0:|-1777988395312611320',
    'datehash|2024,10,6,7,30,0,123456,1,tz:0:|-7875787573260097525',
    'hash|2025,1,1,23,59,0,7000,0,tz:86399999999|-119169320927400022',
    'datehash|2025,1,1,23,59,0,7000,0,tz:86399999999|-51466274286922042' +
    '90',
    'hash|2024,11,3,1,59,0,7000,0,tz:0:Z|-545502412758003906',
    'datehash|2024,11,3,1,59,0,7000,0,tz:0:Z|-7180984855950758992',
    'hash|2025,1,1,7,59,0,7000,1,Rule|6123027320288655651',
    'datehash|2025,1,1,7,59,0,7000,1,Rule|-5146627428692204290',
    'hash|2024,2,29,12,59,0,0,1,tz:-86399999999|515468699580405958',
    'datehash|2024,2,29,12,59,0,0,1,tz:-86399999999|7258198328644207850',
    'hash|2024,10,6,1,0,5,0,1,utc|8163198321045419464',
    'datehash|2024,10,6,1,0,5,0,1,utc|-7875787573260097525',
    'hash|2024,7,4,0,30,5,0,0,plus|-6331569648799962978',
    'datehash|2024,7,4,0,30,5,0,0,plus|-983908013376108055',
    'hash|2024,7,4,0,0,0,0,1,tz:0:|-8735984705001894808',
    'datehash|2024,7,4,0,0,0,0,1,tz:0:|-983908013376108055',
    'hash|2024,11,3,2,59,0,0,0,tz:3600000000|7733922635907705331',
    'datehash|2024,11,3,2,59,0,0,0,tz:3600000000|-7180984855950758992',
    'hash|2024,11,3,1,0,0,0,0,tz:86399999999|3283558792066922803',
    'datehash|2024,11,3,1,0,0,0,0,tz:86399999999|-7180984855950758992',
    'hash|2025,1,1,23,59,0,0,0,tz:3600000000|3482089670246996075',
    'datehash|2025,1,1,23,59,0,0,0,tz:3600000000|-5146627428692204290',
    'hash|2024,3,10,0,0,0,0,1,utc|142721940281828481',
    'datehash|2024,3,10,0,0,0,0,1,utc|7884174645209996658',
    'hash|2024,3,10,2,0,0,123456,0,later|-1112713286155985882',
    'datehash|2024,3,10,2,0,0,123456,0,later|7884174645209996658',
    'hash|2024,3,31,0,30,0,0,0,tz:86399999999|2685030371220595644',
    'datehash|2024,3,31,0,30,0,0,0,tz:86399999999|-7743508861378392921',
    'hash|2024,7,4,0,59,0,0,0,other|3966677718676834554',
    'datehash|2024,7,4,0,59,0,0,0,other|-983908013376108055',
    'hash|2024,7,4,2,30,5,7000,1,tz:3600000000|1771420307399210963',
    'datehash|2024,7,4,2,30,5,7000,1,tz:3600000000|-983908013376108055',
    'hash|2024,10,6,3,30,5,0,1,Pacific|-2107606992730504876',
    'datehash|2024,10,6,3,30,5,0,1,Pacific|-7875787573260097525',
    'hash|2024,2,29,6,30,5,0,0,badst|-3982262930674516530',
    'datehash|2024,2,29,6,30,5,0,0,badst|7258198328644207850',
    'hash|2024,3,31,6,30,0,0,1,later|-3771462031422991089',
    'datehash|2024,3,31,6,30,0,0,1,later|-7743508861378392921',
    'hash|2025,1,1,2,30,0,0,1,Same|4985959044715138828',
    'datehash|2025,1,1,2,30,0,0,1,Same|-5146627428692204290',
    'hash|2024,2,29,1,0,0,123456,0,tz:0:|7124611238811648698',
    'datehash|2024,2,29,1,0,0,123456,0,tz:0:|7258198328644207850',
    'hash|2024,11,3,12,0,0,123456,0,bare|!a tzinfo subclass must implem' +
    'ent utcoffset()',
    'datehash|2024,11,3,12,0,0,123456,0,bare|-7180984855950758992',
    'hash|2025,1,1,12,0,5,7000,1,most|8932665493822924300',
    'datehash|2025,1,1,12,0,5,7000,1,most|-5146627428692204290',
    'hash|2024,4,7,2,0,0,0,1,later|733332326091924257',
    'datehash|2024,4,7,2,0,0,0,1,later|-563222238604100683',
    'hash|2024,3,10,12,30,5,123456,0,bare|!a tzinfo subclass must imple' +
    'ment utcoffset()',
    'datehash|2024,3,10,12,30,5,123456,0,bare|7884174645209996658',
    'hash|2024,3,10,1,30,0,0,1,most|-1339707685799228992',
    'datehash|2024,3,10,1,30,0,0,1,most|7884174645209996658',
    'hash|2024,7,4,1,59,5,123456,0,tz:0:|8942584518662712234',
    'datehash|2024,7,4,1,59,5,123456,0,tz:0:|-983908013376108055',
    'hash|2024,2,29,1,30,5,123456,0,later|890492210652592239',
    'datehash|2024,2,29,1,30,5,123456,0,later|7258198328644207850',
    'hash|2024,3,10,7,30,0,123456,0,East|-4793784254074533551',
    'datehash|2024,3,10,7,30,0,123456,0,East|7884174645209996658',
    'hash|2024,4,7,1,30,5,7000,0,tz:-12345000006:it''s|7265273728774643' +
    '575',
    'datehash|2024,4,7,1,30,5,7000,0,tz:-12345000006:it''s|-56322223860' +
    '4100683',
    'hash|2024,2,29,3,0,0,0,1,tz:0:Z|-7400217594534727419',
    'datehash|2024,2,29,3,0,0,0,1,tz:0:Z|7258198328644207850',
    'hash|2024,3,31,23,0,0,0,0,tz:-86399999999|3112999469777006240',
    'datehash|2024,3,31,23,0,0,0,0,tz:-86399999999|-7743508861378392921',
    'hash|2024,4,7,6,59,0,0,0,badst|6802588517368746786',
    'datehash|2024,4,7,6,59,0,0,0,badst|-563222238604100683',
    'hash|2024,10,27,1,30,0,0,0,NewYork|1498190785031342286',
    'datehash|2024,10,27,1,30,0,0,0,NewYork|4775668985519556459',
    'hash|2024,3,10,0,0,0,123456,1,tz:3600000000|-2366987444511782299',
    'datehash|2024,3,10,0,0,0,123456,1,tz:3600000000|788417464520999665' +
    '8',
    'hash|2024,11,3,2,59,0,0,0,Pacific|2053502753614749807',
    'datehash|2024,11,3,2,59,0,0,0,Pacific|-7180984855950758992',
    'hash|2025,1,1,7,59,0,123456,0,bare|!a tzinfo subclass must impleme' +
    'nt utcoffset()',
    'datehash|2025,1,1,7,59,0,123456,0,bare|-5146627428692204290',
    'hash|2024,3,10,1,0,0,123456,1,tz:3600000000:CET|-85889393456433015' +
    '07',
    'datehash|2024,3,10,1,0,0,123456,1,tz:3600000000:CET|78841746452099' +
    '96658',
    'hash|2024,11,3,2,59,5,0,1,tz:3600000000:CET|7406877523714015442',
    'datehash|2024,11,3,2,59,5,0,1,tz:3600000000:CET|-71809848559507589' +
    '92',
    'hash|2025,1,1,0,0,5,0,1,tz:20700000000|351323216443045999',
    'datehash|2025,1,1,0,0,5,0,1,tz:20700000000|-5146627428692204290',
    'hash|2024,11,3,6,0,0,0,1,tz:20700000000|5930629658443207568',
    'datehash|2024,11,3,6,0,0,0,1,tz:20700000000|-7180984855950758992',
    'hash|2024,4,7,2,30,0,0,1,NewYork|-1233434987387125228',
    'datehash|2024,4,7,2,30,0,0,1,NewYork|-563222238604100683',
    'hash|2024,10,27,2,0,0,0,1,dstnone|-1835420328444972131',
    'datehash|2024,10,27,2,0,0,0,1,dstnone|4775668985519556459',
    'hash|2024,10,6,3,30,5,7000,0,none|1709495032143604614',
    'datehash|2024,10,6,3,30,5,7000,0,none|-7875787573260097525',
    'hash|2024,7,4,2,0,0,0,1,summer|-8735984705001894808',
    'datehash|2024,7,4,2,0,0,0,1,summer|-983908013376108055',
    'hash|2024,10,27,1,0,0,0,1,NewYork|8307285744967704630',
    'datehash|2024,10,27,1,0,0,0,1,NewYork|4775668985519556459',
    'hash|2024,10,6,2,59,0,0,1,most|-6878787533727632964',
    'datehash|2024,10,6,2,59,0,0,1,most|-7875787573260097525',
    'hash|2024,10,6,6,30,0,7000,1,Lord|4923656827251963567',
    'datehash|2024,10,6,6,30,0,7000,1,Lord|-7875787573260097525',
    'hash|2024,2,29,2,0,0,0,0,London|6217972325337997269',
    'datehash|2024,2,29,2,0,0,0,0,London|7258198328644207850',
    'hash|2024,10,6,23,30,0,0,0,utc|-3048850887224916452',
    'datehash|2024,10,6,23,30,0,0,0,utc|-7875787573260097525',
    'hash|2024,7,4,3,59,5,0,0,tz:86399999999|-13999463390586993',
    'datehash|2024,7,4,3,59,5,0,0,tz:86399999999|-983908013376108055',
    'hash|2024,3,31,2,30,5,7000,0,bare|!a tzinfo subclass must implemen' +
    't utcoffset()',
    'datehash|2024,3,31,2,30,5,7000,0,bare|-7743508861378392921',
    'hash|2024,2,29,3,59,5,7000,1,tz:3600000000:CET|584081570977600736',
    'datehash|2024,2,29,3,59,5,7000,1,tz:3600000000:CET|725819832864420' +
    '7850',
    'hash|2024,7,4,7,0,5,0,1,summer|6337192787251014161',
    'datehash|2024,7,4,7,0,5,0,1,summer|-983908013376108055',
    'hash|2024,10,6,1,59,0,0,1,-|7624863390416341984',
    'datehash|2024,10,6,1,59,0,0,1,-|-7875787573260097525',
    'hash|2024,11,3,2,30,0,7000,1,tz:-86399999999|1140257835055785572',
    'datehash|2024,11,3,2,30,0,7000,1,tz:-86399999999|-7180984855950758' +
    '992',
    'hash|2024,3,10,3,30,0,0,1,Same|-3541097903300834591',
    'datehash|2024,3,10,3,30,0,0,1,Same|7884174645209996658',
    'hash|2024,7,4,3,0,0,0,0,dstnone|-829561874662120383',
    'datehash|2024,7,4,3,0,0,0,0,dstnone|-983908013376108055',
    'hash|2024,11,3,0,59,0,0,1,flip|-2741418452991811277',
    'datehash|2024,11,3,0,59,0,0,1,flip|-7180984855950758992',
    'hash|2024,3,10,12,30,5,123456,1,dstnone|7166377132436410305',
    'datehash|2024,3,10,12,30,5,123456,1,dstnone|7884174645209996658',
    'hash|2025,1,1,23,0,0,0,1,tz:0|7496338335497263325',
    'datehash|2025,1,1,23,0,0,0,1,tz:0|-5146627428692204290',
    'hash|2024,10,27,6,59,0,7000,0,Lord|4869065419741292802',
    'datehash|2024,10,27,6,59,0,7000,0,Lord|4775668985519556459',
    'hash|2024,3,31,1,0,0,123456,1,utc|7008367025869484250',
    'datehash|2024,3,31,1,0,0,123456,1,utc|-7743508861378392921',
    'hash|2024,11,3,2,0,0,123456,0,-|-5080294543975651334',
    'datehash|2024,11,3,2,0,0,123456,0,-|-7180984855950758992',
    'hash|2024,10,6,23,59,0,7000,1,tz:3600000000|-4135072258220162467',
    'datehash|2024,10,6,23,59,0,7000,1,tz:3600000000|-78757875732600975' +
    '25',
    'hash|2024,4,7,2,0,0,0,0,most|-2747211820708177440',
    'datehash|2024,4,7,2,0,0,0,0,most|-563222238604100683',
    'hash|2025,1,1,3,0,0,123456,0,minus|!offset must be a timedelta str' +
    'ictly between -timedelta(hours=24) and timedelta(hours=24).',
    'datehash|2025,1,1,3,0,0,123456,0,minus|-5146627428692204290',
    'hash|2024,11,3,7,30,0,7000,1,NewYork|-1055144542511693117',
    'datehash|2024,11,3,7,30,0,7000,1,NewYork|-7180984855950758992',
    'hash|2024,3,10,1,0,0,123456,1,none|-7116888793821340292',
    'datehash|2024,3,10,1,0,0,123456,1,none|7884174645209996658',
    'hash|2024,4,7,7,0,5,7000,0,NewYork|-6506294034770209937',
    'datehash|2024,4,7,7,0,5,7000,0,NewYork|-563222238604100683',
    'hash|2025,1,1,1,30,0,123456,0,tz:20700000000|6662224832987742669',
    'datehash|2025,1,1,1,30,0,123456,0,tz:20700000000|-5146627428692204' +
    '290',
    'hash|2024,3,10,2,30,5,0,1,NewYork|-5645382440125831259',
    'datehash|2024,3,10,2,30,5,0,1,NewYork|7884174645209996658',
    'hash|2024,3,31,12,30,0,0,0,none|-6847954986130090439',
    'datehash|2024,3,31,12,30,0,0,0,none|-7743508861378392921',
    'hash|2024,3,31,2,0,0,123456,1,bare|!a tzinfo subclass must impleme' +
    'nt utcoffset()',
    'datehash|2024,3,31,2,0,0,123456,1,bare|-7743508861378392921',
    'hash|2024,2,29,12,59,0,0,0,none|-3186635161010524354',
    'datehash|2024,2,29,12,59,0,0,0,none|7258198328644207850',
    'hash|2024,10,6,1,59,0,7000,1,other|8515123425267761350',
    'datehash|2024,10,6,1,59,0,7000,1,other|-7875787573260097525',
    'hash|2024,4,7,0,59,0,7000,0,other|5569192757337894374',
    'datehash|2024,4,7,0,59,0,7000,0,other|-563222238604100683',
    'hash|2024,2,29,3,59,0,7000,0,Lord|3592431536052045166',
    'datehash|2024,2,29,3,59,0,7000,0,Lord|7258198328644207850',
    'hash|2024,7,4,6,0,0,0,1,-|-2643785161044677630',
    'datehash|2024,7,4,6,0,0,0,1,-|-983908013376108055',
    'hash|2024,10,6,1,59,5,0,1,tz:0:Z|-1580391148357306857',
    'datehash|2024,10,6,1,59,5,0,1,tz:0:Z|-7875787573260097525',
    'hash|2025,1,1,12,30,5,0,0,East|9136060536782622921',
    'datehash|2025,1,1,12,30,5,0,0,East|-5146627428692204290',
    'hash|2025,1,1,7,0,0,0,1,tz:0:Z|1699789945275635526',
    'datehash|2025,1,1,7,0,0,0,1,tz:0:Z|-5146627428692204290',
    'hash|2024,4,7,1,30,5,0,1,tz:0|-6402807746038127976',
    'datehash|2024,4,7,1,30,5,0,1,tz:0|-563222238604100683',
    'hash|2025,1,1,3,59,5,0,1,bare|!a tzinfo subclass must implement ut' +
    'coffset()',
    'datehash|2025,1,1,3,59,5,0,1,bare|-5146627428692204290',
    'hash|2025,1,1,2,59,0,0,0,plus|-6507228981500500110',
    'datehash|2025,1,1,2,59,0,0,0,plus|-5146627428692204290',
    'hash|2024,7,4,12,0,0,0,1,minus|!offset must be a timedelta strictl' +
    'y between -timedelta(hours=24) and timedelta(hours=24).',
    'datehash|2024,7,4,12,0,0,0,1,minus|-983908013376108055',
    'hash|2024,7,4,1,0,0,0,1,other|-4306280114777531941',
    'datehash|2024,7,4,1,0,0,0,1,other|-983908013376108055',
    'hash|2024,3,10,1,59,0,7000,0,Same|-4214696218063130614',
    'datehash|2024,3,10,1,59,0,7000,0,Same|7884174645209996658',
    'hash|2024,4,7,0,30,0,123456,0,tz:-86399999999|-1038845903551329599',
    'datehash|2024,4,7,0,30,0,123456,0,tz:-86399999999|-563222238604100' +
    '683',
    'hash|2024,3,31,0,0,0,123456,1,summer|5323896096661229033',
    'datehash|2024,3,31,0,0,0,123456,1,summer|-7743508861378392921',
    'hash|2024,7,4,7,0,5,0,0,other|-5030940396928322260',
    'datehash|2024,7,4,7,0,5,0,0,other|-983908013376108055',
    'hash|2024,11,3,0,30,5,0,1,bare|!a tzinfo subclass must implement u' +
    'tcoffset()',
    'datehash|2024,11,3,0,30,5,0,1,bare|-7180984855950758992',
    'hash|2024,2,29,2,59,0,0,0,tz:-12345000006:it''s|480246506588566341' +
    '7',
    'datehash|2024,2,29,2,59,0,0,0,tz:-12345000006:it''s|72581983286442' +
    '07850',
    'hash|2024,10,27,3,30,5,0,0,London|-6735277157502122028',
    'datehash|2024,10,27,3,30,5,0,0,London|4775668985519556459',
    'hash|1,1,1,0,0,0,0,0,-|6974783488857104212',
    'hash|9999,12,31,23,59,59,999999,0,tz:-86399999999|6545214319070768' +
    '77',
    'thash|7,30,0,0,0,Pacific|-2830663211614552247',
    'thash|20,30,0,5000,0,most|7481445461716970794',
    'thash|12,30,59,0,0,tz:3600000000:CET|-6032664785298670283',
    'thash|17,0,59,0,1,NewYork|-907902948331337786',
    'thash|5,0,0,0,0,none|4949972843758109059',
    'thash|17,30,0,0,1,plus|4408628519174268897',
    'thash|11,0,0,5000,1,summer|6834235075647524028',
    'thash|18,30,0,0,1,tz:0|-5894758395497013813',
    'thash|12,30,0,0,0,tz:3600000000|-196764798584549481',
    'thash|18,0,0,5000,0,tz:3600000000:CET|8612467538222375321',
    'thash|1,30,59,5000,1,dstnone|8187471504207357192',
    'thash|17,0,59,0,0,tz:0:|6048954591947463720',
    'thash|5,30,59,0,0,Pacific|1873758045041104142',
    'thash|20,30,0,0,0,other|8506278335084927633',
    'thash|20,30,59,5000,0,bare|!a tzinfo subclass must implement utcof' +
    'fset()',
    'thash|8,30,0,0,1,plus|2200199285746958804',
    'thash|18,30,0,0,1,day|!offset must be a timedelta strictly between' +
    ' -timedelta(hours=24) and timedelta(hours=24).',
    'thash|2,30,59,5000,0,East|7377233278017306770',
    'thash|6,30,0,5000,0,tz:-86399999999|3568578185001032866',
    'thash|21,30,0,0,1,Lord|-7028422435595754309',
    'thash|6,0,0,0,0,minus|!offset must be a timedelta strictly between' +
    ' -timedelta(hours=24) and timedelta(hours=24).',
    'thash|19,0,0,0,0,tz:3600000000|914336564439348531',
    'thash|17,30,0,5000,0,tz:0:Z|1803372578286012977',
    'thash|21,0,0,0,0,tz:20700000000|1239993175765356212',
    'thash|13,30,59,5000,0,tz:-12345000006:it''s|8261671029375741984',
    'thash|11,0,0,0,0,-|-2714725230272281473',
    'thash|9,30,0,0,0,later|-1531026997686456043',
    'thash|18,0,0,0,0,plus|4645562847872763378',
    'thash|13,30,59,5000,1,tz:3600000000:CET|-6227183149234931987',
    'thash|9,30,59,0,0,tz:0:|109299075086738780',
    'thash|7,0,0,0,0,dstnone|7440142102161372093',
    'thash|2,30,0,5000,1,Rule|6167103976096570747',
    'thash|20,0,0,5000,0,NewYork|2549159919297502876',
    'thash|2,0,59,5000,1,plus|8187471504207357192',
    'thash|10,30,0,0,0,utc|6375395832653318382',
    'thash|16,30,0,0,1,other|1599041378609810620',
    'thash|7,30,0,5000,1,tz:3600000000|5736907205244111947',
    'thash|13,0,59,0,0,bare|!a tzinfo subclass must implement utcoffset' +
    '()',
    'thash|12,30,0,0,0,London|6902039530441148457',
    'thash|18,0,0,0,0,day|!offset must be a timedelta strictly between ' +
    '-timedelta(hours=24) and timedelta(hours=24).',
    'thash|1,30,0,5000,0,London|8922848602101507305',
    'thash|9,0,59,5000,1,tz:-12345000006:it''s|-7788108960002301347',
    'thash|3,30,0,0,1,NewYork|-250519183941221808',
    'thash|17,30,59,0,1,tz:0:Z|-760140367988898624',
    'thash|21,30,59,5000,1,tz:-12345000006:it''s|-6754554327974104177',
    'thash|5,0,0,0,1,other|-863895898135502762',
    'thash|8,0,59,5000,0,Pacific|2346370780655795719',
    'thash|15,0,59,0,1,NewYork|-6597481428771042807',
    'thash|7,0,0,5000,1,NewYork|-7474436418801336060',
    'thash|16,0,0,0,1,tz:0:|4408628519174268897',
    'thash|19,0,0,0,1,flip|914336564439348531',
    'thash|4,0,0,5000,1,tz:3600000000:CET|-3326044712384661541',
    'thash|10,30,0,0,0,tz:0|6375395832653318382',
    'thash|19,30,59,5000,0,tz:0:Z|-1367281788158110320',
    'thash|21,0,0,0,1,later|931910279058857339',
    'thash|4,0,59,0,1,tz:-86399999999|-3292714872873007089',
    'thash|19,30,59,5000,0,none|-247663906886498091',
    'thash|0,0,59,0,1,London|-2724878841324678351',
    'thash|3,30,59,0,1,tz:-12345000006:it''s|-8708492181088960532',
    'thash|22,0,0,0,1,Rule|4775052051651512786',
    'thash|6,30,59,0,1,minus|!offset must be a timedelta strictly betwe' +
    'en -timedelta(hours=24) and timedelta(hours=24).',
    'thash|5,0,59,0,0,-|3941098469495591032',
    'thash|9,0,0,0,0,flip|-8770318728475277187',
    'thash|12,0,0,0,0,utc|7042526932204271663',
    'thash|1,30,0,0,1,most|-3379335489257681029',
    'thash|11,0,59,5000,1,tz:-86399999999|7225826886768144352',
    'thash|17,30,0,5000,1,tz:0:|1803372578286012977',
    'thash|9,0,59,0,1,none|-1957431057787384833',
    'thash|0,0,0,5000,0,Pacific|2005680921810697100',
    'thash|3,30,59,0,1,utc|506914245043839210',
    'thash|2,30,0,0,0,Lord|5303866912427830122',
    'thash|20,0,59,0,1,-|-6366052287092663959',
    'thash|1,0,0,0,0,other|7440142102161372093',
    'thash|8,0,0,5000,0,Same|6784079760132656850',
    'thash|2,30,59,0,1,tz:86399999999|264984686629199187',
    'thash|17,0,59,5000,0,badst|2346370780655795719',
    'thash|17,0,0,0,1,none|7857409810381124287',
    'thash|13,0,59,5000,1,dstnone|-2065760094949058340',
    'thash|13,0,59,0,1,East|-4921563422274772271',
    'thash|20,0,0,0,1,tz:3600000000:CET|1344533335291807331',
    'thash|6,0,0,0,0,NewYork|8711001445956827974',
    'thash|4,30,59,5000,0,tz:-12345000006:it''s|6896061623033840683',
    'thash|6,30,0,0,0,tz:20700000000|508933268079049822',
    'thash|7,30,59,0,0,Rule|-5602468014446211483',
    'thash|3,30,59,5000,0,-|-1633959209433663238',
    'thash|15,30,0,0,0,day|!offset must be a timedelta strictly between' +
    ' -timedelta(hours=24) and timedelta(hours=24).',
    'thash|21,30,59,5000,1,-|4592531651007563294',
    'thash|11,0,0,0,1,Pacific|1344533335291807331',
    'thash|16,0,59,0,1,day|!offset must be a timedelta strictly between' +
    ' -timedelta(hours=24) and timedelta(hours=24).',
    'thash|20,30,0,5000,0,flip|4468618198556010482',
    'thash|19,0,0,5000,1,day|!offset must be a timedelta strictly betwe' +
    'en -timedelta(hours=24) and timedelta(hours=24).',
    'thash|12,0,59,5000,0,tz:0|-2065760094949058340',
    'thash|22,0,0,5000,0,tz:-12345000006:it''s|6320637389528837769',
    'thash|7,0,59,0,1,tz:-86399999999|-6356810056755468655',
    'thash|6,0,0,0,0,Pacific|-3497794311165505528',
    'thash|1,30,59,0,1,tz:-86399999999|-4390042743276419170',
    'thash|12,30,59,0,0,NewYork|-9130125807769496727',
    'thash|0,30,0,5000,0,tz:86399999999|8970461493289519851',
    'thash|0,30,0,0,0,dstnone|3675488653023451179',
    'thash|12,30,59,5000,1,-|3145737157114913191',
    'dhash|999999999,-42211,999999|8297343810942048633',
    'dhash|999999999,-3778,-5|5019894624846327127',
    'dhash|1,67520,0|-714310310246894000',
    'dhash|999999999,-65040,1|6810677200956148160',
    'dhash|0,22349,0|-6898123943872979180',
    'dhash|12345,55817,999999|-1937811026815089668',
    'dhash|999999999,-6575,-5|-4699528108571627860',
    'dhash|-1,-11787,1|-8586204366757705368',
    'dhash|0,67950,-5|-4501280494176672066',
    'dhash|-1,48590,999999|-7453104225909046620',
    'dhash|999999999,74679,1|7113288251010226379',
    'dhash|-1,15223,0|-4606456196740158196',
    'dhash|-999999999,2035,1|7543488306001707201',
    'dhash|-999999999,-67078,1|!days=-1000000000; must have magnitude <' +
    '= 999999999',
    'dhash|0,49426,0|1659322201701770698',
    'dhash|0,71051,-5|-4514030214811361737',
    'dhash|1,-15734,0|5599151822357705991',
    'dhash|400,51139,0|-2824115004785449086',
    'dhash|1,63431,-5|8509151035249128671',
    'dhash|-1,60977,999999|2210166421005797794',
    'dhash|1,-72348,0|8021554411543326203',
    'dhash|-1,39513,1|-8293129356327056057',
    'dhash|1,44734,0|3064117865664258502',
    'dhash|-1,35820,999999|1521058208738183725',
    'dhash|999999999,-47360,-5|4515683450043695004',
    'dhash|0,-64871,0|2845339870025039363',
    'dhash|-1,-80232,0|-6136118449341205070',
    'dhash|-999999999,-53543,-5|!days=-1000000000; must have magnitude ' +
    '<= 999999999',
    'dhash|12345,70601,999999|-7199456294437861270',
    'dhash|-1,-56861,0|659733315109504454',
    'dhash|0,17271,0|-3662995282519605072',
    'dhash|0,63742,-5|1034314550629971357',
    'dhash|0,6921,999999|-6232802975231275448',
    'dhash|400,31168,0|680682446262252527',
    'dhash|-999999999,71058,0|-5336900313913739796',
    'dhash|-1,-12148,-5|-6321690532707618751',
    'dhash|-1,-70169,-5|-7139275422372838856',
    'dhash|1,-14635,-5|-3417849222391059704',
    'dhash|12345,51373,999999|959212614765582740',
    'dhash|12345,11088,1|-5172628358428922124',
    'dhash|400,53343,-5|-8488582023133202191',
    'dhash|0,37764,-5|-91040518782796226',
    'dhash|0,63551,999999|-5456331836300449364',
    'dhash|0,-56330,999999|596453628861362046',
    'dhash|1,-118,0|-8476932234252455439',
    'dhash|400,53891,1|-3422112679368622551',
    'dhash|12345,-18319,-5|-8771722373232506123',
    'dhash|999999999,-72347,-5|5568422774033083292',
    'dhash|1,-22021,1|6670365623289931948',
    'dhash|400,88249,0|-1593439229828941972',
    'dhash|-1,10418,0|7712741987844284325',
    'dhash|-1,37783,0|1099058486178018036',
    'dhash|0,-16139,0|7886577884563475502',
    'dhash|0,33237,1|1313241396002734066',
    'dhash|1,37559,0|-2508135519856692409',
    'dhash|12345,-9113,999999|-5408051997624489435',
    'dhash|-1,82332,1|2913777499819776713',
    'dhash|0,57239,999999|3904361746593472147',
    'dhash|0,76205,-5|2975829186556406875',
    'dhash|-1,23422,-5|-1015820214385930346',
    'dhash|-1,7628,-5|4429344994605096737',
    'dhash|0,32774,999999|-6252268823228541433',
    'dhash|1,-49712,1|8114596456590723836',
    'dhash|-1,-69705,-5|-1330378862682277296',
    'dhash|400,56947,-5|-5948372517734187587',
    'dhash|12345,77758,-5|-1586856378156632486',
    'dhash|1,-14837,999999|-5056167346173305211',
    'dhash|999999999,27275,1|6328449227111795041',
    'dhash|999999999,-14067,0|1948005753720151941',
    'dhash|0,-1597,999999|7301371924986380261',
    'dhash|-999999999,-573,0|!days=-1000000000; must have magnitude <= ' +
    '999999999',
    'dhash|12345,-74827,-5|-1506056504420875183',
    'dhash|12345,-47629,1|527689657069307041',
    'dhash|999999999,-49942,1|2074086052230001131',
    'dhash|-1,28659,1|8168669817796102039',
    'dhash|12345,26680,999999|6079000962188530231',
    'dhash|-1,73719,999999|4801508033962494054',
    'dhash|999999999,62603,0|6699322274136212806',
    'dhash|999999999,58921,999999|6768107547080581008',
    'dhash|1,-36912,-5|-693384606465547301',
    'dhash|-1,-1977,999999|-2009255176599478587',
    'dhash|-1,19761,0|-7260943221619139542',
    'dhash|-999999999,39834,-5|-7431580549023509765',
    'dhash|400,48600,-5|-1856570626960447103',
    'dhash|-999999999,54321,1|4297059361296593045',
    'dhash|0,24126,1|-2120656787302024254',
    'dhash|0,-1565,-5|-4675506536304696711',
    'dhash|400,-49874,-5|1012276384570224624',
    'dhash|-999999999,-61435,-5|!days=-1000000000; must have magnitude ' +
    '<= 999999999',
    'dhash|400,-87082,1|5000569417207467763',
    'dhash|999999999,-89339,-5|8513090734567947817',
    'dhash|-999999999,26470,0|807106683638277332',
    'dhash|0,62424,999999|-3084099056879054797',
    'dhash|0,-47556,-5|-8903915150219215972',
    'dhash|1,63520,1|-878132785787903924',
    'dhash|12345,89078,-5|-5843427775849252883',
    'dhash|400,72982,-5|-2525380134796122501',
    'dhash|12345,56524,0|1998765588159326758',
    'dhash|400,-51667,1|3189371295584076149',
    'dhash|1,-55718,0|270320531095833224',
    'zpickle|utc|0|636461746574696d650a74696d657a6f6e650a70300a28636461' +
    '746574696d650a74696d6564656c74610a70310a2849300a49300a49300a747032' +
    '0a5270330a7470340a5270350a2e',
    'zpickle|utc|1|636461746574696d650a74696d657a6f6e650a71002863646174' +
    '6574696d650a74696d6564656c74610a7101284b004b004b007471025271037471' +
    '045271052e',
    'zpickle|utc|2|8002636461746574696d650a74696d657a6f6e650a7100636461' +
    '746574696d650a74696d6564656c74610a71014b004b004b008771025271038571' +
    '045271052e',
    'zpickle|utc|3|8003636461746574696d650a74696d657a6f6e650a7100636461' +
    '746574696d650a74696d6564656c74610a71014b004b004b008771025271038571' +
    '045271052e',
    'zpickle|utc|4|80049537000000000000008c086461746574696d65948c087469' +
    '6d657a6f6e6594939468008c0974696d6564656c74619493944b004b004b008794' +
    '5294859452942e',
    'zpickle|utc|5|80059537000000000000008c086461746574696d65948c087469' +
    '6d657a6f6e6594939468008c0974696d6564656c74619493944b004b004b008794' +
    '5294859452942e',
    'zpickle|tz:0|0|636461746574696d650a74696d657a6f6e650a70300a2863646' +
    '1746574696d650a74696d6564656c74610a70310a2849300a49300a49300a74703' +
    '20a5270330a7470340a5270350a2e',
    'zpickle|tz:0|1|636461746574696d650a74696d657a6f6e650a7100286364617' +
    '46574696d650a74696d6564656c74610a7101284b004b004b00747102527103747' +
    '1045271052e',
    'zpickle|tz:0|2|8002636461746574696d650a74696d657a6f6e650a710063646' +
    '1746574696d650a74696d6564656c74610a71014b004b004b00877102527103857' +
    '1045271052e',
    'zpickle|tz:0|3|8003636461746574696d650a74696d657a6f6e650a710063646' +
    '1746574696d650a74696d6564656c74610a71014b004b004b00877102527103857' +
    '1045271052e',
    'zpickle|tz:0|4|80049537000000000000008c086461746574696d65948c08746' +
    '96d657a6f6e6594939468008c0974696d6564656c74619493944b004b004b00879' +
    '45294859452942e',
    'zpickle|tz:0|5|80059537000000000000008c086461746574696d65948c08746' +
    '96d657a6f6e6594939468008c0974696d6564656c74619493944b004b004b00879' +
    '45294859452942e',
    'zpickle|tz:3600000000|0|636461746574696d650a74696d657a6f6e650a7030' +
    '0a28636461746574696d650a74696d6564656c74610a70310a2849300a49333630' +
    '300a49300a7470320a5270330a7470340a5270350a2e',
    'zpickle|tz:3600000000|1|636461746574696d650a74696d657a6f6e650a7100' +
    '28636461746574696d650a74696d6564656c74610a7101284b004d100e4b007471' +
    '025271037471045271052e',
    'zpickle|tz:3600000000|2|8002636461746574696d650a74696d657a6f6e650a' +
    '7100636461746574696d650a74696d6564656c74610a71014b004d100e4b008771' +
    '025271038571045271052e',
    'zpickle|tz:3600000000|3|8003636461746574696d650a74696d657a6f6e650a' +
    '7100636461746574696d650a74696d6564656c74610a71014b004d100e4b008771' +
    '025271038571045271052e',
    'zpickle|tz:3600000000|4|80049538000000000000008c086461746574696d65' +
    '948c0874696d657a6f6e6594939468008c0974696d6564656c74619493944b004d' +
    '100e4b0087945294859452942e',
    'zpickle|tz:3600000000|5|80059538000000000000008c086461746574696d65' +
    '948c0874696d657a6f6e6594939468008c0974696d6564656c74619493944b004d' +
    '100e4b0087945294859452942e',
    'zpickle|tz:3600000000:CET|0|636461746574696d650a74696d657a6f6e650a' +
    '70300a28636461746574696d650a74696d6564656c74610a70310a2849300a4933' +
    '3630300a49300a7470320a5270330a564345540a70340a7470350a5270360a2e',
    'zpickle|tz:3600000000:CET|1|636461746574696d650a74696d657a6f6e650a' +
    '710028636461746574696d650a74696d6564656c74610a7101284b004d100e4b00' +
    '747102527103580300000043455471047471055271062e',
    'zpickle|tz:3600000000:CET|2|8002636461746574696d650a74696d657a6f6e' +
    '650a7100636461746574696d650a74696d6564656c74610a71014b004d100e4b00' +
    '877102527103580300000043455471048671055271062e',
    'zpickle|tz:3600000000:CET|3|8003636461746574696d650a74696d657a6f6e' +
    '650a7100636461746574696d650a74696d6564656c74610a71014b004d100e4b00' +
    '877102527103580300000043455471048671055271062e',
    'zpickle|tz:3600000000:CET|4|8004953e000000000000008c08646174657469' +
    '6d65948c0874696d657a6f6e6594939468008c0974696d6564656c74619493944b' +
    '004d100e4b00879452948c0343455494869452942e',
    'zpickle|tz:3600000000:CET|5|8005953e000000000000008c08646174657469' +
    '6d65948c0874696d657a6f6e6594939468008c0974696d6564656c74619493944b' +
    '004d100e4b00879452948c0343455494869452942e',
    'zpickle|tz:0:Z|0|636461746574696d650a74696d657a6f6e650a70300a28636' +
    '461746574696d650a74696d6564656c74610a70310a2849300a49300a49300a747' +
    '0320a5270330a565a0a70340a7470350a5270360a2e',
    'zpickle|tz:0:Z|1|636461746574696d650a74696d657a6f6e650a71002863646' +
    '1746574696d650a74696d6564656c74610a7101284b004b004b007471025271035' +
    '8010000005a71047471055271062e',
    'zpickle|tz:0:Z|2|8002636461746574696d650a74696d657a6f6e650a7100636' +
    '461746574696d650a74696d6564656c74610a71014b004b004b008771025271035' +
    '8010000005a71048671055271062e',
    'zpickle|tz:0:Z|3|8003636461746574696d650a74696d657a6f6e650a7100636' +
    '461746574696d650a74696d6564656c74610a71014b004b004b008771025271035' +
    '8010000005a71048671055271062e',
    'zpickle|tz:0:Z|4|8004953b000000000000008c086461746574696d65948c087' +
    '4696d657a6f6e6594939468008c0974696d6564656c74619493944b004b004b008' +
    '79452948c015a94869452942e',
    'zpickle|tz:0:Z|5|8005953b000000000000008c086461746574696d65948c087' +
    '4696d657a6f6e6594939468008c0974696d6564656c74619493944b004b004b008' +
    '79452948c015a94869452942e',
    'zpickle|tz:-12345000006:it''s|0|636461746574696d650a74696d657a6f6e' +
    '650a70300a28636461746574696d650a74696d6564656c74610a70310a28492d31' +
    '0a4937343035340a493939393939340a7470320a5270330a56697427730a70340a' +
    '7470350a5270360a2e',
    'zpickle|tz:-12345000006:it''s|1|636461746574696d650a74696d657a6f6e' +
    '650a710028636461746574696d650a74696d6564656c74610a7101284affffffff' +
    '4a462101004a3a420f007471025271035804000000697427737104747105527106' +
    '2e',
    'zpickle|tz:-12345000006:it''s|2|8002636461746574696d650a74696d657a' +
    '6f6e650a7100636461746574696d650a74696d6564656c74610a71014affffffff' +
    '4a462101004a3a420f008771025271035804000000697427737104867105527106' +
    '2e',
    'zpickle|tz:-12345000006:it''s|3|8003636461746574696d650a74696d657a' +
    '6f6e650a7100636461746574696d650a74696d6564656c74610a71014affffffff' +
    '4a462101004a3a420f008771025271035804000000697427737104867105527106' +
    '2e',
    'zpickle|tz:-12345000006:it''s|4|80049547000000000000008c0864617465' +
    '74696d65948c0874696d657a6f6e6594939468008c0974696d6564656c74619493' +
    '944affffffff4a462101004a3a420f00879452948c046974277394869452942e',
    'zpickle|tz:-12345000006:it''s|5|80059547000000000000008c0864617465' +
    '74696d65948c0874696d657a6f6e6594939468008c0974696d6564656c74619493' +
    '944affffffff4a462101004a3a420f00879452948c046974277394869452942e',
    'zpickle|tz:-86399999999|0|636461746574696d650a74696d657a6f6e650a70' +
    '300a28636461746574696d650a74696d6564656c74610a70310a28492d310a4930' +
    '0a49310a7470320a5270330a7470340a5270350a2e',
    'zpickle|tz:-86399999999|1|636461746574696d650a74696d657a6f6e650a71' +
    '0028636461746574696d650a74696d6564656c74610a7101284affffffff4b004b' +
    '017471025271037471045271052e',
    'zpickle|tz:-86399999999|2|8002636461746574696d650a74696d657a6f6e65' +
    '0a7100636461746574696d650a74696d6564656c74610a71014affffffff4b004b' +
    '018771025271038571045271052e',
    'zpickle|tz:-86399999999|3|8003636461746574696d650a74696d657a6f6e65' +
    '0a7100636461746574696d650a74696d6564656c74610a71014affffffff4b004b' +
    '018771025271038571045271052e',
    'zpickle|tz:-86399999999|4|8004953a000000000000008c086461746574696d' +
    '65948c0874696d657a6f6e6594939468008c0974696d6564656c74619493944aff' +
    'ffffff4b004b0187945294859452942e',
    'zpickle|tz:-86399999999|5|8005953a000000000000008c086461746574696d' +
    '65948c0874696d657a6f6e6594939468008c0974696d6564656c74619493944aff' +
    'ffffff4b004b0187945294859452942e',
    'zpickle|tz:86399999999|0|636461746574696d650a74696d657a6f6e650a703' +
    '00a28636461746574696d650a74696d6564656c74610a70310a2849300a4938363' +
    '339390a493939393939390a7470320a5270330a7470340a5270350a2e',
    'zpickle|tz:86399999999|1|636461746574696d650a74696d657a6f6e650a710' +
    '028636461746574696d650a74696d6564656c74610a7101284b004a7f5101004a3' +
    'f420f007471025271037471045271052e',
    'zpickle|tz:86399999999|2|8002636461746574696d650a74696d657a6f6e650' +
    'a7100636461746574696d650a74696d6564656c74610a71014b004a7f5101004a3' +
    'f420f008771025271038571045271052e',
    'zpickle|tz:86399999999|3|8003636461746574696d650a74696d657a6f6e650' +
    'a7100636461746574696d650a74696d6564656c74610a71014b004a7f5101004a3' +
    'f420f008771025271038571045271052e',
    'zpickle|tz:86399999999|4|8004953d000000000000008c086461746574696d6' +
    '5948c0874696d657a6f6e6594939468008c0974696d6564656c74619493944b004' +
    'a7f5101004a3f420f0087945294859452942e',
    'zpickle|tz:86399999999|5|8005953d000000000000008c086461746574696d6' +
    '5948c0874696d657a6f6e6594939468008c0974696d6564656c74619493944b004' +
    'a7f5101004a3f420f0087945294859452942e',
    'zpickle|tz:0:|0|636461746574696d650a74696d657a6f6e650a70300a286364' +
    '61746574696d650a74696d6564656c74610a70310a2849300a49300a49300a7470' +
    '320a5270330a560a70340a7470350a5270360a2e',
    'zpickle|tz:0:|1|636461746574696d650a74696d657a6f6e650a710028636461' +
    '746574696d650a74696d6564656c74610a7101284b004b004b0074710252710358' +
    '0000000071047471055271062e',
    'zpickle|tz:0:|2|8002636461746574696d650a74696d657a6f6e650a71006364' +
    '61746574696d650a74696d6564656c74610a71014b004b004b0087710252710358' +
    '0000000071048671055271062e',
    'zpickle|tz:0:|3|8003636461746574696d650a74696d657a6f6e650a71006364' +
    '61746574696d650a74696d6564656c74610a71014b004b004b0087710252710358' +
    '0000000071048671055271062e',
    'zpickle|tz:0:|4|8004953a000000000000008c086461746574696d65948c0874' +
    '696d657a6f6e6594939468008c0974696d6564656c74619493944b004b004b0087' +
    '9452948c0094869452942e',
    'zpickle|tz:0:|5|8005953a000000000000008c086461746574696d65948c0874' +
    '696d657a6f6e6594939468008c0974696d6564656c74619493944b004b004b0087' +
    '9452948c0094869452942e',
    'zpickle|tz:20700000000|0|636461746574696d650a74696d657a6f6e650a703' +
    '00a28636461746574696d650a74696d6564656c74610a70310a2849300a4932303' +
    '730300a49300a7470320a5270330a7470340a5270350a2e',
    'zpickle|tz:20700000000|1|636461746574696d650a74696d657a6f6e650a710' +
    '028636461746574696d650a74696d6564656c74610a7101284b004ddc504b00747' +
    '1025271037471045271052e',
    'zpickle|tz:20700000000|2|8002636461746574696d650a74696d657a6f6e650' +
    'a7100636461746574696d650a74696d6564656c74610a71014b004ddc504b00877' +
    '1025271038571045271052e',
    'zpickle|tz:20700000000|3|8003636461746574696d650a74696d657a6f6e650' +
    'a7100636461746574696d650a74696d6564656c74610a71014b004ddc504b00877' +
    '1025271038571045271052e',
    'zpickle|tz:20700000000|4|80049538000000000000008c086461746574696d6' +
    '5948c0874696d657a6f6e6594939468008c0974696d6564656c74619493944b004' +
    'ddc504b0087945294859452942e',
    'zpickle|tz:20700000000|5|80059538000000000000008c086461746574696d6' +
    '5948c0874696d657a6f6e6594939468008c0974696d6564656c74619493944b004' +
    'ddc504b0087945294859452942e',
    'zpickle|London|0|!Cannot pickle a ZoneInfo file from a file stream' +
    '.',
    'zpickle|London|1|!Cannot pickle a ZoneInfo file from a file stream' +
    '.',
    'zpickle|London|2|!Cannot pickle a ZoneInfo file from a file stream' +
    '.',
    'zpickle|London|3|!Cannot pickle a ZoneInfo file from a file stream' +
    '.',
    'zpickle|London|4|!Cannot pickle a ZoneInfo file from a file stream' +
    '.',
    'zpickle|London|5|!Cannot pickle a ZoneInfo file from a file stream' +
    '.',
    'zpickle|NewYork|0|!Cannot pickle a ZoneInfo file from a file strea' +
    'm.',
    'zpickle|NewYork|1|!Cannot pickle a ZoneInfo file from a file strea' +
    'm.',
    'zpickle|NewYork|2|!Cannot pickle a ZoneInfo file from a file strea' +
    'm.',
    'zpickle|NewYork|3|!Cannot pickle a ZoneInfo file from a file strea' +
    'm.',
    'zpickle|NewYork|4|!Cannot pickle a ZoneInfo file from a file strea' +
    'm.',
    'zpickle|NewYork|5|!Cannot pickle a ZoneInfo file from a file strea' +
    'm.',
    'zpickle|Lord|0|!Cannot pickle a ZoneInfo file from a file stream.',
    'zpickle|Lord|1|!Cannot pickle a ZoneInfo file from a file stream.',
    'zpickle|Lord|2|!Cannot pickle a ZoneInfo file from a file stream.',
    'zpickle|Lord|3|!Cannot pickle a ZoneInfo file from a file stream.',
    'zpickle|Lord|4|!Cannot pickle a ZoneInfo file from a file stream.',
    'zpickle|Lord|5|!Cannot pickle a ZoneInfo file from a file stream.',
    'zpickle|Same|0|!Cannot pickle a ZoneInfo file from a file stream.',
    'zpickle|Same|1|!Cannot pickle a ZoneInfo file from a file stream.',
    'zpickle|Same|2|!Cannot pickle a ZoneInfo file from a file stream.',
    'zpickle|Same|3|!Cannot pickle a ZoneInfo file from a file stream.',
    'zpickle|Same|4|!Cannot pickle a ZoneInfo file from a file stream.',
    'zpickle|Same|5|!Cannot pickle a ZoneInfo file from a file stream.',
    'pickle|2024,10,6,2,59,0,0,0,tz:0:|0|636461746574696d650a6461746574' +
    '696d650a70300a28635f636f646563730a656e636f64650a70310a285607e85c75' +
    '3030306106023b5c75303030305c75303030305c75303030305c75303030300a70' +
    '320a566c6174696e310a70330a7470340a5270350a636461746574696d650a7469' +
    '6d657a6f6e650a70360a28636461746574696d650a74696d6564656c74610a7037' +
    '0a2849300a49300a49300a7470380a5270390a560a7031300a747031310a527031' +
    '320a747031330a527031340a2e',
    'datepickle|2024,10,6,2,59,0,0,0,tz:0:|0|636461746574696d650a646174' +
    '650a70300a28635f636f646563730a656e636f64650a70310a285607e85c753030' +
    '3061060a70320a566c6174696e310a70330a7470340a5270350a7470360a527037' +
    '0a2e',
    'pickle|2024,10,27,3,30,0,7000,0,London|1|!Cannot pickle a ZoneInfo' +
    ' file from a file stream.',
    'datepickle|2024,10,27,3,30,0,7000,0,London|1|636461746574696d650a6' +
    '46174650a710028635f636f646563730a656e636f64650a710128580500000007c' +
    '3a80a1b710258060000006c6174696e3171037471045271057471065271072e',
    'pickle|2024,10,27,7,30,0,0,0,tz:0:Z|2|8002636461746574696d650a6461' +
    '746574696d650a7100635f636f646563730a656e636f64650a7101580b00000007' +
    'c3a80a1b071e00000000710258060000006c6174696e3171038671045271056364' +
    '61746574696d650a74696d657a6f6e650a7106636461746574696d650a74696d65' +
    '64656c74610a71074b004b004b0087710852710958010000005a710a86710b5271' +
    '0c86710d52710e2e',
    'datepickle|2024,10,27,7,30,0,0,0,tz:0:Z|2|8002636461746574696d650a' +
    '646174650a7100635f636f646563730a656e636f64650a7101580500000007c3a8' +
    '0a1b710258060000006c6174696e3171038671045271058571065271072e',
    'pickle|2024,10,27,2,0,0,7000,1,tz:0:Z|3|8003636461746574696d650a64' +
    '61746574696d650a7100430a07e80a1b020000001b587101636461746574696d65' +
    '0a74696d657a6f6e650a7102636461746574696d650a74696d6564656c74610a71' +
    '034b004b004b0087710452710558010000005a710686710752710886710952710a' +
    '2e',
    'datepickle|2024,10,27,2,0,0,7000,1,tz:0:Z|3|8003636461746574696d65' +
    '0a646174650a7100430407e80a1b71018571025271032e',
    'pickle|2024,7,4,12,30,5,0,1,tz:-12345000006:it''s|4|80049567000000' +
    '000000008c086461746574696d65948c086461746574696d65949394430a07e887' +
    '040c1e050000009468008c0874696d657a6f6e6594939468008c0974696d656465' +
    '6c74619493944affffffff4a462101004a3a420f00879452948c04697427739486' +
    '945294869452942e',
    'datepickle|2024,7,4,12,30,5,0,1,tz:-12345000006:it''s|4|8004952000' +
    '0000000000008c086461746574696d65948c0464617465949394430407e8070494' +
    '859452942e',
    'pickle|2024,7,4,1,30,5,123456,0,tz:86399999999|5|8005955d000000000' +
    '000008c086461746574696d65948c086461746574696d65949394430a07e807040' +
    '11e0501e2409468008c0874696d657a6f6e6594939468008c0974696d6564656c7' +
    '4619493944b004a7f5101004a3f420f008794529485945294869452942e',
    'datepickle|2024,7,4,1,30,5,123456,0,tz:86399999999|5|8005952000000' +
    '0000000008c086461746574696d65948c0464617465949394430407e8070494859' +
    '452942e',
    'pickle|2024,10,27,23,59,0,123456,0,tz:3600000000:CET|0|63646174657' +
    '4696d650a6461746574696d650a70300a28635f636f646563730a656e636f64650' +
    'a70310a285607e85c75303030611b173b5c753030303001e2400a70320a566c617' +
    '4696e310a70330a7470340a5270350a636461746574696d650a74696d657a6f6e6' +
    '50a70360a28636461746574696d650a74696d6564656c74610a70370a2849300a4' +
    '9333630300a49300a7470380a5270390a564345540a7031300a747031310a52703' +
    '1320a747031330a527031340a2e',
    'datepickle|2024,10,27,23,59,0,123456,0,tz:3600000000:CET|0|6364617' +
    '46574696d650a646174650a70300a28635f636f646563730a656e636f64650a703' +
    '10a285607e85c75303030611b0a70320a566c6174696e310a70330a7470340a527' +
    '0350a7470360a5270370a2e',
    'pickle|2024,4,7,12,59,5,0,1,tz:86399999999|1|636461746574696d650a6' +
    '461746574696d650a710028635f636f646563730a656e636f64650a710128580b0' +
    '0000007c3a804070c3b05000000710258060000006c6174696e317103747104527' +
    '105636461746574696d650a74696d657a6f6e650a710628636461746574696d650' +
    'a74696d6564656c74610a7107284b004a7f5101004a3f420f00747108527109747' +
    '10a52710b74710c52710d2e',
    'datepickle|2024,4,7,12,59,5,0,1,tz:86399999999|1|636461746574696d6' +
    '50a646174650a710028635f636f646563730a656e636f64650a710128580500000' +
    '007c3a80407710258060000006c6174696e3171037471045271057471065271072' +
    'e',
    'pickle|2024,3,31,7,30,0,7000,1,tz:3600000000:CET|2|800263646174657' +
    '4696d650a6461746574696d650a7100635f636f646563730a656e636f64650a710' +
    '1580b00000007c3a8031f071e00001b58710258060000006c6174696e317103867' +
    '104527105636461746574696d650a74696d657a6f6e650a7106636461746574696' +
    'd650a74696d6564656c74610a71074b004d100e4b0087710852710958030000004' +
    '34554710a86710b52710c86710d52710e2e',
    'datepickle|2024,3,31,7,30,0,7000,1,tz:3600000000:CET|2|80026364617' +
    '46574696d650a646174650a7100635f636f646563730a656e636f64650a7101580' +
    '500000007c3a8031f710258060000006c6174696e3171038671045271058571065' +
    '271072e',
    'pickle|2024,7,4,7,59,5,7000,0,tz:20700000000|3|8003636461746574696' +
    'd650a6461746574696d650a7100430a07e80704073b05001b58710163646174657' +
    '4696d650a74696d657a6f6e650a7102636461746574696d650a74696d6564656c7' +
    '4610a71034b004ddc504b008771045271058571065271078671085271092e',
    'datepickle|2024,7,4,7,59,5,7000,0,tz:20700000000|3|800363646174657' +
    '4696d650a646174650a7100430407e8070471018571025271032e',
    'pickle|2024,3,10,7,30,0,123456,0,tz:0:|4|8004955a000000000000008c0' +
    '86461746574696d65948c086461746574696d65949394430a07e8030a071e0001e' +
    '2409468008c0874696d657a6f6e6594939468008c0974696d6564656c746194939' +
    '44b004b004b00879452948c009486945294869452942e',
    'datepickle|2024,3,10,7,30,0,123456,0,tz:0:|4|800495200000000000000' +
    '08c086461746574696d65948c0464617465949394430407e8030a94859452942e',
    'pickle|2024,10,27,7,0,0,7000,1,tz:3600000000:CET|5|8005955e0000000' +
    '00000008c086461746574696d65948c086461746574696d65949394430a07e88a1' +
    'b070000001b589468008c0874696d657a6f6e6594939468008c0974696d6564656' +
    'c74619493944b004d100e4b00879452948c034345549486945294869452942e',
    'datepickle|2024,10,27,7,0,0,7000,1,tz:3600000000:CET|5|80059520000' +
    '000000000008c086461746574696d65948c0464617465949394430407e80a1b948' +
    '59452942e',
    'pickle|2024,2,29,3,59,0,0,0,tz:3600000000:CET|0|636461746574696d65' +
    '0a6461746574696d650a70300a28635f636f646563730a656e636f64650a70310a' +
    '285607e8021d033b5c75303030305c75303030305c75303030305c75303030300a' +
    '70320a566c6174696e310a70330a7470340a5270350a636461746574696d650a74' +
    '696d657a6f6e650a70360a28636461746574696d650a74696d6564656c74610a70' +
    '370a2849300a49333630300a49300a7470380a5270390a564345540a7031300a74' +
    '7031310a527031320a747031330a527031340a2e',
    'datepickle|2024,2,29,3,59,0,0,0,tz:3600000000:CET|0|63646174657469' +
    '6d650a646174650a70300a28635f636f646563730a656e636f64650a70310a2856' +
    '07e8021d0a70320a566c6174696e310a70330a7470340a5270350a7470360a5270' +
    '370a2e',
    'pickle|2024,11,3,12,0,0,0,1,tz:0|1|636461746574696d650a64617465746' +
    '96d650a710028635f636f646563730a656e636f64650a710128580b00000007c3a' +
    '80b030c0000000000710258060000006c6174696e3171037471045271056364617' +
    '46574696d650a74696d657a6f6e650a710628636461746574696d650a74696d656' +
    '4656c74610a7107284b004b004b0074710852710974710a52710b74710c52710d2' +
    'e',
    'datepickle|2024,11,3,12,0,0,0,1,tz:0|1|636461746574696d650a6461746' +
    '50a710028635f636f646563730a656e636f64650a710128580500000007c3a80b0' +
    '3710258060000006c6174696e3171037471045271057471065271072e',
    'pickle|2024,10,27,12,30,5,7000,0,tz:20700000000|2|8002636461746574' +
    '696d650a6461746574696d650a7100635f636f646563730a656e636f64650a7101' +
    '580b00000007c3a80a1b0c1e05001b58710258060000006c6174696e3171038671' +
    '04527105636461746574696d650a74696d657a6f6e650a7106636461746574696d' +
    '650a74696d6564656c74610a71074b004ddc504b0087710852710985710a52710b' +
    '86710c52710d2e',
    'datepickle|2024,10,27,12,30,5,7000,0,tz:20700000000|2|800263646174' +
    '6574696d650a646174650a7100635f636f646563730a656e636f64650a71015805' +
    '00000007c3a80a1b710258060000006c6174696e31710386710452710585710652' +
    '71072e',
    'pickle|2024,11,3,2,0,0,7000,1,-|3|8003636461746574696d650a64617465' +
    '74696d650a7100430a07e80b03020000001b5871018571025271032e',
    'datepickle|2024,11,3,2,0,0,7000,1,-|3|8003636461746574696d650a6461' +
    '74650a7100430407e80b0371018571025271032e',
    'pickle|2024,3,31,7,0,0,0,1,tz:20700000000|4|8004955800000000000000' +
    '8c086461746574696d65948c086461746574696d65949394430a07e8831f070000' +
    '0000009468008c0874696d657a6f6e6594939468008c0974696d6564656c746194' +
    '93944b004ddc504b008794529485945294869452942e',
    'datepickle|2024,3,31,7,0,0,0,1,tz:20700000000|4|800495200000000000' +
    '00008c086461746574696d65948c0464617465949394430407e8031f9485945294' +
    '2e',
    'pickle|2025,1,1,1,59,0,7000,0,tz:0|5|80059557000000000000008c08646' +
    '1746574696d65948c086461746574696d65949394430a07e90101013b00001b589' +
    '468008c0874696d657a6f6e6594939468008c0974696d6564656c74619493944b0' +
    '04b004b008794529485945294869452942e',
    'datepickle|2025,1,1,1,59,0,7000,0,tz:0|5|80059520000000000000008c0' +
    '86461746574696d65948c0464617465949394430407e9010194859452942e',
    'pickle|2024,4,7,7,30,0,0,1,tz:-86399999999|0|636461746574696d650a6' +
    '461746574696d650a70300a28635f636f646563730a656e636f64650a70310a285' +
    '607e80407071e5c75303030305c75303030305c75303030305c75303030300a703' +
    '20a566c6174696e310a70330a7470340a5270350a636461746574696d650a74696' +
    'd657a6f6e650a70360a28636461746574696d650a74696d6564656c74610a70370' +
    'a28492d310a49300a49310a7470380a5270390a747031300a527031310a7470313' +
    '20a527031330a2e',
    'datepickle|2024,4,7,7,30,0,0,1,tz:-86399999999|0|636461746574696d6' +
    '50a646174650a70300a28635f636f646563730a656e636f64650a70310a285607e' +
    '804070a70320a566c6174696e310a70330a7470340a5270350a7470360a5270370' +
    'a2e',
    'pickle|2024,10,27,2,30,0,0,0,tz:3600000000|1|636461746574696d650a6' +
    '461746574696d650a710028635f636f646563730a656e636f64650a710128580b0' +
    '0000007c3a80a1b021e00000000710258060000006c6174696e317103747104527' +
    '105636461746574696d650a74696d657a6f6e650a710628636461746574696d650' +
    'a74696d6564656c74610a7107284b004d100e4b0074710852710974710a52710b7' +
    '4710c52710d2e',
    'datepickle|2024,10,27,2,30,0,0,0,tz:3600000000|1|636461746574696d6' +
    '50a646174650a710028635f636f646563730a656e636f64650a710128580500000' +
    '007c3a80a1b710258060000006c6174696e3171037471045271057471065271072' +
    'e',
    'pickle|2024,7,4,1,30,0,0,0,London|2|!Cannot pickle a ZoneInfo file' +
    ' from a file stream.',
    'datepickle|2024,7,4,1,30,0,0,0,London|2|8002636461746574696d650a64' +
    '6174650a7100635f636f646563730a656e636f64650a7101580500000007c3a807' +
    '04710258060000006c6174696e3171038671045271058571065271072e',
    'pickle|2024,10,27,7,59,5,0,1,tz:-12345000006:it''s|3|8003636461746' +
    '574696d650a6461746574696d650a7100430a07e80a1b073b05000000710163646' +
    '1746574696d650a74696d657a6f6e650a7102636461746574696d650a74696d656' +
    '4656c74610a71034affffffff4a462101004a3a420f00877104527105580400000' +
    '069742773710686710752710886710952710a2e',
    'datepickle|2024,10,27,7,59,5,0,1,tz:-12345000006:it''s|3|800363646' +
    '1746574696d650a646174650a7100430407e80a1b71018571025271032e',
    'pickle|2024,10,27,7,59,5,0,0,tz:86399999999|4|8004955d000000000000' +
    '008c086461746574696d65948c086461746574696d65949394430a07e80a1b073b' +
    '050000009468008c0874696d657a6f6e6594939468008c0974696d6564656c7461' +
    '9493944b004a7f5101004a3f420f008794529485945294869452942e',
    'datepickle|2024,10,27,7,59,5,0,0,tz:86399999999|4|8004952000000000' +
    '0000008c086461746574696d65948c0464617465949394430407e80a1b94859452' +
    '942e',
    'pickle|2024,3,10,1,0,0,0,1,tz:20700000000|5|8005955800000000000000' +
    '8c086461746574696d65948c086461746574696d65949394430a07e8830a010000' +
    '0000009468008c0874696d657a6f6e6594939468008c0974696d6564656c746194' +
    '93944b004ddc504b008794529485945294869452942e',
    'datepickle|2024,3,10,1,0,0,0,1,tz:20700000000|5|800595200000000000' +
    '00008c086461746574696d65948c0464617465949394430407e8030a9485945294' +
    '2e',
    'pickle|2024,3,10,1,30,0,0,1,tz:20700000000|0|636461746574696d650a6' +
    '461746574696d650a70300a28635f636f646563730a656e636f64650a70310a285' +
    '607e8035c7530303061011e5c75303030305c75303030305c75303030305c75303' +
    '030300a70320a566c6174696e310a70330a7470340a5270350a636461746574696' +
    'd650a74696d657a6f6e650a70360a28636461746574696d650a74696d6564656c7' +
    '4610a70370a2849300a4932303730300a49300a7470380a5270390a747031300a5' +
    '27031310a747031320a527031330a2e',
    'datepickle|2024,3,10,1,30,0,0,1,tz:20700000000|0|636461746574696d6' +
    '50a646174650a70300a28635f636f646563730a656e636f64650a70310a285607e' +
    '8035c75303030610a70320a566c6174696e310a70330a7470340a5270350a74703' +
    '60a5270370a2e',
    'pickle|2024,10,6,12,0,0,123456,0,tz:86399999999|1|636461746574696d' +
    '650a6461746574696d650a710028635f636f646563730a656e636f64650a710128' +
    '580c00000007c3a80a060c000001c3a240710258060000006c6174696e31710374' +
    '7104527105636461746574696d650a74696d657a6f6e650a710628636461746574' +
    '696d650a74696d6564656c74610a7107284b004a7f5101004a3f420f0074710852' +
    '710974710a52710b74710c52710d2e',
    'datepickle|2024,10,6,12,0,0,123456,0,tz:86399999999|1|636461746574' +
    '696d650a646174650a710028635f636f646563730a656e636f64650a7101285805' +
    '00000007c3a80a06710258060000006c6174696e31710374710452710574710652' +
    '71072e',
    'pickle|2024,10,6,0,59,0,123456,1,tz:3600000000|2|80026364617465746' +
    '96d650a6461746574696d650a7100635f636f646563730a656e636f64650a71015' +
    '80c00000007c3a80a06003b0001c3a240710258060000006c6174696e317103867' +
    '104527105636461746574696d650a74696d657a6f6e650a7106636461746574696' +
    'd650a74696d6564656c74610a71074b004d100e4b0087710852710985710a52710' +
    'b86710c52710d2e',
    'datepickle|2024,10,6,0,59,0,123456,1,tz:3600000000|2|8002636461746' +
    '574696d650a646174650a7100635f636f646563730a656e636f64650a710158050' +
    '0000007c3a80a06710258060000006c6174696e317103867104527105857106527' +
    '1072e',
    'pickle|2024,11,3,2,59,0,7000,1,tz:0:|3|8003636461746574696d650a646' +
    '1746574696d650a7100430a07e80b03023b00001b587101636461746574696d650' +
    'a74696d657a6f6e650a7102636461746574696d650a74696d6564656c74610a710' +
    '34b004b004b008771045271055800000000710686710752710886710952710a2e',
    'datepickle|2024,11,3,2,59,0,7000,1,tz:0:|3|8003636461746574696d650' +
    'a646174650a7100430407e80b0371018571025271032e',
    'pickle|2025,1,1,2,30,0,123456,0,tz:0:|4|8004955a000000000000008c08' +
    '6461746574696d65948c086461746574696d65949394430a07e90101021e0001e2' +
    '409468008c0874696d657a6f6e6594939468008c0974696d6564656c7461949394' +
    '4b004b004b00879452948c009486945294869452942e',
    'datepickle|2025,1,1,2,30,0,123456,0,tz:0:|4|8004952000000000000000' +
    '8c086461746574696d65948c0464617465949394430407e9010194859452942e',
    'pickle|2024,3,31,1,0,5,0,0,tz:3600000000|5|80059558000000000000008' +
    'c086461746574696d65948c086461746574696d65949394430a07e8031f0100050' +
    '000009468008c0874696d657a6f6e6594939468008c0974696d6564656c7461949' +
    '3944b004d100e4b008794529485945294869452942e',
    'datepickle|2024,3,31,1,0,5,0,0,tz:3600000000|5|8005952000000000000' +
    '0008c086461746574696d65948c0464617465949394430407e8031f94859452942' +
    'e',
    'pickle|2024,11,3,12,30,0,7000,0,tz:3600000000|0|636461746574696d65' +
    '0a6461746574696d650a70300a28635f636f646563730a656e636f64650a70310a' +
    '285607e80b030c1e5c75303030305c75303030301b580a70320a566c6174696e31' +
    '0a70330a7470340a5270350a636461746574696d650a74696d657a6f6e650a7036' +
    '0a28636461746574696d650a74696d6564656c74610a70370a2849300a49333630' +
    '300a49300a7470380a5270390a747031300a527031310a747031320a527031330a' +
    '2e',
    'datepickle|2024,11,3,12,30,0,7000,0,tz:3600000000|0|63646174657469' +
    '6d650a646174650a70300a28635f636f646563730a656e636f64650a70310a2856' +
    '07e80b030a70320a566c6174696e310a70330a7470340a5270350a7470360a5270' +
    '370a2e',
    'pickle|2024,3,31,2,0,5,123456,1,tz:86399999999|1|636461746574696d6' +
    '50a6461746574696d650a710028635f636f646563730a656e636f64650a7101285' +
    '80c00000007c3a8031f02000501c3a240710258060000006c6174696e317103747' +
    '104527105636461746574696d650a74696d657a6f6e650a7106286364617465746' +
    '96d650a74696d6564656c74610a7107284b004a7f5101004a3f420f00747108527' +
    '10974710a52710b74710c52710d2e',
    'datepickle|2024,3,31,2,0,5,123456,1,tz:86399999999|1|6364617465746' +
    '96d650a646174650a710028635f636f646563730a656e636f64650a71012858050' +
    '0000007c3a8031f710258060000006c6174696e317103747104527105747106527' +
    '1072e',
    'pickle|2024,4,7,0,59,5,0,1,tz:0:|2|8002636461746574696d650a6461746' +
    '574696d650a7100635f636f646563730a656e636f64650a7101580b00000007c3a' +
    '80407003b05000000710258060000006c6174696e3171038671045271056364617' +
    '46574696d650a74696d657a6f6e650a7106636461746574696d650a74696d65646' +
    '56c74610a71074b004b004b008771085271095800000000710a86710b52710c867' +
    '10d52710e2e',
    'datepickle|2024,4,7,0,59,5,0,1,tz:0:|2|8002636461746574696d650a646' +
    '174650a7100635f636f646563730a656e636f64650a7101580500000007c3a8040' +
    '7710258060000006c6174696e3171038671045271058571065271072e',
    'pickle|2025,1,1,23,59,0,0,0,tz:20700000000|3|8003636461746574696d6' +
    '50a6461746574696d650a7100430a07e90101173b0000000071016364617465746' +
    '96d650a74696d657a6f6e650a7102636461746574696d650a74696d6564656c746' +
    '10a71034b004ddc504b008771045271058571065271078671085271092e',
    'datepickle|2025,1,1,23,59,0,0,0,tz:20700000000|3|80036364617465746' +
    '96d650a646174650a7100430407e9010171018571025271032e',
    'pickle|2024,3,10,1,30,5,123456,0,tz:-86399999999|4|8004955a0000000' +
    '00000008c086461746574696d65948c086461746574696d65949394430a07e8030' +
    'a011e0501e2409468008c0874696d657a6f6e6594939468008c0974696d6564656' +
    'c74619493944affffffff4b004b018794529485945294869452942e',
    'datepickle|2024,3,10,1,30,5,123456,0,tz:-86399999999|4|80049520000' +
    '000000000008c086461746574696d65948c0464617465949394430407e8030a948' +
    '59452942e',
    'pickle|2024,2,29,2,0,0,0,0,tz:20700000000|5|8005955800000000000000' +
    '8c086461746574696d65948c086461746574696d65949394430a07e8021d020000' +
    '0000009468008c0874696d657a6f6e6594939468008c0974696d6564656c746194' +
    '93944b004ddc504b008794529485945294869452942e',
    'datepickle|2024,2,29,2,0,0,0,0,tz:20700000000|5|800595200000000000' +
    '00008c086461746574696d65948c0464617465949394430407e8021d9485945294' +
    '2e',
    'pickle|2024,3,31,2,0,5,0,0,tz:86399999999|0|636461746574696d650a64' +
    '61746574696d650a70300a28635f636f646563730a656e636f64650a70310a2856' +
    '07e8031f025c7530303030055c75303030305c75303030305c75303030300a7032' +
    '0a566c6174696e310a70330a7470340a5270350a636461746574696d650a74696d' +
    '657a6f6e650a70360a28636461746574696d650a74696d6564656c74610a70370a' +
    '2849300a4938363339390a493939393939390a7470380a5270390a747031300a52' +
    '7031310a747031320a527031330a2e',
    'datepickle|2024,3,31,2,0,5,0,0,tz:86399999999|0|636461746574696d65' +
    '0a646174650a70300a28635f636f646563730a656e636f64650a70310a285607e8' +
    '031f0a70320a566c6174696e310a70330a7470340a5270350a7470360a5270370a' +
    '2e',
    'pickle|2024,3,31,12,30,5,7000,0,tz:-12345000006:it''s|1|6364617465' +
    '74696d650a6461746574696d650a710028635f636f646563730a656e636f64650a' +
    '710128580b00000007c3a8031f0c1e05001b58710258060000006c6174696e3171' +
    '03747104527105636461746574696d650a74696d657a6f6e650a71062863646174' +
    '6574696d650a74696d6564656c74610a7107284affffffff4a462101004a3a420f' +
    '00747108527109580400000069742773710a74710b52710c74710d52710e2e',
    'datepickle|2024,3,31,12,30,5,7000,0,tz:-12345000006:it''s|1|636461' +
    '746574696d650a646174650a710028635f636f646563730a656e636f64650a7101' +
    '28580500000007c3a8031f710258060000006c6174696e31710374710452710574' +
    '71065271072e',
    'pickle|2024,7,4,1,30,0,123456,0,tz:0:Z|2|8002636461746574696d650a6' +
    '461746574696d650a7100635f636f646563730a656e636f64650a7101580c00000' +
    '007c3a80704011e0001c3a240710258060000006c6174696e31710386710452710' +
    '5636461746574696d650a74696d657a6f6e650a7106636461746574696d650a746' +
    '96d6564656c74610a71074b004b004b0087710852710958010000005a710a86710' +
    'b52710c86710d52710e2e',
    'datepickle|2024,7,4,1,30,0,123456,0,tz:0:Z|2|8002636461746574696d6' +
    '50a646174650a7100635f636f646563730a656e636f64650a7101580500000007c' +
    '3a80704710258060000006c6174696e3171038671045271058571065271072e',
    'pickle|2024,7,4,1,59,5,7000,0,tz:0:Z|3|8003636461746574696d650a646' +
    '1746574696d650a7100430a07e80704013b05001b587101636461746574696d650' +
    'a74696d657a6f6e650a7102636461746574696d650a74696d6564656c74610a710' +
    '34b004b004b0087710452710558010000005a710686710752710886710952710a2' +
    'e',
    'datepickle|2024,7,4,1,59,5,7000,0,tz:0:Z|3|8003636461746574696d650' +
    'a646174650a7100430407e8070471018571025271032e',
    'pickle|2024,4,7,7,30,5,7000,1,tz:3600000000|4|80049558000000000000' +
    '008c086461746574696d65948c086461746574696d65949394430a07e88407071e' +
    '05001b589468008c0874696d657a6f6e6594939468008c0974696d6564656c7461' +
    '9493944b004d100e4b008794529485945294869452942e',
    'datepickle|2024,4,7,7,30,5,7000,1,tz:3600000000|4|8004952000000000' +
    '0000008c086461746574696d65948c0464617465949394430407e8040794859452' +
    '942e',
    'pickle|2024,10,6,2,0,0,0,1,London|5|!Cannot pickle a ZoneInfo file' +
    ' from a file stream.',
    'datepickle|2024,10,6,2,0,0,0,1,London|5|80059520000000000000008c08' +
    '6461746574696d65948c0464617465949394430407e80a0694859452942e',
    'pickle|2024,3,31,2,30,0,0,0,tz:0:Z|0|636461746574696d650a646174657' +
    '4696d650a70300a28635f636f646563730a656e636f64650a70310a285607e8031' +
    'f021e5c75303030305c75303030305c75303030305c75303030300a70320a566c6' +
    '174696e310a70330a7470340a5270350a636461746574696d650a74696d657a6f6' +
    'e650a70360a28636461746574696d650a74696d6564656c74610a70370a2849300' +
    'a49300a49300a7470380a5270390a565a0a7031300a747031310a527031320a747' +
    '031330a527031340a2e',
    'datepickle|2024,3,31,2,30,0,0,0,tz:0:Z|0|636461746574696d650a64617' +
    '4650a70300a28635f636f646563730a656e636f64650a70310a285607e8031f0a7' +
    '0320a566c6174696e310a70330a7470340a5270350a7470360a5270370a2e',
    'pickle|2024,4,7,6,30,0,7000,1,tz:3600000000|1|636461746574696d650a' +
    '6461746574696d650a710028635f636f646563730a656e636f64650a710128580b' +
    '00000007c3a80407061e00001b58710258060000006c6174696e31710374710452' +
    '7105636461746574696d650a74696d657a6f6e650a710628636461746574696d65' +
    '0a74696d6564656c74610a7107284b004d100e4b0074710852710974710a52710b' +
    '74710c52710d2e',
    'datepickle|2024,4,7,6,30,0,7000,1,tz:3600000000|1|636461746574696d' +
    '650a646174650a710028635f636f646563730a656e636f64650a71012858050000' +
    '0007c3a80407710258060000006c6174696e317103747104527105747106527107' +
    '2e',
    'pickle|2025,1,1,7,0,0,123456,1,tz:86399999999|2|800263646174657469' +
    '6d650a6461746574696d650a7100635f636f646563730a656e636f64650a710158' +
    '0c00000007c3a9010107000001c3a240710258060000006c6174696e3171038671' +
    '04527105636461746574696d650a74696d657a6f6e650a7106636461746574696d' +
    '650a74696d6564656c74610a71074b004a7f5101004a3f420f0087710852710985' +
    '710a52710b86710c52710d2e',
    'datepickle|2025,1,1,7,0,0,123456,1,tz:86399999999|2|80026364617465' +
    '74696d650a646174650a7100635f636f646563730a656e636f64650a7101580500' +
    '000007c3a90101710258060000006c6174696e3171038671045271058571065271' +
    '072e',
    'pickle|2024,4,7,1,0,0,7000,1,tz:3600000000|3|8003636461746574696d6' +
    '50a6461746574696d650a7100430a07e80407010000001b5871016364617465746' +
    '96d650a74696d657a6f6e650a7102636461746574696d650a74696d6564656c746' +
    '10a71034b004d100e4b008771045271058571065271078671085271092e',
    'datepickle|2024,4,7,1,0,0,7000,1,tz:3600000000|3|80036364617465746' +
    '96d650a646174650a7100430407e8040771018571025271032e',
    'pickle|2025,1,1,12,30,0,0,0,tz:3600000000:CET|4|8004955e0000000000' +
    '00008c086461746574696d65948c086461746574696d65949394430a07e901010c' +
    '1e000000009468008c0874696d657a6f6e6594939468008c0974696d6564656c74' +
    '619493944b004d100e4b00879452948c034345549486945294869452942e',
    'datepickle|2025,1,1,12,30,0,0,0,tz:3600000000:CET|4|80049520000000' +
    '000000008c086461746574696d65948c0464617465949394430407e90101948594' +
    '52942e',
    'pickle|2024,11,3,7,0,0,0,1,tz:3600000000|5|80059558000000000000008' +
    'c086461746574696d65948c086461746574696d65949394430a07e88b030700000' +
    '000009468008c0874696d657a6f6e6594939468008c0974696d6564656c7461949' +
    '3944b004d100e4b008794529485945294869452942e',
    'datepickle|2024,11,3,7,0,0,0,1,tz:3600000000|5|8005952000000000000' +
    '0008c086461746574696d65948c0464617465949394430407e80b0394859452942' +
    'e',
    'pickle|2024,7,4,7,30,0,0,0,tz:0|0|636461746574696d650a646174657469' +
    '6d650a70300a28635f636f646563730a656e636f64650a70310a285607e8070407' +
    '1e5c75303030305c75303030305c75303030305c75303030300a70320a566c6174' +
    '696e310a70330a7470340a5270350a636461746574696d650a74696d657a6f6e65' +
    '0a70360a28636461746574696d650a74696d6564656c74610a70370a2849300a49' +
    '300a49300a7470380a5270390a747031300a527031310a747031320a527031330a' +
    '2e',
    'datepickle|2024,7,4,7,30,0,0,0,tz:0|0|636461746574696d650a64617465' +
    '0a70300a28635f636f646563730a656e636f64650a70310a285607e807040a7032' +
    '0a566c6174696e310a70330a7470340a5270350a7470360a5270370a2e',
    'pickle|2024,11,3,23,30,5,0,1,tz:86399999999|1|636461746574696d650a' +
    '6461746574696d650a710028635f636f646563730a656e636f64650a710128580b' +
    '00000007c3a80b03171e05000000710258060000006c6174696e31710374710452' +
    '7105636461746574696d650a74696d657a6f6e650a710628636461746574696d65' +
    '0a74696d6564656c74610a7107284b004a7f5101004a3f420f0074710852710974' +
    '710a52710b74710c52710d2e',
    'datepickle|2024,11,3,23,30,5,0,1,tz:86399999999|1|636461746574696d' +
    '650a646174650a710028635f636f646563730a656e636f64650a71012858050000' +
    '0007c3a80b03710258060000006c6174696e317103747104527105747106527107' +
    '2e',
    'pickle|2024,10,6,0,59,5,7000,0,tz:3600000000:CET|2|800263646174657' +
    '4696d650a6461746574696d650a7100635f636f646563730a656e636f64650a710' +
    '1580b00000007c3a80a06003b05001b58710258060000006c6174696e317103867' +
    '104527105636461746574696d650a74696d657a6f6e650a7106636461746574696' +
    'd650a74696d6564656c74610a71074b004d100e4b0087710852710958030000004' +
    '34554710a86710b52710c86710d52710e2e',
    'datepickle|2024,10,6,0,59,5,7000,0,tz:3600000000:CET|2|80026364617' +
    '46574696d650a646174650a7100635f636f646563730a656e636f64650a7101580' +
    '500000007c3a80a06710258060000006c6174696e3171038671045271058571065' +
    '271072e',
    'pickle|2024,3,31,1,59,0,7000,1,tz:0:Z|3|8003636461746574696d650a64' +
    '61746574696d650a7100430a07e8031f013b00001b587101636461746574696d65' +
    '0a74696d657a6f6e650a7102636461746574696d650a74696d6564656c74610a71' +
    '034b004b004b0087710452710558010000005a710686710752710886710952710a' +
    '2e',
    'datepickle|2024,3,31,1,59,0,7000,1,tz:0:Z|3|8003636461746574696d65' +
    '0a646174650a7100430407e8031f71018571025271032e',
    'pickle|2024,3,10,6,0,0,0,1,tz:0:|4|8004955a000000000000008c0864617' +
    '46574696d65948c086461746574696d65949394430a07e8830a060000000000946' +
    '8008c0874696d657a6f6e6594939468008c0974696d6564656c74619493944b004' +
    'b004b00879452948c009486945294869452942e',
    'datepickle|2024,3,10,6,0,0,0,1,tz:0:|4|80049520000000000000008c086' +
    '461746574696d65948c0464617465949394430407e8030a94859452942e',
    'pickle|2024,4,7,2,59,0,7000,0,tz:0:Z|5|8005955b000000000000008c086' +
    '461746574696d65948c086461746574696d65949394430a07e80407023b00001b5' +
    '89468008c0874696d657a6f6e6594939468008c0974696d6564656c74619493944' +
    'b004b004b00879452948c015a9486945294869452942e',
    'datepickle|2024,4,7,2,59,0,7000,0,tz:0:Z|5|80059520000000000000008' +
    'c086461746574696d65948c0464617465949394430407e8040794859452942e',
    'pickle|2024,10,6,12,30,0,0,0,tz:86399999999|0|636461746574696d650a' +
    '6461746574696d650a70300a28635f636f646563730a656e636f64650a70310a28' +
    '5607e85c7530303061060c1e5c75303030305c75303030305c75303030305c7530' +
    '3030300a70320a566c6174696e310a70330a7470340a5270350a63646174657469' +
    '6d650a74696d657a6f6e650a70360a28636461746574696d650a74696d6564656c' +
    '74610a70370a2849300a4938363339390a493939393939390a7470380a5270390a' +
    '747031300a527031310a747031320a527031330a2e',
    'datepickle|2024,10,6,12,30,0,0,0,tz:86399999999|0|636461746574696d' +
    '650a646174650a70300a28635f636f646563730a656e636f64650a70310a285607' +
    'e85c7530303061060a70320a566c6174696e310a70330a7470340a5270350a7470' +
    '360a5270370a2e',
    'pickle|2024,11,3,2,59,0,0,1,tz:-12345000006:it''s|1|63646174657469' +
    '6d650a6461746574696d650a710028635f636f646563730a656e636f64650a7101' +
    '28580b00000007c3a80b03023b00000000710258060000006c6174696e31710374' +
    '7104527105636461746574696d650a74696d657a6f6e650a710628636461746574' +
    '696d650a74696d6564656c74610a7107284affffffff4a462101004a3a420f0074' +
    '7108527109580400000069742773710a74710b52710c74710d52710e2e',
    'datepickle|2024,11,3,2,59,0,0,1,tz:-12345000006:it''s|1|6364617465' +
    '74696d650a646174650a710028635f636f646563730a656e636f64650a71012858' +
    '0500000007c3a80b03710258060000006c6174696e317103747104527105747106' +
    '5271072e',
    'pickle|2025,1,1,1,30,0,7000,1,tz:86399999999|2|8002636461746574696' +
    'd650a6461746574696d650a7100635f636f646563730a656e636f64650a7101580' +
    'b00000007c3a90101011e00001b58710258060000006c6174696e3171038671045' +
    '27105636461746574696d650a74696d657a6f6e650a7106636461746574696d650' +
    'a74696d6564656c74610a71074b004a7f5101004a3f420f0087710852710985710' +
    'a52710b86710c52710d2e',
    'datepickle|2025,1,1,1,30,0,7000,1,tz:86399999999|2|800263646174657' +
    '4696d650a646174650a7100635f636f646563730a656e636f64650a71015805000' +
    '00007c3a90101710258060000006c6174696e31710386710452710585710652710' +
    '72e',
    'pickle|2024,4,7,2,59,5,123456,1,tz:0:|3|8003636461746574696d650a64' +
    '61746574696d650a7100430a07e80407023b0501e2407101636461746574696d65' +
    '0a74696d657a6f6e650a7102636461746574696d650a74696d6564656c74610a71' +
    '034b004b004b008771045271055800000000710686710752710886710952710a2e',
    'datepickle|2024,4,7,2,59,5,123456,1,tz:0:|3|8003636461746574696d65' +
    '0a646174650a7100430407e8040771018571025271032e',
    'pickle|2024,11,3,23,59,0,123456,1,tz:3600000000|4|8004955800000000' +
    '0000008c086461746574696d65948c086461746574696d65949394430a07e88b03' +
    '173b0001e2409468008c0874696d657a6f6e6594939468008c0974696d6564656c' +
    '74619493944b004d100e4b008794529485945294869452942e',
    'datepickle|2024,11,3,23,59,0,123456,1,tz:3600000000|4|800495200000' +
    '00000000008c086461746574696d65948c0464617465949394430407e80b039485' +
    '9452942e',
    'pickle|2024,11,3,12,0,5,7000,0,tz:0:Z|5|8005955b000000000000008c08' +
    '6461746574696d65948c086461746574696d65949394430a07e80b030c0005001b' +
    '589468008c0874696d657a6f6e6594939468008c0974696d6564656c7461949394' +
    '4b004b004b00879452948c015a9486945294869452942e',
    'datepickle|2024,11,3,12,0,5,7000,0,tz:0:Z|5|8005952000000000000000' +
    '8c086461746574696d65948c0464617465949394430407e80b0394859452942e',
    'tpickle|6,0,59,5000,1,tz:0:|0|636461746574696d650a74696d650a70300a' +
    '28635f636f646563730a656e636f64650a70310a2856065c75303030303b5c7530' +
    '30303013880a70320a566c6174696e310a70330a7470340a5270350a6364617465' +
    '74696d650a74696d657a6f6e650a70360a28636461746574696d650a74696d6564' +
    '656c74610a70370a2849300a49300a49300a7470380a5270390a560a7031300a74' +
    '7031310a527031320a747031330a527031340a2e',
    'tpickle|23,30,59,0,0,tz:0|0|636461746574696d650a74696d650a70300a28' +
    '635f636f646563730a656e636f64650a70310a2856171e3b5c75303030305c7530' +
    '3030305c75303030300a70320a566c6174696e310a70330a7470340a5270350a63' +
    '6461746574696d650a74696d657a6f6e650a70360a28636461746574696d650a74' +
    '696d6564656c74610a70370a2849300a49300a49300a7470380a5270390a747031' +
    '300a527031310a747031320a527031330a2e',
    'tpickle|13,0,59,0,0,tz:20700000000|3|8003636461746574696d650a74696' +
    'd650a710043060d003b0000007101636461746574696d650a74696d657a6f6e650' +
    'a7102636461746574696d650a74696d6564656c74610a71034b004ddc504b00877' +
    '1045271058571065271078671085271092e',
    'tpickle|8,30,0,0,0,tz:-86399999999|2|8002636461746574696d650a74696' +
    'd650a7100635f636f646563730a656e636f64650a71015806000000081e0000000' +
    '0710258060000006c6174696e317103867104527105636461746574696d650a746' +
    '96d657a6f6e650a7106636461746574696d650a74696d6564656c74610a71074af' +
    'fffffff4b004b0187710852710985710a52710b86710c52710d2e',
    'tpickle|9,0,0,5000,1,tz:3600000000:CET|3|8003636461746574696d650a7' +
    '4696d650a710043060900000013887101636461746574696d650a74696d657a6f6' +
    'e650a7102636461746574696d650a74696d6564656c74610a71034b004d100e4b0' +
    '08771045271055803000000434554710686710752710886710952710a2e',
    'tpickle|2,30,59,0,1,tz:20700000000|2|8002636461746574696d650a74696' +
    'd650a7100635f636f646563730a656e636f64650a71015806000000021e3b00000' +
    '0710258060000006c6174696e317103867104527105636461746574696d650a746' +
    '96d657a6f6e650a7106636461746574696d650a74696d6564656c74610a71074b0' +
    '04ddc504b0087710852710985710a52710b86710c52710d2e',
    'tpickle|0,30,59,0,1,tz:0|3|8003636461746574696d650a74696d650a71004' +
    '306001e3b0000007101636461746574696d650a74696d657a6f6e650a710263646' +
    '1746574696d650a74696d6564656c74610a71034b004b004b00877104527105857' +
    '1065271078671085271092e',
    'tpickle|7,30,59,0,1,tz:0:Z|4|80049553000000000000008c0864617465746' +
    '96d65948c0474696d659493944306871e3b0000009468008c0874696d657a6f6e6' +
    '594939468008c0974696d6564656c74619493944b004b004b00879452948c015a9' +
    '486945294869452942e',
    'tpickle|12,0,59,0,1,tz:0:|5|80059552000000000000008c08646174657469' +
    '6d65948c0474696d6594939443068c003b0000009468008c0874696d657a6f6e65' +
    '94939468008c0974696d6564656c74619493944b004b004b00879452948c009486' +
    '945294869452942e',
    'tpickle|6,30,59,5000,1,tz:3600000000:CET|1|636461746574696d650a746' +
    '96d650a710028635f636f646563730a656e636f64650a7101285807000000061e3' +
    'b0013c288710258060000006c6174696e317103747104527105636461746574696' +
    'd650a74696d657a6f6e650a710628636461746574696d650a74696d6564656c746' +
    '10a7107284b004d100e4b007471085271095803000000434554710a74710b52710' +
    'c74710d52710e2e',
    'tpickle|3,30,0,5000,0,-|5|80059522000000000000008c086461746574696d' +
    '65948c0474696d659493944306031e0000138894859452942e',
    'tpickle|1,30,0,5000,0,tz:0|3|8003636461746574696d650a74696d650a710' +
    '04306011e000013887101636461746574696d650a74696d657a6f6e650a7102636' +
    '461746574696d650a74696d6564656c74610a71034b004b004b008771045271058' +
    '571065271078671085271092e',
    'tpickle|13,0,0,5000,0,tz:0|4|8004954f000000000000008c0864617465746' +
    '96d65948c0474696d6594939443060d00000013889468008c0874696d657a6f6e6' +
    '594939468008c0974696d6564656c74619493944b004b004b00879452948594529' +
    '4869452942e',
    'tpickle|4,0,0,0,1,tz:0|5|8005954f000000000000008c086461746574696d6' +
    '5948c0474696d6594939443068400000000009468008c0874696d657a6f6e65949' +
    '39468008c0974696d6564656c74619493944b004b004b008794529485945294869' +
    '452942e',
    'tpickle|15,30,59,5000,0,tz:3600000000:CET|1|636461746574696d650a74' +
    '696d650a710028635f636f646563730a656e636f64650a71012858070000000f1e' +
    '3b0013c288710258060000006c6174696e31710374710452710563646174657469' +
    '6d650a74696d657a6f6e650a710628636461746574696d650a74696d6564656c74' +
    '610a7107284b004d100e4b007471085271095803000000434554710a74710b5271' +
    '0c74710d52710e2e',
    'tpickle|7,30,59,0,1,tz:0|5|8005954f000000000000008c086461746574696' +
    'd65948c0474696d659493944306871e3b0000009468008c0874696d657a6f6e659' +
    '4939468008c0974696d6564656c74619493944b004b004b0087945294859452948' +
    '69452942e',
    'tpickle|16,30,0,5000,1,tz:3600000000:CET|2|8002636461746574696d650' +
    'a74696d650a7100635f636f646563730a656e636f64650a71015807000000101e0' +
    '00013c288710258060000006c6174696e317103867104527105636461746574696' +
    'd650a74696d657a6f6e650a7106636461746574696d650a74696d6564656c74610' +
    'a71074b004d100e4b008771085271095803000000434554710a86710b52710c867' +
    '10d52710e2e',
    'tpickle|17,0,0,5000,1,-|5|80059522000000000000008c086461746574696d' +
    '65948c0474696d65949394430691000000138894859452942e',
    'tpickle|17,0,59,5000,0,tz:0:|2|8002636461746574696d650a74696d650a7' +
    '100635f636f646563730a656e636f64650a7101580700000011003b0013c288710' +
    '258060000006c6174696e317103867104527105636461746574696d650a74696d6' +
    '57a6f6e650a7106636461746574696d650a74696d6564656c74610a71074b004b0' +
    '04b008771085271095800000000710a86710b52710c86710d52710e2e',
    'tpickle|11,0,59,5000,1,Same|4|!Cannot pickle a ZoneInfo file from ' +
    'a file stream.',
    'tpickle|10,0,0,0,0,tz:0:|0|636461746574696d650a74696d650a70300a286' +
    '35f636f646563730a656e636f64650a70310a28565c75303030615c75303030305' +
    'c75303030305c75303030305c75303030305c75303030300a70320a566c6174696' +
    'e310a70330a7470340a5270350a636461746574696d650a74696d657a6f6e650a7' +
    '0360a28636461746574696d650a74696d6564656c74610a70370a2849300a49300' +
    'a49300a7470380a5270390a560a7031300a747031310a527031320a747031330a5' +
    '27031340a2e',
    'tpickle|3,30,59,5000,1,tz:-86399999999|1|636461746574696d650a74696' +
    'd650a710028635f636f646563730a656e636f64650a7101285807000000031e3b0' +
    '013c288710258060000006c6174696e317103747104527105636461746574696d6' +
    '50a74696d657a6f6e650a710628636461746574696d650a74696d6564656c74610' +
    'a7107284affffffff4b004b0174710852710974710a52710b74710c52710d2e',
    'tpickle|5,0,59,5000,0,tz:3600000000|5|80059550000000000000008c0864' +
    '61746574696d65948c0474696d65949394430605003b0013889468008c0874696d' +
    '657a6f6e6594939468008c0974696d6564656c74619493944b004d100e4b008794' +
    '529485945294869452942e',
    'tpickle|11,30,0,5000,0,Same|3|!Cannot pickle a ZoneInfo file from ' +
    'a file stream.',
    'tpickle|2,0,0,0,0,utc|4|8004954f000000000000008c086461746574696d65' +
    '948c0474696d6594939443060200000000009468008c0874696d657a6f6e659493' +
    '9468008c0974696d6564656c74619493944b004b004b0087945294859452948694' +
    '52942e',
    'tpickle|15,30,0,0,0,tz:0:|4|80049552000000000000008c08646174657469' +
    '6d65948c0474696d6594939443060f1e000000009468008c0874696d657a6f6e65' +
    '94939468008c0974696d6564656c74619493944b004b004b00879452948c009486' +
    '945294869452942e',
    'tpickle|16,30,0,0,1,Same|4|!Cannot pickle a ZoneInfo file from a f' +
    'ile stream.',
    'tpickle|7,0,0,5000,0,tz:3600000000:CET|3|8003636461746574696d650a7' +
    '4696d650a710043060700000013887101636461746574696d650a74696d657a6f6' +
    'e650a7102636461746574696d650a74696d6564656c74610a71034b004d100e4b0' +
    '08771045271055803000000434554710686710752710886710952710a2e',
    'tpickle|3,30,0,5000,0,utc|2|8002636461746574696d650a74696d650a7100' +
    '635f636f646563730a656e636f64650a71015807000000031e000013c288710258' +
    '060000006c6174696e317103867104527105636461746574696d650a74696d657a' +
    '6f6e650a7106636461746574696d650a74696d6564656c74610a71074b004b004b' +
    '0087710852710985710a52710b86710c52710d2e',
    'tpickle|0,0,59,0,0,tz:0:|4|80049552000000000000008c086461746574696' +
    'd65948c0474696d65949394430600003b0000009468008c0874696d657a6f6e659' +
    '4939468008c0974696d6564656c74619493944b004b004b00879452948c0094869' +
    '45294869452942e',
    'tpickle|10,0,59,0,1,tz:3600000000|4|80049550000000000000008c086461' +
    '746574696d65948c0474696d6594939443068a003b0000009468008c0874696d65' +
    '7a6f6e6594939468008c0974696d6564656c74619493944b004d100e4b00879452' +
    '9485945294869452942e',
    'tpickle|5,0,0,0,1,-|5|80059522000000000000008c086461746574696d6594' +
    '8c0474696d65949394430685000000000094859452942e',
    'tpickle|23,30,59,0,0,tz:20700000000|2|8002636461746574696d650a7469' +
    '6d650a7100635f636f646563730a656e636f64650a71015806000000171e3b0000' +
    '00710258060000006c6174696e317103867104527105636461746574696d650a74' +
    '696d657a6f6e650a7106636461746574696d650a74696d6564656c74610a71074b' +
    '004ddc504b0087710852710985710a52710b86710c52710d2e',
    'tpickle|22,30,0,0,1,Same|3|!Cannot pickle a ZoneInfo file from a f' +
    'ile stream.',
    'tpickle|13,0,0,5000,1,tz:-12345000006:it''s|4|8004955f000000000000' +
    '008c086461746574696d65948c0474696d6594939443068d00000013889468008c' +
    '0874696d657a6f6e6594939468008c0974696d6564656c74619493944affffffff' +
    '4a462101004a3a420f00879452948c04697427739486945294869452942e',
    'tpickle|10,30,0,5000,1,tz:0:Z|5|80059553000000000000008c0864617465' +
    '74696d65948c0474696d6594939443068a1e000013889468008c0874696d657a6f' +
    '6e6594939468008c0974696d6564656c74619493944b004b004b00879452948c01' +
    '5a9486945294869452942e',
    'tpickle|21,30,59,0,0,tz:0:|0|636461746574696d650a74696d650a70300a2' +
    '8635f636f646563730a656e636f64650a70310a2856151e3b5c75303030305c753' +
    '03030305c75303030300a70320a566c6174696e310a70330a7470340a5270350a6' +
    '36461746574696d650a74696d657a6f6e650a70360a28636461746574696d650a7' +
    '4696d6564656c74610a70370a2849300a49300a49300a7470380a5270390a560a7' +
    '031300a747031310a527031320a747031330a527031340a2e',
    'tpickle|18,30,59,0,0,tz:0|2|8002636461746574696d650a74696d650a7100' +
    '635f636f646563730a656e636f64650a71015806000000121e3b00000071025806' +
    '0000006c6174696e317103867104527105636461746574696d650a74696d657a6f' +
    '6e650a7106636461746574696d650a74696d6564656c74610a71074b004b004b00' +
    '87710852710985710a52710b86710c52710d2e',
    'tpickle|18,30,0,0,1,utc|4|8004954f000000000000008c086461746574696d' +
    '65948c0474696d659493944306921e000000009468008c0874696d657a6f6e6594' +
    '939468008c0974696d6564656c74619493944b004b004b00879452948594529486' +
    '9452942e',
    'tpickle|8,0,0,5000,0,tz:3600000000:CET|4|80049556000000000000008c0' +
    '86461746574696d65948c0474696d6594939443060800000013889468008c08746' +
    '96d657a6f6e6594939468008c0974696d6564656c74619493944b004d100e4b008' +
    '79452948c034345549486945294869452942e',
    'tpickle|3,30,0,0,1,utc|0|636461746574696d650a74696d650a70300a28635' +
    'f636f646563730a656e636f64650a70310a2856031e5c75303030305c753030303' +
    '05c75303030305c75303030300a70320a566c6174696e310a70330a7470340a527' +
    '0350a636461746574696d650a74696d657a6f6e650a70360a28636461746574696' +
    'd650a74696d6564656c74610a70370a2849300a49300a49300a7470380a5270390' +
    'a747031300a527031310a747031320a527031330a2e',
    'tpickle|3,0,59,5000,1,tz:3600000000:CET|2|8002636461746574696d650a' +
    '74696d650a7100635f636f646563730a656e636f64650a7101580700000003003b' +
    '0013c288710258060000006c6174696e317103867104527105636461746574696d' +
    '650a74696d657a6f6e650a7106636461746574696d650a74696d6564656c74610a' +
    '71074b004d100e4b008771085271095803000000434554710a86710b52710c8671' +
    '0d52710e2e',
    'tpickle|4,0,0,0,0,tz:0|0|636461746574696d650a74696d650a70300a28635' +
    'f636f646563730a656e636f64650a70310a2856045c75303030305c75303030305' +
    'c75303030305c75303030305c75303030300a70320a566c6174696e310a70330a7' +
    '470340a5270350a636461746574696d650a74696d657a6f6e650a70360a2863646' +
    '1746574696d650a74696d6564656c74610a70370a2849300a49300a49300a74703' +
    '80a5270390a747031300a527031310a747031320a527031330a2e',
    'tpickle|15,30,59,5000,0,tz:3600000000|4|80049550000000000000008c08' +
    '6461746574696d65948c0474696d6594939443060f1e3b0013889468008c087469' +
    '6d657a6f6e6594939468008c0974696d6564656c74619493944b004d100e4b0087' +
    '94529485945294869452942e',
    'tpickle|17,30,0,0,0,tz:3600000000:CET|5|80059556000000000000008c08' +
    '6461746574696d65948c0474696d659493944306111e000000009468008c087469' +
    '6d657a6f6e6594939468008c0974696d6564656c74619493944b004d100e4b0087' +
    '9452948c034345549486945294869452942e',
    'tpickle|23,30,0,0,1,tz:0:Z|2|8002636461746574696d650a74696d650a710' +
    '0635f636f646563730a656e636f64650a71015806000000171e000000007102580' +
    '60000006c6174696e317103867104527105636461746574696d650a74696d657a6' +
    'f6e650a7106636461746574696d650a74696d6564656c74610a71074b004b004b0' +
    '087710852710958010000005a710a86710b52710c86710d52710e2e',
    'tpickle|4,30,0,0,1,tz:20700000000|4|80049550000000000000008c086461' +
    '746574696d65948c0474696d659493944306841e000000009468008c0874696d65' +
    '7a6f6e6594939468008c0974696d6564656c74619493944b004ddc504b00879452' +
    '9485945294869452942e',
    'tpickle|10,30,59,0,1,utc|1|636461746574696d650a74696d650a710028635' +
    'f636f646563730a656e636f64650a71012858060000000a1e3b000000710258060' +
    '000006c6174696e317103747104527105636461746574696d650a74696d657a6f6' +
    'e650a710628636461746574696d650a74696d6564656c74610a7107284b004b004' +
    'b0074710852710974710a52710b74710c52710d2e',
    'tpickle|23,30,59,0,1,tz:-86399999999|3|8003636461746574696d650a746' +
    '96d650a71004306171e3b0000007101636461746574696d650a74696d657a6f6e6' +
    '50a7102636461746574696d650a74696d6564656c74610a71034affffffff4b004' +
    'b018771045271058571065271078671085271092e',
    'tpickle|12,0,0,0,1,tz:20700000000|4|80049550000000000000008c086461' +
    '746574696d65948c0474696d6594939443068c00000000009468008c0874696d65' +
    '7a6f6e6594939468008c0974696d6564656c74619493944b004ddc504b00879452' +
    '9485945294869452942e',
    'tpickle|8,30,59,5000,1,tz:0|1|636461746574696d650a74696d650a710028' +
    '635f636f646563730a656e636f64650a7101285807000000081e3b0013c2887102' +
    '58060000006c6174696e317103747104527105636461746574696d650a74696d65' +
    '7a6f6e650a710628636461746574696d650a74696d6564656c74610a7107284b00' +
    '4b004b0074710852710974710a52710b74710c52710d2e',
    'tpickle|18,0,0,0,1,tz:0|4|8004954f000000000000008c086461746574696d' +
    '65948c0474696d6594939443069200000000009468008c0874696d657a6f6e6594' +
    '939468008c0974696d6564656c74619493944b004b004b00879452948594529486' +
    '9452942e',
    'tpickle|3,30,59,0,0,tz:-86399999999|0|636461746574696d650a74696d65' +
    '0a70300a28635f636f646563730a656e636f64650a70310a2856031e3b5c753030' +
    '30305c75303030305c75303030300a70320a566c6174696e310a70330a7470340a' +
    '5270350a636461746574696d650a74696d657a6f6e650a70360a28636461746574' +
    '696d650a74696d6564656c74610a70370a28492d310a49300a49310a7470380a52' +
    '70390a747031300a527031310a747031320a527031330a2e',
    'tpickle|20,30,0,0,1,tz:-12345000006:it''s|4|8004955f00000000000000' +
    '8c086461746574696d65948c0474696d659493944306941e000000009468008c08' +
    '74696d657a6f6e6594939468008c0974696d6564656c74619493944affffffff4a' +
    '462101004a3a420f00879452948c04697427739486945294869452942e',
    'tpickle|1,30,0,0,1,tz:0|0|636461746574696d650a74696d650a70300a2863' +
    '5f636f646563730a656e636f64650a70310a2856011e5c75303030305c75303030' +
    '305c75303030305c75303030300a70320a566c6174696e310a70330a7470340a52' +
    '70350a636461746574696d650a74696d657a6f6e650a70360a2863646174657469' +
    '6d650a74696d6564656c74610a70370a2849300a49300a49300a7470380a527039' +
    '0a747031300a527031310a747031320a527031330a2e',
    'tpickle|13,0,59,0,1,-|3|8003636461746574696d650a74696d650a71004306' +
    '0d003b00000071018571025271032e',
    'tpickle|0,0,0,5000,0,tz:3600000000:CET|2|8002636461746574696d650a7' +
    '4696d650a7100635f636f646563730a656e636f64650a710158070000000000000' +
    '013c288710258060000006c6174696e317103867104527105636461746574696d6' +
    '50a74696d657a6f6e650a7106636461746574696d650a74696d6564656c74610a7' +
    '1074b004d100e4b008771085271095803000000434554710a86710b52710c86710' +
    'd52710e2e',
    'tpickle|11,30,59,5000,0,utc|3|8003636461746574696d650a74696d650a71' +
    '0043060b1e3b0013887101636461746574696d650a74696d657a6f6e650a710263' +
    '6461746574696d650a74696d6564656c74610a71034b004b004b00877104527105' +
    '8571065271078671085271092e',
    'tpickle|6,0,0,5000,0,tz:-86399999999|4|80049552000000000000008c086' +
    '461746574696d65948c0474696d6594939443060600000013889468008c0874696' +
    'd657a6f6e6594939468008c0974696d6564656c74619493944affffffff4b004b0' +
    '18794529485945294869452942e',
    'tpickle|14,0,0,5000,0,tz:20700000000|5|80059550000000000000008c086' +
    '461746574696d65948c0474696d6594939443060e00000013889468008c0874696' +
    'd657a6f6e6594939468008c0974696d6564656c74619493944b004ddc504b00879' +
    '4529485945294869452942e',
    'tpickle|5,0,0,0,0,tz:20700000000|0|636461746574696d650a74696d650a7' +
    '0300a28635f636f646563730a656e636f64650a70310a2856055c75303030305c7' +
    '5303030305c75303030305c75303030305c75303030300a70320a566c6174696e3' +
    '10a70330a7470340a5270350a636461746574696d650a74696d657a6f6e650a703' +
    '60a28636461746574696d650a74696d6564656c74610a70370a2849300a4932303' +
    '730300a49300a7470380a5270390a747031300a527031310a747031320a5270313' +
    '30a2e',
    'tpickle|5,30,59,0,0,tz:0|1|636461746574696d650a74696d650a710028635' +
    'f636f646563730a656e636f64650a7101285806000000051e3b000000710258060' +
    '000006c6174696e317103747104527105636461746574696d650a74696d657a6f6' +
    'e650a710628636461746574696d650a74696d6564656c74610a7107284b004b004' +
    'b0074710852710974710a52710b74710c52710d2e',
    'tpickle|1,0,59,0,1,Same|3|!Cannot pickle a ZoneInfo file from a fi' +
    'le stream.',
    'tpickle|11,0,59,0,0,Same|5|!Cannot pickle a ZoneInfo file from a f' +
    'ile stream.',
    'tpickle|14,30,0,0,1,tz:0|2|8002636461746574696d650a74696d650a71006' +
    '35f636f646563730a656e636f64650a710158060000000e1e00000000710258060' +
    '000006c6174696e317103867104527105636461746574696d650a74696d657a6f6' +
    'e650a7106636461746574696d650a74696d6564656c74610a71074b004b004b008' +
    '7710852710985710a52710b86710c52710d2e',
    'tpickle|2,0,59,5000,1,tz:0:|3|8003636461746574696d650a74696d650a71' +
    '00430602003b0013887101636461746574696d650a74696d657a6f6e650a710263' +
    '6461746574696d650a74696d6564656c74610a71034b004b004b00877104527105' +
    '5800000000710686710752710886710952710a2e',
    'tpickle|7,0,59,5000,1,tz:0:Z|2|8002636461746574696d650a74696d650a7' +
    '100635f636f646563730a656e636f64650a7101580700000007003b0013c288710' +
    '258060000006c6174696e317103867104527105636461746574696d650a74696d6' +
    '57a6f6e650a7106636461746574696d650a74696d6564656c74610a71074b004b0' +
    '04b0087710852710958010000005a710a86710b52710c86710d52710e2e',
    'tpickle|12,30,59,0,1,Same|4|!Cannot pickle a ZoneInfo file from a ' +
    'file stream.',
    'tpickle|18,30,59,5000,1,tz:3600000000|0|636461746574696d650a74696d' +
    '650a70300a28635f636f646563730a656e636f64650a70310a2856121e3b5c7530' +
    '30303013880a70320a566c6174696e310a70330a7470340a5270350a6364617465' +
    '74696d650a74696d657a6f6e650a70360a28636461746574696d650a74696d6564' +
    '656c74610a70370a2849300a49333630300a49300a7470380a5270390a74703130' +
    '0a527031310a747031320a527031330a2e',
    'tpickle|9,0,0,5000,0,tz:20700000000|3|8003636461746574696d650a7469' +
    '6d650a710043060900000013887101636461746574696d650a74696d657a6f6e65' +
    '0a7102636461746574696d650a74696d6564656c74610a71034b004ddc504b0087' +
    '71045271058571065271078671085271092e',
    'tpickle|10,0,59,5000,1,tz:3600000000|0|636461746574696d650a74696d6' +
    '50a70300a28635f636f646563730a656e636f64650a70310a28565c75303030615' +
    'c75303030303b5c753030303013880a70320a566c6174696e310a70330a7470340' +
    'a5270350a636461746574696d650a74696d657a6f6e650a70360a2863646174657' +
    '4696d650a74696d6564656c74610a70370a2849300a49333630300a49300a74703' +
    '80a5270390a747031300a527031310a747031320a527031330a2e',
    'tpickle|22,30,0,5000,0,tz:0:Z|2|8002636461746574696d650a74696d650a' +
    '7100635f636f646563730a656e636f64650a71015807000000161e000013c28871' +
    '0258060000006c6174696e317103867104527105636461746574696d650a74696d' +
    '657a6f6e650a7106636461746574696d650a74696d6564656c74610a71074b004b' +
    '004b0087710852710958010000005a710a86710b52710c86710d52710e2e',
    'tpickle|18,30,0,0,1,tz:20700000000|1|636461746574696d650a74696d650' +
    'a710028635f636f646563730a656e636f64650a7101285806000000121e0000000' +
    '0710258060000006c6174696e317103747104527105636461746574696d650a746' +
    '96d657a6f6e650a710628636461746574696d650a74696d6564656c74610a71072' +
    '84b004ddc504b0074710852710974710a52710b74710c52710d2e',
    'dpickle|12345,65651,999999|0|636461746574696d650a74696d6564656c746' +
    '10a70300a284931323334350a4936353635310a493939393939390a7470310a527' +
    '0320a2e',
    'dpickle|0,76125,-5|1|636461746574696d650a74696d6564656c74610a71002' +
    '84b004a5c2901004a3b420f007471015271022e',
    'dpickle|0,10706,0|2|8002636461746574696d650a74696d6564656c74610a71' +
    '004b004dd2294b008771015271022e',
    'dpickle|0,-14349,-5|3|8003636461746574696d650a74696d6564656c74610a' +
    '71004affffffff4a721901004a3b420f008771015271022e',
    'dpickle|-999999999,21697,1|4|80049528000000000000008c0864617465746' +
    '96d65948c0974696d6564656c74619493944a013665c44dc1544b01879452942e',
    'dpickle|400,-39316,0|5|80059526000000000000008c086461746574696d659' +
    '48c0974696d6564656c74619493944d8f014decb74b00879452942e',
    'dpickle|-999999999,-13845,1|0|!days=-1000000000; must have magnitu' +
    'de <= 999999999',
    'dpickle|1,-66212,999999|1|636461746574696d650a74696d6564656c74610a' +
    '7100284b004ddc4e4a3f420f007471015271022e',
    'dpickle|-999999999,-76062,0|2|!days=-1000000000; must have magnitu' +
    'de <= 999999999',
    'dpickle|0,-71413,1|3|8003636461746574696d650a74696d6564656c74610a7' +
    '1004affffffff4d8b3a4b018771015271022e',
    'dpickle|0,-85647,999999|4|8004952b000000000000008c086461746574696d' +
    '65948c0974696d6564656c74619493944affffffff4df1024a3f420f0087945294' +
    '2e',
    'dpickle|999999999,-42116,1|5|80059528000000000000008c0864617465746' +
    '96d65948c0974696d6564656c74619493944afec99a3b4dfcac4b01879452942e',
    'dpickle|-999999999,1391,1|0|636461746574696d650a74696d6564656c7461' +
    '0a70300a28492d3939393939393939390a49313339310a49310a7470310a527032' +
    '0a2e',
    'dpickle|12345,-73311,-5|1|636461746574696d650a74696d6564656c74610a' +
    '7100284d38304d20334a3b420f007471015271022e',
    'dpickle|1,34544,-5|2|8002636461746574696d650a74696d6564656c74610a7' +
    '1004b014def864a3b420f008771015271022e',
    'dpickle|0,-75982,0|3|8003636461746574696d650a74696d6564656c74610a7' +
    '1004affffffff4db2284b008771015271022e',
    'dpickle|-999999999,-44567,0|4|!days=-1000000000; must have magnitu' +
    'de <= 999999999',
    'dpickle|1,-23584,999999|5|80059528000000000000008c086461746574696d' +
    '65948c0974696d6564656c74619493944b004d60f54a3f420f00879452942e',
    'dpickle|0,-52516,999999|0|636461746574696d650a74696d6564656c74610a' +
    '70300a28492d310a4933333838340a493939393939390a7470310a5270320a2e',
    'dpickle|0,87138,0|1|636461746574696d650a74696d6564656c74610a710028' +
    '4b014de2024b007471015271022e',
    'dpickle|400,-80499,999999|2|8002636461746574696d650a74696d6564656c' +
    '74610a71004d8f014d0d174a3f420f008771015271022e',
    'dpickle|0,11090,1|3|8003636461746574696d650a74696d6564656c74610a71' +
    '004b004d522b4b018771015271022e',
    'dpickle|999999999,-87561,0|4|8004952a000000000000008c0864617465746' +
    '96d65948c0974696d6564656c74619493944afdc99a3b4af74c01004b008794529' +
    '42e',
    'dpickle|-1,-86487,0|5|8005952a000000000000008c086461746574696d6594' +
    '8c0974696d6564656c74619493944afdffffff4a295101004b00879452942e',
    'dpickle|-1,-1063,-5|0|636461746574696d650a74696d6564656c74610a7030' +
    '0a28492d320a4938353333360a493939393939350a7470310a5270320a2e',
    'dpickle|400,-68670,1|1|636461746574696d650a74696d6564656c74610a710' +
    '0284d8f014d42454b017471015271022e',
    'dpickle|-1,-10221,1|2|8002636461746574696d650a74696d6564656c74610a' +
    '71004afeffffff4a932901004b018771015271022e',
    'dpickle|12345,74347,-5|3|8003636461746574696d650a74696d6564656c746' +
    '10a71004d39304a6a2201004a3b420f008771015271022e',
    'dpickle|12345,13869,-5|4|80049529000000000000008c086461746574696d6' +
    '5948c0974696d6564656c74619493944d39304d2c364a3b420f00879452942e',
    'dpickle|-1,62921,999999|5|8005952b000000000000008c086461746574696d' +
    '65948c0974696d6564656c74619493944affffffff4dc9f54a3f420f0087945294' +
    '2e',
    'dpickle|0,-85717,0|0|636461746574696d650a74696d6564656c74610a70300' +
    'a28492d310a493638330a49300a7470310a5270320a2e',
    'dpickle|1,75023,-5|1|636461746574696d650a74696d6564656c74610a71002' +
    '84b014a0e2501004a3b420f007471015271022e',
    'dpickle|12345,-79955,999999|2|8002636461746574696d650a74696d656465' +
    '6c74610a71004d38304d2d194a3f420f008771015271022e',
    'dpickle|12345,-34491,0|3|8003636461746574696d650a74696d6564656c746' +
    '10a71004d38304dc5ca4b008771015271022e',
    'dpickle|1,-47817,999999|4|80049528000000000000008c086461746574696d' +
    '65948c0974696d6564656c74619493944b004db7964a3f420f00879452942e',
    'dpickle|0,40640,0|5|80059525000000000000008c086461746574696d65948c' +
    '0974696d6564656c74619493944b004dc09e4b00879452942e',
    'dpickle|1,82483,-5|0|636461746574696d650a74696d6564656c74610a70300' +
    'a2849310a4938323438320a493939393939350a7470310a5270320a2e',
    'dpickle|0,79511,1|1|636461746574696d650a74696d6564656c74610a710028' +
    '4b004a973601004b017471015271022e',
    'dpickle|1,75161,999999|2|8002636461746574696d650a74696d6564656c746' +
    '10a71004b014a992501004a3f420f008771015271022e',
    'dpickle|12345,38638,999999|3|8003636461746574696d650a74696d6564656' +
    'c74610a71004d39304dee964a3f420f008771015271022e',
    'settz|CET-1CEST,M3.5.0,M10.5.0/3|',
    'as|2024,2,29,7,59,0,0,1,utc|-|2024-02-29T08:59:00+01:00 fold=0',
    'as|2025,1,1,7,0,0,0,1,none|utc|2025-01-01T06:00:00+00:00 fold=0',
    'as|2024,10,27,1,59,5,0,0,London|-|2024-10-27T02:59:05+02:00 fold=0',
    'as|2024,3,10,0,59,5,7000,0,-|-|2024-03-10T00:59:05.007000+01:00 fo' +
    'ld=0',
    'as|2024,7,4,1,30,0,0,0,none|utc|2024-07-03T23:30:00+00:00 fold=0',
    'as|2024,11,3,23,30,5,0,1,-|-|2024-11-03T23:30:05+01:00 fold=0',
    'as|2024,10,27,0,59,0,0,0,-|-|2024-10-27T00:59:00+02:00 fold=0',
    'as|2024,3,31,1,0,0,0,0,utc|utc|2024-03-31T01:00:00+00:00 fold=0',
    'as|2024,11,3,23,59,5,123456,1,-|-|2024-11-03T23:59:05.123456+01:00' +
    ' fold=0',
    'as|2024,10,6,12,59,0,7000,1,utc|East|2024-10-06T08:59:00.007000-04' +
    ':00 fold=0',
    'as|2024,7,4,2,0,0,0,1,London|-|2024-07-04T03:00:00+02:00 fold=0',
    'as|2024,4,7,12,30,0,7000,1,London|-|2024-04-07T13:30:00.007000+02:' +
    '00 fold=0',
    'as|2024,3,31,1,59,0,0,0,utc|utc|2024-03-31T01:59:00+00:00 fold=0',
    'as|2024,10,27,2,59,0,7000,0,London|East|2024-10-26T22:59:00.007000' +
    '-04:00 fold=0',
    'as|2024,4,7,1,30,0,0,0,-|-|2024-04-07T01:30:00+02:00 fold=0',
    'as|2024,3,31,1,0,0,0,1,-|-|2024-03-31T01:00:00+01:00 fold=0',
    'as|2024,3,31,2,0,5,123456,0,-|utc|2024-03-31T01:00:05.123456+00:00' +
    ' fold=0',
    'as|2024,11,3,7,59,0,7000,1,London|East|2024-11-03T02:59:00.007000-' +
    '05:00 fold=0',
    'as|2024,4,7,2,0,0,0,0,none|East|2024-04-06T20:00:00-04:00 fold=0',
    'as|2024,7,4,2,0,0,0,0,utc|utc|2024-07-04T02:00:00+00:00 fold=0',
    'as|2024,7,4,0,59,0,0,0,none|utc|2024-07-03T22:59:00+00:00 fold=0',
    'as|2024,3,10,23,59,0,0,0,-|-|2024-03-10T23:59:00+01:00 fold=0',
    'as|2024,11,3,1,30,0,0,1,-|-|2024-11-03T01:30:00+01:00 fold=0',
    'as|2024,3,31,23,59,0,0,0,none|-|2024-03-31T23:59:00+02:00 fold=0',
    'as|2024,3,10,7,0,5,0,0,none|-|2024-03-10T07:00:05+01:00 fold=0',
    'as|2024,3,10,6,30,0,0,1,-|East|2024-03-10T00:30:00-05:00 fold=0',
    'as|2024,4,7,7,59,0,0,1,utc|East|2024-04-07T03:59:00-04:00 fold=0',
    'as|2024,7,4,6,59,0,0,1,none|East|2024-07-04T00:59:00-04:00 fold=0',
    'as|2024,11,3,12,59,5,0,1,-|East|2024-11-03T06:59:05-05:00 fold=0',
    'as|2024,10,27,7,0,5,123456,1,London|utc|2024-10-27T07:00:05.123456' +
    '+00:00 fold=0',
    'as|2024,10,27,2,59,0,123456,0,London|East|2024-10-26T22:59:00.1234' +
    '56-04:00 fold=0',
    'as|2024,11,3,0,30,0,0,1,none|-|2024-11-03T00:30:00+01:00 fold=0',
    'as|2024,10,27,23,0,5,0,1,London|-|2024-10-28T00:00:05+01:00 fold=0',
    'as|2024,2,29,7,30,0,0,1,none|East|2024-02-29T01:30:00-05:00 fold=0',
    'as|2024,10,27,0,0,0,7000,0,London|-|2024-10-27T01:00:00.007000+02:' +
    '00 fold=0',
    'as|2024,3,31,3,59,0,7000,1,none|utc|2024-03-31T01:59:00.007000+00:' +
    '00 fold=0',
    'as|2024,2,29,23,30,0,0,0,-|utc|2024-02-29T22:30:00+00:00 fold=0',
    'as|2024,10,27,1,59,5,0,0,London|East|2024-10-26T20:59:05-04:00 fol' +
    'd=0',
    'as|2025,1,1,12,30,0,7000,1,London|-|2025-01-01T13:30:00.007000+01:' +
    '00 fold=0',
    'as|2024,4,7,3,0,0,0,1,none|utc|2024-04-07T01:00:00+00:00 fold=0',
    'as|2024,3,31,1,30,5,0,0,utc|-|2024-03-31T03:30:05+02:00 fold=0',
    'as|2024,11,3,6,0,0,0,1,none|-|2024-11-03T06:00:00+01:00 fold=0',
    'as|2025,1,1,23,59,0,0,0,none|utc|2025-01-01T22:59:00+00:00 fold=0',
    'as|2024,10,6,3,30,0,0,0,utc|utc|2024-10-06T03:30:00+00:00 fold=0',
    'as|2024,3,31,7,30,0,123456,1,none|-|2024-03-31T07:30:00.123456+02:' +
    '00 fold=0',
    'as|2024,10,27,0,59,0,0,1,London|-|2024-10-27T01:59:00+02:00 fold=0',
    'as|2024,7,4,7,59,5,0,0,-|-|2024-07-04T07:59:05+02:00 fold=0',
    'as|2024,3,10,3,59,0,0,1,London|utc|2024-03-10T03:59:00+00:00 fold=' +
    '0',
    'as|2024,11,3,2,30,0,0,1,none|utc|2024-11-03T01:30:00+00:00 fold=0',
    'as|2024,7,4,6,0,0,0,1,none|East|2024-07-04T00:00:00-04:00 fold=0',
    'as|2024,3,31,1,0,0,0,0,London|-|2024-03-31T03:00:00+02:00 fold=0',
    'as|2024,3,31,6,30,0,0,1,none|utc|2024-03-31T04:30:00+00:00 fold=0',
    'as|2024,3,31,23,59,5,0,1,-|-|2024-03-31T23:59:05+02:00 fold=0',
    'as|2024,10,6,3,0,5,123456,1,-|-|2024-10-06T03:00:05.123456+02:00 f' +
    'old=0',
    'as|2024,2,29,3,59,0,0,1,utc|-|2024-02-29T04:59:00+01:00 fold=0',
    'as|2024,10,6,23,59,5,0,1,-|East|2024-10-06T17:59:05-04:00 fold=0',
    'as|2024,3,10,3,0,0,7000,0,utc|-|2024-03-10T04:00:00.007000+01:00 f' +
    'old=0',
    'as|2024,2,29,23,59,5,7000,0,London|-|2024-03-01T00:59:05.007000+01' +
    ':00 fold=0',
    'as|2024,10,6,1,0,0,0,1,-|-|2024-10-06T01:00:00+02:00 fold=0',
    'as|2024,10,6,7,0,0,0,1,none|-|2024-10-06T07:00:00+02:00 fold=0',
    'as|2024,2,29,2,0,0,0,1,-|-|2024-02-29T02:00:00+01:00 fold=0',
    'as|2025,1,1,0,59,5,0,0,utc|East|2024-12-31T19:59:05-05:00 fold=0',
    'as|2024,10,6,1,30,5,0,1,utc|-|2024-10-06T03:30:05+02:00 fold=0',
    'as|2024,7,4,3,30,0,123456,0,-|East|2024-07-03T21:30:00.123456-04:0' +
    '0 fold=0',
    'as|2024,2,29,12,30,0,7000,1,-|East|2024-02-29T06:30:00.007000-05:0' +
    '0 fold=0',
    'as|2024,10,27,1,59,0,0,1,utc|-|2024-10-27T02:59:00+01:00 fold=0',
    'as|2024,10,27,23,0,5,0,1,-|-|2024-10-27T23:00:05+01:00 fold=0',
    'as|2024,10,6,23,30,5,0,1,-|-|2024-10-06T23:30:05+02:00 fold=0',
    'as|2024,10,27,2,0,0,123456,0,-|-|2024-10-27T02:00:00.123456+02:00 ' +
    'fold=0',
    'as|2024,10,27,1,0,0,0,1,utc|East|2024-10-26T21:00:00-04:00 fold=0',
    'as|2024,4,7,0,0,0,0,1,-|-|2024-04-07T00:00:00+02:00 fold=0',
    'as|2024,11,3,0,0,0,123456,0,London|utc|2024-11-03T00:00:00.123456+' +
    '00:00 fold=0',
    'as|2024,3,31,23,30,5,0,1,London|-|2024-04-01T00:30:05+02:00 fold=0',
    'as|2025,1,1,2,30,0,123456,1,none|utc|2025-01-01T01:30:00.123456+00' +
    ':00 fold=0',
    'as|2024,10,27,2,30,5,0,0,utc|East|2024-10-26T22:30:05-04:00 fold=0',
    'as|2024,7,4,1,30,5,0,0,utc|utc|2024-07-04T01:30:05+00:00 fold=0',
    'as|2024,3,31,6,59,0,0,1,-|-|2024-03-31T06:59:00+02:00 fold=0',
    'as|2025,1,1,3,30,5,0,0,none|utc|2025-01-01T02:30:05+00:00 fold=0',
    'as|2024,7,4,7,59,5,0,0,London|-|2024-07-04T08:59:05+02:00 fold=0',
    'as|2024,4,7,1,30,5,123456,1,-|-|2024-04-07T01:30:05.123456+02:00 f' +
    'old=0',
    'as|2025,1,1,0,0,0,0,0,none|utc|2024-12-31T23:00:00+00:00 fold=0',
    'as|2025,1,1,2,0,5,123456,0,-|-|2025-01-01T02:00:05.123456+01:00 fo' +
    'ld=0',
    'as|2024,3,31,3,59,0,123456,1,-|utc|2024-03-31T01:59:00.123456+00:0' +
    '0 fold=0',
    'as|2024,3,10,12,0,0,0,0,London|-|2024-03-10T13:00:00+01:00 fold=0',
    'as|2024,10,27,6,0,0,123456,1,London|utc|2024-10-27T06:00:00.123456' +
    '+00:00 fold=0',
    'as|2024,3,10,2,59,5,0,1,none|utc|2024-03-10T01:59:05+00:00 fold=0',
    'as|2024,3,31,6,0,0,0,1,-|-|2024-03-31T06:00:00+02:00 fold=0',
    'as|2024,10,6,6,30,0,7000,1,-|-|2024-10-06T06:30:00.007000+02:00 fo' +
    'ld=0',
    'as|2024,2,29,1,30,0,0,0,London|-|2024-02-29T02:30:00+01:00 fold=0',
    'as|2024,7,4,1,59,5,0,0,none|East|2024-07-03T19:59:05-04:00 fold=0',
    'as|2024,11,3,12,0,0,123456,1,London|utc|2024-11-03T12:00:00.123456' +
    '+00:00 fold=0',
    'as|2024,7,4,2,59,0,0,1,-|East|2024-07-03T20:59:00-04:00 fold=0',
    'as|2024,2,29,1,30,5,7000,0,-|East|2024-02-28T19:30:05.007000-05:00' +
    ' fold=0',
    'as|2024,4,7,3,30,0,123456,0,-|-|2024-04-07T03:30:00.123456+02:00 f' +
    'old=0',
    'as|2024,11,3,2,59,5,0,1,utc|-|2024-11-03T03:59:05+01:00 fold=0',
    'as|2024,3,31,6,30,0,0,1,utc|utc|2024-03-31T06:30:00+00:00 fold=1',
    'as|2024,4,7,7,0,5,0,0,-|East|2024-04-07T01:00:05-04:00 fold=0',
    'as|2024,4,7,1,0,0,7000,0,-|East|2024-04-06T19:00:00.007000-04:00 f' +
    'old=0',
    'as|2024,3,31,2,0,0,0,1,-|East|2024-03-30T20:00:00-04:00 fold=0',
    'as|2024,3,31,7,30,0,123456,0,utc|utc|2024-03-31T07:30:00.123456+00' +
    ':00 fold=0',
    'as|2024,10,6,2,59,0,0,0,-|East|2024-10-05T20:59:00-04:00 fold=0',
    'as|2024,3,10,6,30,0,123456,1,none|utc|2024-03-10T05:30:00.123456+0' +
    '0:00 fold=0',
    'as|2024,7,4,3,30,0,0,1,utc|East|2024-07-03T23:30:00-04:00 fold=0',
    'as|2025,1,1,6,59,0,7000,1,-|utc|2025-01-01T05:59:00.007000+00:00 f' +
    'old=0',
    'as|2024,2,29,23,0,0,0,1,-|utc|2024-02-29T22:00:00+00:00 fold=0',
    'as|2024,10,27,1,30,0,123456,1,utc|-|2024-10-27T02:30:00.123456+01:' +
    '00 fold=0',
    'as|2024,10,6,2,30,5,123456,0,utc|East|2024-10-05T22:30:05.123456-0' +
    '4:00 fold=0',
    'as|2024,3,31,1,30,0,0,1,-|-|2024-03-31T01:30:00+01:00 fold=0',
    'as|2024,10,6,3,59,0,0,0,London|East|2024-10-05T22:59:00-04:00 fold' +
    '=0',
    'as|2024,3,31,12,30,0,0,0,utc|East|2024-03-31T08:30:00-04:00 fold=0',
    'as|2024,3,31,2,30,0,0,0,-|-|2024-03-31T03:30:00+02:00 fold=0',
    'as|2024,7,4,0,59,5,7000,1,London|-|2024-07-04T01:59:05.007000+02:0' +
    '0 fold=0',
    'as|2024,2,29,6,0,0,7000,0,utc|-|2024-02-29T07:00:00.007000+01:00 f' +
    'old=0',
    'as|2024,7,4,2,59,0,7000,0,-|utc|2024-07-04T00:59:00.007000+00:00 f' +
    'old=0',
    'as|2024,3,10,1,0,0,123456,1,none|utc|2024-03-10T00:00:00.123456+00' +
    ':00 fold=0',
    'as|2024,3,10,7,0,0,0,0,none|East|2024-03-10T01:00:00-05:00 fold=0',
    'as|2024,4,7,1,0,0,0,1,utc|-|2024-04-07T03:00:00+02:00 fold=0',
    'as|2025,1,1,23,0,0,123456,1,utc|East|2025-01-01T18:00:00.123456-05' +
    ':00 fold=0',
    'as|2024,11,3,2,0,5,0,0,none|East|2024-11-02T21:00:05-04:00 fold=0',
    'ts|2024,7,4,7,59,0,0,1,-|1720072740.0',
    'ts|2024,10,27,6,0,5,0,1,-|1730005205.0',
    'ts|2024,10,27,7,59,0,0,0,-|1730012340.0',
    'ts|2024,7,4,1,30,5,7000,0,-|1720049405.007',
    'ts|2024,3,31,1,59,5,7000,0,-|1711846745.007',
    'ts|2024,7,4,3,59,0,7000,1,-|1720058340.007',
    'ts|2024,7,4,1,59,5,123456,0,-|1720051145.123456',
    'ts|2024,11,3,1,59,0,0,0,-|1730595540.0',
    'ts|2024,3,31,3,0,5,0,0,-|1711846805.0',
    'ts|2025,1,1,23,0,5,0,0,-|1735768805.0',
    'ts|2025,1,1,23,59,0,0,1,-|1735772340.0',
    'ts|2024,3,31,3,59,0,7000,1,-|1711850340.007',
    'ts|2024,3,31,6,30,0,7000,1,-|1711859400.007',
    'ts|2024,10,27,6,30,0,7000,1,-|1730007000.007',
    'ts|2024,3,31,1,0,5,0,0,-|1711843205.0',
    'ts|2024,7,4,12,59,5,0,1,-|1720090745.0',
    'ts|2025,1,1,2,30,0,0,0,-|1735695000.0',
    'ts|2024,3,31,3,0,0,0,1,-|1711846800.0',
    'ts|2024,7,4,23,0,0,0,1,-|1720126800.0',
    'ts|2024,10,6,7,30,0,123456,1,-|1728192600.123456',
    'ts|2024,3,10,6,0,0,7000,0,-|1710046800.007',
    'ts|2024,3,31,3,30,0,0,1,-|1711848600.0',
    'ts|2024,2,29,3,30,5,123456,1,-|1709173805.123456',
    'ts|2024,3,10,2,30,5,0,1,-|1710034205.0',
    'ts|2025,1,1,7,30,5,7000,0,-|1735713005.007',
    'ts|2024,11,3,23,0,0,123456,0,-|1730671200.123456',
    'ts|2024,10,27,0,59,5,0,0,-|1729983545.0',
    'ts|2024,11,3,12,30,0,7000,1,-|1730633400.007',
    'ts|2024,11,3,2,59,0,0,0,-|1730599140.0',
    'ts|2024,3,10,1,0,0,0,1,-|1710028800.0',
    'ts|2025,1,1,6,30,0,0,1,-|1735709400.0',
    'ts|2024,10,27,7,30,0,0,1,-|1730010600.0',
    'ts|2024,4,7,2,0,0,0,0,-|1712448000.0',
    'ts|2024,11,3,7,30,5,0,1,-|1730615405.0',
    'ts|2024,2,29,23,59,0,0,1,-|1709247540.0',
    'ts|2024,11,3,2,0,0,123456,0,-|1730595600.123456',
    'ts|2025,1,1,12,0,5,0,1,-|1735729205.0',
    'ts|2025,1,1,6,30,0,0,0,-|1735709400.0',
    'ts|2024,4,7,7,30,0,0,1,-|1712467800.0',
    'fromts|0|-|1970-01-01T01:00:00 fold=0',
    'fromts|1730611800|-|2024-11-03T06:30:00 fold=0',
    'fromts|1730615400.25|-|2024-11-03T07:30:00.250000 fold=0',
    'fromts|1711846800|-|2024-03-31T03:00:00 fold=0',
    'fromts|1729990800|-|2024-10-27T02:00:00 fold=1',
    'fromts|1729994400|-|2024-10-27T03:00:00 fold=0',
    'strp|2024 CET|%Y %Z|datetime.datetime(2024, 1, 1, 0, 0)',
    'strp|2024 EDT|%Y %Z|!time data ''2024 EDT'' does not match format ' +
    '''%Y %Z''',
    'strp|2024 EST -0500|%Y %Z %z|!time data ''2024 EST -0500'' does no' +
    't match format ''%Y %Z %z''',
    'settz|EST5EDT,M3.2.0,M11.1.0|',
    'as|2024,2,29,1,30,0,0,0,-|-|2024-02-29T01:30:00-05:00 fold=0',
    'as|2024,10,6,0,59,0,0,0,utc|East|2024-10-05T20:59:00-04:00 fold=0',
    'as|2024,3,10,0,0,5,0,0,London|East|2024-03-09T19:00:05-05:00 fold=' +
    '0',
    'as|2024,3,10,2,30,5,0,1,-|-|2024-03-10T01:30:05-05:00 fold=0',
    'as|2025,1,1,2,30,5,0,0,-|utc|2025-01-01T07:30:05+00:00 fold=0',
    'as|2024,11,3,7,59,0,0,0,utc|-|2024-11-03T02:59:00-05:00 fold=0',
    'as|2024,10,27,1,59,5,0,0,London|utc|2024-10-27T00:59:05+00:00 fold' +
    '=0',
    'as|2024,4,7,23,30,5,0,0,-|-|2024-04-07T23:30:05-04:00 fold=0',
    'as|2024,11,3,1,0,5,7000,0,-|-|2024-11-03T01:00:05.007000-04:00 fol' +
    'd=0',
    'as|2024,10,27,23,0,0,0,1,-|utc|2024-10-28T03:00:00+00:00 fold=0',
    'as|2024,3,31,1,0,0,0,1,London|-|2024-03-30T20:00:00-04:00 fold=0',
    'as|2024,4,7,1,0,0,0,1,none|-|2024-04-07T01:00:00-04:00 fold=0',
    'as|2024,10,6,2,0,0,7000,1,London|utc|2024-10-06T01:00:00.007000+00' +
    ':00 fold=0',
    'as|2024,4,7,2,0,5,0,0,London|-|2024-04-06T21:00:05-04:00 fold=0',
    'as|2024,10,6,1,30,0,0,0,London|East|2024-10-05T20:30:00-04:00 fold' +
    '=0',
    'as|2024,2,29,6,0,5,0,1,none|utc|2024-02-29T11:00:05+00:00 fold=0',
    'as|2024,3,10,1,59,5,0,1,-|-|2024-03-10T01:59:05-05:00 fold=0',
    'as|2024,10,6,2,0,5,0,0,-|East|2024-10-06T02:00:05-04:00 fold=0',
    'as|2025,1,1,7,0,0,0,1,utc|-|2025-01-01T02:00:00-05:00 fold=0',
    'as|2024,3,10,0,59,5,7000,0,-|-|2024-03-10T00:59:05.007000-05:00 fo' +
    'ld=0',
    'as|2025,1,1,7,0,0,123456,1,none|-|2025-01-01T07:00:00.123456-05:00' +
    ' fold=0',
    'as|2024,7,4,1,30,0,0,1,none|-|2024-07-04T01:30:00-04:00 fold=0',
    'as|2024,10,6,6,30,5,0,1,utc|utc|2024-10-06T06:30:05+00:00 fold=1',
    'as|2025,1,1,12,0,0,7000,1,utc|utc|2025-01-01T12:00:00.007000+00:00' +
    ' fold=1',
    'as|2024,2,29,6,0,0,0,0,-|-|2024-02-29T06:00:00-05:00 fold=0',
    'as|2024,3,10,2,0,0,0,1,-|-|2024-03-10T01:00:00-05:00 fold=0',
    'as|2024,10,27,0,0,0,7000,0,-|-|2024-10-27T00:00:00.007000-04:00 fo' +
    'ld=0',
    'as|2024,4,7,6,59,0,0,1,-|East|2024-04-07T06:59:00-04:00 fold=0',
    'as|2024,11,3,23,30,0,0,0,London|East|2024-11-03T18:30:00-05:00 fol' +
    'd=0',
    'as|2024,3,10,1,0,0,0,0,-|-|2024-03-10T01:00:00-05:00 fold=0',
    'as|2024,7,4,3,59,0,7000,1,London|-|2024-07-03T22:59:00.007000-04:0' +
    '0 fold=0',
    'as|2024,3,10,3,30,0,0,1,London|utc|2024-03-10T03:30:00+00:00 fold=' +
    '0',
    'as|2024,10,6,0,59,0,123456,1,-|utc|2024-10-06T04:59:00.123456+00:0' +
    '0 fold=0',
    'as|2024,4,7,0,30,0,0,1,utc|utc|2024-04-07T00:30:00+00:00 fold=1',
    'as|2024,3,31,2,0,0,0,1,London|utc|2024-03-31T01:00:00+00:00 fold=0',
    'as|2024,7,4,0,59,5,0,1,-|East|2024-07-04T00:59:05-04:00 fold=0',
    'as|2024,3,10,2,0,5,0,0,-|utc|2024-03-10T07:00:05+00:00 fold=0',
    'as|2024,4,7,23,59,0,123456,1,London|East|2024-04-07T18:59:00.12345' +
    '6-04:00 fold=0',
    'as|2024,11,3,7,59,0,123456,0,-|utc|2024-11-03T12:59:00.123456+00:0' +
    '0 fold=0',
    'as|2024,3,31,0,0,5,123456,0,utc|East|2024-03-30T20:00:05.123456-04' +
    ':00 fold=0',
    'as|2024,10,6,12,30,0,123456,1,utc|East|2024-10-06T08:30:00.123456-' +
    '04:00 fold=0',
    'as|2024,10,6,23,59,0,7000,1,-|East|2024-10-06T23:59:00.007000-04:0' +
    '0 fold=0',
    'as|2024,4,7,1,59,5,7000,1,-|-|2024-04-07T01:59:05.007000-04:00 fol' +
    'd=0',
    'as|2024,11,3,23,59,0,0,0,utc|East|2024-11-03T18:59:00-05:00 fold=0',
    'as|2025,1,1,3,0,0,0,0,utc|-|2024-12-31T22:00:00-05:00 fold=0',
    'as|2024,10,27,12,30,0,123456,0,utc|East|2024-10-27T08:30:00.123456' +
    '-04:00 fold=0',
    'as|2024,11,3,3,59,0,123456,1,utc|-|2024-11-02T23:59:00.123456-04:0' +
    '0 fold=0',
    'as|2024,3,10,2,0,5,0,1,utc|East|2024-03-09T21:00:05-05:00 fold=0',
    'as|2024,2,29,3,59,0,123456,0,-|East|2024-02-29T03:59:00.123456-05:' +
    '00 fold=0',
    'as|2025,1,1,1,30,0,0,1,-|utc|2025-01-01T06:30:00+00:00 fold=0',
    'as|2024,10,6,7,59,0,7000,1,none|-|2024-10-06T07:59:00.007000-04:00' +
    ' fold=0',
    'as|2024,10,27,2,30,0,0,0,none|-|2024-10-27T02:30:00-04:00 fold=0',
    'as|2025,1,1,0,30,5,0,1,London|utc|2025-01-01T00:30:05+00:00 fold=0',
    'as|2024,4,7,12,0,5,0,1,-|-|2024-04-07T12:00:05-04:00 fold=0',
    'as|2024,7,4,6,59,5,0,0,-|-|2024-07-04T06:59:05-04:00 fold=0',
    'as|2024,10,6,2,59,0,0,1,-|-|2024-10-06T02:59:00-04:00 fold=0',
    'as|2024,3,10,1,0,0,0,0,none|-|2024-03-10T01:00:00-05:00 fold=0',
    'as|2024,7,4,6,30,0,0,0,utc|East|2024-07-04T02:30:00-04:00 fold=0',
    'as|2024,3,10,2,30,0,0,0,London|-|2024-03-09T21:30:00-05:00 fold=0',
    'as|2024,2,29,3,59,0,123456,1,-|utc|2024-02-29T08:59:00.123456+00:0' +
    '0 fold=0',
    'as|2024,2,29,1,59,0,123456,1,none|-|2024-02-29T01:59:00.123456-05:' +
    '00 fold=0',
    'as|2024,7,4,7,0,5,123456,1,-|utc|2024-07-04T11:00:05.123456+00:00 ' +
    'fold=0',
    'as|2024,4,7,7,59,5,0,0,-|-|2024-04-07T07:59:05-04:00 fold=0',
    'as|2024,10,27,12,59,5,0,1,-|-|2024-10-27T12:59:05-04:00 fold=0',
    'as|2024,7,4,1,59,5,7000,0,-|utc|2024-07-04T05:59:05.007000+00:00 f' +
    'old=0',
    'as|2024,4,7,6,59,5,7000,1,-|East|2024-04-07T06:59:05.007000-04:00 ' +
    'fold=0',
    'as|2024,3,31,3,30,5,0,1,-|utc|2024-03-31T07:30:05+00:00 fold=0',
    'as|2024,7,4,3,30,0,7000,0,London|utc|2024-07-04T02:30:00.007000+00' +
    ':00 fold=0',
    'as|2024,7,4,1,59,0,123456,0,London|-|2024-07-03T20:59:00.123456-04' +
    ':00 fold=0',
    'as|2024,10,6,1,0,5,0,0,none|East|2024-10-06T01:00:05-04:00 fold=0',
    'as|2024,10,27,2,0,0,0,0,-|-|2024-10-27T02:00:00-04:00 fold=0',
    'as|2024,10,6,6,0,5,0,0,London|-|2024-10-06T01:00:05-04:00 fold=0',
    'as|2024,10,6,23,59,0,7000,0,none|-|2024-10-06T23:59:00.007000-04:0' +
    '0 fold=0',
    'as|2024,10,6,0,59,5,0,1,utc|-|2024-10-05T20:59:05-04:00 fold=0',
    'as|2024,2,29,2,30,5,0,1,-|-|2024-02-29T02:30:05-05:00 fold=0',
    'as|2024,3,31,23,0,5,0,1,none|-|2024-03-31T23:00:05-04:00 fold=0',
    'as|2024,3,10,2,30,0,7000,1,-|East|2024-03-10T01:30:00.007000-05:00' +
    ' fold=0',
    'as|2024,11,3,1,59,0,0,0,-|East|2024-11-03T01:59:00-04:00 fold=0',
    'as|2024,11,3,0,0,0,7000,0,-|East|2024-11-03T00:00:00.007000-04:00 ' +
    'fold=0',
    'as|2024,4,7,1,30,0,0,0,utc|-|2024-04-06T21:30:00-04:00 fold=0',
    'as|2024,4,7,1,0,5,123456,0,London|East|2024-04-06T20:00:05.123456-' +
    '04:00 fold=0',
    'as|2024,7,4,23,59,0,0,0,-|East|2024-07-04T23:59:00-04:00 fold=0',
    'as|2024,3,10,6,30,5,0,0,-|East|2024-03-10T06:30:05-04:00 fold=0',
    'as|2024,4,7,2,30,0,7000,1,-|-|2024-04-07T02:30:00.007000-04:00 fol' +
    'd=0',
    'as|2024,3,31,0,59,5,0,1,none|East|2024-03-31T00:59:05-04:00 fold=0',
    'as|2024,10,6,1,0,0,7000,0,London|utc|2024-10-06T00:00:00.007000+00' +
    ':00 fold=0',
    'as|2024,4,7,1,59,0,0,1,-|-|2024-04-07T01:59:00-04:00 fold=0',
    'as|2024,11,3,0,30,0,0,0,London|utc|2024-11-03T00:30:00+00:00 fold=' +
    '0',
    'as|2024,2,29,12,0,5,7000,1,-|East|2024-02-29T12:00:05.007000-05:00' +
    ' fold=0',
    'as|2024,7,4,2,30,0,0,1,London|East|2024-07-03T21:30:00-04:00 fold=' +
    '0',
    'as|2024,10,27,7,30,5,123456,1,utc|-|2024-10-27T03:30:05.123456-04:' +
    '00 fold=0',
    'as|2024,10,6,3,59,0,0,0,London|utc|2024-10-06T02:59:00+00:00 fold=' +
    '0',
    'as|2024,7,4,0,59,0,0,0,London|utc|2024-07-03T23:59:00+00:00 fold=0',
    'as|2024,7,4,12,0,0,0,0,none|-|2024-07-04T12:00:00-04:00 fold=0',
    'as|2024,11,3,6,59,5,123456,0,utc|utc|2024-11-03T06:59:05.123456+00' +
    ':00 fold=0',
    'as|2024,3,31,1,0,0,0,0,-|-|2024-03-31T01:00:00-04:00 fold=0',
    'as|2024,10,6,2,0,0,0,0,none|East|2024-10-06T02:00:00-04:00 fold=0',
    'as|2024,7,4,6,30,5,0,1,-|East|2024-07-04T06:30:05-04:00 fold=0',
    'as|2024,3,31,2,0,0,0,0,utc|utc|2024-03-31T02:00:00+00:00 fold=0',
    'as|2024,11,3,3,59,5,0,1,none|-|2024-11-03T03:59:05-05:00 fold=0',
    'as|2024,4,7,1,0,0,0,1,London|-|2024-04-06T20:00:00-04:00 fold=0',
    'as|2024,3,10,23,0,0,0,0,London|utc|2024-03-10T23:00:00+00:00 fold=' +
    '0',
    'as|2025,1,1,3,59,0,0,0,London|-|2024-12-31T22:59:00-05:00 fold=0',
    'as|2024,7,4,7,0,0,0,0,-|East|2024-07-04T07:00:00-04:00 fold=0',
    'as|2025,1,1,12,0,0,0,1,London|utc|2025-01-01T12:00:00+00:00 fold=0',
    'as|2024,11,3,1,30,5,123456,1,utc|utc|2024-11-03T01:30:05.123456+00' +
    ':00 fold=1',
    'as|2024,2,29,2,30,5,0,1,none|-|2024-02-29T02:30:05-05:00 fold=0',
    'as|2024,11,3,1,59,0,0,1,-|utc|2024-11-03T06:59:00+00:00 fold=0',
    'as|2025,1,1,3,0,0,0,0,-|East|2025-01-01T03:00:00-05:00 fold=0',
    'as|2024,4,7,7,59,0,0,1,utc|utc|2024-04-07T07:59:00+00:00 fold=1',
    'as|2024,4,7,12,59,0,0,1,-|-|2024-04-07T12:59:00-04:00 fold=0',
    'as|2024,3,31,6,30,0,123456,0,utc|-|2024-03-31T02:30:00.123456-04:0' +
    '0 fold=0',
    'as|2024,3,31,3,0,5,0,0,utc|utc|2024-03-31T03:00:05+00:00 fold=0',
    'as|2025,1,1,2,59,0,123456,1,-|utc|2025-01-01T07:59:00.123456+00:00' +
    ' fold=0',
    'as|2024,3,10,3,30,5,7000,0,utc|-|2024-03-09T22:30:05.007000-05:00 ' +
    'fold=0',
    'as|2024,4,7,23,0,5,7000,0,-|-|2024-04-07T23:00:05.007000-04:00 fol' +
    'd=0',
    'as|2024,4,7,0,0,5,7000,1,-|-|2024-04-07T00:00:05.007000-04:00 fold' +
    '=0',
    'as|2024,3,31,2,0,0,7000,1,none|utc|2024-03-31T06:00:00.007000+00:0' +
    '0 fold=0',
    'as|2024,3,31,6,59,0,123456,1,-|-|2024-03-31T06:59:00.123456-04:00 ' +
    'fold=0',
    'ts|2025,1,1,0,59,0,123456,0,-|1735711140.123456',
    'ts|2024,3,31,7,0,0,0,0,-|1711882800.0',
    'ts|2024,7,4,0,59,0,123456,0,-|1720069140.123456',
    'ts|2024,10,6,1,0,0,7000,1,-|1728190800.007',
    'ts|2024,3,10,12,0,0,0,1,-|1710086400.0',
    'ts|2024,7,4,23,0,5,123456,0,-|1720148405.123456',
    'ts|2024,10,6,23,30,0,0,1,-|1728271800.0',
    'ts|2024,2,29,23,30,0,0,0,-|1709267400.0',
    'ts|2024,10,6,0,30,5,7000,1,-|1728189005.007',
    'ts|2024,2,29,23,0,0,123456,0,-|1709265600.123456',
    'ts|2024,2,29,3,59,0,7000,0,-|1709197140.007',
    'ts|2024,2,29,1,59,0,7000,1,-|1709189940.007',
    'ts|2024,10,6,1,0,5,0,0,-|1728190805.0',
    'ts|2024,3,10,1,0,0,0,0,-|1710050400.0',
    'ts|2024,2,29,1,30,0,123456,0,-|1709188200.123456',
    'ts|2024,10,27,6,59,0,0,1,-|1730026740.0',
    'ts|2024,11,3,6,59,0,123456,1,-|1730635140.123456',
    'ts|2024,7,4,3,59,0,123456,0,-|1720079940.123456',
    'ts|2024,4,7,12,30,5,123456,0,-|1712507405.123456',
    'ts|2024,11,3,1,59,0,7000,1,-|1730617140.007',
    'ts|2024,11,3,1,59,0,123456,1,-|1730617140.123456',
    'ts|2024,10,27,6,30,0,123456,1,-|1730025000.123456',
    'ts|2024,3,10,7,0,0,0,1,-|1710068400.0',
    'ts|2024,3,10,3,59,0,123456,0,-|1710057540.123456',
    'ts|2024,10,6,7,0,5,7000,1,-|1728212405.007',
    'ts|2024,2,29,3,0,0,7000,0,-|1709193600.007',
    'ts|2024,3,10,3,30,5,123456,1,-|1710055805.123456',
    'ts|2024,7,4,12,30,5,0,1,-|1720110605.0',
    'ts|2024,10,27,0,30,0,7000,1,-|1730003400.007',
    'ts|2025,1,1,2,30,0,0,1,-|1735716600.0',
    'ts|2024,3,10,2,0,0,0,1,-|1710050400.0',
    'ts|2025,1,1,1,59,5,0,0,-|1735714745.0',
    'ts|2024,4,7,6,0,0,0,1,-|1712484000.0',
    'ts|2024,3,10,3,30,0,0,0,-|1710055800.0',
    'ts|2024,3,31,2,0,0,0,1,-|1711864800.0',
    'ts|2024,2,29,6,0,0,0,0,-|1709204400.0',
    'ts|2024,10,6,3,30,0,123456,1,-|1728199800.123456',
    'ts|2024,4,7,7,0,0,123456,0,-|1712487600.123456',
    'ts|2024,4,7,2,59,0,7000,1,-|1712473140.007',
    'ts|2024,4,7,2,30,5,7000,1,-|1712471405.007',
    'fromts|0|-|1969-12-31T19:00:00 fold=0',
    'fromts|1730611800|-|2024-11-03T01:30:00 fold=0',
    'fromts|1730615400.25|-|2024-11-03T01:30:00.250000 fold=1',
    'fromts|1711846800|-|2024-03-30T21:00:00 fold=0',
    'fromts|1729990800|-|2024-10-26T21:00:00 fold=0',
    'fromts|1729994400|-|2024-10-26T22:00:00 fold=0',
    'strp|2024 CET|%Y %Z|!time data ''2024 CET'' does not match format ' +
    '''%Y %Z''',
    'strp|2024 EDT|%Y %Z|datetime.datetime(2024, 1, 1, 0, 0)',
    'strp|2024 EST -0500|%Y %Z %z|datetime.datetime(2024, 1, 1, 0, 0, t' +
    'zinfo=datetime.timezone(datetime.timedelta(days=-1, seconds=68400)' +
    ', ''EST''))');
