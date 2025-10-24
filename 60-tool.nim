# Character Translator
# Translate or delete characters
#
# Usage:
#   nim c -d:release text-tr.nim
#   ./text-tr [options] SET1 [SET2]

import parseopt, os, strutils, strformat, terminal, unicode, sets

proc showHelp() =
  echo """
Character Translator - Translate or delete characters

Usage:
  text-tr [options] SET1 [SET2]

Options:
  -h, --help       Show this help
  -d, --delete     Delete characters in SET1
  -s, --squeeze    Squeeze repeated characters
  -c, --complement Use complement of SET1
  -t, --truncate   Truncate SET1 to length of SET2
  -u, --unicode    Handle as Unicode (default)
  -i, --input FILE Input file (default: stdin)
  -o, --output FILE Output file (default: stdout)

Examples:
  echo "hello" | text-tr 'l' 'x'  # hexlo
  echo "hello" | text-tr -d 'l'   # heo
  echo "aaabbb" | text-tr -s 'a'  # abbb
  """

proc parseSet(s: string): seq[Rune] =
  var i = 0
  var res: seq[Rune]
  while i < s.len:
    if s[i] == '\\':
      i += 1
      if i >= s.len:
        styledEcho fgRed, "Error: Incomplete escape sequence"
        quit(1)
      case s[i]
      of 'n': res.add(Rune('\n'))
      of 't': res.add(Rune('\t'))
      of 'r': res.add(Rune('\r'))
      of 'a': res.add(Rune('\a'))
      of 'b': res.add(Rune('\b'))
      of 'f': res.add(Rune('\f'))
      of 'v': res.add(Rune('\v'))
      of '\\': res.add(Rune('\\'))
      else: res.add(Rune(s[i]))
      i += 1
    elif i + 2 < s.len and s[i + 1] == '-':
      let start = Rune(s[i])
      let end = Rune(s[i + 2])
      if start > end:
        styledEcho fgRed, "Error: Invalid character range: ", s[i], "-", s[i+2]
        quit(1)
      for r in start..end:
        res.add(r)
      i += 3
    else:
      res.add(Rune(s[i]))
      i += 1
  return res

proc squeeze(output: var seq[Rune], squeezeSet: HashSet[Rune]) =
  var i = 0
  while i < output.len:
    if output[i] in squeezeSet:
      var j = i + 1
      while j < output.len and output[j] == output[i]:
        j += 1
      output.delete(i + 1, j - 1)
      i += 1
    else:
      i += 1

proc main() =
  var delete = false
  var squeeze = false
  var complement = false
  var truncate = false
  var unicodeMode = false
  var inputFile = ""
  var outputFile = ""
  var sets: seq[string]

  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "d", "delete":
        delete = true
      of "s", "squeeze":
        squeeze = true
      of "c", "complement":
        complement = true
      of "t", "truncate":
        truncate = true
      of "u", "unicode":
        unicodeMode = true
      of "i", "input":
        inputFile = val
      of "o", "output":
        outputFile = val
      else:
        styledEcho fgRed, "Error: Unknown option: ", key
        quit(1)
    of cmdArgument:
      sets.add(key)

  if sets.len == 0:
    styledEcho fgRed, "Error: At least one set required"
    showHelp()
    quit(1)
  if sets.len > 2:
    styledEcho fgRed, "Error: Too many sets"
    quit(1)
  if delete or squeeze:
    if sets.len != 1:
      styledEcho fgRed, "Error: Delete and squeeze require exactly one set"
      quit(1)
  if complement and not delete and not squeeze and sets.len == 1:
    styledEcho fgRed, "Error: Complement for translation requires SET2"
    quit(1)

  var set1: seq[Rune]
  var set2: seq[Rune]
  try:
    set1 = parseSet(sets[0])
    if sets.len == 2:
      set2 = parseSet(sets[1])
  except:
    styledEcho fgRed, "Error: Failed to parse sets"
    quit(1)

  var input: string
  try:
    if inputFile != "":
      input = readFile(inputFile)
    else:
      input = stdin.readAll()
  except:
    styledEcho fgRed, "Error: Failed to read input"
    quit(1)

  var inputRunes = toRunes(input)
  var outputRunes: seq[Rune]

  var targetSet = initHashSet[Rune]()
  for r in set1:
    targetSet.incl(r)

  var squeezeSetHash = initHashSet[Rune]()
  var squeezeSet = if sets.len > 1: set2 else: set1
  for r in squeezeSet:
    squeezeSetHash.incl(r)

  for r in inputRunes:
    var inSet = if complement: r notin targetSet else: r in targetSet
    if delete:
      if not inSet:
        outputRunes.add(r)
    else:
      if inSet:
        if set2.len > 0:
          let idx = set1.find(r)
          if idx >= 0:
            let mappedIdx = if truncate and idx >= set2.len: set2.high else: idx mod set2.len
            outputRunes.add(set2[mappedIdx])
          else:
            outputRunes.add(r)
        else:
          outputRunes.add(r)
      else:
        outputRunes.add(r)

  if squeeze:
    squeeze(outputRunes, squeezeSetHash)

  try:
    if outputFile != "":
      writeFile(outputFile, $outputRunes)
    else:
      stdout.write($outputRunes)
  except:
    styledEcho fgRed, "Error: Failed to write output"
    quit(1)

when isMainModule:
  main()