# JSON Flattener
# Flatten nested JSON to key-value pairs
#
# Usage:
#   nim c -d:release json-flatten.nim
#   ./json-flatten [options]

import parseopt, os, strutils, strformat, json, terminal, tables, sequtils

proc showHelp() =
  echo """
JSON Flattener - Flatten nested JSON to key-value pairs

Usage:
  json-flatten [options] [input_file]

Options:
  -h, --help                Show this help
  -d, --delimiter <str>     Delimiter for flattened keys (default: .)
  -u, --unflatten           Unflatten mode (input is flat, output is nested JSON)
  -f, --filter <paths>      Comma-separated paths to filter (only include matching keys)
  -s, --stats               Show statistics after processing
  -o, --output <file>       Output to file instead of stdout

Examples:
  json-flatten --help
  json-flatten input.json
  json-flatten -d '/' input.json
  json-flatten -u flat.txt
  json-flatten -f 'a.b,c.d' input.json
  json-flatten -s input.json
  json-flatten -o output.txt input.json
  """

proc flattenJson(node: JsonNode, prefix: string, delim: string, result: var seq[(string, string)]) =
  case node.kind
  of JObject:
    for key, val in node.pairs:
      let newPrefix = if prefix == "": key else: prefix & delim & key
      flattenJson(val, newPrefix, delim, result)
  of JArray:
    for i, val in node.elems:
      let newPrefix = prefix & "[" & $i & "]"
      flattenJson(val, newPrefix, delim, result)
  else:
    result.add((prefix, $node))

proc unflattenJson(flat: seq[(string, string)], delim: string): JsonNode =
  result = newJObject()
  for (key, val) in flat:
    var parts = key.split(delim)
    var current = result
    for i in 0..<parts.len - 1:
      let part = parts[i]
      if part.endsWith("]"):
        let idx = part.find('[')
        if idx == -1: continue
        let arrKey = part[0..<idx]
        let arrIdx = parseInt(part[idx+1..^2])
        if not current.hasKey(arrKey):
          current[arrKey] = newJArray()
        while current[arrKey].len <= arrIdx:
          current[arrKey].add(newJNull())
        if current[arrKey][arrIdx].kind != JObject and current[arrKey][arrIdx].kind != JArray:
          current[arrKey][arrIdx] = newJObject()
        current = current[arrKey][arrIdx]
      else:
        if not current.hasKey(part):
          current[part] = newJObject()
        current = current[part]
    let lastPart = parts[^1]
    if lastPart.endsWith("]"):
      let idx = lastPart.find('[')
      if idx != -1:
        let arrKey = lastPart[0..<idx]
        let arrIdx = parseInt(lastPart[idx+1..^2])
        if not current.hasKey(arrKey):
          current[arrKey] = newJArray()
        while current[arrKey].len <= arrIdx:
          current[arrKey].add(newJNull())
        current[arrKey][arrIdx] = parseJson(val)
    else:
      current[lastPart] = parseJson(val)

proc filterFlat(flat: seq[(string, string)], filters: seq[string]): seq[(string, string)] =
  if filters.len == 0: return flat
  result = @[]
  for (k, v) in flat:
    for f in filters:
      if k.startsWith(f):
        result.add((k, v))
        break

proc showStats(flat: seq[(string, string)]) =
  let totalKeys = flat.len
  var maxDepth = 0
  for (k, _) in flat:
    let depth = k.count('.')
    if depth > maxDepth: maxDepth = depth
  echo fmt"Statistics:"
  echo fmt"  Total keys: {totalKeys}"
  echo fmt"  Max depth: {maxDepth}"

proc main() =
  var delimiter = "."
  var unflatten = false
  var filterStr = ""
  var showStatsFlag = false
  var outputFile = ""
  var inputFile = ""

  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "d", "delimiter":
        delimiter = val
      of "u", "unflatten":
        unflatten = true
      of "f", "filter":
        filterStr = val
      of "s", "stats":
        showStatsFlag = true
      of "o", "output":
        outputFile = val
    of cmdArgument:
      if inputFile == "": inputFile = key

  let filters = if filterStr != "": filterStr.split(',').mapIt(it.strip()) else: @[]

  var input: string
  if inputFile != "":
    try:
      input = readFile(inputFile)
    except:
      styledEcho fgRed, "Error reading input file: ", getCurrentExceptionMsg()
      quit(1)
  else:
    try:
      input = readAll(stdin)
    except:
      styledEcho fgRed, "Error reading from stdin: ", getCurrentExceptionMsg()
      quit(1)

  if unflatten:
    # Input is flat lines like key=value
    var flat: seq[(string, string)] = @[]
    for line in input.splitLines:
      let parts = line.split('=', 1)
      if parts.len == 2:
        flat.add((parts[0].strip(), parts[1].strip()))
    flat = filterFlat(flat, filters)
    try:
      let nested = unflattenJson(flat, delimiter)
      let output = $nested
      if outputFile != "":
        writeFile(outputFile, output)
      else:
        echo output
    except:
      styledEcho fgRed, "Error unflattening: ", getCurrentExceptionMsg()
      quit(1)
  else:
    try:
      let j = parseJson(input)
      var flat: seq[(string, string)] = @[]
      flattenJson(j, "", delimiter, flat)
      flat = filterFlat(flat, filters)
      var output = ""
      for (k, v) in flat:
        output &= fmt"{k}={v}\n"
      if outputFile != "":
        writeFile(outputFile, output)
      else:
        echo output
      if showStatsFlag:
        showStats(flat)
    except:
      styledEcho fgRed, "Error processing JSON: ", getCurrentExceptionMsg()
      quit(1)

when isMainModule:
  main()