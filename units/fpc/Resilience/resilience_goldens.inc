{ Recorded by src/resilience_goldens.py; do not edit. }

type
  TNotationCase = record
    Text, Expected: string;
  end;

const
  cNotationCases: array[0..14] of TNotationCase = (
    (Text: '10 per hour';
    Expected: '10 per 1 hour'),
    (Text: '10/hour';
    Expected: '10 per 1 hour'),
    (Text: '100 per day;10/minute';
    Expected: '100 per 1 day; 10 per 1 minute'),
    (Text: '5/2 minutes';
    Expected: '5 per 2 minute'),
    (Text: ' 1 PER 3 Months ';
    Expected: '1 per 3 month'),
    (Text: '1 per second, 2/year | 3 per 4 days';
    Expected: '1 per 1 second; 2 per 1 year; 3 per 4 day'),
    (Text: '10';
    Expected: 'ValueError: couldn''t parse rate limit string ''10'''),
    (Text: '';
    Expected: 'ValueError: couldn''t parse rate limit string '''''),
    (Text: 'per hour';
    Expected: 'ValueError: couldn''t parse rate limit string ''per hour'''),
    (Text: '10 hours';
    Expected: 'ValueError: couldn''t parse rate limit string ''10 hours'''),
    (Text: '10 per week';
    Expected: 'ValueError: no granularity matched for week'),
    (Text: '1/second;';
    Expected: 'ValueError: couldn''t parse rate limit string ''1/second;'''),
    (Text: '1perhour';
    Expected: '1 per 1 hour'),
    (Text: '0/minute';
    Expected: '0 per 1 minute'),
    (Text: '5 / 1second';
    Expected: '5 per 1 second'));

type
  TLimitCase = record
    Strategy, Limit, Script, Expected: string;
  end;

