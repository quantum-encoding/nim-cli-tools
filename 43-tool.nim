# Unit Converter
# Convert between units
#
# Usage:
#   nim c -d:release math-convert.nim
#   ./math-convert [options]

import parseopt, os, strutils, strformat, tables, terminal

proc showHelp() =
  echo """
Unit Converter - Convert between units

Usage:
  math-convert [options] <category> <from_unit> <to_unit> <value>

Options:
  -h, --help       Show this help
  -l, --list       List available units for each category
  --rate <float>   Conversion rate for custom category (from to to)

Categories:
  length    - m, km, cm, mm, inch, ft, yard, mile
  weight    - kg, g, mg, ton, lb, oz
  temp      - C, F, K
  currency  - USD, EUR, GBP, JPY, CAD, AUD (approximate rates)
  data      - B, KB, MB, GB, TB (decimal)
  time      - s, min, h, d, w, y
  custom    - any units with --rate (value * rate)

Examples:
  math-convert length m ft 100
  math-convert temp C F 0
  math-convert currency USD EUR 100
  math-convert custom apples oranges 5 --rate 2.0
  math-convert --list
  """

proc showUnits() =
  echo fgCyan, "Available units:", resetStyle
  echo "Length: m, km, cm, mm, inch, ft, yard, mile"
  echo "Weight: kg, g, mg, ton, lb, oz"
  echo "Temperature: C, F, K"
  echo "Currency: USD, EUR, GBP, JPY, CAD, AUD (approximate rates)"
  echo "Data sizes: B, KB, MB, GB, TB (decimal)"
  echo "Time: s, min, h, d, w, y"
  echo "Custom: any (specify --rate)"

proc toCelsius(temp: float, unit: string): float =
  case unit
  of "C": temp
  of "F": (temp - 32) * 5 / 9
  of "K": temp - 273.15
  else: raise newException(ValueError, "Invalid temperature unit: " & unit)

proc fromCelsius(temp: float, unit: string): float =
  case unit
  of "C": temp
  of "F": temp * 9 / 5 + 32
  of "K": temp + 273.15
  else: raise newException(ValueError, "Invalid temperature unit: " & unit)

proc convert(category, fromU, toU: string, value: float, rate: float = 1.0): float =
  case category
  of "length":
    let conv = {"m": 1.0, "km": 1000.0, "cm": 0.01, "mm": 0.001, "inch": 0.0254, "ft": 0.3048, "yard": 0.9144, "mile": 1609.344}.toTable
    if fromU notin conv or toU notin conv:
      raise newException(ValueError, "Invalid length unit: " & fromU & " or " & toU)
    return value * conv[fromU] / conv[toU]
  of "weight":
    let conv = {"kg": 1.0, "g": 0.001, "mg": 0.000001, "ton": 1000.0, "lb": 0.453592, "oz": 0.0283495}.toTable
    if fromU notin conv or toU notin conv:
      raise newException(ValueError, "Invalid weight unit: " & fromU & " or " & toU)
    return value * conv[fromU] / conv[toU]
  of "temp":
    let c = toCelsius(value, fromU)
    return fromCelsius(c, toU)
  of "currency":
    let conv = {"USD": 1.0, "EUR": 0.85, "GBP": 0.73, "JPY": 110.0, "CAD": 1.25, "AUD": 1.35}.toTable
    if fromU notin conv or toU notin conv:
      raise newException(ValueError, "Invalid currency unit: " & fromU & " or " & toU)
    return value * conv[fromU] / conv[toU]
  of "data":
    let conv = {"B": 1.0, "KB": 1000.0, "MB": 1000000.0, "GB": 1000000000.0, "TB": 1000000000000.0}.toTable
    if fromU notin conv or toU notin conv:
      raise newException(ValueError, "Invalid data unit: " & fromU & " or " & toU)
    return value * conv[fromU] / conv[toU]
  of "time":
    let conv = {"s": 1.0, "min": 60.0, "h": 3600.0, "d": 86400.0, "w": 604800.0, "y": 31536000.0}.toTable
    if fromU notin conv or toU notin conv:
      raise newException(ValueError, "Invalid time unit: " & fromU & " or " & toU)
    return value * conv[fromU] / conv[toU]
  of "custom":
    return value * rate
  else:
    raise newException(ValueError, "Invalid category: " & category)

proc main() =
  var args: seq[string]
  var rate: float = 1.0
  var listUnits = false
  var p = initOptParser()

  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "l", "list":
        listUnits = true
      of "rate":
        try:
          rate = parseFloat(val)
        except ValueError:
          echo fgRed, "Invalid rate: ", val, resetStyle
          quit(1)
    of cmdArgument:
      args.add(key)

  if listUnits:
    showUnits()
    quit(0)

  if args.len != 4:
    echo fgRed, "Error: Expected 4 arguments: category from_unit to_unit value", resetStyle
    showHelp()
    quit(1)

  let category = args[0]
  let fromU = args[1]
  let toU = args[2]
  let valueStr = args[3]

  var value: float
  try:
    value = parseFloat(valueStr)
  except ValueError:
    echo fgRed, "Invalid value: ", valueStr, resetStyle
    quit(1)

  try:
    let result = convert(category, fromU, toU, value, rate)
    echo fgGreen, fmt"Converted {value} {fromU} to {result:.2f} {toU}", resetStyle
  except ValueError as e:
    echo fgRed, "Error: ", e.msg, resetStyle
    quit(1)

when isMainModule:
  main()