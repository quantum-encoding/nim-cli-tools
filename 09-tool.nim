# Word/Line/Byte Counter
# Count lines, words, bytes, and characters
#
# Usage:
#   nim c -d:release text-wc.nim
#   ./text-wc [options]

import parseopt, os, strutils, strformat, terminal, unicode

proc showHelp() =
  echo """
Word/Line/Byte Counter - Count lines, words, bytes, and characters

Usage:
  text-wc [options] [files...]

Options:
  -h, --help       Show this help
  -l, --lines      Count lines
  -w, --words      Count words
  -c, --bytes      Count bytes
  -m, --chars      Count characters (Unicode)

If no options are specified, all counts are shown.
If no files are specified, reads from stdin.

Examples:
  text-wc --help
  text-wc file.txt
  text-wc -l -w file1.txt file2.txt
  cat file.txt | text-wc -c
  """

proc countFile(path: string): (int, int, int, int) =
  let content = if path == "": readAll(stdin) else: readFile(path)
  let lines = content.count('\n')
  let bytes = content.len
  let chars = runeLen(content)
  let words = len(content.splitWhitespace())
  return (lines, words, bytes, chars)

proc output(l, w, b, ch: int, name: string, showL, showW, showB, showC: bool) =
  stdout.styledWrite(fgGreen)
  if showL: stdout.write(fmt"{l:>8}")
  if showW: stdout.write(fmt"{w:>8}")
  if showB: stdout.write(fmt"{b:>8}")
  if showC: stdout.write(fmt"{ch:>8}")
  stdout.resetAttributes()
  stdout.write(" ")
  if name != "":
    stdout.styledWrite(fgYellow, name)
  else:
    stdout.styledWrite(fgYellow, "(stdin)")
  stdout.write("\n")

proc main() =
  var linesOpt = false
  var wordsOpt = false
  var bytesOpt = false
  var charsOpt = false
  var files: seq[string]

  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "l", "lines":
        linesOpt = true
      of "w", "words":
        wordsOpt = true
      of "c", "bytes":
        bytesOpt = true
      of "m", "chars":
        charsOpt = true
    of cmdArgument:
      files.add(key)

  if not linesOpt and not wordsOpt and not bytesOpt and not charsOpt:
    linesOpt = true
    wordsOpt = true
    bytesOpt = true
    charsOpt = true

  if files.len == 0:
    files.add("")  # stdin

  var totalLines = 0
  var totalWords = 0
  var totalBytes = 0
  var totalChars = 0

  for file in files:
    try:
      let (l, w, b, ch) = countFile(file)
      output(l, w, b, ch, file, linesOpt, wordsOpt, bytesOpt, charsOpt)
      totalLines += l
      totalWords += w
      totalBytes += b
      totalChars += ch
    except:
      stderr.writeLine("Error reading " & (if file == "": "(stdin)" else: file) & ": " & getCurrentExceptionMsg())
      quit(1)

  if files.len > 1:
    output(totalLines, totalWords, totalBytes, totalChars, "total", linesOpt, wordsOpt, bytesOpt, charsOpt)

when isMainModule:
  main()