# Where the books' chapters are

Six Python books, chapter by chapter: which units of the library take the
place of what the chapter uses. "Language" means that Free Pascal has it
itself. The last section lists what is left out and why.

## Mastering Python Design Patterns, 3rd edition

| Chapter | Here |
| --- | --- |
| 1 Foundational principles, 2 SOLID | Language: interfaces, abstract classes, composition; [STYLE.md](STYLE.md) |
| 3 Creational patterns | Language (factory, builder, prototype, singleton); object pool: `Resilience`; copies: `Copy`; see `examples/patterns_demo.pas` |
| 4 Structural patterns | Language; memoizing decorators: `FunctUtils`; lazy proxies: `Resilience` |
| 5 Behavioral patterns | Language; state machine: `Resilience`; interpreter: `Tokenize`, `Re`; memento: `Pickle`, `Json`; iterator: `IterUtils` |
| 6 Architectural patterns | MVC: `examples/trials_form.pas`; services over HTTP: `HttpServer`, `WebServerX` (extras); event sourcing: `EventSourcing` |
| 7 Concurrency and asynchronous patterns | `Futures`, `Threading`, `QueueX`, `Multiprocessing`, `Asyncio`; reactive streams: `Observables` |
| 8 Performance patterns | Cache-aside: `RedisX` (extras), `Sqlite3`, `Csv`; memoization: `FunctUtils`; lazy loading: `Resilience` |
| 9 Distributed systems patterns | Throttling, retry, circuit breaker: `Resilience` |
| 10 Patterns for testing | `UnitTest`, `Mock` (in `units/fpc/UnitTest`) |
| 11 Anti-patterns | Rules for this library: [STYLE.md](STYLE.md); the compiler itself reports most of the faults the tools of the chapter look for |

Made-up data (Faker) is `FakerX` (extras).

## Modern Python Cookbook

| Chapter | Here |
| --- | --- |
| 1 Numbers, strings, tuples | `DecimalX`, `Fractions`, `MathX`, `Re`, `FormatX`, `Codecs`, `Encodings`, `StringX`; tuples are records |
| 2 Statements and syntax | Language; exception classes and causes: `PyErrors`, `Traceback` |
| 3 Function definitions | Language: default values, overloads, open arrays; partial functions: `FunctUtils`; recursion limit: `Sys` |
| 4, 5 Lists, sets, dictionaries | Dynamic arrays; `CollectionsX`, `HashMap`, `Copy` |
| 6 Input and output | `Getpass`, `ArgParse`, `Cmd`, `Os`; invoke: `InvokeX` (extras) |
| 7 Classes and objects | Language: properties, records; `Dataclasses`, `CollectionsX`, `Statistics`; contexts: `ContextLib`, `try ... finally` |
| 8 More advanced classes | Language; order: `FunctUtils`, `Bisect`, `Heap` |
| 9 Functional programming | `IterUtils`, `FunctUtils`, `PyOperator` |
| 10 Type matching | The compiler checks types; checked models (pydantic): `DataModels` (extras) |
| 11 Files and formats | `PathLib`, `Csv`, `Re`, `Json`, `ElemTree`, `Shutil`; YAML: `YamlX`, HTML: `SoupX`, JSON Schema: `JsonSchemaX` (extras) |
| 12 Graphics | `Charts` draws scatter plots and more into SVG and HTML files |
| 13 Configuration | `TomlLib`, `ConfigParserX`, `PlistLib`, `Logging`, `LoggingConfig`, `LoggingHandlers` |
| 14 Combining programs | `Subprocess`, `Shlex`, `ArgParse`, `InvokeX` (extras) |
| 15 Testing | `UnitTest`, `Mock`, `TestKit`; repeatable chance: `RandomX`; times: `DateTimeX` |
| 16 Dependencies, 17 Documentation | See below; reading of `pyproject.toml`: `TomlLib` |

## Python Object-Oriented Programming

| Chapter | Here |
| --- | --- |
| 1 to 6 Classes, inheritance, exceptions, properties, abstract classes, operators | Language: classes, interfaces, properties, `operator` overloads; `Abc`, `PyErrors`, `Enum`, `Warnings` |
| 7 Data structures | `CollectionsX`, `Dataclasses`, `QueueX`, `Heap` |
| 8 Functions and objects | `FunctUtils`, `PyOperator`, `PyIO`; delayed calls: `Sched` |
| 9 Strings, files, serializing | `StringX`, `FormatX`, `Re`, `PathLib`, `Pickle`, `Json`, `Struct` |
| 10 Iterators | `IterUtils`; iterating a class with `for ... in`: language |
| 11, 12 Design patterns | `examples/patterns_demo.pas`, and the first book above |
| 13 Testing | `UnitTest`, `Mock` |
| 14 Concurrency | `Threading`, `Multiprocessing`, `Futures`, `Asyncio`, `QueueX`, `Mmap`, `Selectors` |
| Case study: nearest neighbours | `Neighbors`; the files: `Csv`, `Json`, `YamlX`, `JsonSchemaX` (extras) |

## Python and Algorithmic Thinking for the Complete Beginner