const
  cLimitCases: array[0..11] of TLimitCase = (
    (Strategy: 'fixed-window';
    Limit: '2/minute';
    Script: '15/1 30/1 0/1 15/1 45/1 0/1 30/2 0/1 0/2 0/1 7.5/1 45/2 0/1 0/1 15' +
    '/2 7.5/1 45/1 45/1 0/1 15/1 45/1 45/1 45/1 30/2 15/2 45/2 15/1 7.5' +
    '/1 7.5/1 45/1 45/2 15/2 15/1 0/2 7.5/1 7.5/2 30/1 0/1 15/1 45/2 45' +
    '/2 0/1 15/2 0/1 15/2 15/2 15/1 30/1 7.5/1 30/1 7.5/1 7.5/1 30/2 30' +
    '/1 7.5/2 30/1 7.5/2 45/1 30/1 30/1';
    Expected: '11 1 60.0000|11 0 30.0000|00 0 30.0000|00 0 15.0000|11 1 60.0000|1' +
    '1 0 60.0000|00 0 30.0000|00 0 30.0000|00 0 30.0000|00 0 30.0000|00' +
    ' 0 22.5000|11 0 60.0000|00 0 60.0000|00 0 60.0000|00 0 45.0000|00 ' +
    '0 37.5000|11 1 60.0000|11 0 15.0000|00 0 15.0000|11 1 60.0000|11 0' +
    ' 15.0000|11 1 60.0000|11 0 15.0000|11 0 60.0000|00 0 45.0000|11 0 ' +
    '60.0000|00 0 45.0000|00 0 37.5000|00 0 30.0000|11 1 60.0000|00 0 1' +
    '5.0000|11 0 60.0000|00 0 45.0000|00 0 45.0000|00 0 37.5000|00 0 30' +
    '.0000|11 1 60.0000|11 0 60.0000|00 0 45.0000|11 0 60.0000|00 0 15.' +
    '0000|00 0 15.0000|11 0 60.0000|00 0 60.0000|00 0 45.0000|00 0 30.0' +
    '000|00 0 15.0000|11 1 60.0000|11 0 52.5000|00 0 22.5000|00 0 15.00' +
    '00|00 0 7.5000|11 0 60.0000|00 0 30.0000|00 0 22.5000|11 1 60.0000' +
    '|00 0 52.5000|00 0 7.5000|11 1 60.0000|11 0 30.0000'),
    (Strategy: 'fixed-window';
    Limit: '10 per 3 seconds';
    Script: '0/1 0/1 0/1 0/2 0.5/1 0.25/1 0/1 0.25/1 0.5/1 0/1 0.25/2 0.25/2 0.' +
    '25/1 0.25/2 0/1 0/1 0.25/1 0/1 0.5/1 0/1 0.5/1 0.5/1 0.25/1 0/1 0.' +
    '5/2 0/1 0.25/1 0.25/1 0/2 0.25/2 0.25/1 0/1 0/1 0.25/2 0/1 0/1 0/1' +
    ' 0.5/1 0/1 0.5/1 0/1 0/1 0/1 0/2 0/1 0.5/2 0.25/1 0/1 0.25/1 0/1 0' +
    '.25/1 0.25/1 0/1 0/2 0/1 0/2 0.5/1 0.25/1 0/1 0.25/1';
    Expected: '11 9 3.0000|11 8 3.0000|11 7 3.0000|11 5 3.0000|11 4 2.5000|11 3 2' +
    '.2500|11 2 2.2500|11 1 2.0000|11 0 1.5000|00 0 1.5000|00 0 1.2500|' +
    '00 0 1.0000|00 0 0.7500|00 0 0.5000|00 0 0.5000|00 0 0.5000|00 0 0' +
    '.2500|00 0 0.2500|11 9 3.0000|11 8 3.0000|11 7 2.5000|11 6 2.0000|' +
    '11 5 1.7500|11 4 1.7500|11 2 1.2500|11 1 1.2500|11 0 1.0000|00 0 0' +
    '.7500|00 0 0.7500|00 0 0.5000|00 0 0.2500|00 0 0.2500|00 0 0.2500|' +
    '11 8 3.0000|11 7 3.0000|11 6 3.0000|11 5 3.0000|11 4 2.5000|11 3 2' +
    '.5000|11 2 2.0000|11 1 2.0000|11 0 2.0000|00 0 2.0000|00 0 2.0000|' +
    '00 0 2.0000|00 0 1.5000|00 0 1.2500|00 0 1.2500|00 0 1.0000|00 0 1' +
    '.0000|00 0 0.7500|00 0 0.5000|00 0 0.5000|00 0 0.5000|00 0 0.5000|' +
    '00 0 0.5000|11 9 3.0000|11 8 2.7500|11 7 2.7500|11 6 2.5000'),
    (Strategy: 'fixed-window';
    Limit: '5/2 minutes';
    Script: '24/1 24/1 0/2 24/2 0/1 6/1 0/1 36/2 6/2 12/1 36/1 0/1 0/1 24/1 6/1' +
    ' 12/1 12/1 36/1 12/2 6/1 12/2 36/2 36/1 36/1 36/1 24/1 36/1 6/1 6/' +
    '2 36/1 36/1 12/2 0/1 6/1 12/1 0/2 36/1 0/2 12/1 12/2 36/2 36/1 36/' +
    '1 36/1 24/1 24/1 24/2 12/1 6/2 0/1 12/1 6/1 6/1 6/2 6/1 24/2 6/1 6' +
    '/2 36/2 12/2';
    Expected: '11 4 120.0000|11 3 96.0000|11 1 96.0000|00 0 72.0000|00 0 72.0000|' +
    '00 0 66.0000|00 0 66.0000|00 0 30.0000|00 0 24.0000|00 0 12.0000|1' +
    '1 4 120.0000|11 3 120.0000|11 2 120.0000|11 1 96.0000|11 0 90.0000' +
    '|00 0 78.0000|00 0 66.0000|00 0 30.0000|00 0 18.0000|00 0 12.0000|' +
    '11 3 120.0000|11 1 84.0000|11 0 48.0000|00 0 12.0000|11 4 120.0000' +
    '|11 3 96.0000|11 2 60.0000|11 1 54.0000|00 0 48.0000|00 0 12.0000|' +
    '11 4 120.0000|11 2 108.0000|11 1 108.0000|11 0 102.0000|00 0 90.00' +
    '00|00 0 90.0000|00 0 54.0000|00 0 54.0000|00 0 42.0000|00 0 30.000' +
    '0|11 3 120.0000|11 2 84.0000|11 1 48.0000|11 0 12.0000|11 4 120.00' +
    '00|11 3 96.0000|11 1 72.0000|11 0 60.0000|00 0 54.0000|00 0 54.000' +
    '0|00 0 42.0000|00 0 36.0000|00 0 30.0000|00 0 24.0000|00 0 18.0000' +
    '|11 3 120.0000|11 2 114.0000|11 0 108.0000|00 0 72.0000|00 0 60.00' +
    '00'),
    (Strategy: 'fixed-window';
    Limit: '1/second';
    Script: '0.25/1 0.5/1 0.5/1 0.5/2 1/1 1/1 1.5/1 1.5/1 0/1 0/1 0.5/1 0/1 0.5' +
    '/1 1/1 1/1 1.5/2 0.5/1 0.5/1 0.25/2 0/1 0/1 0.5/1 1.5/1 0/1 0/2 0/' +
    '1 1.5/2 0.5/1 0/1 0/1 0.5/1 0.25/1 0.5/1 1.5/1 0.5/2 1.5/1 0.5/1 0' +
    '/1 0/1 0/1 1.5/2 0.25/2 0/2 1/2 1.5/1 0.25/1 0.5/1 0.25/2 0.5/1 0.' +
    '25/1 0/1 1/1 0/1 1/1 1.5/1 0.5/1 1/1 0.25/1 1/1 0.5/1';
    Expected: '11 0 1.0000|00 0 0.5000|11 0 1.0000|00 0 0.5000|11 0 1.0000|11 0 1' +
    '.0000|11 0 1.0000|11 0 1.0000|00 0 1.0000|00 0 1.0000|00 0 0.5000|' +
    '00 0 0.5000|11 0 1.0000|11 0 1.0000|11 0 1.0000|00 0 1.0000|00 0 0' +
    '.5000|11 0 1.0000|00 0 0.7500|00 0 0.7500|00 0 0.7500|00 0 0.2500|' +
    '11 0 1.0000|00 0 1.0000|00 0 1.0000|00 0 1.0000|00 0 1.0000|00 0 0' +
    '.5000|00 0 0.5000|00 0 0.5000|11 0 1.0000|00 0 0.7500|00 0 0.2500|' +
    '11 0 1.0000|00 0 0.5000|11 0 1.0000|00 0 0.5000|00 0 0.5000|00 0 0' +
    '.5000|00 0 0.5000|00 0 1.0000|00 0 0.7500|00 0 0.7500|00 0 1.0000|' +
    '11 0 1.0000|00 0 0.7500|00 0 0.2500|00 0 1.0000|00 0 0.5000|00 0 0' +
    '.2500|00 0 0.2500|11 0 1.0000|00 0 1.0000|11 0 1.0000|11 0 1.0000|' +
    '00 0 0.5000|11 0 1.0000|00 0 0.7500|11 0 1.0000|00 0 0.5000'),
    (Strategy: 'moving-window';
    Limit: '2/minute';
    Script: '15/1 7.5/1 15/1 15/1 0/1 30/1 30/1 45/1 7.5/1 0/1 0/1 30/1 30/1 15' +
    '/1 7.5/1 45/1 45/2 15/2 7.5/1 45/1 0/2 45/1 45/1 45/1 0/1 0/1 15/1' +
    ' 30/2 45/1 0/1 30/1 0/2 0/1 45/1 30/1 0/1 7.5/1 7.5/2 30/2 0/2 15/' +
    '1 45/1 0/1 15/1 15/1 0/2 0/2 15/1 7.5/2 15/1 30/2 30/1 45/1 15/1 3' +
    '0/1 15/2 0/2 15/2 7.5/1 0/1';
    Expected: '11 1 60.0000|11 0 52.5000|00 0 37.5000|00 0 22.5000|00 0 22.5000|1' +
    '1 1 60.0000|11 0 30.0000|11 0 15.0000|00 0 7.5000|00 0 7.5000|00 0' +
    ' 7.5000|11 0 22.5000|11 0 30.0000|00 0 15.0000|00 0 7.5000|11 1 60' +
    '.0000|00 1 15.0000|11 0 60.0000|00 0 52.5000|00 0 7.5000|00 0 7.50' +
    '00|11 1 60.0000|11 0 15.0000|11 0 15.0000|00 0 15.0000|00 0 15.000' +
    '0|11 0 45.0000|00 0 15.0000|11 1 60.0000|11 0 60.0000|00 0 30.0000' +
    '|00 0 30.0000|00 0 30.0000|11 1 60.0000|11 0 30.0000|00 0 30.0000|' +
    '00 0 22.5000|00 0 15.0000|00 1 15.0000|00 1 15.0000|11 1 60.0000|1' +
    '1 0 15.0000|00 0 15.0000|11 0 45.0000|00 0 30.0000|00 0 30.0000|00' +
    ' 0 30.0000|00 0 15.0000|00 0 7.5000|11 0 7.5000|00 1 30.0000|11 1 ' +
    '60.0000|11 0 15.0000|11 0 45.0000|00 0 15.0000|00 1 15.0000|00 1 1' +
    '5.0000|11 0 60.0000|00 0 52.5000|00 0 52.5000'),
    (Strategy: 'moving-window';
    Limit: '10 per 3 seconds';
    Script: '0/1 0.25/1 0.5/1 0/1 0/2 0.25/2 0/1 0/2 0.25/2 0.25/1 0.25/1 0.25/' +
    '1 0/1 0/1 0.25/2 0/1 0/1 0.25/1 0/2 0.25/1 0.25/2 0.25/1 0.25/1 0/' +
    '1 0/1 0.25/2 0.5/1 0/1 0.25/1 0.25/1 0/1 0.25/2 0.5/1 0.25/2 0/1 0' +
    '/2 0.25/1 0.25/1 0.25/1 0.25/1 0.25/2 0.5/2 0/1 0/1 0/2 0.5/1 0.25' +
    '/1 0.25/2 0/1 0/1 0/1 0.5/1 0.25/1 0.25/1 0.5/1 0/2 0.25/2 0.5/1 0' +
    '.25/1 0.25/1';
    Expected: '11 9 3.0000|11 8 2.7500|11 7 2.2500|11 6 2.2500|11 4 2.2500|11 2 2' +
    '.0000|11 1 2.0000|00 1 2.0000|00 1 1.7500|11 0 1.5000|00 0 1.2500|' +
    '00 0 1.0000|00 0 1.0000|00 0 1.0000|00 0 0.7500|00 0 0.7500|00 0 0' +
    '.7500|00 0 0.5000|00 0 0.5000|00 0 0.2500|00 1 0.2500|11 1 0.5000|' +
    '11 0 0.2500|00 0 0.2500|00 0 0.2500|11 2 0.2500|11 4 0.2500|11 3 0' +
    '.2500|11 3 1.7500|11 2 1.5000|11 1 1.5000|00 1 1.2500|11 0 0.7500|' +
    '00 0 0.5000|00 0 0.5000|00 0 0.5000|00 0 0.2500|11 0 0.2500|11 0 0' +
    '.2500|11 1 0.5000|00 1 0.2500|11 2 0.2500|11 1 0.2500|11 0 0.2500|' +
    '00 0 0.2500|11 1 0.5000|11 0 0.2500|00 1 0.7500|11 0 0.7500|00 0 0' +
    '.7500|00 0 0.7500|00 0 0.2500|11 0 0.2500|11 0 0.2500|11 0 0.5000|' +
    '00 0 0.5000|00 0 0.2500|11 3 0.2500|11 3 0.2500|11 3 0.2500'),
    (Strategy: 'moving-window';
    Limit: '5/2 minutes';
    Script: '24/1 36/1 6/1 0/1 6/2 24/2 24/1 0/1 0/2 24/2 0/1 24/2 24/1 0/1 6/1' +
    ' 36/1 24/1 36/1 0/1 6/1 12/1 12/2 0/1 0/1 36/1 24/1 6/1 0/1 24/1 1' +
    '2/1 24/1 36/1 0/2 12/1 0/1 24/2 0/1 6/2 12/1 24/1 12/2 12/2 6/1 12' +
    '/1 6/2 6/1 6/1 24/1 12/1 0/2 36/1 6/2 24/1 36/1 24/1 6/1 36/1 24/1' +
    ' 0/1 24/2';
    Expected: '11 4 120.0000|11 3 84.0000|11 2 78.0000|11 1 78.0000|00 1 72.0000|' +
    '00 1 48.0000|11 0 24.0000|00 0 24.0000|00 0 24.0000|00 1 36.0000|1' +
    '1 0 36.0000|00 0 12.0000|11 2 48.0000|11 1 48.0000|11 0 42.0000|00' +
    ' 0 6.0000|11 0 6.0000|11 0 18.0000|00 0 18.0000|00 0 12.0000|11 1 ' +
    '6.0000|11 0 54.0000|00 0 54.0000|00 0 54.0000|00 0 18.0000|11 0 30' +
    '.0000|00 0 24.0000|00 0 24.0000|11 0 18.0000|00 0 6.0000|11 2 54.0' +
    '000|11 1 18.0000|00 1 18.0000|11 0 6.0000|00 0 6.0000|00 1 12.0000' +
    '|11 0 12.0000|00 0 6.0000|11 0 30.0000|00 0 6.0000|00 1 30.0000|00' +
    ' 1 18.0000|11 0 12.0000|11 0 12.0000|00 0 6.0000|11 0 24.0000|00 0' +
    ' 18.0000|11 0 12.0000|11 0 54.0000|00 0 54.0000|00 0 18.0000|00 0 ' +
    '12.0000|11 1 12.0000|11 1 6.0000|11 2 60.0000|11 1 54.0000|11 0 18' +
    '.0000|11 0 30.0000|00 0 30.0000|00 0 6.0000'),
    (Strategy: 'moving-window';
    Limit: '1/second';
    Script: '0.5/1 0/1 0.5/1 0.25/2 0/1 1/1 0.5/2 0.25/1 0/1 0.5/1 0.5/2 0/1 1/' +
    '1 0.5/2 0/1 1/1 0.5/2 0.25/1 0.5/2 0/2 0.25/2 0/2 0/2 0/1 0.5/1 0/' +
    '1 0.5/1 0.5/1 0.5/1 0.5/1 0/1 0/1 0/2 1/2 0.5/2 1/1 1/1 0/1 0.25/1' +
    ' 0.5/1 1/1 1.5/1 1.5/1 1/1 0.25/2 0/1 1/1 0.25/2 0/1 0.5/1 0.25/1 ' +
    '1/2 1/1 0.25/1 1/2 1.5/1 1.5/1 0.5/1 0.5/1 0.5/1';
    Expected: '11 0 1.0000|00 0 1.0000|00 0 0.5000|00 0 0.2500|00 0 0.2500|11 0 1' +
    '.0000|00 0 0.5000|00 0 0.2500|00 0 0.2500|11 0 1.0000|00 0 0.5000|' +
    '00 0 0.5000|11 0 1.0000|00 0 0.5000|00 0 0.5000|11 0 1.0000|00 0 0' +
    '.5000|00 0 0.2500|00 1 1.0000|00 1 1.0000|00 1 1.0000|00 1 1.0000|' +
    '00 1 1.0000|11 0 1.0000|00 0 0.5000|00 0 0.5000|11 0 1.0000|00 0 0' +
    '.5000|11 0 1.0000|00 0 0.5000|00 0 0.5000|00 0 0.5000|00 0 0.5000|' +
    '00 1 1.0000|00 1 1.0000|11 0 1.0000|11 0 1.0000|00 0 1.0000|00 0 0' +
    '.7500|00 0 0.2500|11 0 1.0000|11 0 1.0000|11 0 1.0000|11 0 1.0000|' +
    '00 0 0.7500|00 0 0.7500|11 0 1.0000|00 0 0.7500|00 0 0.7500|00 0 0' +
    '.2500|11 0 1.0000|00 1 1.0000|11 0 1.0000|00 0 0.7500|00 1 1.0000|' +
    '11 0 1.0000|11 0 1.0000|00 0 0.5000|11 0 1.0000|00 0 0.5000'),
    (Strategy: 'sliding-window-counter';
    Limit: '2/minute';
    Script: '15/1 30/1 7.5/1 7.5/1 15/1 15/1 30/1 7.5/1 0/2 0/1 0/2 7.5/2 15/1 ' +
    '15/1 0/1 7.5/1 0/1 45/1 30/1 0/1 45/1 7.5/1 15/1 7.5/1 7.5/1 0/1 0' +
    '/1 30/1 7.5/1 0/1 0/2 45/2 0/2 0/2 45/1 45/1 7.5/2 15/2 15/1 30/1 ' +
    '15/1 30/2 0/1 7.5/2 30/1 0/2 7.5/2 0/1 30/1 30/1 7.5/1 0/1 30/1 45' +
    '/1 45/1 7.5/1 15/1 45/1 0/1 30/2';
    Expected: '11 1 5.0000|11 1 35.0000|11 0 27.5000|00 0 20.0000|00 0 5.0000|11 ' +
    '0 20.0000|11 0 20.0000|00 0 12.5000|00 0 12.5000|00 0 12.5000|00 0' +
    ' 12.5000|00 0 5.0000|11 0 20.0000|00 0 5.0000|00 0 5.0000|11 0 27.' +
    '5000|00 0 27.5000|11 0 12.5000|11 0 12.5000|00 0 12.5000|11 1 27.5' +
    '000|11 0 20.0000|00 0 5.0000|11 0 27.5000|00 0 20.0000|00 0 20.000' +
    '0|00 0 20.0000|11 0 20.0000|00 0 12.5000|00 0 12.5000|00 0 12.5000' +
    '|11 0 27.5000|00 0 27.5000|00 0 27.5000|11 0 12.5000|11 1 57.5000|' +
    '00 1 50.0000|00 1 35.0000|11 0 20.0000|11 0 20.0000|00 0 5.0000|00' +
    ' 1 5.0000|11 0 5.0000|00 1 27.5000|11 1 27.5000|00 1 27.5000|00 1 ' +
    '20.0000|11 0 20.0000|11 0 20.0000|11 0 20.0000|00 0 12.5000|00 0 1' +
    '2.5000|11 0 12.5000|11 1 57.5000|11 0 12.5000|00 0 5.0000|11 0 20.' +
    '0000|11 0 5.0000|00 0 5.0000|00 1 5.0000'),
    (Strategy: 'sliding-window-counter';
    Limit: '10 per 3 seconds';
    Script: '0/1 0/1 0.25/1 0/2 0/1 0/2 0.5/1 0.25/1 0.5/1 0/2 0.5/1 0.25/1 0/1' +
    ' 0/1 0/1 0.25/1 0.25/2 0.5/1 0.25/1 0.5/1 0.25/2 0.25/2 0.5/2 0/1 ' +
    '0/2 0.25/1 0.25/2 0/2 0.25/1 0/1 0.25/2 0.25/1 0.25/1 0/1 0/1 0.5/' +
    '1 0/2 0/1 0/1 0/1 0.25/1 0/1 0/1 0.5/1 0/1 0.5/1 0.25/1 0.25/2 0/1' +
    ' 0.5/1 0.25/1 0/1 0/2 0/1 0.25/2 0/1 0/1 0.25/2 0.5/1 0.25/2';
    Expected: '11 9 2.0000|11 8 2.0000|11 7 1.7500|11 5 1.7500|11 4 1.7500|11 2 1' +
    '.7500|11 1 1.2500|11 0 1.0000|00 0 0.5000|00 0 0.5000|00 0 0.0000|' +
    '11 0 0.0500|00 0 0.0500|00 0 0.0500|00 0 0.0500|11 0 0.1000|00 1 0' +
    '.1500|11 2 0.2500|11 1 0.0000|11 2 0.1000|11 1 0.1500|11 0 0.2000|' +
    '00 1 0.0000|11 0 0.0000|00 0 0.0000|11 0 0.0833|00 1 0.1667|00 1 0' +
    '.1667|11 1 0.2500|11 0 0.2500|00 0 0.0000|11 0 0.0833|11 0 0.1667|' +
    '00 0 0.1667|00 0 0.1667|11 1 0.3333|00 1 0.3333|11 0 0.3333|00 0 0' +
    '.3333|00 0 0.3333|00 0 0.0833|00 0 0.0833|00 0 0.0833|11 1 0.2500|' +
    '11 0 0.2500|11 0 0.0500|11 0 0.1000|00 1 0.1500|11 0 0.1500|11 1 0' +
    '.2500|11 0 0.0000|00 0 0.0000|00 0 0.0000|00 0 0.0000|00 1 0.0500|' +
    '11 0 0.0500|00 0 0.0500|00 1 0.1000|11 2 0.2000|11 1 0.2500'),
    (Strategy: 'sliding-window-counter';
    Limit: '5/2 minutes';
    Script: '12/1 24/1 36/1 12/1 0/2 6/1 36/1 12/1 12/1 0/1 6/1 12/2 24/1 0/1 2' +
    '4/1 36/1 0/1 0/1 12/1 36/1 36/1 24/1 36/1 6/1 36/2 6/1 0/1 6/2 0/1' +
    ' 6/1 24/1 0/1 36/1 36/2 36/2 6/1 0/1 0/1 24/1 6/1 0/1 0/1 6/2 6/2 ' +
    '36/1 36/1 0/1 0/2 36/1 24/2 24/1 24/1 6/1 12/1 0/1 12/1 0/1 36/2 3' +
    '6/1 12/1';
    Expected: '11 4 68.0000|11 3 44.0000|11 2 8.0000|11 2 36.0000|11 0 36.0000|00' +
    ' 0 30.0000|11 0 34.0000|00 0 22.0000|00 0 10.0000|00 0 10.0000|00 ' +
    '0 4.0000|00 1 32.0000|11 0 8.0000|00 0 8.0000|11 0 8.0000|11 1 20.' +
    '0000|11 0 20.0000|00 0 20.0000|00 0 8.0000|11 1 20.0000|11 1 14.00' +
    '00|11 1 20.0000|11 1 14.0000|11 0 8.0000|00 1 2.0000|11 1 26.0000|' +
    '11 0 26.0000|00 0 20.0000|00 0 20.0000|00 0 14.0000|11 0 20.0000|0' +
    '0 0 20.0000|11 0 14.0000|00 1 8.0000|11 0 2.0000|11 0 26.0000|00 0' +
    ' 26.0000|00 0 26.0000|00 0 2.0000|11 0 26.0000|00 0 26.0000|00 0 2' +
    '6.0000|00 0 20.0000|00 0 14.0000|11 0 8.0000|11 1 20.0000|11 0 20.' +
    '0000|00 0 20.0000|11 0 8.0000|00 1 8.0000|11 1 8.0000|11 1 14.0000' +
    '|11 0 8.0000|11 0 26.0000|00 0 26.0000|00 0 14.0000|00 0 14.0000|0' +
    '0 1 8.0000|11 1 2.0000|11 1 20.0000'),
    (Strategy: 'sliding-window-counter';
    Limit: '1/second';
    Script: '0/1 0.25/1 0.25/1 0.25/1 0.25/2 0.5/1 1/2 1/1 0/2 0.25/1 0.25/2 1.' +
    '5/1 1.5/1 0.25/1 0/1 0/1 0.5/1 0/1 0/1 0/1 0/1 1.5/1 0.25/1 1/1 0.' +
    '25/1 0.25/1 0/1 0/1 1/1 0.25/1 0.25/1 0.5/1 1/1 0/1 0.5/1 0/1 0.5/' +
    '2 0.5/1 1/1 1/1 0.5/2 0/1 0/1 0.25/2 0/1 0.5/1 0/1 1/1 1/1 1/1 1.5' +
    '/1 1.5/1 0.5/1 0.25/2 0.25/1 0/2 1.5/1 0.5/1 0/2 1/1';
    Expected: '11 0 0.0000|00 0 0.7500|00 0 0.5000|00 0 0.2500|00 0 0.0000|11 0 0' +
    '.5000|00 1 0.5000|11 0 0.5000|00 0 0.5000|00 0 0.2500|00 0 0.0000|' +
    '11 0 0.5000|11 0 0.0000|00 0 0.7500|00 0 0.7500|00 0 0.7500|00 0 0' +
    '.2500|00 0 0.2500|00 0 0.2500|00 0 0.2500|00 0 0.2500|11 0 0.7500|' +
    '00 0 0.5000|11 0 0.5000|00 0 0.2500|00 0 0.0000|00 0 0.0000|00 0 0' +
    '.0000|11 0 0.0000|00 0 0.7500|00 0 0.5000|00 0 0.0000|11 0 0.0000|' +
    '00 0 0.0000|00 0 0.5000|00 0 0.5000|00 0 0.0000|11 0 0.5000|11 0 0' +
    '.5000|11 0 0.5000|00 0 0.0000|00 0 0.0000|00 0 0.0000|00 1 0.7500|' +
    '11 0 0.7500|00 0 0.2500|00 0 0.2500|11 0 0.2500|11 0 0.2500|11 0 0' +
    '.2500|11 0 0.7500|11 0 0.2500|11 0 0.7500|00 0 0.5000|00 0 0.2500|' +
    '00 0 0.2500|11 0 0.7500|00 0 0.2500|00 0 0.2500|11 0 0.2500'));

