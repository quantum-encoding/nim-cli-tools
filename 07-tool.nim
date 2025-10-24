```nim
# Stream Editor
# Search and replace in text streams
#
# Usage:
#   nim c -d:release text-sed.nim
#   ./text-sed [options]

import parseopt, os, strutils, strformat, re, terminal, sequtils

type Expression = tuple[pattern, replacement: string]
type Range = tuple[start, end: int]

proc showHelp() =
  setForegroundColor(fgGreen)
  echo "Stream Editor"
  resetAttributes()
  echo "Search and replace in text streams\n"
  echo "Usage:"
  echo "  text-sed [options] [file]\n"
  echo "Options:"
  echo "  -h, --help                   Show this help"
  echo "  -e, --expression PATTERN/REPL  Add search/replace expression (regex)"
  echo "  -i, --in-place               Edit files in-place"
  echo "  -b, --backup                 Create backup files (.bak)"
  echo "  -r, --range START-END        Apply to line range (1-based, multiple allowed)\n"
  echo "Examples:"
  echo "  text-sed --help"
  echo "  text-sed -e 'foo/bar' file.txt"
  echo "  text-sed -e 'foo/bar' -i file.txt"
  echo "  text-sed -e 'foo/bar' -r 1-10 -i -b file.txt"
  echo "  cat file.txt | text-sed -e 'foo/bar'"

proc main() =
  var expressions: seq[Expression] = @[]
  var inPlace = false
  var backup = false
  var ranges: seq[Range] = @[]
  var file = ""
  var p = initOptParser()

  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "e", "expression":
        let parts = val.split('/')
        if parts.len != 2:
          setForegroundColor(fgRed)
          echo "Error: Invalid expression format. Use PATTERN/REPLACEMENT"
          resetAttributes()
          quit(1)
        expressions.add((parts[0], parts[1]))
      of "i", "in-place":
        inPlace = true
      of "b", "backup":
        backup = true
      of "r", "range":
        let parts = val.split('-')
        if parts.len != 2:
          setForegroundColor(fgRed)
          echo "Error: Invalid range format. Use START-END"
          resetAttributes()
          quit(1)
        try:
          let start = parseInt(parts[0]) - 1
          let end = parseInt(parts[1]) - 1
          ranges.add((start, end))
        except ValueError:
          setForegroundColor(fgRed)
          echo "Error: Range must be integers"
          resetAttributes()
          quit(1)
    of cmdArgument:
      if file == "":
        file = key
      else:
        setForegroundColor(fgRed)
        echo "Error: Too many files specified"
        resetAttributes()
        quit(1)

  if expressions.len == 0:
    setForegroundColor(fgRed)
    echo "Error: No expressions provided"
    resetAttributes()
    quit(1)

  if inPlace and file == "":
    setForegroundColor(fgRed)
    echo "Error: In-place editing requires a file"
    resetAttributes()
    quit(1)

  var lines: seq[string] = @[]

  if file != "":
    try:
      lines = readFile(file).splitLines()
    except IOError:
      setForegroundColor(fgRed)
      echo fmt"Error: Cannot read file '{file}'"
      resetAttributes()
      quit(1)
  else:
    # Read from stdin
    var line: string
    while true:
      try:
        line = readLine(stdin)
        lines.add(line)
      except EOFError:
        break

  # Process lines
  for i in 0..<lines.len:
    var apply = ranges.len == 0  # Apply to all if no ranges
    if not apply:
      for r in ranges:
        if i >= r.start and i <= r.end:
          apply = true
          break
    if apply:
      for expr in expressions:
        try:
          lines[i] = re.replace(lines[i], expr.pattern, expr.replacement)
        except:
          setForegroundColor(fgRed)
          echo fmt"Error: Invalid regex pattern '{expr.pattern}'"
          resetAttributes()
          quit(1)

  # Output
  if inPlace:
    if backup:
      try:
        copyFile(file, file & ".bak")
      except IOError:
        setForegroundColor(fgRed)
        echo "Error: Cannot create backup file"
        resetAttributes()
        quit(1)
    try:
      writeFile(file, lines.join("\n"))
    except IOError:
      setForegroundColor(fgRed)
      echo fmt"Error: Cannot write to file '{file}'"
      resetAttributes()
      quit(1)
  else:
    for line in lines:
      echo line

when isMainModule:
  main()
```