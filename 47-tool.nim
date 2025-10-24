```nim
# Cron Parser
# Parse and explain cron expressions
#
# Usage:
#   nim c -d:release auto-cron.nim
#   ./auto-cron [options]

import parseopt, os, strutils, strformat, times, sequtils, math

const
  red = "\e[31m"
  green = "\e[32m"
  yellow = "\e[33m"
  reset = "\e[0m"

type
  Cron = object
    minVals, hourVals, dayVals, monVals, dowVals: seq[int]

proc parseField(field: string, minVal, maxVal: int): seq[int] =
  if field == "*":
    return toSeq(minVal..maxVal)
  let slash = field.split('/')
  if slash.len == 2:
    let step = parseInt(slash[1])
    let base = if slash[0] == "*": toSeq(minVal..maxVal) else: parseField(slash[0], minVal, maxVal)
    return base.filterIt(it mod step == 0)
  let dash = field.split('-')
  if dash.len == 2:
    let start = parseInt(dash[0])
    let endv = parseInt(dash[1])
    if start > endv or start < minVal or endv > maxVal:
      raise ValueError.newException("Invalid range")
    return toSeq(start..endv)
  let comma = field.split(',')
  if comma.len > 1:
    var res: seq[int]
    for c in comma:
      res.add parseField(c.strip(), minVal, maxVal)
    return res.deduplicate.sorted
  let num = parseInt(field)
  if num in minVal..maxVal:
    return @[num]
  raise ValueError.newException("Invalid value")

proc parseCron(s: string): Cron =
  let parts = s.splitWhitespace()
  if parts.len != 5:
    raise ValueError.newException("Invalid cron: must have 5 fields")
  return Cron(
    minVals: parseField(parts[0], 0, 59),
    hourVals: parseField(parts[1], 0, 23),
    dayVals: parseField(parts[2], 1, 31),
    monVals: parseField(parts[3], 1, 12),
    dowVals: parseField(parts[4], 0, 7)
  )

proc validateCron(c: Cron): bool =
  try:
    discard c  # Already parsed, so valid
    return true
  except:
    return false

proc matches(c: Cron, dt: DateTime): bool =
  let min = dt.minute
  let hour = dt.hour
  let day = dt.day
  let mon = dt.month.int
  let dow = dt.weekday
  let cronDow = case dow
    of dSun: 0
    of dMon: 1
    of dTue: 2
    of dWed: 3
    of dThu: 4
    of dFri: 5
    of dSat: 6
  let dowMatch = cronDow in c.dowVals or (cronDow == 0 and 7 in c.dowVals)
  return min in c.minVals and hour in c.hourVals and day in c.dayVals and mon in c.monVals and dowMatch

proc nextRuns(c: Cron, num: int = 5): seq[DateTime] =
  var res: seq[DateTime]
  var current = now()
  while res.len < num:
    if matches(c, current):
      res.add current
    current = current + 1.minutes
  return res

proc explainCron(c: Cron): string =
  # Simple explanation
  if c.minVals == toSeq(0..59) and c.hourVals == toSeq(0..23) and c.dayVals == toSeq(1..31) and c.monVals == toSeq(1..12) and c.dowVals == @[0,1,2,3,4,5,6,7]:
    return "Every minute"
  if c.minVals == @[0] and c.hourVals == toSeq(0..23) and c.dayVals == toSeq(1..31) and c.monVals == toSeq(1..12) and c.dowVals == @[0,1,2,3,4,5,6,7]:
    return "Every hour at minute 0"
  if c.minVals == @[0] and c.hourVals == @[0] and c.dayVals == toSeq(1..31) and c.monVals == toSeq(1..12) and c.dowVals == @[0,1,2,3,4,5,6,7]:
    return "Every day at 00:00"
  if c.minVals.len == 1 and c.hourVals.len == 1 and c.dayVals.len == 1 and c.monVals.len == 1 and c.dowVals.len == 1:
    let min = c.minVals[0]
    let hour = c.hourVals[0]
    let day = c.dayVals[0]
    let mon = c.monVals[0]
    let dow = c.dowVals[0]
    return fmt"At {hour:02}:{min:02} on day {day} of month {mon}, weekday {dow}"
  return "Complex cron expression"

proc showExamples() =
  echo "Common cron expressions:"
  echo "* * * * * : Every minute"
  echo "0 * * * * : Every hour at minute 0"
  echo "0 0 * * * : Every day at 00:00"
  echo "0 0 1 * * : Every month on the 1st at 00:00"
  echo "*/5 * * * * : Every 5 minutes"

proc showHelp() =
  echo """
Cron Parser - Parse and explain cron expressions

Usage:
  auto-cron [options] <cron_expression>

Options:
  -h, --help             Show this help
  -e, --explain          Explain the cron expression in human readable form
  -n, --next [num]       Show next [num] runs (default 5)
  -v, --validate         Validate the cron expression
  --examples             Show example cron expressions

Examples:
  auto-cron --help
  auto-cron -v "* * * * *"
  auto-cron -e "0 0 * * *"
  auto-cron -n "*/5 * * * *" 10
  auto-cron --examples
  """

proc main() =
  try:
    var cronExpr = ""
    var command = ""
    var numNext = 5
    var p = initOptParser()
    for kind, key, val in p.getopt():
      case kind
      of cmdEnd: break
      of cmdShortOption, cmdLongOption:
        case key
        of "h", "help":
          showHelp()
          quit(0)
        of "e", "explain":
          command = "explain"
        of "n", "next":
          command = "next"
          if val != "":
            numNext = parseInt(val)
        of "v", "validate":
          command = "validate"
        of "examples":
          command = "examples"
      of cmdArgument:
        cronExpr = key

    case command
    of "explain":
      if cronExpr == "":
        echo red & "Error: No cron expression provided" & reset
        quit(1)
      let c = parseCron(cronExpr)
      echo green & explainCron(c) & reset
    of "next":
      if cronExpr == "":
        echo red & "Error: No cron expression provided" & reset
        quit(1)
      let c = parseCron(cronExpr)
      let runs = nextRuns(c, numNext)
      for r in runs:
        echo yellow & r.format("yyyy-MM-dd HH:mm") & reset
    of "validate":
      if cronExpr == "":
        echo red & "Error: No cron expression provided" & reset
        quit(1)
      try:
        discard parseCron(cronExpr)
        echo green & "Valid" & reset
      except:
        echo red & "Invalid" & reset
    of "examples":
      showExamples()
    else:
      echo red & "Error: No command specified. Use --help" & reset
      quit(1)
  except:
    echo red & "Error: " & getCurrentExceptionMsg() & reset
    quit(1)

when isMainModule:
  main()
```