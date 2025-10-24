# Name Generator
# Generate random names
#
# Usage:
#   nim c -d:release gen-name.nim
#   ./gen-name [options]

import parseopt, os, strutils, strformat, tables, random

const
  Red = "\e[31m"
  Green = "\e[32m"
  Yellow = "\e[33m"
  Blue = "\e[34m"
  Reset = "\e[0m"

type
  Gender = enum
    gMale, gFemale, gNeutral, gRandom

  NameType = enum
    ntFirst, ntLast, ntBoth

proc showHelp() =
  echo fmt"""
{Green}Name Generator - Generate random names{Reset}

Usage:
  gen-name [options]

Options:
  -h, --help                Show this help
  -f, --first               Generate first names only
  -l, --last                Generate last names only
  -g, --gender <gender>     Gender: male, female, neutral (default: random)
  -c, --culture <culture>   Culture: american, british, french, german, italian (default: random)
  -n, --count <number>      Number of names to generate (default: 1)
  -u, --unique              Ensure uniqueness (default: false)

Examples:
  gen-name --help
  gen-name
  gen-name --first --gender male --culture american --count 5 --unique
  gen-name --last --culture british --count 10
  """

proc getRandomCulture(cultures: seq[string]): string =
  result = cultures[rand(cultures.len - 1)]

proc getRandomGender(): Gender =
  result = rand([gMale, gFemale, gNeutral])

proc generateName(nameType: NameType, gender: Gender, culture: string,
                   firstNames, lastNames: Table[string, seq[string]]): string =
  var first = ""
  var last = ""

  if nameType in {ntFirst, ntBoth}:
    var genderSeq: seq[string]
    case gender
    of gMale: genderSeq = firstNames[culture][0]
    of gFemale: genderSeq = firstNames[culture][1]
    of gNeutral: genderSeq = firstNames[culture][2]
    of gRandom:
      let rg = getRandomGender()
      case rg
      of gMale: genderSeq = firstNames[culture][0]
      of gFemale: genderSeq = firstNames[culture][1]
      of gNeutral: genderSeq = firstNames[culture][2]
    first = genderSeq[rand(genderSeq.len - 1)]

  if nameType in {ntLast, ntBoth}:
    last = lastNames[culture][rand(lastNames[culture].len - 1)]

  if nameType == ntBoth:
    result = first & " " & last
  elif nameType == ntFirst:
    result = first
  else:
    result = last

