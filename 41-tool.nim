# Expression Calculator
# Evaluate mathematical expressions
#
# Usage:
#   nim c -d:release math-calc.nim
#   ./math-calc [options]

import parseopt, os, strutils, strformat, tables, math, terminal, sequtils

type
  CalcError = object of CatchableError

var
  variables: Table[string, float]
  history: seq[string]
  precision = 6

proc showHelp() =
  echo """
Expression Calculator - Evaluate mathematical expressions

Usage:
  math-calc [options] [expressions...]

Options:
  -h, --help          Show this help
  -p, --precision INT Set output precision (default: 6)
  -v, --variable NAME=VALUE  Set a variable
  -c, --clear-vars    Clear all variables

Examples:
  math-calc --help
  math-calc "2 + 3 * 4"
  math-calc -p 2 "sin(pi/2)"
  math-calc -v x=5 "x^2 + 1"
  """

proc tokenize(expr: string): seq[string] =
  var tokens: seq[string] = @[]
  var i = 0
  while i < expr.len:
    if expr[i] in Whitespace:
      i += 1
      continue
    if expr[i] in {'0'..'9', '.'}:
      var num = ""
      while i < expr.len and expr[i] in {'0'..'9', '.'}:
        num.add(expr[i])
        i += 1
      tokens.add(num)
    elif expr[i] in {'a'..'z', 'A'..'Z'}:
      var ident = ""
      while i < expr.len and expr[i] in {'a'..'z', 'A'..'Z', '_'}:
        ident.add(expr[i])
        i += 1
      tokens.add(ident)
    elif expr[i] in {'+', '-', '*', '/', '^', '(', ')'}:
      tokens.add($expr[i])
      i += 1
    else:
      raise newException(CalcError, fmt"Invalid character: {expr[i]}")
  return tokens

proc parseExpr(tokens: var seq[string], index: var int): float
proc parseTerm(tokens: var seq[string], index: var int): float
proc parseFactor(tokens: var seq[string], index: var int): float
proc parsePower(tokens: var seq[string], index: var int): float
proc parsePrimary(tokens: var seq[string], index: var int): float

proc parseExpr(tokens: var seq[string], index: var int): float =
  result = parseTerm(tokens, index)
  while index < tokens.len and tokens[index] in ["+", "-"]:
    let op = tokens[index]
    index += 1
    let right = parseTerm(tokens, index)
    if op == "+":
      result += right
    else:
      result -= right

proc parseTerm(tokens: var seq[string], index: var int): float =
  result = parseFactor(tokens, index)
  while index < tokens.len and tokens[index] in ["*", "/"]:
    let op = tokens[index]
    index += 1
    let right = parseFactor(tokens, index)
    if op == "*":
      result *= right
    else:
      if right == 0:
        raise newException(CalcError, "Division by zero")
      result /= right

proc parseFactor(tokens: var seq[string], index: var int): float =
  result = parsePower(tokens, index)
  while index < tokens.len and tokens[index] == "^":
    index += 1
    let right = parsePower(tokens, index)
    result = pow(result, right)

proc parsePower(tokens: var seq[string], index: var int): float =
  if tokens[index] == "(":
    index += 1
    result = parseExpr(tokens, index)
    if index >= tokens.len or tokens[index] != ")":
      raise newException(CalcError, "Mismatched parentheses")
    index += 1
  else:
    result = parsePrimary(tokens, index)

proc parsePrimary(tokens: var seq[string], index: var int): float =
  let token = tokens[index]
  index += 1
  if token =~ re"^\d+(\.\d+)?$":
    try:
      return parseFloat(token)
    except ValueError:
      raise newException(CalcError, fmt"Invalid number: {token}")
  elif token in ["sin", "cos", "tan", "log", "ln", "exp", "sqrt", "abs"]:
    if index >= tokens.len or tokens[index] != "(":
      raise newException(CalcError, fmt"Expected '(' after {token}")
    index += 1
    let arg = parseExpr(tokens, index)
    if index >= tokens.len or tokens[index] != ")":
      raise newException(CalcError, "Mismatched parentheses")
    index += 1
    case token
    of "sin": return sin(arg)
    of "cos": return cos(arg)
    of "tan": return tan(arg)
    of "log": return log10(arg)
    of "ln": return ln(arg)
    of "exp": return exp(arg)
    of "sqrt": return sqrt(arg)
    of "abs": return abs(arg)
  elif token == "pi":
    return PI
  elif token == "e":
    return E
  else:
    if variables.hasKey(token):
      return variables[token]
    else:
      raise newException(CalcError, fmt"Unknown variable or function: {token}")

proc evaluate(expr: string): float =
  var tokens = tokenize(expr)
  var index = 0
  if tokens.len == 0:
    raise newException(CalcError, "Empty expression")
  result = parseExpr(tokens, index)
  if index < tokens.len:
    raise newException(CalcError, fmt"Unexpected token: {tokens[index]}")

proc loadHistory() =
  if fileExists("history.txt"):
    try:
      history = readFile("history.txt").splitLines().filterIt(it.len > 0)
    except:
      history = @[]

proc saveHistory() =
  try:
    writeFile("history.txt", history.join("\n") & "\n")
  except:
    discard

proc main() =
  loadHistory()
  var expressions: seq[string] = @[]
  var clearVars = false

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
      of "p", "precision":
        try:
          precision = parseInt(val)
        except ValueError:
          echo "Invalid precision value"
          quit(1)
      of "v", "variable":
        let parts = val.split('=')
        if parts.len != 2:
          echo "Invalid variable format: NAME=VALUE"
          quit(1)
        try:
          variables[parts[0]] = parseFloat(parts[1])
        except ValueError:
          echo "Invalid variable value"
          quit(1)
      of "c", "clear-vars":
        clearVars = true
    of cmdArgument:
      expressions.add(key)

  if clearVars:
    variables.clear()

  if expressions.len > 0:
    # Evaluate each expression
    for expr in expressions:
      try:
        let result = evaluate(expr)
        let output = fmt"{expr} = {formatFloat(result, ffDecimal, precision)}"
        echo output
        history.add(output)
      except CalcError as e:
        setForegroundColor(fgRed)
        echo fmt"Error: {e.msg}"
        resetAttributes()
        quit(1)
      except Exception as e:
        setForegroundColor(fgRed)
        echo fmt"Unexpected error: {e.msg}"
        resetAttributes()
        quit(1)
  else:
    # Interactive mode
    echo "Expression Calculator (type 'quit' or 'exit' to exit, 'history' to show history, 'vars' to show variables)"
    while true:
      write(stdout, "> ")
      let line = readLine(stdin)
      let expr = line.strip()
      if expr in ["quit", "exit"]:
        break
      elif expr == "history":
        for h in history:
          echo h
        continue
      elif expr == "vars":
        if variables.len == 0:
          echo "No variables defined"
        else:
          for k, v in variables:
            echo fmt"{k} = {v}"
        continue
      elif expr.len == 0:
        continue
      try:
        let result = evaluate(expr)
        let output = fmt"{expr} = {formatFloat(result, ffDecimal, precision)}"
        echo output
        history.add(output)
      except CalcError as e:
        setForegroundColor(fgRed)
        echo fmt"Error: {e.msg}"
        resetAttributes()
      except Exception as e:
        setForegroundColor(fgRed)
        echo fmt"Unexpected error: {e.msg}"
        resetAttributes()

  saveHistory()

when isMainModule:
  main()