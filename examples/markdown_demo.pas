program markdown_demo;

{ MarkdownX demo: render a small CommonMark document to
  HTML. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, MarkdownX;

const
  Doc = '# Report' + #10 + #10 +
    'Generated with **MarkdownX**. Items:' + #10 + #10 +
    '- parse blocks' + #10 +
    '- render "inline *emphasis* and `code`"' + #10 +
    '- emit HTML' + #10 + #10 +
    '> quoted note' + #10 + #10 +
    '[project page](https://example.com)'; 

begin
  Write(MarkdownX.MarkdownToHtml(Doc));
end.
