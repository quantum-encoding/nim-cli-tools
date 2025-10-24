```nim
# Caesar Cipher
# Classical Caesar cipher encode/decode
#
# Usage:
#   nim c -d:release crypto-caesar.nim
#   ./crypto-caesar [options]

import parseopt, os, strutils, strformat, terminal

const englishFreq = [
  0.08167, 0.01492, 0.02782, 0.04253, 0.12702, 0.02228,
  0.02015, 0.06094, 0.06966, 0.00153, 0.00772, 0.04025,
  0.02406, 0.06749, 0.07507, 0.01929, 0.00095, 0.05987,
  0.06327, 0.09056, 0.02758, 0.00978, 0.02360, 0.00150,
  0.01974, 0.00074
]

proc showHelp() =
  echo """
Caesar Cipher - Classical Caesar cipher encode/decode

Usage:
  crypto-caesar [options] [text]

Options:
  -h, --help             Show this help
  -e, --encode           Encode mode (default)
  -d, --decode           Decode mode
  -s, --shift <int>      Shift value (default: 3)
  -i, --input <file>     Input file
  -o, --output <file>    Output file (default: stdout)
  -b, --brute            Brute force decode (try all shifts)
  -f, --freq             Frequency analysis to suggest shift and decode
  --batch                Batch mode: process file line by line
  --stats                Show letter frequency statistics

Examples:
  crypto-caesar -e -s 5 "Hello World"
  crypto-caesar -d -s 5 -i input.txt -o output.txt
  crypto-caesar -b -i encrypted.txt
  crypto-caesar -f -i encrypted.txt
  crypto-caesar --batch -e -i messages.txt -o encoded.txt
  """

proc caesar(text: string, shift: int, encode: bool): string =
  let actualShift = if encode: shift else: -shift
  result = ""
  for c in text:
    if c.isUpperAscii():
      let base = 'A'.ord
      result.add char((c.ord - base + actualShift) mod 26 + base)
    elif c.isLowerAscii():
      let base = 'a'.ord
      result.add char((c.ord - base + actualShift) mod 26 + base)
    else:
      result.add c

proc getFreq(text: string): array[26, int] =
  var counts: array[26, int]
  for c in text:
    if c.isUpperAscii():
      inc counts[c.ord - 'A'.ord]
    elif c.isLowerAscii():
      inc counts[c.ord - 'a'.ord]
  return counts

proc chiSquare(counts: array[26, int], total: int, freq: array[26, float]): float =
  var chi = 0.0
  for i in 0..25:
    let expected = freq[i] * total.float
    let observed = counts[i].float
    if expected > 0:
      chi += (observed - expected)^2 / expected
  return chi

proc showStats(text: string) =
  let counts = getFreq(text)
  var total = 0
  for c in counts: total += c
  echo "Letter frequencies (total letters: ", total, "):"
  for i in 0..25:
    if counts[i] > 0:
      echo fmt"{char('A'+i)}: {counts[i]} ({counts[i].float / total.float * 100:.2f}%)"

proc main() =
  try:
    var encode = true
    var shift = 3
    var inputText = ""
    var inputFile = ""
    var outputFile = ""
    var brute = false
    var freq = false
    var batch = false
    var stats = false

    var p = initOptParser()
    for kind, key, val in p.getopt():
      case kind
      of cmdEnd: break
      of cmdShortOption, cmdLongOption:
        case key
        of "h", "help":
          showHelp()
          quit(0)
        of "e", "encode":
          encode = true
        of "d", "decode":
          encode = false
        of "s", "shift":
          shift = parseInt(val)
        of "i", "input":
          inputFile = val
        of "o", "output":
          outputFile = val
        of "b", "brute":
          brute = true
        of "f", "freq":
          freq = true
        of "batch":
          batch = true
        of "stats":
          stats = true
      of cmdArgument:
        inputText = key

    var text = ""
    if inputFile != "":
      text = readFile(inputFile)
    elif inputText != "":
      text = inputText
    else:
      text = stdin.readAll()

    if brute:
      setForegroundColor fgGreen
      echo "Brute force decoding:"
      resetAttributes()
      for s in 1..25:
        let decoded = caesar(text, s, false)
        echo fmt"Shift {s}: {decoded}"
    elif freq:
      let counts = getFreq(text)
      var total = 0
      for c in counts: total += c
      if total == 0:
        echo "Error: No letters in text for frequency analysis"
        quit(1)
      var bestShift = 0
      var bestChi = Inf
      for s in 0..25:
        var shifted: array[26, int]
        for i in 0..25:
          shifted[i] = counts[(i + s) mod 26]
        let chi = chiSquare(shifted, total, englishFreq)
        if chi < bestChi:
          bestChi = chi
          bestShift = s
      setForegroundColor fgYellow
      echo fmt"Suggested shift: {bestShift}"
      resetAttributes()
      let decoded = caesar(text, bestShift, false)
      setForegroundColor fgGreen
      echo fmt"Decoded: {decoded}"
      resetAttributes()
      if stats:
        showStats(decoded)
    else:
      var output = ""
      if batch and inputFile != "":
        for line in lines(inputFile):
          let processed = caesar(line, shift, encode)
          output.add processed & "\n"
      else:
        output = caesar(text, shift, encode)
      if outputFile != "":
        writeFile(outputFile, output)
        setForegroundColor fgCyan
        echo fmt"Output written to {outputFile}"
        resetAttributes()
      else:
        setForegroundColor fgGreen
        stdout.write output
        resetAttributes()
        echo ""
      if stats:
        showStats(if encode: text else: output)
  except:
    setForegroundColor fgRed
    echo "Error: ", getCurrentExceptionMsg()
    resetAttributes()
    quit(1)

when isMainModule:
  main()
```