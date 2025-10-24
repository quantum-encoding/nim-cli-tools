# Compression Analyzer
# Test compression ratios of different algorithms
#
# Usage:
#   nim c -d:release compress-analyze.nim
#   ./compress-analyze [options] <file>

import parseopt, os, strutils, strformat, zip/zlib, times

const
  Reset = "\e[0m"
  Green = "\e[32m"
  Red = "\e[31m"
  Yellow = "\e[33m"
  Blue = "\e[34m"

proc showHelp() =
  echo """
Compression Analyzer - Test compression ratios of different algorithms

Usage:
  compress-analyze [options] <file>

Options:
  -h, --help       Show this help

Examples:
  compress-analyze --help
  compress-analyze myfile.txt
  """

type Algo = tuple[name: string, compressProc: proc(data: string): string]

proc gzipCompress(data: string): string =
  zlib.compress(data, Z_GZIP, Z_BEST_COMPRESSION)

proc deflateCompress(data: string): string =
  zlib.compress(data, Z_DEFLATED, Z_BEST_COMPRESSION)

proc main() =
  # Parse command line arguments
  var p = initOptParser()
  var file = ""

  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      else:
        echo fmt"{Red}Unknown option: {key}{Reset}"
        showHelp()
        quit(1)
    of cmdArgument:
      if file == "":
        file = key
      else:
        echo fmt"{Red}Error: multiple files specified{Reset}"
        quit(1)

  if file == "":
    echo fmt"{Red}Error: no file specified{Reset}"
    showHelp()
    quit(1)

  if not fileExists(file):
    echo fmt"{Red}Error: file '{file}' not found{Reset}"
    quit(1)

  # Read file
  var data: string
  try:
    data = readFile(file)
  except:
    echo fmt"{Red}Error reading file '{file}'{Reset}"
    quit(1)

  let origSize = data.len
  echo fmt"{Blue}Original file:{Reset} {file}, size: {origSize} bytes"
  echo ""

  let algos = @[
    ("gzip", gzipCompress),
    ("deflate", deflateCompress)
  ]

  echo fmt"{Yellow}Compression Analysis:{Reset}"
  for algo in algos:
    let start = cpuTime()
    var compressed: string
    try:
      compressed = algo.compressProc(data)
    except:
      echo fmt"{Red}Error compressing with {algo.name}{Reset}"
      continue
    let elapsed = cpuTime() - start
    let compSize = compressed.len
    let ratio = (compSize.float / origSize.float) * 100
    let color = if ratio < 50: Green elif ratio < 80: Yellow else: Red
    echo fmt"  {Green}{algo.name}{Reset}: compressed size {compSize} bytes ({color}{ratio:.2f}%{Reset}), time {elapsed:.3f}s"

when isMainModule:
  main()