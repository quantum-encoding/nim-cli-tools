```nim
# CSV Sorter
# Sort CSV files by columns
#
# Usage:
#   nim c -d:release csv-sort.nim
#   ./csv-sort [options]

import parseopt, os, strutils, strformat, algorithm, sequtils

proc showHelp() =
  echo """
CSV Sorter - Sort CSV files by columns

Usage:
  csv-sort [options]

Options:
  -i, --input FILE     Input CSV file (required)
  -o, --output FILE    Output CSV file (default: stdout)
  -c, --columns LIST   Columns to sort by (comma-separated, 1-based, default: 1)
  -n, --numeric LIST   Numeric columns (comma-separated, 1-based, optional)
  -r, --reverse        Reverse sort order
  -H, --header         Skip header row (first line)
  -h, --help           Show this help

Examples:
  csv-sort -i data.csv -c 1,2 -n 1 -r
  csv-sort --input data.csv --output sorted.csv --columns 2 --numeric 2 --header
  """

proc cmpRows(row1, row2: seq[string], columns: seq[int], numeric: set[int], reverse: bool): int =
  for col in columns:
    let idx = col - 1
    let s1 = if idx < row1.len: row1[idx] else ""
    let s2 = if idx < row2.len: row2[idx] else ""
    var cmpVal: int
    if idx in numeric:
      try:
        let f1 = parseFloat(s1)
        let f2 = parseFloat(s2)
        cmpVal = cmp(f1, f2)
      except:
        raise newException(ValueError, fmt"Non-numeric value in column {col}")
    else:
      cmpVal = cmp(s1, s2)
    if cmpVal != 0:
      return if reverse: -cmpVal else cmpVal
  return 0

proc main() =
  var inputFile = ""
  var outputFile = ""
  var columns: seq[int] = @[]
  var numericColumns: seq[int] = @[]
  var reverse = false
  var skipHeader = false

  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "i", "input":
        inputFile = val
      of "o", "output":
        outputFile = val
      of "c", "columns":
        if val == "":
          echo "Error: columns required"
          quit(1)
        try:
          columns = val.split(',').mapIt(parseInt(it.strip()))
        except:
          echo "Error: invalid columns"
          quit(1)
      of "n", "numeric":
        if val != "":
          try:
            numericColumns = val.split(',').mapIt(parseInt(it.strip()))
          except:
            echo "Error: invalid numeric columns"
            quit(1)
      of "r", "reverse":
        reverse = true
      of "H", "header":
        skipHeader = true
      of "h", "help":
        showHelp()
        quit(0)
      else:
        echo fmt"Unknown option: {key}"
        quit(1)
    of cmdArgument:
      echo "Unexpected argument"
      quit(1)

  if inputFile == "":
    echo "Error: input file required"
    quit(1)

  if columns.len == 0:
    columns = @[1]

  try:
    let content = readFile(inputFile)
    let lines = content.splitLines()
    if lines.len == 0:
      echo "Error: empty file"
      quit(1)

    var header = ""
    var dataLines = lines
    if skipHeader:
      header = lines[0] & "\n"
      dataLines = lines[1..^1]

    var rows: seq[seq[string]] = @[]
    for line in dataLines:
      if line.strip() == "": continue
      let fields = line.split(',')
      rows.add(fields)

    if rows.len == 0:
      echo "Error: no data rows"
      quit(1)

    let numCols = rows[0].len
    for col in columns:
      if col < 1 or col > numCols:
        echo fmt"Error: invalid column {col}"
        quit(1)

    let numSet = numericColumns.toSet()
    sort(rows, proc (a, b: seq[string]): int = cmpRows(a, b, columns, numSet, reverse))

    var output = header
    for row in rows:
      output &= row.join(",") & "\n"

    if outputFile != "":
      writeFile(outputFile, output)
    else:
      echo output

  except Exception as e:
    echo fmt"Error: {e.msg}"
    quit(1)

when isMainModule:
  main()
```