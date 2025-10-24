# JSON to CSV Converter
# Convert JSON to CSV with flattening
#
# Usage:
#   nim c -d:release json-csv.nim
#   ./json-csv [options]

import parseopt, os, strutils, strformat, json, tables, sets, terminal

proc showHelp() =
  echo fgGreen & """
JSON to CSV Converter - Convert JSON to CSV with flattening

Usage:
  json-csv [options] <input_file> [output_file]

Options:
  -h, --help             Show this help
  -i, --input <file>     Input JSON file (required)
  -o, --output <file>    Output CSV file (default: stdout)
  -d, --delimiter <char> CSV delimiter (default: ,)
  -q, --quote <char>     Quote character (default: ")
  --no-headers           Exclude headers from output

Examples:
  json-csv --help
  json-csv input.json output.csv
  json-csv -d ';' -q '"' input.json
  """ & resetStyle

proc quoteIfNeeded(s: string, delim: char, quote: char): string =
  if s.contains(delim) or s.contains(quote) or s.contains('\n') or s.contains('\r'):
    result = $quote & s.replace($quote, $quote & $quote) & $quote
  else:
    result = s

proc flatten(obj: JsonNode, prefix: string = ""): Table[string, string] =
  case obj.kind
  of JObject:
    for key, val in obj.pairs:
      let newPrefix = if prefix == "": key else: prefix & "." & key
      let sub = flatten(val, newPrefix)
      for k, v in sub: result[k] = v
  of JArray:
    for i, item in obj.elems:
      let newPrefix = prefix & "[" & $i & "]"
      let sub = flatten(item, newPrefix)
      for k, v in sub: result[k] = v
  of JString, JInt, JFloat, JBool, JNull:
    result[prefix] = $obj
  else:
    discard

proc main() =
  # Parse command line arguments
  var p = initOptParser()
  var inputFile = ""
  var outputFile = ""
  var delimiter: char = ','
  var quoteChar: char = '"'
  var noHeaders = false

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
      of "d", "delimiter":
        if val.len == 1:
          delimiter = val[0]
        else:
          stderr.writeLine fgRed & "Error: Delimiter must be a single character" & resetStyle
          quit(1)
      of "q", "quote":
        if val.len == 1:
          quoteChar = val[0]
        else:
          stderr.writeLine fgRed & "Error: Quote must be a single character" & resetStyle
          quit(1)
      of "no-headers":
        noHeaders = true
      else:
        stderr.writeLine fgRed & "Error: Unknown option: " & key & resetStyle
        quit(1)
    of cmdArgument:
      if inputFile == "":
        inputFile = key
      elif outputFile == "":
        outputFile = key
      else:
        stderr.writeLine fgRed & "Error: Too many arguments" & resetStyle
        quit(1)

  if inputFile == "":
    stderr.writeLine fgRed & "Error: Input file required" & resetStyle
    quit(1)

  try:
    let jsonStr = readFile(inputFile)
    let root = parseJson(jsonStr)
    var rows: seq[Table[string, string]]

    if root.kind == JArray:
      for item in root.elems:
        rows.add flatten(item)
    else:
      rows.add flatten(root)

    # Collect all unique keys
    var allKeys = initHashSet[string]()
    for row in rows:
      for key in row.keys:
        allKeys.incl key
    let keys = toSeq(allKeys).sorted()

    # Build CSV output
    var output = ""
    if not noHeaders:
      var headerLine: seq[string]
      for key in keys:
        headerLine.add quoteIfNeeded(key, delimiter, quoteChar)
      output.add headerLine.join($delimiter) & "\n"

    for row in rows:
      var line: seq[string]
      for key in keys:
        let val = row.getOrDefault(key, "")
        line.add quoteIfNeeded(val, delimiter, quoteChar)
      output.add line.join($delimiter) & "\n"

    if outputFile == "":
      echo output
    else:
      writeFile(outputFile, output)
      echo fgGreen & "Conversion successful" & resetStyle

  except Exception as e:
    stderr.writeLine fgRed & "Error: " & e.msg & resetStyle
    quit(1)

when isMainModule:
  main()