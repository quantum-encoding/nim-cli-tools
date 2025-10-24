# File Splitter
# Split files into chunks
#
# Usage:
#   nim c -d:release file-split.nim
#   ./file-split [options]

import parseopt, os, strutils, strformat, md5, terminal

proc showHelp() =
  echo """
\e[1;36mFile Splitter - Split files into chunks\e[0m

Usage:
  file-split [options]

Options:
  -i, --input <file>     Input file (for split) or prefix (for merge)
  -o, --output <file>    Output prefix (for split) or file (for merge)
  -s, --size <bytes>     Split by size in bytes (mutually exclusive with --lines)
  -l, --lines <num>      Split by number of lines (mutually exclusive with --size)
  -m, --merge            Merge mode: combine chunks back into file
  -v, --verify           Verify integrity after merge (requires .sum file)
  -h, --help             Show this help

Examples:
  file-split --input largefile.txt --output part --size 1048576
  file-split --input part --output merged.txt --merge --verify
  file-split --help
  """

proc splitFile(input, output: string, size, lines: int) =
  if not fileExists(input):
    echo "\e[31mError: input file not found\e[0m"
    quit(1)
  var f: File
  try:
    f = open(input)
  except:
    echo "\e[31mError: cannot open input file\e[0m"
    quit(1)
  defer: f.close()

  var part = 1
  var currentSize = 0
  var currentLines = 0
  var outF: File
  var outName = fmt"{output}.{part:03}"
  try:
    outF = open(outName, fmWrite)
  except:
    echo "\e[31mError: cannot create output file\e[0m"
    quit(1)
  defer: outF.close()

  var md5ctx = initMD5()

  if lines > 0:
    for line in f.lines:
      let lineWithNl = line & "\n"
      md5ctx.update(lineWithNl)
      try:
        outF.write(lineWithNl)
      except:
        echo "\e[31mError: write failed\e[0m"
        quit(1)
      currentLines += 1
      if currentLines >= lines:
        outF.close()
        part += 1
        outName = fmt"{output}.{part:03}"
        try:
          outF = open(outName, fmWrite)
        except:
          echo "\e[31mError: cannot create output file\e[0m"
          quit(1)
        currentLines = 0
  else:
    var buffer = newString(size)
    while true:
      let read = f.readChars(buffer, 0, size)
      if read == 0: break
      md5ctx.update(buffer[0..<read])
      try:
        outF.write(buffer[0..<read])
      except:
        echo "\e[31mError: write failed\e[0m"
        quit(1)
      currentSize += read
      if currentSize >= size:
        outF.close()
        part += 1
        outName = fmt"{output}.{part:03}"
        try:
          outF = open(outName, fmWrite)
        except:
          echo "\e[31mError: cannot create output file\e[0m"
          quit(1)
        currentSize = 0
  outF.close()
  # write md5 sum
  let sum = md5ctx.final().toHex()
  try:
    writeFile(output & ".sum", sum)
  except:
    echo "\e[31mError: cannot write sum file\e[0m"
    quit(1)
  echo fmt"\e[32mSplit complete: {part} parts created\e[0m"

proc mergeFiles(prefix, output: string, verify: bool) =
  var files = newSeq[string]()
  var i = 1
  while true:
    let fname = fmt"{prefix}.{i:03}"
    if not fileExists(fname): break
    files.add(fname)
    i += 1
  if files.len == 0:
    echo "\e[31mError: no files to merge\e[0m"
    quit(1)

  var outF: File
  try:
    outF = open(output, fmWrite)
  except:
    echo "\e[31mError: cannot create output file\e[0m"
    quit(1)
  defer: outF.close()

  var md5ctx = initMD5()

  for fname in files:
    var inF: File
    try:
      inF = open(fname)
    except:
      echo fmt"\e[31mError: cannot open {fname}\e[0m"
      quit(1)
    defer: inF.close()
    var buffer = newString(4096)
    while true:
      let read = inF.readChars(buffer, 0, 4096)
      if read == 0: break
      md5ctx.update(buffer[0..<read])
      try:
        outF.write(buffer[0..<read])
      except:
        echo "\e[31mError: write failed\e[0m"
        quit(1)
  outF.close()

  if verify:
    let sumFile = prefix & ".sum"
    if fileExists(sumFile):
      let expected = readFile(sumFile).strip()
      let actual = md5ctx.final().toHex()
      if actual == expected:
        echo "\e[32mVerification: OK\e[0m"
      else:
        echo "\e[31mVerification: FAILED\e[0m"
    else:
      echo "\e[33mNo sum file found for verification\e[0m"
  echo fmt"\e[32mMerge complete: {files.len} parts merged\e[0m"

proc main() =
  var input = ""
  var output = ""
  var size = 0
  var lines = 0
  var merge = false
  var verify = false

  var p = initOptParser()

  while true:
    p.next()
    case p.kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case p.key
      of "h", "help":
        showHelp()
        quit(0)
      of "i", "input":
        input = p.val
      of "o", "output":
        output = p.val
      of "s", "size":
        try:
          size = parseInt(p.val)
        except:
          echo "\e[31mError: invalid size\e[0m"
          quit(1)
      of "l", "lines":
        try:
          lines = parseInt(p.val)
        except:
          echo "\e[31mError: invalid lines\e[0m"
          quit(1)
      of "m", "merge":
        merge = true
      of "v", "verify":
        verify = true
    of cmdArgument:
      discard

  if merge:
    if input == "" or output == "":
      echo "\e[31mError: --input and --output required for merge\e[0m"
      quit(1)
    mergeFiles(input, output, verify)
  else:
    if input == "" or output == "" or (size == 0 and lines == 0):
      echo "\e[31mError: --input, --output, and (--size or --lines) required for split\e[0m"
      quit(1)
    if size > 0 and lines > 0:
      echo "\e[31mError: --size and --lines are mutually exclusive\e[0m"
      quit(1)
    splitFile(input, output, size, lines)

when isMainModule:
  main()