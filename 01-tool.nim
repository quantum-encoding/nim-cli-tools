# Hex Dump Viewer
# Display file contents in hexadecimal format with ASCII sidebar
#
# Usage:
#   nim c -d:release file-hex-dump.nim
#   ./file-hex-dump [options] <file>

import parseopt, os, strutils, strformat, terminal

const
  green = "\e[32m"
  red = "\e[31m"
  reset = "\e[0m"

proc showHelp() =
  echo """
Hex Dump Viewer - Display file contents in hexadecimal format with ASCII sidebar

Usage:
  file-hex-dump [options] <file>

Options:
  -h, --help       Show this help

Examples:
  file-hex-dump --help
  file-hex-dump myfile.bin
  """

proc main() =
  var filename = ""
  var showHelpFlag = false

  # Parse command line arguments
  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelpFlag = true
    of cmdArgument:
      if filename == "":
        filename = val
      else:
        echo "Error: Multiple files specified. Only one file allowed."
        quit(1)

  if showHelpFlag or filename == "":
    showHelp()
    quit(0)

  # Read file as bytes
  var data: seq[byte] = @[]
  try:
    var file = open(filename, fmRead)
    var buffer: array[1024, byte]
    while true:
      let bytesRead = readBytes(file, buffer, 0, buffer.len)
      if bytesRead == 0: break
      data.add(buffer[0..<bytesRead])
    file.close()
  except:
    echo "Error reading file '", filename, "': ", getCurrentExceptionMsg()
    quit(1)

  # Process and display hex dump
  let totalLen = data.len
  var offset = 0
  while offset < totalLen:
    var lineHex = ""
    var lineAscii = ""
    for i in 0..<16:
      let idx = offset + i
      if idx >= totalLen: break
      let b = data[idx]
      lineHex.add(fmt"{b:02X}")
      if i < 15:
        if i == 7:
          lineHex.add("  ")
        else:
          lineHex.add(" ")
      let ch = if b >= 32 and b < 127: chr(b) else: '.'
      lineAscii.add(ch)

    # Color the ASCII
    var coloredAscii = ""
    for i in 0..<lineAscii.len:
      let b = data[offset + i]
      let ch = lineAscii[i]
      if b >= 32 and b < 127:
        coloredAscii.add(green & ch & reset)
      else:
        coloredAscii.add(red & ch & reset)

    # Output the line
    echo fmt"{offset:08X}  {lineHex}  |{coloredAscii}|"
    offset += 16

when isMainModule:
  main()