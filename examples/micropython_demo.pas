program micropython_demo;

{ Python code inside a Pascal program: PyEngine with MicroPython.

  First compile MicroPython, which needs a C compiler:
    sh src/build_micropython.sh
  The finished program needs no Python and no further files. }

{$mode objfpc}{$H+}

uses
  SysUtils, DecimalX, PyEngine, MicroPyEngine, PyLibRe, PyLibSqlite3,
  PyLibDecimal;

type
  EStockError = class(Exception);

  { things of the program that Python code can call }
  TShop = class
    function Price(A: TPyArgs): TPyValue;
  end;

var
  Py: TMicroPyEngine;

function TShop.Price(A: TPyArgs): TPyValue;
begin
  A.Bind(['item', 'count'], 1);
  case A.Str(0) of
    'apple': Result := PyLibDecimal.PyDecimal(A.Engine,
      DecimalX.Decimal('0.35'));
    'melon': Result := PyLibDecimal.PyDecimal(A.Engine,
      DecimalX.Decimal('2.80'));
  else
    raise EStockError.Create('no ' + A.Str(0) + ' in the shop');
  end;
end;

var
  Shop: TShop;
  Total: TPyValue;
begin
  Shop := TShop.Create;
  Py := TMicroPyEngine.Create;
  try
    { units of this library as modules of Python }
    PyLibRe.Install(Py);
    PyLibSqlite3.Install(Py);
    PyLibDecimal.Install(Py);
    { a method of the program as a function of Python }
    Py.Module('shop').Func('price', @Shop.Price);
    { and an exception of the program as one of Python }
    Py.Module('shop').Error('StockError', Py.Builtin('Exception'),
      EStockError);

    { values go both ways }
    Py['order'] := '3 apple, 2 melon, 10 apple';
    Py.Exec(
      'import re, shop, sqlite3'#10 +
      'db = sqlite3.connect(":memory:")'#10 +
      'db.execute("create table lines (item, count integer)")'#10 +
      'for count, item in re.findall(r"(\d+) (\w+)", order):'#10 +
      '    db.execute("insert into lines values (?, ?)",'#10 +
      '               (item, int(count)))'#10 +
      'total = 0'#10 +
      'for item, count in db.execute(''''''select item, sum(count)'#10 +
      '        from lines group by item order by item''''''):'#10 +
      '    cost = shop.price(item) * count'#10 +
      '    print(f"{count:3} {item:8} {cost:>8}")'#10 +
      '    total += cost'#10 +
      'db.close()');
    Total := Py['total'];
    WriteLn('total in Pascal: ', PyLibDecimal.AsDecimal(Total).ToString);

    { Pascal calls a function of Python }
    Py.Exec('def discount(amount, percent=10):'#10 +
      '    return round(amount * (100 - percent) / 100, 2)');
    WriteLn('with discount:   ', Py['discount'].Call([Total]).ToStr);

    { an exception of Pascal goes to Python, and to Pascal again }
    Py.Exec('try:'#10 +
      '    shop.price("kiwi")'#10 +
      'except shop.StockError as e:'#10 +
      '    print("Python caught:", e)');
    try
      Py.Exec('shop.price("pear")', 'job.py');
    except
      on E: EPythonError do
        Write('Pascal caught ', E.TypeName, ':'#10, E.Traceback);
    end;
  finally
    Py.Free;
    Shop.Free;
  end;
end.
