```nim
# JSON Query Tool
# Query and filter JSON data with path expressions
#
# Usage:
#   nim c -d:release json-query.nim
#   ./json-query [options]

import parseopt, os, strutils, strformat, json, terminal, streams

proc showHelp() =
  echo """
JSON Query Tool - Query and filter JSON data with path expressions

Usage:
  json-query [options]

Options:
  -h, --help                Show this help
  -i, --input <file>        Input JSON file (default: stdin)
  -o, --output <file>       Output file (default: stdout)
  -q, --query <path>        JSONPath query (e.g., $.store.book[0].title)
  -p, --pretty              Pretty print output
  -v, --validate            Validate JSON without output
  -s, --set <path=value>    Set value at path (e.g., $.newField="value")

Examples:
  json-query --help
  echo '{"a":1}' | json-query --pretty
  json-query -i data.json -q $.items[0]
  json-query -i data.json -s $.new="hello" -p
  json-query -v -i data.json
  """

proc parseJsonPath(path: string): seq[string] =
  # Simple JSONPath parser: supports $.field[index].field
  # Remove leading $
  var p = path
  if p.startsWith("$"):
    p = p[1..^1]
  if p == "":
    return @[]
  # Split by '.'
  result = p.split('.')

proc getValueAtPath(node: JsonNode, parts: seq[string]): JsonNode =
  result = node
  for part in parts:
    var field = part
    var index = -1
    let bracketPos = part.find('[')
    if bracketPos != -1:
      field = part[0..<bracketPos]
      let indexStr = part[bracketPos+1..^2]  # remove ]
      try:
        index = parseInt(indexStr)
      except:
        raise newException(ValueError, "Invalid array index: " & indexStr)
    if field != "":
      if result.kind != JObject:
        raise newException(ValueError, "Expected object at " & field)
      if not result.hasKey(field):
        raise newException(ValueError, "Key not found: " & field)
      result = result[field]
    if index != -1:
      if result.kind != JArray:
        raise newException(ValueError, "Expected array at index " & $index)
      if index < 0 or index >= result.len:
        raise newException(ValueError, "Index out of bounds: " & $index)
      result = result[index]

proc setValueAtPath(node: var JsonNode, parts: seq[string], value: JsonNode) =
  if parts.len == 0:
    node = value
    return
  var current = node
  for i in 0..<parts.len-1:
    let part = parts[i]
    var field = part
    var index = -1
    let bracketPos = part.find('[')
    if bracketPos != -1:
      field = part[0..<bracketPos]
      let indexStr = part[bracketPos+1..^2]
      try:
        index = parseInt(indexStr)
      except:
        raise newException(ValueError, "Invalid array index: " & indexStr)
    if field != "":
      if current.kind != JObject:
        raise newException(ValueError, "Expected object at " & field)
      if not current.hasKey(field):
        current[field] = newJObject()
      current = current[field]
    if index != -1:
      if current.kind != JArray:
        raise newException(ValueError, "Expected array at index " & $index)
      if index < 0 or index >= current.len:
        raise newException(ValueError, "Index out of bounds: " & $index)
      current = current[index]
  # Set the last part
  let part = parts[^1]
  var field = part
  var index = -1
  let bracketPos = part.find('[')
  if bracketPos != -1:
    field = part[0..<bracketPos]
    let indexStr = part[bracketPos+1..^2]
    try:
      index = parseInt(indexStr)
    except:
      raise newException(ValueError, "Invalid array index: " & indexStr)
  if field != "":
    if current.kind != JObject:
      raise newException(ValueError, "Expected object at " & field)
    current[field] = value
  elif index != -1:
    if current.kind != JArray:
      raise newException(ValueError, "Expected array at index " & $index)
    if index < 0 or index >= current.len:
      raise newException(ValueError, "Index out of bounds: " & $index)
    current[index] = value

proc parseValue(val: string): JsonNode =
  if val.startsWith("\"") and val.endsWith("\""):
    result = newJString(val[1..^2])
  elif val == "true":
    result = newJBool(true)
  elif val == "false":
    result = newJBool(false)
  elif val == "null":
    result = newJNull()
  else:
    try:
      result = newJInt(parseInt(val))
    except:
      try:
        result = newJFloat(parseFloat(val))
      except:
        raise newException(ValueError, "Invalid value: " & val)

proc main() =
  var inputFile = ""
  var outputFile = ""
  var query = ""
  var pretty = false
  var validate = false
  var setStr = ""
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
      of "q", "query":
        query = val
      of "p", "pretty":
        pretty = true
      of "v", "validate":
        validate = true
      of "s", "set":
        setStr = val
    of cmdArgument:
      discard

  # Read input
  var inputStr: string
  try:
    if inputFile == "":
      inputStr = stdin.readAll()
    else:
      inputStr = readFile(inputFile)
  except:
    styledWriteLine(stderr, fgRed, "Error reading input: ", getCurrentExceptionMsg())
    quit(1)

  # Parse JSON
  var root: JsonNode
  try:
    root = parseJson(inputStr)
  except:
    styledWriteLine(stderr, fgRed, "Invalid JSON: ", getCurrentExceptionMsg())
    quit(1)

  # Validate only
  if validate:
    styledWriteLine(stdout, fgGreen, "Valid JSON")
    quit(0)

  # Apply query if specified
  if query != "":
    try:
      let parts = parseJsonPath(query)
      root = getValueAtPath(root, parts)
    except:
      styledWriteLine(stderr, fgRed, "Query error: ", getCurrentExceptionMsg())
      quit(1)

  # Apply set if specified
  if setStr != "":
    let eqPos = setStr.find('=')
    if eqPos == -1:
      styledWriteLine(stderr, fgRed, "Invalid set format: use path=value")
      quit(1)
    let path = setStr[0..<eqPos]
    let valStr = setStr[eqPos+1..^1]
    try:
      let parts = parseJsonPath(path)
      let value = parseValue(valStr)
      setValueAtPath(root, parts, value)
    except:
      styledWriteLine(stderr, fgRed, "Set error: ", getCurrentExceptionMsg())
      quit(1)

  # Output
  var output = ""
  if pretty:
    output = root.pretty()
  else:
    output = $root

  try:
    if outputFile == "":
      echo output
    else:
      writeFile(outputFile, output)
  except:
    styledWriteLine(stderr, fgRed, "Error writing output: ", getCurrentExceptionMsg())
    quit(1)

when isMainModule:
  main()
```