# JSON Merger
# Merge multiple JSON files
#
# Usage:
#   nim c -d:release json-merge.nim
#   ./json-merge [options]

import parseopt, os, strutils, strformat, json

const
  red = "\e[31m"
  green = "\e[32m"
  reset = "\e[0m"

proc showHelp() =
  echo """
JSON Merger - Merge multiple JSON files

Usage:
  json-merge [options] file1.json [file2.json ...]

Options:
  -h, --help          Show this help
  -o, --output <file> Output to file instead of stdout
  -p, --pretty        Pretty print JSON (default)
  -c, --compact       Compact JSON output
  -v, --validate      Validate JSON files without merging

Examples:
  json-merge file1.json file2.json
  json-merge -o merged.json file1.json file2.json file3.json
  json-merge --compact file1.json file2.json > output.json
  json-merge --validate file1.json file2.json
  """

proc mergeJson(a, b: JsonNode): JsonNode =
  if a.kind == JObject and b.kind == JObject:
    result = copy(a)
    for key, val in b.pairs:
      if result.hasKey(key):
        result[key] = mergeJson(result[key], val)
      else:
        result[key] = val
  elif a.kind == JArray and b.kind == JArray:
    result = copy(a)
    for item in b:
      result.add(item)
  else:
    result = b  # overwrite

proc main() =
  var
    outputFile = ""
    pretty = true
    validateOnly = false
    files: seq[string]

  var p = initOptParser()

  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "o", "output":
        if val == "":
          echo red & "Error: --output requires a file name" & reset
          quit(1)
        outputFile = val
      of "p", "pretty":
        pretty = true
      of "c", "compact":
        pretty = false
      of "v", "validate":
        validateOnly = true
      else:
        echo red & fmt"Error: Unknown option '{key}'" & reset
        showHelp()
        quit(1)
    of cmdArgument:
      files.add(key)

  if files.len == 0:
    echo red & "Error: No input files specified" & reset
    showHelp()
    quit(1)

  if validateOnly:
    var allValid = true
    for f in files:
      if not fileExists(f):
        echo red & fmt"Error: File '{f}' does not exist" & reset
        allValid = false
        continue
      try:
        discard parseJson(readFile(f))
        echo green & fmt"File '{f}' is valid JSON" & reset
      except:
        echo red & fmt"Error: File '{f}' is not valid JSON: {getCurrentExceptionMsg()}" & reset
        allValid = false
    if allValid:
      echo green & "All files are valid." & reset
    else:
      quit(1)
  else:
    if files.len < 1:
      echo red & "Error: At least one input file required for merging" & reset
      quit(1)
    var merged: JsonNode
    try:
      if not fileExists(files[0]):
        echo red & fmt"Error: File '{files[0]}' does not exist" & reset
        quit(1)
      merged = parseJson(readFile(files[0]))
      for i in 1..<files.len:
        if not fileExists(files[i]):
          echo red & fmt"Error: File '{files[i]}' does not exist" & reset
          quit(1)
        let next = parseJson(readFile(files[i]))
        merged = mergeJson(merged, next)
    except:
      echo red & fmt"Error: {getCurrentExceptionMsg()}" & reset
      quit(1)

    let output = if pretty: pretty(merged) else: $merged
    if outputFile != "":
      try:
        writeFile(outputFile, output)
        echo green & fmt"Merged JSON written to '{outputFile}'" & reset
      except:
        echo red & fmt"Error writing to file '{outputFile}': {getCurrentExceptionMsg()}" & reset
        quit(1)
    else:
      echo output

when isMainModule:
  main()