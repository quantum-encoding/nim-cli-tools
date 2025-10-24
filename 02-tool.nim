```nim
# Tail -f Implementation
# Follow file changes in real-time like Unix tail -f
#
# Usage:
#   nim c -d:release file-tail.nim
#   ./file-tail [options]

import parseopt, os, strutils, strformat, times, terminal

type
  FileState = object
    path: string
    pos: int64
    color: ForegroundColor

proc colored(s: string, color: ForegroundColor): string =
  ansiForegroundColorCode(color) & s & ansiResetCode

proc showHelp() =
  echo """
Tail -f Implementation - Follow file changes in real-time like Unix tail -f

Usage:
  file-tail [options] <files>

Options:
  -h, --help       Show this help
  -f               Follow mode: output appended data as the file grows
  -n <num>         Output the last <num> lines (default: 10)
  -c <num>         Output the last <num> bytes

Examples:
  file-tail --help
  file-tail file.txt
  file-tail -n 20 file.txt
  file-tail -c 100 file.txt
  file-tail -f file1.txt file2.txt
  """

proc main() =
  var follow = false
  var lines = 10
  var bytes = 0
  var files: seq[string] = @[]

  var p = initOptParser(commandLineParams())
  while true:
    p.next()
    case p.kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case p.key
      of "h", "help":
        showHelp()
        quit(0)
      of "f":
        follow = true
      of "n":
        try:
          lines = parseInt(p.val)
          bytes = 0
        except ValueError:
          echo "Invalid number for -n: ", p.val
          quit(1)
      of "c":
        try:
          bytes = parseInt(p.val)
          lines = 0
        except ValueError:
          echo "Invalid number for -c: ", p.val
          quit(1)
      else:
        echo "Unknown option: ", p.key
        quit(1)
    of cmdArgument:
      files.add(p.key)

  if files.len == 0:
    echo "No files specified"
    quit(1)

  if lines == 0 and bytes == 0:
    lines = 10

  for file in files:
    if not fileExists(file):
      echo "File not found: ", file
      quit(1)

  if not follow:
    for file in files:
      try:
        let content = readFile(file)
        if files.len > 1:
          echo fmt"==> {file} <=="
        if bytes > 0:
          let start = max(0, content.len - bytes)
          echo content[start..^1]
        else:
          let ls = content.splitLines()
          let start = max(0, ls.len - lines)
          for i in start..<ls.len:
            echo ls[i]
      except:
        echo "Error reading file: ", file
        quit(1)
  else:
    var states: seq[FileState] = @[]
    let colors = [fgGreen, fgBlue, fgRed, fgYellow, fgMagenta, fgCyan]
    for i, file in files:
      let color = colors[i mod colors.len]
      states.add(FileState(path: file, pos: 0, color: color))

    # Initial output
    for state in states.mitems:
      try:
        let info = getFileInfo(state.path)
        state.pos = info.size
        let content = readFile(state.path)
        var toPrint = ""
        if bytes > 0:
          let start = max(0, content.len - bytes)
          toPrint = content[start..^1]
        else:
          let ls = content.splitLines()
          let start = max(0, ls.len - lines)
          toPrint = ls[start..^1].join("\n")
          if toPrint.len > 0: toPrint &= "\n"
        if files.len > 1:
          echo fmt"==> {state.path} <=="
        echo toPrint
      except:
        echo "Error reading file: ", state.path
        quit(1)

    # Follow mode
    while true:
      sleep(1000)  # Poll every 1 second
      for state in states.mitems:
        try:
          let info = getFileInfo(state.path)
          if info.size > state.pos:
            let f = open(state.path)
            f.setFilePos(state.pos)
            let newContent = f.readAll()
            f.close()
            state.pos = info.size
            if bytes > 0:
              if files.len > 1:
                echo colored(fmt"{state.path}: ", state.color), newContent
              else:
                echo newContent
            else:
              let newLines = newContent.splitLines()
              for line in newLines:
                if files.len > 1:
                  echo colored(fmt"{state.path}: ", state.color), line
                else:
                  echo line
        except:
          discard  # Ignore errors during follow (e.g., file temporarily unavailable)

when isMainModule:
  main()
```