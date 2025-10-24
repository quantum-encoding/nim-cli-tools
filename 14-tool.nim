# YAML/JSON Converter
# Convert between YAML and JSON formats
#
# Usage:
#   nim c -d:release yaml-json.nim
#   ./yaml-json [options]

import parseopt, os, strutils, strformat, json, tables, sequtils

type
  YamlKind = enum
    ykString, ykInt, ykFloat, ykBool, ykNull, ykArray, ykObject

  YamlNode = ref object
    case kind: YamlKind
    of ykString: str: string
    of ykInt: num: int
    of ykFloat: fnum: float
    of ykBool: bval: bool
    of ykNull: discard
    of ykArray: arr: seq[YamlNode]
    of ykObject: obj: Table[string, YamlNode]

proc parseYaml(s: string): YamlNode =
  var lines = s.splitLines
  var i = 0

  proc skipEmptyAndComments() =
    while i < lines.len and (lines[i].strip == "" or lines[i].strip.startsWith("#")):
      i.inc

  proc parseSimpleValue(s: string): YamlNode =
    if s == "null" or s == "~": return YamlNode(kind: ykNull)
    if s == "true": return YamlNode(kind: ykBool, bval: true)
    if s == "false": return YamlNode(kind: ykBool, bval: false)
    try:
      let num = parseInt(s)
      return YamlNode(kind: ykInt, num: num)
    except ValueError:
      try:
        let fnum = parseFloat(s)
        return YamlNode(kind: ykFloat, fnum: fnum)
      except ValueError:
        return YamlNode(kind: ykString, str: s)

  proc parseNode(indent: int): YamlNode =
    skipEmptyAndComments()
    if i >= lines.len: return YamlNode(kind: ykNull)
    let line = lines[i]
    let currIndent = line.len - line.lstrip.len
    if currIndent < indent: return YamlNode(kind: ykNull)
    let trimmed = line.strip
    if trimmed.startsWith("-"):
      result = YamlNode(kind: ykArray, arr: @[])
      let valStr = trimmed[1..^1].strip
      if valStr != "":
        result.arr.add(parseSimpleValue(valStr))
      i.inc
      while i < lines.len:
        let sub = parseNode(currIndent + 2)
        if sub.kind == ykNull: break
        result.arr.add(sub)
    elif ":" in trimmed:
      let parts = trimmed.split(":", 1)
      let key = parts[0].strip
      let valStr = if parts.len > 1: parts[1].strip else: ""
      if valStr == "":
        result = YamlNode(kind: ykObject, obj: initTable[string, YamlNode]())
        i.inc
        let sub = parseNode(currIndent + 2)
        result.obj[key] = sub
      else:
        result = YamlNode(kind: ykObject, obj: initTable[string, YamlNode]())
        result.obj[key] = parseSimpleValue(valStr)
        i.inc
    else:
      result = parseSimpleValue(trimmed)
      i.inc

  result = parseNode(0)

proc yamlToJson(yn: YamlNode): JsonNode =
  case yn.kind
  of ykString: %yn.str
  of ykInt: %yn.num
  of ykFloat: %yn.fnum
  of ykBool: %yn.bval
  of ykNull: newJNull()
  of ykArray: %yn.arr.map(yamlToJson)
  of ykObject:
    result = newJObject()
    for k, v in yn.obj:
      result[k] = yamlToJson(v)

proc jsonToYaml(jn: JsonNode, indent: int = 0): string =
  let spaces = "  ".repeat(indent)
  case jn.kind
  of JNull: "null"
  of JBool: $jn.bval
  of JInt: $jn.num
  of JFloat: $jn.fnum
  of JString: jn.str
  of JArray:
    if jn.elems.len == 0: "[]"
    else:
      var res = "\n"
      for e in jn.elems:
        res.add(spaces & "- " & jsonToYaml(e, 0) & "\n")
      res.strip
  of JObject:
    if jn.fields.len == 0: "{}"
    else:
      var res = "\n"
      for k, v in jn.fields:
        res.add(spaces & k & ": " & jsonToYaml(v, indent + 1) & "\n")
      res.strip

proc showHelp() =
  echo """
YAML/JSON Converter - Convert between YAML and JSON formats

Usage:
  yaml-json [options] [input file]

Options:
  -h, --help          Show this help
  -f, --from <fmt>    Input format: yaml or json (auto-detect if not specified)
  -t, --to <fmt>      Output format: yaml or json (auto-detect if not specified)
  -o, --output <file> Output file (stdout if not specified)
  -p, --pretty        Pretty print output
  -v, --validate      Validate input without conversion

Examples:
  yaml-json --help
  yaml-json input.yaml
  yaml-json -f yaml -t json input.yaml -o output.json -p
  yaml-json -v input.json
  echo '{"key": "value"}' | yaml-json -t yaml
  """

proc main() =
  var fromFormat = ""
  var toFormat = ""
  var inputFile = ""
  var outputFile = ""
  var pretty = false
  var validate = false
  var help = false

  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help": help = true
      of "f", "from": fromFormat = val
      of "t", "to": toFormat = val
      of "o", "output": outputFile = val
      of "p", "pretty": pretty = true
      of "v", "validate": validate = true
    of cmdArgument:
      if inputFile == "": inputFile = key

  if help:
    showHelp()
    quit(0)

  var input: string
  try:
    if inputFile == "":
      input = stdin.readAll()
    else:
      input = readFile(inputFile)
  except:
    echo "Error: Cannot read input"
    quit(1)

  let isJson = input.strip.startsWith("{") or input.strip.startsWith("[")
  let actualFrom = if fromFormat != "": fromFormat else: (if isJson: "json" else: "yaml")
  let actualTo = if toFormat != "": toFormat else: (if actualFrom == "json": "yaml" else: "json")

  var jn: JsonNode
  try:
    if actualFrom == "json":
      jn = parseJson(input)
    else:
      let yn = parseYaml(input)
      jn = yamlToJson(yn)
  except:
    echo "Error: Invalid input format"
    quit(1)

  if validate:
    echo "Valid"
    quit(0)

  var output: string
  if actualTo == "json":
    output = if pretty: jn.pretty else: $jn
  else:
    output = jsonToYaml(jn)

  try:
    if outputFile == "":
      echo output
    else:
      writeFile(outputFile, output)
  except:
    echo "Error: Cannot write output"
    quit(1)

when isMainModule:
  main()