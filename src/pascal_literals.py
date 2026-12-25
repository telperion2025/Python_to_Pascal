"""Pascal source text from Python values, for the golden generators."""


def pas(text):
    """A Pascal string literal of the UTF-8 bytes of text, in short lines."""
    data = text.encode('utf-8') if isinstance(text, str) else text
    parts, cur, quoted = [], '', False
    for b in data:
        if 32 <= b < 127:
            piece = "''" if b == 39 else chr(b)
            if not quoted:
                cur += "'"
                quoted = True
            cur += piece
        else:
            if quoted:
                cur += "'"
                quoted = False
            cur += '#%d' % b
        if len(cur) > 66:
            if quoted:
                cur += "'"
                quoted = False
            parts.append(cur)
            cur = ''
    if quoted:
        cur += "'"
    if cur or not parts:
        parts.append(cur or "''")
    return ' +\n    '.join(parts)
