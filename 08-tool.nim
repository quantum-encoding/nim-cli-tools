# Text Column Processor
# Process columnar text data like AWK
#
# Usage:
#   nim c -d:release text-awk.nim
#   ./text-awk [options]

import parseopt, os, strutils, strformat, terminal, re

proc showHelp() =
  echo """
Text Column Processor - Process columnar text data like AWK

Usage:
  text-awk [options]

Options:
  -h, --help                Show this help
  -F, --field-separator     Field separator (default: space)
  -c, --columns             Columns to select (1-based, comma-separated, e.g., 1,3,5)
  -p, --pattern             Pattern to match lines (regex)
  -a, --arithmetic          Arithmetic operation on selected columns (sum, avg, min, max)
  -o, --output-format       Output format (default: same as input separator)

Input is read from stdin, output to stdout.
Arithmetic ops assume numeric fields.

Examples:
  echo "1 2 3\n4 5 6" | text-awk -c 1,2 -a sum
  echo "a,b,c\n1,2,3" | text-awk -F , -c 1,3 -p "1"
  """

proc main() =
  var sep = " "
  var colStr = ""
  var pattern = ""
  var arith = ""
  var outputFmt = ""

  # Parse command line arguments
  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "F", "field-separator":
        sep = val
      of "c", "columns":
        colStr = val
      of "p", "pattern":
        pattern = val
      of "a", "arithmetic":
        arith = val
      of "o", "output-format":
        outputFmt = val
    of cmdArgument:
      discard

  # Parse columns
  var columns: seq[int]
  if colStr != "":
    try:
      for s in colStr.split(','):
        columns.add(parseInt(s.strip()) - 1)
    except:
      echo "Error: Invalid column specification"
      quit(1)

  # Compile pattern
  var pat: Regex
  if pattern != "":
    try:
      pat = re(pattern)
    except:
      echo "Error: Invalid regex pattern"
      quit(1)

  # Determine output separator
  var outSep = sep
  if outputFmt == "csv":
    outSep = ","

  # Process input
  var lineNum = 0
  try:
    for line in stdin.lines:
      lineNum += 1
      # Check pattern
      if pattern != "" and not line.match(pat):
        continue
      # Split fields
      var fields = line.split(sep)
      # Select columns
      var selected: seq[string]
      if columns.len > 0:
        for i in columns:
          if i >= 0 and i < fields.len:
            selected.add(fields[i])
          else:
            selected.add("")
      else:
        selected = fields
      # Apply arithmetic or output
      if arith != "":
        try:
          var nums: seq[float]
          for s in selected:
            nums.add(parseFloat(s.strip()))
          var result: float
          case arith
          of "sum":
            result = 0.0
            for n in nums: result += n
          of "avg":
            result = 0.0
            for n in nums: result += n
            if nums.len > 0:
              result /= float(nums.len)
          of "min":
            if nums.len > 0:
              result = nums[0]
              for n in nums:
                if n < result: result = n
          of "max":
            if nums.len > 0:
              result = nums[0]
              for n in nums:
                if n > result: result = n
          else:
            echo "Error: Unknown arithmetic operation"
            continue
          # Colorful output
          setForegroundColor(if lineNum mod 2 == 0: fgGreen else: fgBlue)
          echo fmt"{result:.2f}"
          resetAttributes()
        except:
          echo "Error: Non-numeric field in arithmetic operation"
      else:
        # Colorful output
        setForegroundColor(if lineNum mod 2 == 0: fgGreen else: fgBlue)
        echo selected.join(outSep)
        resetAttributes()
  except:
    echo "Error: Failed to process input"
    quit(1)

when isMainModule:
  main()