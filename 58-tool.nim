# Column Cutter
# Extract columns from text
#
# Usage:
#   nim c -d:release text-cut.nim
#   ./text-cut [options] [file]

import parseopt, os, strutils, strformat, terminal

proc showHelp() =
  echo """
Column Cutter - Extract columns from text

Usage:
  text-cut [options] [file]

Options:
  -f, --fields FIELDS     Select fields (e.g., 1,3-5)
  -d, --delimiter DELIM   Field delimiter (default: tab)
  -c, --characters CHARS  Select character ranges (e.g., 1-10,20-)
  -b, --bytes BYTES       Select byte ranges
  -o, --output-delimiter OUT_DELIM  Output delimiter (default: same as input)
  -h, --help              Show this help

If no file is given, read from stdin.
"""

proc parseRanges(s: string): seq[(int, int)] =
  var res: seq[(int, int)]
  for part in s.split(','):
    if '-' in part:
      let spl = part.split('-')
      let start = if spl[0] == "": 1 else: parseInt(spl[0])
      let endv = if spl[1] == "": int.high else: parseInt(spl[1])
      res.add((start, endv))
    else:
      let num = parseInt(part)
      res.add((num, num))
  return res

proc extractFields(line: string, delim: string, ranges: seq[(int,int)], outDelim: string): string =
  let fields = line.split(delim)
  var selected: seq[string]
  for (start, endv) in ranges:
    for i in max(1, start)..min(fields.high + 1, endv):
      selected.add fields[i - 1]
  return selected.join(outDelim)

proc extractChars(line: string, ranges: seq[(int,int)], outDelim: string): string =
  var selected: seq[string]
  for (start, endv) in ranges:
    let s = max(1, start) - 1
    let e = min(line.len, endv)
    if s < e:
      selected.add line[s..<e]
  return selected.join(outDelim)

proc extractBytes(line: string, ranges: seq[(int,int)], outDelim: string): string =
  let bytes = cast[seq[byte]](line)
  var selected: seq[string]
  for (start, endv) in ranges:
    let s = max(1, start) - 1
    let e = min(bytes.len, endv)
    if s < e:
      let part = bytes[s..<e]
      selected.add cast[string](part)
  return selected.join(outDelim)

proc main() =
  var fields = ""
  var delim = "\t"
  var chars = ""
  var bytes = ""
  var outDelim = ""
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
      of "f", "fields":
        fields = val
      of "d", "delimiter":
        delim = val
      of "c", "characters":
        chars = val
      of "b", "bytes":
        bytes = val
      of "o", "output-delimiter":
        outDelim = val
    of cmdArgument:
      file = val
  # Check modes
  var mode = ""
  if fields != "":
    mode = "fields"
  elif chars != "":
    mode = "chars"
  elif bytes != "":
    mode = "bytes"
  else:
    stderr.writeLine fgRed, "Error: Must specify one of -f, -c, or -b"
    quit(1)
  if outDelim == "":
    outDelim = delim
  # Parse ranges
  var ranges: seq[(int,int)]
  try:
    if mode == "fields":
      ranges = parseRanges(fields)
    elif mode == "chars":
      ranges = parseRanges(chars)
    else:
      ranges = parseRanges(bytes)
  except ValueError:
    stderr.writeLine fgRed, "Error: Invalid range format"
    quit(1)
  # Get input
  var input: string
  try:
    if file == "":
      input = stdin.readAll()
    else:
      input = readFile(file)
  except IOError:
    stderr.writeLine fgRed, "Error: Cannot read input"
    quit(1)
  # Process each line
  for line in input.splitLines():
    var out: string
    try:
      if mode == "fields":
        out = extractFields(line, delim, ranges, outDelim)
      elif mode == "chars":
        out = extractChars(line, ranges, outDelim)
      else:
        out = extractBytes(line, ranges, outDelim)
    except:
      stderr.writeLine fgRed, "Error processing line: " & line
      continue
    echo out

when isMainModule:
  main()