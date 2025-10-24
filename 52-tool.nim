```nim
# File Joiner
# Join split files back together
#
# Usage:
#   nim c -d:release file-join.nim
#   ./file-join [options] <output_file>

import parseopt, os, strutils, strformat, times, sha1

const
  Reset = "\e[0m"
  Red = "\e[31m"
  Green = "\e[32m"
  Yellow = "\e[33m"
  Blue = "\e[34m"
  Magenta = "\e[35m"
  Cyan = "\e[36m"

proc showHelp() =
  echo """
File Joiner - Join split files back together

Usage:
  file-join [options] <output_file>

Options:
  -h, --help       Show this help
  -f, --fast       Fast mode: skip verification

Examples:
  file-join myfile.txt
  file-join --fast myfile.txt
  """

proc getParts(base: string): seq[string] =
  var i = 1
  while true:
    let part = fmt"{base}.{i:03d}"
    if not fileExists(part):
      break
    result.add(part)
    inc i

proc getTotalSize(parts: seq[string]): int64 =
  for part in parts:
    result += getFileSize(part)

proc progressBar(current, total: int64, width: int = 50): string =
  let percent = (current.float / total.float * 100).int
  let filled = (current.float / total.float * width.float).int
  let bar = "#".repeat(filled) & " ".repeat(width - filled)
  result = fmt"[{bar}] {percent}%"

proc joinFiles(output: string, parts: seq[string], fast: bool): bool =
  var outfile: File
  if not open(outfile, output, fmWrite):
    echo fmt"{Red}Error: Cannot open output file for writing{Reset}"
    return false

  defer: close(outfile)

  let totalSize = getTotalSize(parts)
  var written: int64 = 0
  let startTime = cpuTime()

  for part in parts:
    var infile: File
    if not open(infile, part, fmRead):
      echo fmt"{Red}Error: Cannot open part file {part}{Reset}"
      return false
    defer: close(infile)

    var buffer: array[8192, byte]
    while true:
      let bytesRead = infile.readBytes(buffer, 0, buffer.len)
      if bytesRead == 0:
        break
      outfile.writeBytes(buffer, 0, bytesRead)
      written += bytesRead
      let elapsed = cpuTime() - startTime
      let eta = if written > 0: (totalSize - written).float / (written.float / elapsed) else: 0.0
      stdout.write fmt"\r{Cyan}{progressBar(written, totalSize)}{Reset} ETA: {eta:.1f}s"
      stdout.flushFile()

  echo ""  # New line after progress

  if not fast:
    echo fmt"{Yellow}Verifying...{Reset}"
    let hashFile = output & ".sha1"
    if fileExists(hashFile):
      let expectedHash = readFile(hashFile).strip()
      let actualHash = $secureHashFile(output)
      if actualHash != expectedHash:
        echo fmt"{Red}Error: Hash verification failed. Expected {expectedHash}, got {actualHash}{Reset}"
        return false
      else:
        echo fmt"{Green}Verification successful{Reset}"
    else:
      echo fmt"{Yellow}Warning: No .sha1 file found, skipping verification{Reset}"

  result = true

proc main() =
  var fast = false
  var output = ""

  var p = initOptParser()

  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "f", "fast":
        fast = true
    of cmdArgument:
      if output == "":
        output = key
      else:
        echo fmt"{Red}Error: Too many arguments. Expected one output file.{Reset}"
        quit(1)

  if output == "":
    echo fmt"{Red}Error: No output file specified.{Reset}"
    showHelp()
    quit(1)

  try:
    let parts = getParts(output)
    if parts.len == 0:
      echo fmt"{Red}Error: No parts found for {output}{Reset}"
      quit(1)

    echo fmt"{Blue}Found {parts.len} parts for {output}{Reset}"
    for part in parts:
      echo fmt"  {part}"

    if joinFiles(output, parts, fast):
      echo fmt"{Green}Successfully joined files to {output}{Reset}"
    else:
      echo fmt"{Red}Failed to join files{Reset}"
      quit(1)
  except CatchableError as e:
    echo fmt"{Red}Error: {e.msg}{Reset}"
    quit(1)

when isMainModule:
  main()
```