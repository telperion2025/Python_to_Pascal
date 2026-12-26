"""Generate units/fpc/Html/HtmlEntities.pas from html.entities of CPython.

The unit has the tables of the 252 names of HTML 4, in the order of the
dictionaries of Python. The names of HTML 5 are in HtmlTables.

Run: python3.12 -I src/html_entities.py
"""
import os
import sys
from html.entities import codepoint2name, entitydefs, name2codepoint

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'Html', 'HtmlEntities.pas')

TEMPLATE = """unit HtmlEntities;

{ HtmlEntities - Free Pascal port of Python's html.entities module.

  GENERATED FILE: produced by src/html_entities.py from CPython %(version)s
  Lib/html/entities.py. Do not edit by hand.

  name2codepoint, codepoint2name and entitydefs are dictionaries in Python.
  Here they are functions that are False where Python has a KeyError, and
  ENTITY_NAMES with ENTITY_CODES has their items in the same order. Html5 is
  the dictionary html5, whose table is in HtmlTables: its keys have the
  semicolon, and some names are there without it as well. Texts are
  UTF-8. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

const
  ENTITY_COUNT = %(count)d;
  ENTITY_NAMES: array[0..ENTITY_COUNT - 1] of string = (
%(names)s
  );
  ENTITY_CODES: array[0..ENTITY_COUNT - 1] of Integer = (
%(codes)s
  );

{ the character that a name of HTML 4 stands for, as in 'amp' }
function Name2Codepoint(const Name: string; out Codepoint: Integer): Boolean;
{ the name of a character }
function Codepoint2Name(Codepoint: Integer; out Name: string): Boolean;
{ the same as Name2Codepoint, with the character as a text }
function EntityDefs(const Name: string; out Text: string): Boolean;
{ the text for a name of HTML 5, as in 'amp;' }
function Html5(const Name: string; out Text: string): Boolean;

implementation

uses
  HtmlTables;

{ chr() }
function CharText(Codepoint: Integer): string;
begin
  if Codepoint < $80 then
    Result := Chr(Codepoint)
  else if Codepoint < $800 then
    Result := Chr($C0 or (Codepoint shr 6)) +
      Chr($80 or (Codepoint and $3F))
  else if Codepoint < $10000 then
    Result := Chr($E0 or (Codepoint shr 12)) +
      Chr($80 or ((Codepoint shr 6) and $3F)) +
      Chr($80 or (Codepoint and $3F))
  else
    Result := Chr($F0 or (Codepoint shr 18)) +
      Chr($80 or ((Codepoint shr 12) and $3F)) +
      Chr($80 or ((Codepoint shr 6) and $3F)) +
      Chr($80 or (Codepoint and $3F));
end;

function Name2Codepoint(const Name: string; out Codepoint: Integer): Boolean;
var
  I: Integer;
begin
  for I := 0 to ENTITY_COUNT - 1 do
    if ENTITY_NAMES[I] = Name then
    begin
      Codepoint := ENTITY_CODES[I];
      Exit(True);
    end;
  Codepoint := 0;
  Result := False;
end;

function Codepoint2Name(Codepoint: Integer; out Name: string): Boolean;
var
  I: Integer;
begin
  { no character has two names }
  for I := 0 to ENTITY_COUNT - 1 do
    if ENTITY_CODES[I] = Codepoint then
    begin
      Name := ENTITY_NAMES[I];
      Exit(True);
    end;
  Name := '';
  Result := False;
end;

function EntityDefs(const Name: string; out Text: string): Boolean;
var
  Codepoint: Integer;
begin
  Text := '';
  Result := Name2Codepoint(Name, Codepoint);
  if Result then
    Text := CharText(Codepoint);
end;

function Html5(const Name: string; out Text: string): Boolean;
var
  Lo, Hi, Mid, I: Integer;
begin
  Text := '';
  { the names are sorted by their bytes }
  Lo := 0;
  Hi := HTML5_COUNT;
  while Lo < Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if HTML5_NAMES[Mid] < Name then
      Lo := Mid + 1
    else
      Hi := Mid;
  end;
  Result := (Lo < HTML5_COUNT) and (HTML5_NAMES[Lo] = Name);
  if Result then
    for I := HTML5_STARTS[Lo] to HTML5_STARTS[Lo + 1] - 1 do
      Text := Text + CharText(HTML5_CPS[I]);
end;

end.
"""


def table(words):
    lines = ['   ']
    for word in words:
        if len(lines[-1]) + len(word) + 2 > 78:
            lines.append('   ')
        lines[-1] += ' ' + word + ','
    return '\n'.join(lines).rstrip(',')


def main():
    names = list(name2codepoint)
    # what the functions rely on
    assert list(codepoint2name.items()) == [
        (code, name) for name, code in name2codepoint.items()]
    assert entitydefs == {n: chr(c) for n, c in name2codepoint.items()}
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write(TEMPLATE % {
            'version': sys.version.split()[0], 'count': len(names),
            'names': table("'%s'" % n for n in names),
            'codes': table(str(name2codepoint[n]) for n in names)})
    print(len(names), 'names')


if __name__ == '__main__':
    main()