| Part | Here |
| --- | --- |
| I, II First steps | Language; [examples/README.md](../examples/README.md) says how to compile and run |
| III Numbers and strings | `MathX`, `StringX`, `RandomX` |
| IV, V Decisions and loops | Language; the worked exercises (digits, primes, equations, series, progressive rates): `Algorithms` |
| VI Lists and dictionaries | `Algorithms` (sorting, searching, matrices), `CollectionsX` |
| VII Subprograms | Language; recursion: `Algorithms` |
| VIII Classes | Language |
| IX Files | `PyIO`; language |

All of it at work: `examples/algorithms_demo.pas`.

## Python Data Cleaning Cookbook, 2nd edition

| Chapter | Here |
| --- | --- |
| 1 Tabular data | CSV: `TablesText`; Excel: `ExcelX`; SQL: `TablesSql`, `TablesSqlDb`, `PostgresTables` (extras); SPSS, Stata, SAS: `StatFiles`; R: `RFiles`; storing: `Arrow` (Feather), `Parquet` |
| 2 HTML, JSON | `Json`, `MsgPack`, `RequestsX` and `SoupX` (extras); versions of data: `DeltaLake` |
| 3 A first look | `Tables`, `TablesStats` |
| 4 Outliers | `TablesStats`, `StatsModels`, `StatsChecks` (normality, influence), `Neighbors`, `MachineLearning` (isolation forest) |
| 5 Charts | `Charts` (histograms, boxes, violins, swarms, scatter, lines, heat maps), `StatsCharts` |
| 6 Series | `Tables`, `TablesText`, `TablesTime` |
| 7 Missing values | `Tables`; regression, neighbours and random forest: `DataPrep`, `Neighbors` |
| 8 Encoding and scaling | `DataPrep`: encoders, bins, transformations, scalers, split into training and test data |
| 9 to 11 Grouping, merging, reshaping | `Tables` |
| 12 Functions, classes, pipelines | `DataPrep` (step chains, a step for each group of columns, cross-validation) |

All of it at work: `examples/datacleaning_demo.pas`.

## Python GUI Programming with Tkinter, 2nd edition

| Chapter | Here |
| --- | --- |
| 1, 3, 4 Widgets, forms, classes | `Tkinter`, `TkTtk`, `TkConstants` |
| 2, 6 Design and structure | `examples/trials_form.pas`: model, views and program |
| 5 Validated fields | `TkForms` |
| 7 Menus and dialogs | `Tkinter`, `TkMessageBox`, `TkFileDialog`, `TkSimpleDialog`; settings: `Json` |
| 8 Treeview and Notebook | `TkTtk` |
| 9 Styles, images, fonts | `TkTtk`, `TkFont`, `Tkinter` |
| 10 Other systems | `Platform`, `PathLib` |
| 11 Tests | `UnitTest`, `Mock`; the widgets are tested in `test_TkForms.pas` by typing into them |
| 12 SQL | PostgreSQL: `Postgres` (extras) |
| 13 Cloud | `UrlRequest`, `ElemTree`, `RequestsX` (extras); SFTP: `Ssh` |
| 14 Threads | `Threading`, `QueueX`, `Subprocess` |
| 15 Canvas and charts | `Tkinter`, `TkCharts`; charts in files: `Charts` |

The book builds one program from chapter to chapter; its counterpart is
`examples/trials_form.pas`.

## Left out

| What | Why |
| --- | --- |
| Spark (data cleaning, 2) | It is a client of a Java system for clusters; `Tables` and `Parquet` do the same work on one computer |
| PandasAI, OpenAI, Lanarky (data cleaning, 3, 4, 6, 7; design patterns) | They need a paid service, and their answers can not be checked by a test |
| gRPC (design patterns, 6) | It needs HTTP/2 and a code generator; services here talk over HTTP with JSON |
| Serverless functions (design patterns, 6) | They run at a cloud company, with that company's tools for Python |
| Jupyter (cookbook, 12) | Cells that run one by one need an interpreter; `Charts` writes pages that a browser shows |
| venv, pip, pip-tools, conda, poetry (cookbook, 16); setuptools, cx_Freeze (Tkinter, 16) | They install and pack Python programs. Free Pascal makes one executable file |
| Sphinx, tox (cookbook, 17) | Tools for Python projects. `fpdoc`, which comes with Free Pascal, makes documents from comments and units |
| doctest (cookbook, 15) | It runs Python examples in comments; the programs in `examples` are compared with their expected output instead |
| pytest (cookbook, 15; object-oriented programming, 13) | It finds tests by the names of functions while running; `UnitTest` has the same checks and preparations |
| Type hints and mypy, metaclasses, `__slots__`, duck typing | The compiler checks types; classes can not be made while the program runs |
| Pickled pandas tables (data cleaning, 1) | Their content is the inside of pandas; `Parquet` and `Arrow` keep the same tables |
| Matplotlib inside a window (Tkinter, 15) | `TkCharts` draws on the canvas itself |
| MySQL, SQL Server (data cleaning, 1) | Free Pascal brings connections to both; `TablesSqlDb` reads tables through them |
