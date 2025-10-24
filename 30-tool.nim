# Lorem Ipsum Generator
# Generate placeholder text
#
# Usage:
#   nim c -d:release gen-lorem.nim
#   ./gen-lorem [options]

import parseopt, os, strutils, strformat, random

const latinWords = @["lorem", "ipsum", "dolor", "sit", "amet", "consectetur", "adipiscing", "elit", "sed", "do", "eiusmod", "tempor", "incididunt", "ut", "labore", "et", "dolore", "magna", "aliqua", "quis", "nostrud", "exercitation", "ullamco", "laboris", "nisi", "aliquip", "ex", "ea", "commodo", "consequat"]
const englishWords = @["the", "quick", "brown", "fox", "jumps", "over", "the", "lazy", "dog", "and", "runs", "away", "from", "the", "hungry", "wolf", "in", "the", "forest", "near", "the", "river", "where", "fish", "swim", "freely"]

proc color(text: string, code: string): string =
  fmt"\e[{code}m{text}\e[0m"

proc showHelp() =
  echo color("""
Lorem Ipsum Generator - Generate placeholder text

Usage:
  gen-lorem [options]

Options:
  -p, --paragraphs <int>  Number of paragraphs to generate (default: 1)
  -w, --words <int>       Number of words to generate (default: 100)
  -s, --sentences         Generate by sentences instead of words
  -len, --length <int>    Custom length (words or sentences, depending on mode)
  -l, --language <str>    Language: latin or english (default: latin)
  -html                   Output in HTML format
  -h, --help              Show this help

Examples:
  gen-lorem --help
  gen-lorem --paragraphs 2
  gen-lorem --words 50
  gen-lorem --sentences --length 10
  gen-lorem --language english --html --words 20
""", "32")

proc getWords(lang: string): seq[string] =
  case lang.toLowerAscii()
  of "latin":
    return latinWords
  of "english":
    return englishWords
  else:
    return latinWords

proc generateText(words: seq[string], count: int, mode: string): string =
  if mode == "sentence":
    var result = ""
    for i in 1..count:
      var sentence = ""
      let sentenceLength = rand(5..15)
      for j in 1..sentenceLength:
        sentence &= words[rand(words.len - 1)] & " "
      sentence = sentence.strip() & "."
      if i > 1:
        result &= " "
      result &= sentence
    return result
  else:  # word
    var result = ""
    for i in 1..count:
      result &= words[rand(words.len - 1)] & " "
    return result.strip()

proc generateParagraphs(words: seq[string], numParas: int, html: bool): string =
  var result = ""
  for p in 1..numParas:
    let para = generateText(words, rand(50..150), "word")
    if html:
      result &= fmt"<p>{para}</p>\n"
    else:
      result &= para & "\n\n"
  return result.strip()

proc main() =
  randomize()
  var count = 100
  var unit = "words"
  var mode = "word"
  var language = "latin"
  var html = false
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
        of "p", "paragraphs":
          unit = "paragraphs"
          count = parseInt(val)
        of "w", "words":
          unit = "words"
          count = parseInt(val)
        of "s", "sentences":
          mode = "sentence"
          unit = "sentences"
        of "len", "length":
          count = parseInt(val)
        of "l", "language":
          language = val
        of "html":
          html = true
      of cmdArgument:
        discard
  except ValueError:
    echo color("Error: Invalid argument value. Use --help for usage.", "31")
    quit(1)

  let words = getWords(language)
  if unit == "paragraphs":
    echo generateParagraphs(words, count, html)
  elif unit in ["words", "sentences"]:
    let text = generateText(words, count, mode)
    if html:
      echo fmt"<p>{text}</p>"
    else:
      echo text

when isMainModule:
  main()