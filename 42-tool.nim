```nim
# Statistical Calculator
# Calculate statistics from data
#
# Usage:
#   nim c -d:release math-stats.nim
#   ./math-stats [options]

import parseopt, os, strutils, strformat, math, tables, terminal

proc showHelp() =
  echo """
Statistical Calculator - Calculate statistics from data

Usage:
  math-stats [options]

Options:
  -f, --file <file>        CSV file to read data from (required)
  -c, --column <col>       Column name or 0-based index for stats (required unless --corr)
  -s, --stats <list>       Comma-separated list of stats: mean,median,mode,stddev,percentiles
  -p, --percentile <list>  Comma-separated percentiles to calculate (e.g., 25,50,75)
  --corr                   Calculate correlation instead of other stats
  --col1 <col>             First column for correlation
  --col2 <col>             Second column for correlation
  -h, --help               Show this help

Examples:
  math-stats --file data.csv --column 0 --stats mean,median,stddev
  math-stats --file data.csv --corr --col1 age --col2 height
  math-stats --help
  """

proc readCSV(file: string): seq[seq[string]] =
  let content = readFile(file)
  result = @[]
  for line in content.splitLines:
    if line.strip != "":
      result.add line.split(',').mapIt(it.strip)

proc getColumn(csv: seq[seq[string]], col: string): seq[float] =
  let headers = csv[0]
  var idx = -1
  try:
    idx = parseInt(col)
  except:
    idx = headers.find(col)
  if idx < 0 or idx >= headers.len:
    raise newException(ValueError, "Column not found: " & col)
  for i in 1..<csv.len:
    if idx < csv[i].len:
      try:
        result.add parseFloat(csv[i][idx])
      except:
        discard  # skip invalid numbers

proc mean(data: seq[float]): float =
  if data.len == 0: 0.0 else: sum(data) / data.len.float

proc median(data: seq[float]): float =
  var d = data
  sort(d)
  let n = d.len
  if n == 0: 0.0
  elif n mod 2 == 1: d[n div 2]
  else: (d[n div 2 - 1] + d[n div 2]) / 2.0

proc mode(data: seq[float]): seq[float] =
  var freq = initTable[float, int]()
  for d in data: freq[d] = freq.getOrDefault(d, 0) + 1
  if freq.len == 0: @[]
  else:
    let maxf = max(freq.values.toSeq)
    for k, v in freq:
      if v == maxf: result.add k

proc stddev(data: seq[float]): float =
  let n = data.len
  if n < 2: 0.0
  else:
    let m = mean(data)
    let sqsum = sum(data.mapIt((it - m)^2))
    sqrt(sqsum / (n - 1).float)

proc percentile(data: seq[float], p: float): float =
  var d = data
  sort(d)
  let n = d.len.float
  if n == 0: 0.0
  else:
    let pos = (p / 100.0) * (n - 1)
    let idx = pos.int
    let frac = pos - idx.float
    if idx + 1 >= d.len: d[idx]
    else: d[idx] * (1 - frac) + d[idx + 1] * frac

proc correlation(x, y: seq[float]): float =
  let n = x.len
  if n != y.len or n == 0: 0.0
  else:
    let mx = mean(x)
    let my = mean(y)
    var num = 0.0
    var dx2 = 0.0
    var dy2 = 0.0
    for i in 0..<n:
      let dx = x[i] - mx
      let dy = y[i] - my
      num += dx * dy
      dx2 += dx * dx
      dy2 += dy * dy
    if dx2 == 0 or dy2 == 0: 0.0 else: num / sqrt(dx2 * dy2)

proc main() =
  var file = ""
  var column = ""
  var stats = ""
  var percentileStr = ""
  var corr = false
  var col1 = ""
  var col2 = ""

  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "f", "file": file = val
      of "c", "column": column = val
      of "s", "stats": stats = val
      of "p", "percentile": percentileStr = val
      of "corr": corr = true
      of "col1": col1 = val
      of "col2": col2 = val
    of cmdArgument:
      discard

  try:
    if file == "":
      echo "Error: File not specified. Use --file <file>"
      quit(1)
    if not fileExists(file):
      echo "Error: File does not exist: ", file
      quit(1)

    let csv = readCSV(file)
    if csv.len < 2:
      echo "Error: CSV must have at least header and one data row"
      quit(1)

    if corr:
      if col1 == "" or col2 == "":
        echo "Error: For correlation, specify --col1 and --col2"
        quit(1)
      let data1 = getColumn(csv, col1)
      let data2 = getColumn(csv, col2)
      let corrVal = correlation(data1, data2)
      setForegroundColor(fgGreen)
      echo fmt"Correlation between {col1} and {col2}: {corrVal:.4f}"
      resetAttributes()
    else:
      if column == "":
        echo "Error: Column not specified. Use --column <col>"
        quit(1)
      let data = getColumn(csv, column)
      if data.len == 0:
        echo "Error: No valid data in column ", column
        quit(1)

      for stat in stats.split(','):
        case stat.strip
        of "mean":
          setForegroundColor(fgGreen)
          echo fmt"Mean: {mean(data):.4f}"
          resetAttributes()
        of "median":
          setForegroundColor(fgGreen)
          echo fmt"Median: {median(data):.4f}"
          resetAttributes()
        of "mode":
          let modes = mode(data)
          setForegroundColor(fgGreen)
          echo "Mode: ", modes.mapIt(fmt"{it:.4f}").join(", ")
          resetAttributes()
        of "stddev":
          setForegroundColor(fgGreen)
          echo fmt"Std Deviation: {stddev(data):.4f}"
          resetAttributes()
        of "percentiles":
          setForegroundColor(fgGreen)
          echo fmt"25th Percentile: {percentile(data, 25.0):.4f}"
          echo fmt"50th Percentile: {percentile(data, 50.0):.4f}"
          echo fmt"75th Percentile: {percentile(data, 75.0):.4f}"
          resetAttributes()
        else:
          discard

      if percentileStr != "":
        for pStr in percentileStr.split(','):
          try:
            let p = parseFloat(pStr.strip)
            setForegroundColor(fgGreen)
            echo fmt"{p}th Percentile: {percentile(data, p):.4f}"
            resetAttributes()
          except:
            echo "Error: Invalid percentile value: ", pStr
  except Exception as e:
    echo "Error: ", e.msg
    quit(1)

when isMainModule:
  main()
```