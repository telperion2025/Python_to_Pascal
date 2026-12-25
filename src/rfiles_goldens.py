"""Files that R wrote, with what R says is in them.

Writes units/fpc/RFiles/rfiles_goldens.inc for test_RFiles.pas: each file in
base64, then for each object a table as text: the name and the names of the
rows, and for each column its name, its kind and its cells.

Usage: python3.12 src/rfiles_goldens.py   (needs Rscript, from R 4)
"""

import base64
import subprocess
import tempfile
from pathlib import Path

from pascal_literals import pas

OUT = (Path(__file__).resolve().parent.parent / 'units' / 'fpc' / 'RFiles' /
       'rfiles_goldens.inc')
SEP = '\x1f'

SCRIPT = r'''
Sys.setenv(TZ = "UTC")
folder <- commandArgs(TRUE)[1]
out <- file(file.path(folder, "dump.txt"), "w", encoding = "UTF-8")
sep <- "\x1f"
cells <- function(x) {
  real <- function(v) ifelse(is.na(v), "~", sprintf("%a", v))
  whole <- function(v) ifelse(is.na(v), "~", sprintf("%.0f", v))
  if (is.factor(x))
    return(c(if (is.ordered(x)) "ordered" else "factor",
             paste(levels(x), collapse = "|"),
             ifelse(is.na(x), "~", as.character(x))))
  if (inherits(x, "Date"))
    return(c("date", whole(floor(as.numeric(x)) * 86400e6)))
  if (inherits(x, "POSIXct"))
    return(c("date", whole(round(as.numeric(x) * 1e6))))
  if (inherits(x, "difftime"))
    return(c("duration", whole(round(as.numeric(x, units = "secs") * 1e6))))
  if (is.logical(x))
    return(c("bool", ifelse(is.na(x), "~", as.character(as.integer(x)))))
  if (is.integer(x)) return(c("int", whole(as.numeric(x))))
  if (is.double(x)) return(c("float", real(x)))
  c("text", ifelse(is.na(x), "~", enc2utf8(x)))
}
line <- function(...) writeLines(paste(c(...), collapse = sep), out,
                                 useBytes = TRUE)
show <- function(name, x) {
  rows <- NULL
  if (is.data.frame(x)) {
    if (is.character(attr(x, "row.names"))) rows <- row.names(x)
    line("object", name, nrow(x), rows)
    for (n in names(x)) line("column", n, cells(x[[n]]))
  } else if (is.matrix(x)) {
    line("object", name, nrow(x), rownames(x))
    for (i in seq_len(ncol(x))) {
      n <- if (is.null(colnames(x))) as.character(i - 1) else colnames(x)[i]
      line("column", n, cells(as.vector(x[, i])))
    }
  } else {
    line("object", name, length(x), names(x))
    line("column", "value", cells(x))
  }
}
rds <- function(name, x, ...) {
  saveRDS(x, file.path(folder, name), ...)
  line("open", name)
  show("", x)
}

nls <- data.frame(
  personid = c(100061L, 100139L, NA, -5L),
  weight = c(165.5, NA, NaN, 1 / 3),
  gender = factor(c("Male", NA, "Female", "Male"),
                  levels = c("Male", "Female", "Unknown")),
  health = factor(c("Good", "Poor", "Fair", NA),
                  levels = c("Poor", "Fair", "Good"), ordered = TRUE),
  smoker = c(TRUE, FALSE, NA, TRUE),
  state = c("Maine", "\u00c5ngstr\u00f6m", NA, ""),
  born = as.Date(c("1980-05-17", "1899-12-31", NA, "2024-02-29")),
  seen = as.POSIXct(c("2017-09-01 13:05:59.25", NA, "1960-01-01 00:00:01",
                      "2038-01-19 03:14:07"), tz = "UTC"),
  slept = as.difftime(c(7.5, NA, 0, 26), units = "hours"),
  stringsAsFactors = FALSE)
rds("nls.rds", nls)
rds("nls2.rds", nls, version = 2)
rds("plain.rds", nls, compress = FALSE)
rds("bzip2.rds", nls, compress = "bzip2")
rds("xz.rds", nls, compress = "xz")

cars <- mtcars[1:5, 1:4]
rds("cars.rds", cars)
rds("empty.rds", nls[0, ])
rds("one.rds", nls[3, ])

# the forms in which R keeps vectors from calculations
short <- data.frame(up = 1:6, down = 6:1, sorted = sort(c(3.5, 2, 9, 1, 7, 8)),
                    text = as.character(c(1:5, NA)),
                    stringsAsFactors = FALSE)
short$real <- as.character(c(0.1, 1e5, 123456, 1e-5, 1 / 3, 1e15))
short$more <- as.character(c(100, 1e-15, 1234567.125, -2.5e10, NA, Inf))
short$first <- as.numeric(1:6)
short$again <- sort(c("b", "a", "d", "c", "f", "e"))
rds("short.rds", short)
rds("numbers.rds", c(a = 1.5, b = NA, c = -Inf))
rds("texts.rds", c("x", NA, "\u03b5"))

m <- matrix(c(1.5, 2, NA, 4, 5, 6), nrow = 2)
rds("matrix.rds", m)
dimnames(m) <- list(c("r1", "r2"), c("a", "b", "c"))
rds("named.rds", m)

latin <- "Gr\xf6\xdfe"
Encoding(latin) <- "latin1"
rds("latin.rds", data.frame(x = c(latin, "plain"), stringsAsFactors = FALSE))

# functions, calls, environments and packages between the tables
square <- function(x, ...) { y <- x * x; if (y > 3) y else sapply(x, sum) }
bytes <- compiler::cmpfun(function(a, b = 2) {
  for (i in 1:10) { if (a > i) next; a <- a + i }
  switch(b, "x" = a, "y" = { b; NULL }); a$z[[1]] <- quote(f(x)); a })
place <- new.env()
assign("inner", 1:3, envir = place)
assign("self", place, envir = place)
formula <- weight ~ log(personid) + state
bag <- list(a = 1L, b = list("two", 3 + 4i), c = NULL, d = as.raw(1:3))
fit <- lm(mpg ~ wt, data = mtcars)
for (v in c(2, 3)) {
  name <- paste0("study", v, ".RData")
  save(square, nls, bytes, place, formula, bag, fit, cars, latin,
       file = file.path(folder, name), version = v)
  line("open", name)
  for (n in c("nls", "cars", "latin")) show(n, get(n))
}
close(out)
'''


