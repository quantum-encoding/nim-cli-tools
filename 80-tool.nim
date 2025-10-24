```nim
# Markdown Table Generator
# Generate markdown tables
#
# Usage:
#   nim c -d:release gen-markdown.nim
#   ./gen-markdown [options]

import parseopt, os, strutils, strformat, sequtils, terminal

type
  Align = enum
    left, center, right

  Border = enum
    default, none

proc showHelp() =
  stdout.styledWriteLine(fgGreen, "Markdown Table Generator - Generate markdown tables")
  echo ""
  stdout.styledWriteLine(fgCyan, "Usage:")
  echo "  gen-markdown [options]"
  echo ""
  stdout.styledWriteLine(fgCyan, "Options:")
  echo "  -h, --help             Show this help"
  echo "  -i, --input <file>     Input CSV file (default: stdin)"
  echo "  -o, --output <file>    Output file (default: stdout)"
  echo "  -a, --align <type>     Column alignment: left, center, right (default: left)"
  echo "  -b, --border <type>    Border style: default, none (default: default)"
  echo "  --no-header            Treat first row as data, not header"
  echo ""
  stdout.styledWriteLine(fgCyan, "Examples:")
  echo "  gen-markdown --help"
  echo "  gen-markdown -i data.csv -o table.md -a center"
  echo "  gen-markdown --no-header < data.csv"

proc parseCSV(text: string): seq[seq[string]] =
  var rows: seq[seq[string]]
  for line in text.splitLines():
    if line.strip() != "":
      rows.add(line.split(',').mapIt(it.strip()))
  return rows

proc generateTable(data: seq[seq[string]], header: seq[string], align: Align, border: Border, widths: seq[int]): string =
  var table = ""
  # Header row
  table.add("|")
  for i, h in header:
    let w = widths[i]
    let padded = case align
    of left: h.alignLeft(w)
    of center: h.center(w)
    of right: h.align(w)
    table.add(" " & padded & " |")
  table.add("\n")
  # Separator row
  if border == default:
    table.add("|")
    for w in widths:
      let dashes = max(3, w)
      let sep = case align
      of left: ":" & "-".repeat(dashes - 1)
      of center: ":" & "-".repeat(dashes - 2) & ":"
      of right: "-".repeat(dashes - 1) & ":"
      table.add(sep & "|")
    table.add("\n")
  # Data rows
  for row in data:
    table.add("|")
    for i in 0..<header.len:
      let val = if i < row.len: row[i] else: ""
      let padded = case align
      of left: val.alignLeft(widths[i])
      of center: val.center(widths[i])
      of right: val.align(widths[i])
      table.add(" " & padded & " |")
    table.add("\n")
  return table

proc main() =
  var inputFile = ""
  var outputFile = ""
  var align = Align.left
  var border = Border.default
  var hasHeader = true

  try:
    var p = initOptParser()
    for kind, key, val in p.getopt():
      case kind
      of cmdEnd: break
      of cmdShortOption, cmdLongOption:
        case key
        of "h", "help":
          showHelp()
          quit(0)
        of "i", "input":
          inputFile = val
        of "o", "output":
          outputFile = val
        of "a", "align":
          case val.toLower()
          of "left": align = Align.left
          of "center": align = Align.center
          of "right": align = Align.right
          else:
            stdout.styledWriteLine(fgRed, "Error: Invalid alignment. Use left, center, or right.")
            quit(1)
        of "b", "border":
          case val.toLower()
          of "default": border = Border.default
          of "none": border = Border.none
          else:
            stdout.styledWriteLine(fgRed, "Error: Invalid border style. Use default or none.")
            quit(1)
        of "no-header":
          hasHeader = false
        else:
          stdout.styledWriteLine(fgRed, fmt"Error: Unknown option '{key}'")
          showHelp()
          quit(1)
      of cmdArgument:
        stdout.styledWriteLine(fgRed, "Error: Unexpected argument")
        showHelp()
        quit(1)
  except:
    stdout.styledWriteLine(fgRed, "Error parsing command line arguments")
    quit(1)

  # Read input
  var csvText = ""
  try:
    if inputFile != "":
      csvText = readFile(inputFile)
    else:
      csvText = stdin.readAll()
  except:
    stdout.styledWriteLine(fgRed, "Error reading input")
    quit(1)

  if csvText.strip() == "":
    stdout.styledWriteLine(fgRed, "Error: No input data")
    quit(1)

  # Parse CSV
  let rows = parseCSV(csvText)
  if rows.len == 0:
    stdout.styledWriteLine(fgRed, "Error: No data rows")
    quit(1)

  # Determine header and data
  var header: seq[string]
  var data = rows
  if hasHeader and rows.len > 0:
    header = rows[0]
    data = rows[1..^1]
  else:
    for i in 0..<rows[0].len:
      header.add("Col" & $i)

  if header.len == 0:
    stdout.styledWriteLine(fgRed, "Error: No columns")
    quit(1)

  # Calculate column widths
  var widths: seq[int]
  for i in 0..<header.len:
    var maxw = header[i].len
    for row in data:
      if i < row.len:
        maxw = max(maxw, row[i].len)
    widths.add(maxw)

  # Generate table
  let table = generateTable(data, header, align, border, widths)

  # Output
  try:
    if outputFile != "":
      writeFile(outputFile, table)
    else:
      echo table
  except:
    stdout.styledWriteLine(fgRed, "Error writing output")
    quit(1)

when isMainModule:
  main()
```