# Line Sorter
# Sort text lines with various criteria
#
# Usage:
#   nim c -d:release text-sort.nim
#   ./text-sort [options]

import parseopt, os, strutils, strformat, algorithm

const
  ansiReset = "\e[0m"
  ansiRed = "\e[31m"
  ansiGreen = "\e[32m"

proc showHelp() =
  echo fmt"""{ansiGreen}Line Sorter{ansiReset} - Sort text lines with various criteria

Usage:
  text-sort [options] [files...]

Options:
  -h, --help          Show this help
  -n, --numeric       Sort numerically
  -r, --reverse       Reverse sort
  -u, --unique        Remove duplicate lines
  -k=N, --key=N       Sort on column N (1-based, default 1)
  -i, --ignore-case   Case insensitive sort

Examples:
  text-sort --help
  cat file.txt | text-sort -n -r
  text-sort -u file1.txt file2.txt
"""

proc cmpLines(a, b: string, ignoreCase, numeric: bool, key: int): int =
  var sa = a
  var sb = b
  if ignoreCase:
    sa = sa.toLowerAscii
    sb = sb.toLowerAscii
  if key > 1:
    let partsA = sa.splitWhitespace
    let partsB = sb.splitWhitespace
    if partsA.len >= key and partsB.len >= key:
      sa = partsA[key-1]
      sb = partsB[key-1]
    # else compare whole lines
  if numeric:
    try:
      let na = sa.parseFloat
      let nb = sb.parseFloat
      result = if na < nb: -1 elif na > nb: 1 else: 0
    except ValueError:
      result = sa.cmp(sb)
  else:
    result = sa.cmp(sb)

proc main() =
  var
    numeric = false
    reverse = false
    unique = false
    key = 1
    ignoreCase = false
    args: seq[string]

  var p = initOptParser()
  for kind, k, v in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case k
      of "h", "help":
        showHelp()
        quit(0)
      of "n", "numeric":
        numeric = true
      of "r", "reverse":
        reverse = true
      of "u", "unique":
        unique = true
      of "i", "ignore-case":
        ignoreCase = true
      of "k", "key":
        try:
          key = v.parseInt
          if key < 1: key = 1
        except ValueError:
          echo fmt"{ansiRed}Invalid key value: {v}{ansiReset}"
          quit(1)
      else:
        echo fmt"{ansiRed}Unknown option: {k}{ansiReset}"
        showHelp()
        quit(1)
    of cmdArgument:
      args.add(k)

  # Read input lines
  var lines: seq[string]
  if args.len > 0:
    for f in args:
      if not f.fileExists:
        echo fmt"{ansiRed}File not found: {f}{ansiReset}"
        quit(1)
      try:
        let content = f.readFile
        for line in content.splitLines:
          lines.add(line)
      except:
        echo fmt"{ansiRed}Error reading file: {f}{ansiReset}"
        quit(1)
  else:
    try:
      for line in stdin.lines:
        lines.add(line)
    except:
      echo fmt"{ansiRed}Error reading from stdin{ansiReset}"
      quit(1)

  # Sort
  proc cmp(a, b: string): int = cmpLines(a, b, ignoreCase, numeric, key)
  lines.sort(cmp, if reverse: Descending else: Ascending)

  # Unique
  if unique:
    var i = 0
    while i < lines.len - 1:
      if lines[i] == lines[i+1]:
        lines.delete(i+1)
      else:
        inc i

  # Output
  for line in lines:
    echo line

when isMainModule:
  main()