```nim
# Line Paster
# Merge files line by line
#
# Usage:
#   nim c -d:release text-paste.nim
#   ./text-paste [options]

import parseopt, os, strutils, strformat, terminal

proc showHelp() =
  styledWriteLine(stderr, fgGreen, """
Line Paster - Merge files line by line

Usage:
  text-paste [options] <file1> [file2] ...

Options:
  -h, --help          Show this help
  -d, --delimiter DELIM  Set delimiter (default: tab)
  -s, --serial        Serial mode: append files one after another
  -e, --empty FILL    Empty handling: 'pad' to pad shorter files (default), 'skip' to stop at shortest

Examples:
  text-paste --help
  text-paste file1.txt file2.txt
  text-paste -d ' ' file1.txt file2.txt
  text-paste -s file1.txt file2.txt
  text-paste -e skip file1.txt file2.txt
""")

proc main() =
  var
    delimiter = "\t"
    serial = false
    emptyMode = "pad"
    files: seq[string]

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
      of "d", "delimiter":
        delimiter = val
      of "s", "serial":
        serial = true
      of "e", "empty":
        if val notin ["pad", "skip"]:
          styledWriteLine(stderr, fgRed, fmt"Error: Invalid empty mode '{val}'. Use 'pad' or 'skip'.")
          quit(1)
        emptyMode = val
    of cmdArgument:
      files.add(key)

  if files.len == 0:
    styledWriteLine(stderr, fgRed, "Error: No input files specified.")
    showHelp()
    quit(1)

  # Read all files
  var fileLines: seq[seq[string]]
  try:
    for file in files:
      if not fileExists(file):
        styledWriteLine(stderr, fgRed, fmt"Error: File '{file}' does not exist.")
        quit(1)
      let content = readFile(file)
      fileLines.add(content.splitLines())
  except Exception as e:
    styledWriteLine(stderr, fgRed, fmt"Error reading files: {e.msg}")
    quit(1)

  # Process based on mode
  if serial:
    # Serial mode: append all lines
    for lines in fileLines:
      for line in lines:
        echo line
  else:
    # Parallel mode: merge line by line
    var maxLen = 0
    for lines in fileLines:
      if lines.len > maxLen:
        maxLen = lines.len
    for i in 0..<maxLen:
      var parts: seq[string]
      for lines in fileLines:
        if emptyMode == "pad" or i < lines.len:
          if i < lines.len:
            parts.add(lines[i])
          else:
            if emptyMode == "pad":
              parts.add("")
            # else skip
        # if skip and i >= lines.len, don't add anything, but since join, it will be empty
      echo parts.join(delimiter)

when isMainModule:
  main()
```