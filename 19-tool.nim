```nim
# Environment Manager
# View and manage environment variables
#
# Usage:
#   nim c -d:release sys-env.nim
#   ./sys-env [options]

import parseopt, os, strutils, strformat, json, tables

proc green(s: string): string = "\e[32m" & s & "\e[0m"
proc red(s: string): string = "\e[31m" & s & "\e[0m"
proc yellow(s: string): string = "\e[33m" & s & "\e[0m"

proc showHelp() =
  echo """
Environment Manager - View and manage environment variables

Usage:
  sys-env [options]

Options:
  -l, --list                List all environment variables
  -s, --search <pattern>    Search environment variables containing pattern
  -e, --export <format> [file]  Export environment variables in format (shell or json) to file or stdout
  -d, --diff <file>         Diff current environment with environment from file
  -v, --validate <vars>...  Validate if specified variables are set
  -h, --help                Show this help

Examples:
  sys-env --list
  sys-env --search PATH
  sys-env --export shell
  sys-env --export json env.json
  sys-env --diff env.txt
  sys-env --validate HOME USER
  """

proc listAll() =
  for k, v in envPairs():
    echo fmt"{green(k)}={yellow(v)}"

proc search(pattern: string) =
  for k, v in envPairs():
    if k.contains(pattern) or v.contains(pattern):
      echo fmt"{green(k)}={yellow(v)}"

proc exportEnv(format: string, file: string) =
  var s: string
  if format == "shell":
    for k, v in envPairs():
      s &= fmt"export {k}=\"{v}\"\n"
  elif format == "json":
    var d = newJObject()
    for k, v in envPairs():
      d[k] = %v
    s = $d & "\n"
  else:
    echo "Invalid format. Use 'shell' or 'json'."
    quit(1)
  if file == "":
    echo s
  else:
    try:
      writeFile(file, s)
      echo fmt"Exported to {file}"
    except:
      echo "Error writing to file"
      quit(1)

proc diffEnv(file: string) =
  var envFromFile = initTable[string, string]()
  try:
    var content = readFile(file)
    for line in content.splitLines():
      var l = line.strip()
      if l.startsWith("export "):
        l = l[7..^1].strip()
      var parts = l.split('=', 1)
      if parts.len == 2:
        var key = parts[0].strip()
        var val = parts[1].strip()
        if val.startsWith('"') and val.endsWith('"'):
          val = val[1..^2]
        envFromFile[key] = val
  except:
    echo "Error reading file"
    quit(1)
  var current = getEnvVars()
  var added: seq[string]
  var removed: seq[string]
  var changed: seq[string]
  for k, v in current:
    if k notin envFromFile:
      added.add(k)
    elif envFromFile[k] != v:
      changed.add(k)
  for k in envFromFile.keys:
    if k notin current:
      removed.add(k)
  for k in added:
    echo fmt"+ {green(k)}={yellow(current[k])}"
  for k in removed:
    echo fmt"- {red(k)}={yellow(envFromFile[k])}"
  for k in changed:
    echo fmt"~ {green(k)}: {red(envFromFile[k])} -> {yellow(current[k])}"

proc validate(vars: seq[string]) =
  if vars.len == 0:
    echo "No variables specified for validation"
    quit(1)
  for v in vars:
    var val = getEnv(v, "")
    if val == "":
      echo fmt"{red(v)} not set"
    else:
      echo fmt"{green(v)}={yellow(val)}"

proc main() =
  var p = initOptParser()
  var doList = false
  var doSearch = false
  var searchPattern = ""
  var doExport = false
  var exportFormat = ""
  var exportFile = ""
  var doDiff = false
  var diffFile = ""
  var doValidate = false
  var validateVars: seq[string]
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "l", "list":
        doList = true
      of "s", "search":
        doSearch = true
        searchPattern = val
      of "e", "export":
        doExport = true
        exportFormat = val
      of "d", "diff":
        doDiff = true
        diffFile = val
      of "v", "validate":
        doValidate = true
    of cmdArgument:
      if doExport and exportFile == "":
        exportFile = key
      elif doValidate:
        validateVars.add(key)
  # Execute actions
  if doList:
    listAll()
  elif doSearch:
    if searchPattern == "":
      echo "Search pattern required"
      quit(1)
    search(searchPattern)
  elif doExport:
    if exportFormat == "":
      echo "Export format required"
      quit(1)
    exportEnv(exportFormat, exportFile)
  elif doDiff:
    if diffFile == "":
      echo "Diff file required"
      quit(1)
    diffEnv(diffFile)
  elif doValidate:
    validate(validateVars)
  else:
    # Default to list
    listAll()

when isMainModule:
  main()
```