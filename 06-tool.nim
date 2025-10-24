```nim
# Fast Grep Clone
# Search text in files with regex support
#
# Usage:
#   nim c -d:release text-grep.nim
#   ./text-grep [options]

import parseopt, os, strutils, strformat, re, terminal

type Options = tuple[recursive: bool, lineNumbers: bool, context: int, color: bool]

proc showHelp() =
  echo """
Fast Grep Clone - Search text in files with regex support

Usage:
  text-grep [options] pattern [file ...]

Options:
  -r, --recursive       Recursive search
  -n, --line-number     Show line numbers
  -C, --context NUM     Show NUM lines of context
  -c, --color           Enable color output
  -h, --help            Show this help

Examples:
  text-grep -r "import" .
  text-grep -C 2 "func" file.nim
  """

proc printContext(opt: Options, lineNum: int, line: string) =
  if opt.lineNumbers:
    if opt.color:
      setForegroundColor(fgYellow)
      stdout.write fmt"{lineNum}: "
      resetAttributes()
    else:
      stdout.write fmt"{lineNum}: "
  stdout.write line
  stdout.write "\n"

proc printMatch(opt: Options, lineNum: int, line: string, matchStart: int, matchEnd: int) =
  if opt.lineNumbers:
    if opt.color:
      setForegroundColor(fgYellow)
      stdout.write fmt"{lineNum}: "
      resetAttributes()
    else:
      stdout.write fmt"{lineNum}: "
  if opt.color:
    stdout.write line[0..<matchStart]
    setForegroundColor(fgRed)
    stdout.write line[matchStart..<matchEnd]
    resetAttributes()
    stdout.write line[matchEnd..<line.len]
  else:
    stdout.write line
  stdout.write "\n"

proc searchFile(path: string, regex: Regex, opt: Options) =
  try:
    let content = readFile(path)
    if '\0' in content:
      return  # Skip binary files
    let lines = content.splitLines()
    for i in 0..<lines.len:
      let line = lines[i]
      var start = 0
      while true:
        let match = re.find(line, regex, start)
        if match == -1:
          break
        let matchStart = match[0]
        let matchEnd = match[1]
        # Print context before
        for j in max(0, i - opt.context) .. i-1:
          printContext(opt, j+1, lines[j])
        # Print the match
        printMatch(opt, i+1, lines[i], matchStart, matchEnd)
        # Print context after
        for j in i+1 .. min(lines.high, i + opt.context):
          printContext(opt, j+1, lines[j])
        if opt.context > 0 or i < lines.high:
          echo "--"
        start = matchEnd
  except:
    echo "Error reading file: ", path
    quit(1)

proc main() =
  var options: Options = (recursive: false, lineNumbers: false, context: 0, color: true)
  var pattern = ""
  var paths: seq[string]
  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "r", "recursive":
        options.recursive = true
      of "n", "line-number":
        options.lineNumbers = true
      of "C", "context":
        try:
          options.context = parseInt(val)
        except ValueError:
          echo "Invalid context number: ", val
          quit(1)
      of "c", "color":
        options.color = true
      else:
        echo "Unknown option: ", key
        showHelp()
        quit(1)
    of cmdArgument:
      if pattern == "":
        pattern = key
      else:
        paths.add(key)
  if pattern == "":
    echo "Pattern required"
    showHelp()
    quit(1)
  if paths.len == 0:
    paths.add(".")
  var regex: Regex
  try:
    regex = re(pattern)
  except:
    echo "Invalid regex pattern: ", pattern
    quit(1)
  for path in paths:
    if dirExists(path):
      if options.recursive:
        for file in walkDirRec(path):
          if fileExists(file):
            searchFile(file, regex, options)
      else:
        echo "Path is a directory, use -r for recursive search: ", path
    elif fileExists(path):
      searchFile(path, regex, options)
    else:
      echo "Path not found: ", path

when isMainModule:
  main()
```