```nim
# Batch Renamer
# Rename files in batch with patterns
#
# Usage:
#   nim c -d:release file-rename.nim
#   ./file-rename [options]

import parseopt, os, strutils, strformat, re, terminal, sequtils, times, tables

type
  RenameAction = object
    oldName: string
    newName: string
    timestamp: DateTime

proc showHelp() =
  echo """
Batch Renamer - Rename files in batch with patterns

Usage:
  file-rename [options]

Options:
  -h, --help                 Show this help
  -d, --dir DIR              Directory to rename files in (default: .)
  -p, --pattern PATTERN      Pattern to match files (supports regex if --regex used)
  -r, --replace REPLACE      Replacement pattern (use $1, $2 for regex groups, {num} for numbering)
  -e, --regex                Use regex for pattern matching
  -n, --number START         Add sequential numbering starting from START (default: 1)
  -c, --case CASE            Case transform: upper, lower, title (default: none)
  -v, --preview              Preview changes without applying
  -u, --undo                 Undo previous rename operation using log
  -l, --logfile FILE         Log file for undo (default: rename.log)

Examples:
  file-rename --help
  file-rename --dir /path/to/files --pattern "file*" --replace "newfile{num}" --number 1 --preview
  file-rename --dir /path/to/files --pattern ".*\.txt" --replace "doc_$1" --regex --case lower
  file-rename --undo --logfile mylog.log
  """

proc colorEcho(color: ForegroundColor, msg: string) =
  setForegroundColor(color)
  echo msg
  resetAttributes()

proc errorEcho(msg: string) =
  colorEcho(fgRed, "Error: " & msg)

proc successEcho(msg: string) =
  colorEcho(fgGreen, msg)

proc infoEcho(msg: string) =
  colorEcho(fgYellow, msg)

proc logRename(logfile: string, actions: seq[RenameAction]) =
  try:
    var f: File
    if open(f, logfile, fmAppend):
      for action in actions:
        f.writeLine(fmt"{action.timestamp.format(""yyyy-MM-dd HH:mm:ss"")} {action.oldName} -> {action.newName}")
      f.close()
    else:
      errorEcho("Cannot open log file for writing")
  except:
    errorEcho("Failed to write to log file")

proc undoRename(logfile: string) =
  if not fileExists(logfile):
    errorEcho("Log file does not exist")
    quit(1)
  try:
    var actions: seq[RenameAction]
    for line in lines(logfile):
      let parts = line.split(" ", maxsplit=2)
      if parts.len == 3:
        let timestamp = parse(parts[0] & " " & parts[1], "yyyy-MM-dd HH:mm:ss")
        let names = parts[2].split(" -> ")
        if names.len == 2:
          actions.add(RenameAction(oldName: names[1], newName: names[0], timestamp: timestamp))
    # Sort by timestamp descending to undo in reverse order
    actions.sort(proc(a, b: RenameAction): int = cmp(b.timestamp, a.timestamp))
    for action in actions:
      try:
        moveFile(action.oldName, action.newName)
        successEcho(fmt"Undid: {action.oldName} -> {action.newName}")
      except:
        errorEcho(fmt"Failed to undo: {action.oldName} -> {action.newName}")
    # Clear log after undo
    writeFile(logfile, "")
  except:
    errorEcho("Failed to read log file")

proc applyCase(name: string, caseType: string): string =
  case caseType
  of "upper": toUpperAscii(name)
  of "lower": toLowerAscii(name)
  of "title": title(name)
  else: name

proc main() =
  var dir = "."
  var pattern = ""
  var replace = ""
  var useRegex = false
  var numberStart = 1
  var caseType = ""
  var preview = false
  var undo = false
  var logfile = "rename.log"

  # Parse command line arguments
  var p = initOptParser()

  try:
    for kind, key, val in p.getopt():
      case kind
      of cmdEnd: break
      of cmdShortOption, cmdLongOption:
        case key
        of "h", "help":
          showHelp()
          quit(0)
        of "d", "dir": dir = val
        of "p", "pattern": pattern = val
        of "r", "replace": replace = val
        of "e", "regex": useRegex = true
        of "n", "number": numberStart = parseInt(val)
        of "c", "case": caseType = val
        of "v", "preview": preview = true
        of "u", "undo": undo = true
        of "l", "logfile": logfile = val
        else:
          errorEcho(fmt"Unknown option: {key}")
          quit(1)
      of cmdArgument:
        discard
  except ValueError:
    errorEcho("Invalid argument value")
    quit(1)

  if undo:
    undoRename(logfile)
    quit(0)

  if pattern == "" or replace == "":
    errorEcho("Pattern and replace are required")
    quit(1)

  if not dirExists(dir):
    errorEcho("Directory does not exist")
    quit(1)

  var files: seq[string]
  try:
    for file in walkFiles(dir / "*"):
      if useRegex:
        if file =~ re(pattern):
          files.add(file)
      else:
        if file.contains(pattern):
          files.add(file)
  except:
    errorEcho("Failed to list files")
    quit(1)

  if files.len == 0:
    infoEcho("No files matched the pattern")
    quit(0)

  var actions: seq[RenameAction]
  var num = numberStart
  let timestamp = now()

  for file in files:
    var newName = replace
    if useRegex:
      var m: RegexMatch
      if file =~ re(pattern, m):
        for i in 1..m.groupsCount:
          newName = newName.replace("$" & $i, m.group(i))
    else:
      newName = newName.replace(pattern, replace)
    newName = newName.replace("{num}", $num)
    newName = applyCase(newName, caseType)
    if newName == file:
      continue  # No change
    actions.add(RenameAction(oldName: file, newName: dir / newName, timestamp: timestamp))
    num.inc

  if preview:
    infoEcho("Preview of changes:")
    for action in actions:
      echo fmt"{action.oldName} -> {action.newName}"
  else:
    for action in actions:
      try:
        moveFile(action.oldName, action.newName)
        successEcho(fmt"Renamed: {action.oldName} -> {action.newName}")
      except:
        errorEcho(fmt"Failed to rename: {action.oldName} -> {action.newName}")
    logRename(logfile, actions)

when isMainModule:
  main()
```