type
  TBreakerCase = record
    FailMax, Timeout, Threshold: Integer; ThrowNew: Boolean; Script, Expected: string;
  end;

const
  cBreakerCases: array[0..17] of TBreakerCase = (
    (FailMax: 2;
    Timeout: 5;
    Threshold: 1;
    ThrowNew: True;
    Script: 's f s f f s 4 s 2 s f f';
    Expected: 'closed 0 0  [call, success]|closed 1 0 ValueError: bad [call, fail' +
    'ure ValueError]|closed 0 0  [call, success]|closed 1 0 ValueError:' +
    ' bad [call, failure ValueError]|open 2 0 CircuitBreakerError: Fail' +
    'ures threshold reached, circuit breaker opened [call, failure Valu' +
    'eError, closed>open]|open 2 0 CircuitBreakerError: Timeout not ela' +
    'psed yet, circuit breaker still open []|open 2 0  []|open 2 0 Circ' +
    'uitBreakerError: Timeout not elapsed yet, circuit breaker still op' +
    'en []|open 2 0  []|closed 0 0  [open>half-open, call, half-open>cl' +
    'osed, success]|closed 1 0 ValueError: bad [call, failure ValueErro' +
    'r]|open 2 0 CircuitBreakerError: Failures threshold reached, circu' +
    'it breaker opened [call, failure ValueError, closed>open]'),
    (FailMax: 2;
    Timeout: 5;
    Threshold: 1;
    ThrowNew: True;
    Script: 'f x f f f 6 f 6 x s';
    Expected: 'closed 1 0 ValueError: bad [call, failure ValueError]|closed 0 0 K' +
    'eyError: ''k'' [call, success]|closed 1 0 ValueError: bad [call, f' +
    'ailure ValueError]|open 2 0 CircuitBreakerError: Failures threshol' +
    'd reached, circuit breaker opened [call, failure ValueError, close' +
    'd>open]|open 2 0 CircuitBreakerError: Timeout not elapsed yet, cir' +
    'cuit breaker still open []|open 2 0  []|open 3 0 CircuitBreakerErr' +
    'or: Trial call failed, circuit breaker opened [open>half-open, cal' +
    'l, failure ValueError, half-open>open]|open 3 0  []|closed 0 0 Key' +
    'Error: ''k'' [open>half-open, call, half-open>closed, success]|clo' +
    'sed 0 0  [call, success]'),
    (FailMax: 2;
    Timeout: 5;
    Threshold: 1;
    ThrowNew: True;
    Script: 'f f 5 f 5 s f f';
    Expected: 'closed 1 0 ValueError: bad [call, failure ValueError]|open 2 0 Cir' +
    'cuitBreakerError: Failures threshold reached, circuit breaker open' +
    'ed [call, failure ValueError, closed>open]|open 2 0  []|open 3 0 C' +
    'ircuitBreakerError: Trial call failed, circuit breaker opened [ope' +
    'n>half-open, call, failure ValueError, half-open>open]|open 3 0  [' +
    ']|closed 0 0  [open>half-open, call, half-open>closed, success]|cl' +
    'osed 1 0 ValueError: bad [call, failure ValueError]|open 2 0 Circu' +
    'itBreakerError: Failures threshold reached, circuit breaker opened' +
    ' [call, failure ValueError, closed>open]'),
    (FailMax: 2;
    Timeout: 5;
    Threshold: 1;
    ThrowNew: True;
    Script: 'o s 11 s s f f f 20 s f s';
    Expected: 'open 0 0  [closed>open]|open 0 0 CircuitBreakerError: Timeout not ' +
    'elapsed yet, circuit breaker still open []|open 0 0  []|closed 0 0' +
    '  [open>half-open, call, half-open>closed, success]|closed 0 0  [c' +
    'all, success]|closed 1 0 ValueError: bad [call, failure ValueError' +
    ']|open 2 0 CircuitBreakerError: Failures threshold reached, circui' +
    't breaker opened [call, failure ValueError, closed>open]|open 2 0 ' +
    'CircuitBreakerError: Timeout not elapsed yet, circuit breaker stil' +
    'l open []|open 2 0  []|closed 0 0  [open>half-open, call, half-ope' +
    'n>closed, success]|closed 1 0 ValueError: bad [call, failure Value' +
    'Error]|closed 0 0  [call, success]'),
    (FailMax: 2;
    Timeout: 5;
    Threshold: 1;
    ThrowNew: True;
    Script: 'h f c f f f c s h s s';
    Expected: 'half-open 0 0  [closed>half-open]|open 1 0 CircuitBreakerError: Tr' +
    'ial call failed, circuit breaker opened [call, failure ValueError,' +
    ' half-open>open]|closed 0 0  [open>closed]|closed 1 0 ValueError: ' +
    'bad [call, failure ValueError]|open 2 0 CircuitBreakerError: Failu' +
    'res threshold reached, circuit breaker opened [call, failure Value' +
    'Error, closed>open]|open 2 0 CircuitBreakerError: Timeout not elap' +
    'sed yet, circuit breaker still open []|closed 0 0  [open>closed]|c' +
    'losed 0 0  [call, success]|half-open 0 0  [closed>half-open]|close' +
    'd 0 0  [call, half-open>closed, success]|closed 0 0  [call, succes' +
    's]'),
    (FailMax: 2;
    Timeout: 5;
    Threshold: 1;
    ThrowNew: True;
    Script: 'x x x x f s f';
    Expected: 'closed 0 0 KeyError: ''k'' [call, success]|closed 0 0 KeyError: ''' +
    'k'' [call, success]|closed 0 0 KeyError: ''k'' [call, success]|clo' +
    'sed 0 0 KeyError: ''k'' [call, success]|closed 1 0 ValueError: bad' +
    ' [call, failure ValueError]|closed 0 0  [call, success]|closed 1 0' +
    ' ValueError: bad [call, failure ValueError]'),
    (FailMax: 3;
    Timeout: 10;
    Threshold: 2;
    ThrowNew: True;
    Script: 's f s f f s 4 s 2 s f f';
    Expected: 'closed 0 0  [call, success]|closed 1 0 ValueError: bad [call, fail' +
    'ure ValueError]|closed 0 0  [call, success]|closed 1 0 ValueError:' +
    ' bad [call, failure ValueError]|closed 2 0 ValueError: bad [call, ' +
    'failure ValueError]|closed 0 0  [call, success]|closed 0 0  []|clo' +
    'sed 0 0  [call, success]|closed 0 0  []|closed 0 0  [call, success' +
    ']|closed 1 0 ValueError: bad [call, failure ValueError]|closed 2 0' +
    ' ValueError: bad [call, failure ValueError]'),
    (FailMax: 3;
    Timeout: 10;
    Threshold: 2;
    ThrowNew: True;
    Script: 'f x f f f 6 f 6 x s';
    Expected: 'closed 1 0 ValueError: bad [call, failure ValueError]|closed 0 0 K' +
    'eyError: ''k'' [call, success]|closed 1 0 ValueError: bad [call, f' +
    'ailure ValueError]|closed 2 0 ValueError: bad [call, failure Value' +
    'Error]|open 3 0 CircuitBreakerError: Failures threshold reached, c' +
    'ircuit breaker opened [call, failure ValueError, closed>open]|open' +
    ' 3 0  []|open 3 0 CircuitBreakerError: Timeout not elapsed yet, ci' +
    'rcuit breaker still open []|open 3 0  []|half-open 0 1 KeyError: ''' +
    'k'' [open>half-open, call, success]|closed 0 0  [call, half-open>c' +
    'losed, success]'),
    (FailMax: 3;
    Timeout: 10;
    Threshold: 2;
    ThrowNew: True;
    Script: 'f f 5 f 5 s f f';
    Expected: 'closed 1 0 ValueError: bad [call, failure ValueError]|closed 2 0 V' +
    'alueError: bad [call, failure ValueError]|closed 2 0  []|open 3 0 ' +
    'CircuitBreakerError: Failures threshold reached, circuit breaker o' +
    'pened [call, failure ValueError, closed>open]|open 3 0  []|open 3 ' +
    '0 CircuitBreakerError: Timeout not elapsed yet, circuit breaker st' +
    'ill open []|open 3 0 CircuitBreakerError: Timeout not elapsed yet,' +
    ' circuit breaker still open []|open 3 0 CircuitBreakerError: Timeo' +
    'ut not elapsed yet, circuit breaker still open []'),
    (FailMax: 3;
    Timeout: 10;
    Threshold: 2;
    ThrowNew: True;
    Script: 'o s 11 s s f f f 20 s f s';
    Expected: 'open 0 0  [closed>open]|open 0 0 CircuitBreakerError: Timeout not ' +
    'elapsed yet, circuit breaker still open []|open 0 0  []|half-open ' +
    '0 1  [open>half-open, call, success]|closed 0 0  [call, half-open>' +
    'closed, success]|closed 1 0 ValueError: bad [call, failure ValueEr' +
    'ror]|closed 2 0 ValueError: bad [call, failure ValueError]|open 3 ' +
    '0 CircuitBreakerError: Failures threshold reached, circuit breaker' +
    ' opened [call, failure ValueError, closed>open]|open 3 0  []|half-' +
    'open 0 1  [open>half-open, call, success]|open 1 0 CircuitBreakerE' +
    'rror: Trial call failed, circuit breaker opened [call, failure Val' +
    'ueError, half-open>open]|open 1 0 CircuitBreakerError: Timeout not' +
    ' elapsed yet, circuit breaker still open []'),
    (FailMax: 3;
    Timeout: 10;
    Threshold: 2;
    ThrowNew: True;
    Script: 'h f c f f f c s h s s';
    Expected: 'half-open 0 0  [closed>half-open]|open 1 0 CircuitBreakerError: Tr' +
    'ial call failed, circuit breaker opened [call, failure ValueError,' +
    ' half-open>open]|closed 0 0  [open>closed]|closed 1 0 ValueError: ' +
    'bad [call, failure ValueError]|closed 2 0 ValueError: bad [call, f' +
    'ailure ValueError]|open 3 0 CircuitBreakerError: Failures threshol' +
    'd reached, circuit breaker opened [call, failure ValueError, close' +
    'd>open]|closed 0 0  [open>closed]|closed 0 0  [call, success]|half' +
    '-open 0 0  [closed>half-open]|half-open 0 1  [call, success]|close' +
    'd 0 0  [call, half-open>closed, success]'),
    (FailMax: 3;
    Timeout: 10;
    Threshold: 2;
    ThrowNew: True;
    Script: 'x x x x f s f';
    Expected: 'closed 0 0 KeyError: ''k'' [call, success]|closed 0 0 KeyError: ''' +
    'k'' [call, success]|closed 0 0 KeyError: ''k'' [call, success]|clo' +
    'sed 0 0 KeyError: ''k'' [call, success]|closed 1 0 ValueError: bad' +
    ' [call, failure ValueError]|closed 0 0  [call, success]|closed 1 0' +
    ' ValueError: bad [call, failure ValueError]'),
    (FailMax: 2;
    Timeout: 5;
    Threshold: 1;
    ThrowNew: False;
    Script: 's f s f f s 4 s 2 s f f';
    Expected: 'closed 0 0  [call, success]|closed 1 0 ValueError: bad [call, fail' +
    'ure ValueError]|closed 0 0  [call, success]|closed 1 0 ValueError:' +
    ' bad [call, failure ValueError]|open 2 0 ValueError: bad [call, fa' +
    'ilure ValueError, closed>open]|open 2 0 CircuitBreakerError: Timeo' +
    'ut not elapsed yet, circuit breaker still open []|open 2 0  []|ope' +
    'n 2 0 CircuitBreakerError: Timeout not elapsed yet, circuit breake' +
    'r still open []|open 2 0  []|closed 0 0  [open>half-open, call, ha' +
    'lf-open>closed, success]|closed 1 0 ValueError: bad [call, failure' +
    ' ValueError]|open 2 0 ValueError: bad [call, failure ValueError, c' +
    'losed>open]'),
    (FailMax: 2;
    Timeout: 5;
    Threshold: 1;
    ThrowNew: False;
    Script: 'f x f f f 6 f 6 x s';
    Expected: 'closed 1 0 ValueError: bad [call, failure ValueError]|closed 0 0 K' +
    'eyError: ''k'' [call, success]|closed 1 0 ValueError: bad [call, f' +
    'ailure ValueError]|open 2 0 ValueError: bad [call, failure ValueEr' +
    'ror, closed>open]|open 2 0 CircuitBreakerError: Timeout not elapse' +
    'd yet, circuit breaker still open []|open 2 0  []|open 3 0 ValueEr' +
    'ror: bad [open>half-open, call, failure ValueError, half-open>open' +
    ']|open 3 0  []|closed 0 0 KeyError: ''k'' [open>half-open, call, h' +
    'alf-open>closed, success]|closed 0 0  [call, success]'),
    (FailMax: 2;
    Timeout: 5;
    Threshold: 1;
    ThrowNew: False;
    Script: 'f f 5 f 5 s f f';
    Expected: 'closed 1 0 ValueError: bad [call, failure ValueError]|open 2 0 Val' +
    'ueError: bad [call, failure ValueError, closed>open]|open 2 0  []|' +
    'open 3 0 ValueError: bad [open>half-open, call, failure ValueError' +
    ', half-open>open]|open 3 0  []|closed 0 0  [open>half-open, call, ' +
    'half-open>closed, success]|closed 1 0 ValueError: bad [call, failu' +
    're ValueError]|open 2 0 ValueError: bad [call, failure ValueError,' +
    ' closed>open]'),
    (FailMax: 2;
    Timeout: 5;
    Threshold: 1;
    ThrowNew: False;
    Script: 'o s 11 s s f f f 20 s f s';
    Expected: 'open 0 0  [closed>open]|open 0 0 CircuitBreakerError: Timeout not ' +
    'elapsed yet, circuit breaker still open []|open 0 0  []|closed 0 0' +
    '  [open>half-open, call, half-open>closed, success]|closed 0 0  [c' +
    'all, success]|closed 1 0 ValueError: bad [call, failure ValueError' +
    ']|open 2 0 ValueError: bad [call, failure ValueError, closed>open]' +
    '|open 2 0 CircuitBreakerError: Timeout not elapsed yet, circuit br' +
    'eaker still open []|open 2 0  []|closed 0 0  [open>half-open, call' +
    ', half-open>closed, success]|closed 1 0 ValueError: bad [call, fai' +
    'lure ValueError]|closed 0 0  [call, success]'),
    (FailMax: 2;
    Timeout: 5;
    Threshold: 1;
    ThrowNew: False;
    Script: 'h f c f f f c s h s s';
    Expected: 'half-open 0 0  [closed>half-open]|open 1 0 ValueError: bad [call, ' +
    'failure ValueError, half-open>open]|closed 0 0  [open>closed]|clos' +
    'ed 1 0 ValueError: bad [call, failure ValueError]|open 2 0 ValueEr' +
    'ror: bad [call, failure ValueError, closed>open]|open 2 0 CircuitB' +
    'reakerError: Timeout not elapsed yet, circuit breaker still open [' +
    ']|closed 0 0  [open>closed]|closed 0 0  [call, success]|half-open ' +
    '0 0  [closed>half-open]|closed 0 0  [call, half-open>closed, succe' +
    'ss]|closed 0 0  [call, success]'),
    (FailMax: 2;
    Timeout: 5;
    Threshold: 1;
    ThrowNew: False;
    Script: 'x x x x f s f';
    Expected: 'closed 0 0 KeyError: ''k'' [call, success]|closed 0 0 KeyError: ''' +
    'k'' [call, success]|closed 0 0 KeyError: ''k'' [call, success]|clo' +
    'sed 0 0 KeyError: ''k'' [call, success]|closed 1 0 ValueError: bad' +
    ' [call, failure ValueError]|closed 0 0  [call, success]|closed 1 0' +
    ' ValueError: bad [call, failure ValueError]'));
