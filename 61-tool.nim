```nim
# JSON Validator
# Validate JSON syntax and structure
#
# Usage:
#   nim c -d:release json-validate.nim
#   ./json-validate [options]

import parseopt, os, strutils, strformat, json, terminal

type
  Stats = object
    total: int
    valid: int
    invalid: int

proc showHelp() =
  echo """
JSON Validator - Validate JSON syntax and structure

Usage:
  json-validate [options] <files>

Options:
  -h, --help             Show this help
  -s, --schema <file>    JSON schema file for validation (optional)
  -b, --batch            Process multiple files in batch mode

Schema format:
  Schema is a JSON object where values are type strings: "string", "int", "float", "bool", "null", "object", "array"
  For objects, nested objects are supported.
  For arrays, schema should be an array with one element specifying the type of items.

Examples:
  json-validate --help
  json-validate file.json
  json-validate -s schema.json file.json
  json-validate -b file1.json file2.json
  """

proc validateNode(node: JsonNode, schema: JsonNode): bool =
  if schema.kind == JString:
    case schema.str
    of "string": return node.kind == JString
    of "int": return node.kind == JInt
    of "float": return node.kind == JFloat
    of "bool": return node.kind == JBool
    of "null": return node.kind == JNull
    of "object": return node.kind == JObject
    of "array": return node.kind == JArray
    else: return false
  elif schema.kind == JObject:
    if node.kind != JObject: return false
    for key, val in schema.pairs:
      if not node.hasKey(key): return false
      if not validateNode(node[key], val): return false
    return true
  elif schema.kind == JArray:
    if node.kind != JArray: return false
    if schema.len != 1: return false  # Schema array must have exactly one element
    let itemSchema = schema[0]
    for item in node.elems:
      if not validateNode(item, itemSchema): return false
    return true
  else:
    return false

proc validateAgainstSchema(data: JsonNode, schema: JsonNode, filename: string): bool =
  if validateNode(data, schema):
    styledEcho fgGreen, fmt"{filename}: Valid against schema"
    return true
  else:
    styledEcho fgRed, fmt"{filename}: Invalid against schema"
    return false

proc validateJson(data: string, filename: string): JsonNode =
  try:
    result = parseJson(data)
    styledEcho fgGreen, fmt"{filename}: Valid JSON syntax"
  except JsonParsingError as e:
    styledEcho fgRed, fmt"{filename}: Invalid JSON syntax - {e.msg} at position {e.pos}"
    raise

proc main() =
  var
    schemaFile = ""
    batch = false
    files = newSeq[string]()
    schema: JsonNode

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
      of "s", "schema":
        schemaFile = val
      of "b", "batch":
        batch = true
    of cmdArgument:
      files.add(key)

  # Validate arguments
  if files.len == 0:
    styledEcho fgRed, "Error: No input files specified"
    quit(1)
  if not batch and files.len > 1:
    styledEcho fgRed, "Error: Multiple files specified without --batch"
    quit(1)

  # Load schema if provided
  if schemaFile != "":
    try:
      let schemaData = readFile(schemaFile)
      schema = parseJson(schemaData)
      styledEcho fgBlue, fmt"Loaded schema from {schemaFile}"
    except IOError:
      styledEcho fgRed, fmt"Error: Cannot read schema file '{schemaFile}'"
      quit(1)
    except JsonParsingError as e:
      styledEcho fgRed, fmt"Error: Invalid schema JSON - {e.msg} at position {e.pos}"
      quit(1)

  # Process files
  var stats = Stats(total: 0, valid: 0, invalid: 0)
  for filename in files:
    stats.total += 1
    try:
      let data = readFile(filename)
      let jsonNode = validateJson(data, filename)
      if schemaFile != "":
        if validateAgainstSchema(jsonNode, schema, filename):
          stats.valid += 1
        else:
          stats.invalid += 1
      else:
        stats.valid += 1
    except IOError:
      styledEcho fgRed, fmt"{filename}: Error - Cannot read file"
      stats.invalid += 1
    except JsonParsingError:
      stats.invalid += 1  # Already printed in validateJson

  # Print stats
  echo ""
  styledEcho fgBlue, "Stats:"
  echo fmt"Total files: {stats.total}"
  echo fmt"Valid: {stats.valid}"
  echo fmt"Invalid: {stats.invalid}"

  if stats.invalid > 0:
    quit(1)
  else:
    quit(0)

when isMainModule:
  main()
```