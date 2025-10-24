# Diff Tool
# Compare files and show differences
#
# Usage:
#   nim c -d:release text-diff.nim
#   ./text-diff [options] file1 file2

import parseopt, os, strutils, strformat, terminal

const red = "\e[31m"
const green = "\e[32m"
const reset = "\e[0m"

proc showHelp() =
  echo """
Diff Tool - Compare files and show differences

Usage:
  text-diff [options] <file1> <file2>

Options:
  -h, --help             Show this help
  -u, --unified          Unified diff output (default)
  -y, --side-by-side     Side-by-side diff output
  -c, --context <num>    Number of context lines (default: 3)
  -p, --patch            Generate patch output
  -o, --output <file>    Output file for patch (implies -p)
  --color <bool>         Enable color output (default: true)

Examples:
  text-diff file1.txt file2.txt
  text-diff -y file1.txt file2.txt
  text-diff -c 5 file1.txt file2.txt
  text-diff -p -o patch.diff file1.txt file2.txt
  """

proc unifiedDiff(lines1, lines2: seq[string], file1, file2: string, context: int): string =
  var result = fmt"--- {file1}\n+++ {file2}\n"
  var i = 0
  while i < max(lines1.len, lines2.len):
    var start = i
    # Find next difference
    while i < min(lines1.len, lines2.len) and lines1[i] == lines2[i]:
      i += 1
    if i == min(lines1.len, lines2.len):
      break
    # Go back context lines
    var hunkStart = max(0, i - context)
    var hunkEnd = min(max(lines1.len, lines2.len), i + context)
    # Count lines in hunk
    var count1 = 0
    var count2 = 0
    for k in hunkStart..<hunkEnd:
      if k < lines1.len:
        count1 += 1
      if k < lines2.len:
        count2 += 1
    result &= fmt"@@ -{hunkStart+1},{count1} +{hunkStart+1},{count2} @@\n"
    for k in hunkStart..<hunkEnd:
      if k < lines1.len and k < lines2.len and lines1[k] == lines2[k]:
        result &= fmt" {lines1[k]}\n"
      elif k < lines1.len:
        result &= fmt"-{lines1[k]}\n"
      elif k < lines2.len:
        result &= fmt"+{lines2[k]}\n"
    i = hunkEnd
  return result

proc coloredUnifiedDiff(lines1, lines2: seq[string], file1, file2: string, context: int): string =
  var result = fmt"--- {file1}\n+++ {file2}\n"
  var i = 0
  while i < max(lines1.len, lines2.len):
    var start = i
    # Find next difference
    while i < min(lines1.len, lines2.len) and lines1[i] == lines2[i]:
      i += 1
    if i == min(lines1.len, lines2.len):
      break
    # Go back context lines
    var hunkStart = max(0, i - context)
    var hunkEnd = min(max(lines1.len, lines2.len), i + context)
    # Count lines in hunk
    var count1 = 0
    var count2 = 0
    for k in hunkStart..<hunkEnd:
      if k < lines1.len:
        count1 += 1
      if k < lines2.len:
        count2 += 1
    result &= fmt"@@ -{hunkStart+1},{count1} +{hunkStart+1},{count2} @@\n"
    for k in hunkStart..<hunkEnd:
      if k < lines1.len and k < lines2.len and lines1[k] == lines2[k]:
        result &= fmt" {lines1[k]}\n"
      elif k < lines1.len:
        result &= fmt"{red}-{lines1[k]}{reset}\n"
      elif k < lines2.len:
        result &= fmt"{green}+{lines2[k]}{reset}\n"
    i = hunkEnd
  return result

proc sideBySide(lines1, lines2: seq[string], file1, file2: string): string =
  var result = fmt"{file1:<40} {file2}\n" & "-".repeat(80) & "\n"
  var maxLen = 40
  for l in lines1 & lines2:
    if l.len > maxLen - 2: maxLen = l.len + 2
  var i = 0
  while i < max(lines1.len, lines2.len):
    var l1 = if i < lines1.len: lines1[i] else ""
    var l2 = if i < lines2.len: lines2[i] else ""
    if l1 == l2:
      result &= fmt"{l1:<maxLen} {l2}\n"
    else:
      result &= fmt"{red}{l1:<maxLen}{reset} {green}{l2}{reset}\n"
    i += 1
  return result

proc main() =
  try:
    var unified = true
    var sideBySide = false
    var context = 3
    var patch = false
    var outputFile = ""
    var color = true
    var files: seq[string] = @[]
    var p = initOptParser()
    for kind, key, val in p.getopt():
      case kind
      of cmdEnd: break
      of cmdShortOption, cmdLongOption:
        case key
        of "h", "help":
          showHelp()
          quit(0)
        of "u", "unified":
          unified = true
          sideBySide = false
        of "y", "side-by-side":
          sideBySide = true
          unified = false
        of "c", "context":
          context = parseInt(val)
        of "p", "patch":
          patch = true
        of "o", "output":
          outputFile = val
          patch = true
        of "color":
          color = parseBool(val)
      of cmdArgument:
        files.add(key)
    if files.len != 2:
      echo "Error: Need exactly two files"
      quit(1)
    let file1 = files[0]
    let file2 = files[1]
    if not fileExists(file1) or not fileExists(file2):
      echo "Error: Files do not exist"
      quit(1)
    let lines1 = readFile(file1).splitLines()
    let lines2 = readFile(file2).splitLines()
    var output = ""
    if patch:
      output = unifiedDiff(lines1, lines2, file1, file2, context)
    elif sideBySide:
      output = sideBySide(lines1, lines2, file1, file2)
    else:
      if color:
        output = coloredUnifiedDiff(lines1, lines2, file1, file2, context)
      else:
        output = unifiedDiff(lines1, lines2, file1, file2, context)
    if outputFile != "":
      writeFile(outputFile, output)
    else:
      echo output
  except:
    echo "Error: " & getCurrentExceptionMsg()
    quit(1)

when isMainModule:
  main()