proc main() =
  randomize()

  # Define name data
  let cultures = @["american", "british", "french", "german", "italian"]

  var firstNames = initTable[string, array[3, seq[string]]]()
  firstNames["american"] = [
    @["John", "Mike", "David", "James", "Robert", "Michael", "William", "Richard", "Charles", "Joseph"],  # male
    @["Mary", "Linda", "Patricia", "Susan", "Deborah", "Barbara", "Debra", "Karen", "Nancy", "Donna"],  # female
    @["Pat", "Alex", "Jordan", "Taylor", "Riley", "Casey", "Jamie", "Morgan", "Skyler", "Avery"]  # neutral
  ]
  firstNames["british"] = [
    @["Oliver", "Harry", "George", "Jack", "Jacob", "Noah", "Charlie", "Thomas", "Oscar", "William"],  # male
    @["Amelia", "Olivia", "Isla", "Ava", "Emily", "Sophia", "Grace", "Mia", "Poppy", "Ella"],  # female
    @["Robin", "Francis", "Pat", "Rowan", "Avery", "Morgan", "Ellis", "Jordan", "Sage", "Cameron"]  # neutral
  ]
  firstNames["french"] = [
    @["Jean", "Pierre", "Michel", "André", "Philippe", "René", "Louis", "Alain", "Henri", "Robert"],  # male
    @["Marie", "Jeanne", "Françoise", "Monique", "Nicole", "Suzanne", "Michelle", "Jacqueline", "Catherine", "Christine"],  # female
    @["Alex", "Jordan", "Morgan", "Patrice", "Robin", "Taylor", "Cameron", "Avery", "Sage", "Ellis"]  # neutral
  ]
  firstNames["german"] = [
    @["Hans", "Peter", "Michael", "Thomas", "Andreas", "Christian", "Stefan", "Markus", "Alexander", "Martin"],  # male
    @["Anna", "Maria", "Ursula", "Elisabeth", "Barbara", "Monika", "Ingrid", "Sabine", "Claudia", "Petra"],  # female
    @["Alex", "Jordan", "Morgan", "Pat", "Robin", "Taylor", "Cameron", "Avery", "Sage", "Ellis"]  # neutral
  ]
  firstNames["italian"] = [
    @["Giovanni", "Marco", "Luca", "Antonio", "Paolo", "Roberto", "Mario", "Luigi", "Giuseppe", "Franco"],  # male
    @["Maria", "Anna", "Rosa", "Giuseppe", "Angela", "Giovanna", "Teresa", "Carla", "Francesca", "Lucia"],  # female
    @["Alex", "Jordan", "Morgan", "Pat", "Robin", "Taylor", "Cameron", "Avery", "Sage", "Ellis"]  # neutral
  ]

  var lastNames = initTable[string, seq[string]]()
  lastNames["american"] = @["Smith", "Johnson", "Williams", "Brown", "Jones", "Garcia", "Miller", "Davis", "Rodriguez", "Martinez"]
  lastNames["british"] = @["Smith", "Jones", "Taylor", "Brown", "Williams", "Wilson", "Johnson", "Davies", "Robinson", "Wright"]
  lastNames["french"] = @["Martin", "Bernard", "Dubois", "Thomas", "Robert", "Richard", "Petit", "Durand", "Leroy", "Moreau"]
  lastNames["german"] = @["Müller", "Schmidt", "Schneider", "Fischer", "Weber", "Meyer", "Wagner", "Becker", "Schulz", "Hoffmann"]
  lastNames["italian"] = @["Rossi", "Ferrari", "Esposito", "Bianchi", "Romano", "Colombo", "Ricci", "Marino", "Greco", "Bruno"]

  var nameType = ntBoth
  var gender = gRandom
  var culture = ""
  var count = 1
  var unique = false

  # Parse command line arguments
  var p = initOptParser()

  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "f", "first":
        nameType = ntFirst
      of "l", "last":
        nameType = ntLast
      of "g", "gender":
        case val.toLowerAscii()
        of "male": gender = gMale
        of "female": gender = gFemale
        of "neutral": gender = gNeutral
        else:
          echo fmt"{Red}Error: Invalid gender '{val}'. Use male, female, or neutral.{Reset}"
          quit(1)
      of "c", "culture":
        let c = val.toLowerAscii()
        if c notin cultures:
          echo fmt"{Red}Error: Invalid culture '{val}'. Available: {cultures.join(\", \")}{Reset}"
          quit(1)
        culture = c
      of "n", "count":
        try:
          count = parseInt(val)
          if count < 1:
            raise newException(ValueError, "")
        except ValueError:
          echo fmt"{Red}Error: Invalid count '{val}'. Must be a positive integer.{Reset}"
          quit(1)
      of "u", "unique":
        unique = true
    of cmdArgument:
      echo fmt"{Red}Error: Unexpected argument '{key}'{Reset}"
      showHelp()
      quit(1)

  # Set default culture if not specified
  if culture == "":
    culture = getRandomCulture(cultures)

  # Generate names
  var generated = initTable[string, bool]()
  var results: seq[string]

  for i in 1..count:
    var name: string
    var attempts = 0
    while true:
      name = generateName(nameType, gender, culture, firstNames, lastNames)
      if not unique or name notin generated:
        break
      attempts += 1
      if attempts > 1000:
        echo fmt"{Yellow}Warning: Could not generate unique name after 1000 attempts.{Reset}"
        break
    generated[name] = true
    results.add(fmt"{Blue}{i:>3}: {Green}{name}{Reset}")

  # Output results
  for r in results:
    echo r

when isMainModule:
  main()