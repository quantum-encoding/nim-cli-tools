# CSV to JSON Converter
# Convert CSV to JSON with schema detection
#
# Usage:
#   nim c -d:release csv-json.nim
#   ./csv-json [options]

import parseopt, os, strutils, strformat, json

proc showHelp() =
  echo """
CSV to JSON Converter - Convert CSV to JSON with schema detection

Usage:
  csv-json [options] <input.csv> [output.json]

Options:
  -h, --help       Show this help

If output.json is not specified, defaults to input.json

Examples:
  csv-json data.csv
  csv-json data.csv output.json
  csv-json --help
  """

proc main() =
  var inputFile = ""
  var outputFile = ""
  var p = initOptParser()

  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
    of cmdArgument:
      if inputFile == "":
        inputFile = key
      elif outputFile == "":
        outputFile = key
      else:
        echo "\e[31mError: Too many arguments\e[0m"
        quit(1)

  if inputFile == "":
    showHelp()
    quit(1)

  if outputFile == "":
    outputFile = inputFile.changeFileExt("json")

  try:
    let csvContent = readFile(inputFile)
    let lines = csvContent.splitLines()
    if lines.len < 1:
      echo "\e[31mError: Empty CSV file\e[0m"
      quit(1)

    let headers = lines[0].split(',').mapIt(it.strip())
    if headers.len == 0:
      echo "\e[31mError: No headers found\e[0m"
      quit(1)

    var typeCandidates: seq[seq[string]] = @[]
    for i in 0..<headers.len:
      typeCandidates.add(@[])

    for i in 1..<lines.len:
      let row = lines[i].split(',').mapIt(it.strip())
      if row.len != headers.len:
        echo &"\e[31mError: Inconsistent number of columns at line {i+1}\e[0m"
        quit(1)
      for j in 0..<row.len:
        typeCandidates[j].add(row[j])

    var schema = newJObject()
    for j in 0..<headers.len:
      var isInt = true
      var isFloat = true
      for val in typeCandidates[j]:
        if val != "":
          try:
            discard parseInt(val)
          except:
            isInt = false
          try:
            discard parseFloat(val)
          except:
            isFloat = false
      if isInt:
        schema[headers[j]] = % "int"
      elif isFloat:
        schema[headers[j]] = % "float"
      else:
        schema[headers[j]] = % "string"

    var data: seq[JsonNode] = @[]
    for i in 1..<lines.len:
      let row = lines[i].split(',').mapIt(it.strip())
      var obj = newJObject()
      for j in 0..<headers.len:
        let val = row[j]
        let typ = schema[headers[j]].getStr()
        if typ == "int":
          try:
            obj[headers[j]] = % parseInt(val)
          except:
            obj[headers[j]] = % val
        elif typ == "float":
          try:
            obj[headers[j]] = % parseFloat(val)
          except:
            obj[headers[j]] = % val
        else:
          obj[headers[j]] = % val
      data.add(obj)

    let output = %* {"schema": schema, "data": data}
    writeFile(outputFile, output.pretty())
    echo "\e[32mConversion successful. Output written to " & outputFile & "\e[0m"
  except Exception as e:
    echo "\e[31mError: " & e.msg & "\e[0m"
    quit(1)

when isMainModule:
  main()