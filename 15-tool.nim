# Base64 Encoder/Decoder
# Encode and decode Base64 data
#
# Usage:
#   nim c -d:release base64-tool.nim
#   ./base64-tool [options]

import parseopt, os, strutils, strformat, times, terminal

proc showHelp() =
  echo """
Base64 Encoder/Decoder - Encode and decode Base64 data

Usage:
  base64-tool [options] <args>

Options:
  -h, --help              Show this help
  -e, --encode            Encode mode (default)
  -d, --decode            Decode mode
  -u, --urlsafe           Use URL-safe Base64 (RFC 4648)
  -w, --wrap <cols>       Wrap output lines at <cols> columns (default: no wrap)
  -f, --file <file>       Input file (default: stdin)
  -o, --output <file>     Output file (default: stdout)
  -b, --benchmark         Show benchmark time

Examples:
  base64-tool --help
  echo "Hello World" | base64-tool -e
  echo "SGVsbG8gV29ybGQ=" | base64-tool -d
  base64-tool -e -f input.txt -o output.txt
  base64-tool -d -u -w 64 -f input.b64
  """

proc encodeBase64(data: string, urlsafe: bool): string =
  result = encode(data)
  if urlsafe:
    result = result.replace('+', '-').replace('/', '_')
    while result.endsWith('='):
      result = result[0..^2]

proc decodeBase64(data: string, urlsafe: bool): string =
  var s = data
  if urlsafe:
    s = s.replace('-', '+').replace('_', '/')
    let padding = (4 - (s.len mod 4)) mod 4
    s &= repeat('=', padding)
  try:
    result = decode(s)
  except ValueError:
    styledEcho fgRed, "Error: Invalid Base64 input"
    quit(1)

proc wrapLines(s: string, cols: int): string =
  if cols <= 0:
    return s
  var lines: seq[string]
  var start = 0
  while start < s.len:
    let endIdx = min(start + cols, s.len)
    lines.add(s[start..<endIdx])
    start = endIdx
  result = lines.join("\n")

proc main() =
  var
    mode = "encode"
    urlsafe = false
    wrapCols = 0
    inputFile = ""
    outputFile = ""
    benchmark = false
    p = initOptParser()

  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "e", "encode":
        mode = "encode"
      of "d", "decode":
        mode = "decode"
      of "u", "urlsafe":
        urlsafe = true
      of "w", "wrap":
        try:
          wrapCols = parseInt(val)
        except ValueError:
          styledEcho fgRed, "Error: Invalid wrap columns: ", val
          quit(1)
      of "f", "file":
        inputFile = val
      of "o", "output":
        outputFile = val
      of "b", "benchmark":
        benchmark = true
      else:
        styledEcho fgRed, "Error: Unknown option: ", key
        quit(1)
    of cmdArgument:
      discard

  if mode notin ["encode", "decode"]:
    styledEcho fgRed, "Error: Must specify -e or -d"
    quit(1)

  # Read input
  var input: string
  try:
    if inputFile != "":
      input = readFile(inputFile)
    else:
      input = stdin.readAll()
  except IOError:
    styledEcho fgRed, "Error: Cannot read input"
    quit(1)

  # Benchmark start
  var startTime: float
  if benchmark:
    startTime = cpuTime()

  # Process
  var output: string
  case mode
  of "encode":
    output = encodeBase64(input, urlsafe)
  of "decode":
    output = decodeBase64(input, urlsafe)

  # Wrap if needed
  output = wrapLines(output, wrapCols)

  # Benchmark end
  if benchmark:
    let endTime = cpuTime()
    styledEcho fgGreen, fmt"Time: {(endTime - startTime):.3f}s"

  # Write output
  try:
    if outputFile != "":
      writeFile(outputFile, output)
    else:
      echo output
  except IOError:
    styledEcho fgRed, "Error: Cannot write output"
    quit(1)

when isMainModule:
  main()