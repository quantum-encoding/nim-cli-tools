# Unique Lines
# Filter duplicate lines
#
# Usage:
#   nim c -d:release text-uniq.nim
#   ./text-uniq [options]

import parseopt, os, strutils, strformat, terminal, tables, algorithm

type
  Options = object
    count: bool
    ignoreCase: bool
    fields: int
    skipChars: int
    unique: bool
    repeated: bool
    allRepeated: bool
    sorted: bool
    stats: bool
    inputFile: string

proc showHelp() =
  echo """
Unique Lines - Filter duplicate lines

Usage:
  text-uniq [options] [file]

Options:
  -h, --help                Show this help
  -c, --count               Prefix lines by the number of occurrences
  -i, --ignore-case         Ignore case when comparing
  -f, --fields=N            Avoid comparing the first N fields
  -s, --skip-chars=N        Avoid comparing the first N characters
  -u, --unique              Only print unique lines
  -d, --repeated            Only print duplicate lines (one per group)
  -D, --all-repeated        Print all duplicate lines
  --sorted                  Assume input is sorted
  --stats                   Show statistics at the end

Examples:
  text-uniq --help
  echo -e "a\nA\na" | text-uniq -i -c
  text-uniq -f 1 file.txt
  """

proc getKey(line: string, options: Options): string =
  var s = line
  if options.skipChars > 0:
    if s.len > options.skipChars:
      s = s[options.skipChars..^1]
    else:
      s = ""
  if options.fields > 0:
    let parts = s.splitWhitespace()
    if parts.len > options.fields:
      s = parts[options.fields..^1].join(" ")
    else:
      s = ""
  if options.ignoreCase:
    s = s.toLower()
  result = s

proc outputLine(line: string, count: int, options: Options) =
  if options.count:
    setForegroundColor(fgGreen)
    stdout.write fmt"{count:>7} "
    resetAttributes()
  stdout.writeLine(line)

proc processGroup(group: seq[string], options: Options, stats: var tuple[unique, duplicates, total: int]) =
  let count = group.len
  stats.total += count
  if count == 1:
    stats.unique += 1
  else:
    stats.duplicates += count
  if options.unique and count == 1:
    outputLine(group[0], count, options)
  elif options.repeated and count > 1:
    outputLine(group[0], count, options)
  elif options.allRepeated and count > 1:
    for line in group:
      outputLine(line, count, options)
  elif options.count:
    outputLine(group[0], count, options)
  else:
    # Default: output unique lines without count
    if count == 1:
      outputLine(group[0], 0, options)

proc main() =
  var options = Options()
  var files: seq[string]
  var p = initOptParser()

  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "c", "count":
        options.count = true
      of "i", "ignore-case":
        options.ignoreCase = true
      of "f", "fields":
        try:
          options.fields = parseInt(val)
        except ValueError:
          echo "Error: Invalid value for --fields"
          quit(1)
      of "s", "skip-chars":
        try:
          options.skipChars = parseInt(val)
        except ValueError:
          echo "Error: Invalid value for --skip-chars"
          quit(1)
      of "u", "unique":
        options.unique = true
      of "d", "repeated":
        options.repeated = true
      of "D", "all-repeated":
        options.allRepeated = true
      of "sorted":
        options.sorted = true
      of "stats":
        options.stats = true
      else:
        echo fmt"Unknown option: {key}"
        quit(1)
    of cmdArgument:
      files.add(val)

  if files.len > 1:
    echo "Error: Only one input file supported"
    quit(1)
  elif files.len == 1:
    options.inputFile = files[0]

  var lines: seq[string]
  try:
    if options.inputFile == "":
      lines = readAll(stdin).splitLines()
    else:
      lines = readFile(options.inputFile).splitLines()
  except IOError:
    echo "Error: Failed to read input"
    quit(1)

  if not options.sorted:
    lines.sort(proc(a, b: string): int = cmp(getKey(a, options), getKey(b, options)))

  var stats = (unique: 0, duplicates: 0, total: 0)
  var currentGroup: seq[string] = @[]
  var lastKey = ""

  for line in lines:
    let key = getKey(line, options)
    if key != lastKey:
      if currentGroup.len > 0:
        processGroup(currentGroup, options, stats)
      currentGroup = @[line]
      lastKey = key
    else:
      currentGroup.add(line)

  if currentGroup.len > 0:
    processGroup(currentGroup, options, stats)

  if options.stats:
    echo ""
    setForegroundColor(fgYellow)
    echo fmt"Total lines: {stats.total}"
    echo fmt"Unique lines: {stats.unique}"
    echo fmt"Duplicate lines: {stats.duplicates}"
    resetAttributes()

when isMainModule:
  main()