def tidy(line):
    """Hexadecimal floats as Python writes them."""
    parts = line.split(SEP)
    if parts[0] == 'column' and parts[2] == 'float':
        parts[3:] = [p if p == '~' else repr(float.fromhex(p))
                     for p in parts[3:]]
    return SEP.join(parts)


def main():
    out = ['{ Generated by src/rfiles_goldens.py; do not edit. }', '',
           'procedure AllFiles;', 'begin']
    with tempfile.TemporaryDirectory() as temp:
        script = Path(temp) / 'make.R'
        script.write_text(SCRIPT, encoding='utf-8')
        subprocess.run(['Rscript', '--vanilla', script, temp], check=True)
        text = (Path(temp) / 'dump.txt').read_text(encoding='utf-8')
        blocks = []
        for line in text.splitlines():
            if line.startswith('open' + SEP):
                blocks.append([line.split(SEP)[1], []])
            else:
                blocks[-1][1].append(tidy(line))
        for name, lines in blocks:
            data = base64.b64encode((Path(temp) / name).read_bytes()).decode()
            out.append(f"  OpenFile('{name}',\n    {pas(data)});")
            table = '\n'.join(lines)
            out.append(f"  CheckFile(\n    {pas(table)});")
    out += ['end;', '']
    OUT.write_text('\n'.join(out), encoding='utf-8')


if __name__ == '__main__':
    main()
