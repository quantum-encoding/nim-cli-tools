# ASCII Graph Plotter
# Plot mathematical functions
#
# Usage:
#   nim c -d:release math-graph.nim
#   ./math-graph [options]

import parseopt, os, strutils, strformat, math

type
  TokenType = enum tkNumber, tkIdent, tkPlus, tkMinus, tkMul, tkDiv, tkPow, tkLParen, tkRParen, tkEOF
  Token = object
    kind: TokenType
    value: string
  Lexer = object
    input: string
    pos: int
  ExprKind = enum ekNumber, ekVar, ekBinOp, ekFunc
  Expr = ref object
    case kind: ExprKind
    of ekNumber: value: float
    of ekVar: name: string
    of ekBinOp: op: char, left, right: Expr
    of ekFunc: fname: string, arg: Expr

proc initLexer(input: string): Lexer = Lexer(input: input, pos: 0)

proc peek(lexer: Lexer): char = if lexer.pos < lexer.input.len: lexer.input[lexer.pos] else: '\0'

proc advance(lexer: var Lexer) = lexer.pos += 1

proc skipWhitespace(lexer: var Lexer) =
  while lexer.peek.isSpaceAscii: lexer.advance()

proc readNumber(lexer: var Lexer): string =
  var s = ""
  while lexer.peek in '0'..'9' or lexer.peek == '.':
    s.add lexer.peek
    lexer.advance()
  s

proc readIdent(lexer: var Lexer): string =
  var s = ""
  while lexer.peek.isAlphaAscii or lexer.peek == '_':
    s.add lexer.peek
    lexer.advance()
  s

proc nextToken(lexer: var Lexer): Token =
  skipWhitespace(lexer)
  let c = lexer.peek
  if c == '\0': return Token(kind: tkEOF)
  elif c in '0'..'9' or c == '.':
    let val = lexer.readNumber
    return Token(kind: tkNumber, value: val)
  elif c.isAlphaAscii:
    let val = lexer.readIdent
    return Token(kind: tkIdent, value: val)
  elif c == '+':
    lexer.advance()
    return Token(kind: tkPlus)
  elif c == '-':
    lexer.advance()
    return Token(kind: tkMinus)
  elif c == '*':
    lexer.advance()
    return Token(kind: tkMul)
  elif c == '/':
    lexer.advance()
    return Token(kind: tkDiv)
  elif c == '^':
    lexer.advance()
    return Token(kind: tkPow)
  elif c == '(':
    lexer.advance()
    return Token(kind: tkLParen)
  elif c == ')':
    lexer.advance()
    return Token(kind: tkRParen)
  else:
    raise newException(ValueError, "Invalid character: " & $c)

var currentToken: Token

proc expr(lexer: var Lexer): Expr
proc term(lexer: var Lexer): Expr
proc factor(lexer: var Lexer): Expr
proc power(lexer: var Lexer): Expr

proc parse(input: string): Expr =
  var lexer = initLexer(input)
  currentToken = lexer.nextToken()
  result = expr(lexer)
  if currentToken.kind != tkEOF:
    raise newException(ValueError, "Unexpected token")

proc expr(lexer: var Lexer): Expr =
  result = term(lexer)
  while currentToken.kind in {tkPlus, tkMinus}:
    let op = if currentToken.kind == tkPlus: '+' else: '-'
    currentToken = lexer.nextToken()
    let right = term(lexer)
    result = Expr(kind: ekBinOp, op: op, left: result, right: right)

proc term(lexer: var Lexer): Expr =
  result = factor(lexer)
  while currentToken.kind in {tkMul, tkDiv}:
    let op = if currentToken.kind == tkMul: '*' else: '/'
    currentToken = lexer.nextToken()
    let right = factor(lexer)
    result = Expr(kind: ekBinOp, op: op, left: result, right: right)

proc factor(lexer: var Lexer): Expr =
  result = power(lexer)
  if currentToken.kind == tkPow:
    currentToken = lexer.nextToken()
    let right = factor(lexer)
    result = Expr(kind: ekBinOp, op: '^', left: result, right: right)

proc power(lexer: var Lexer): Expr =
  if currentToken.kind == tkMinus:
    currentToken = lexer.nextToken()
    result = Expr(kind: ekBinOp, op: '-', left: Expr(kind: ekNumber, value: 0.0), right: power(lexer))
  elif currentToken.kind == tkNumber:
    result = Expr(kind: ekNumber, value: parseFloat(currentToken.value))
    currentToken = lexer.nextToken()
  elif currentToken.kind == tkIdent:
    let name = currentToken.value
    currentToken = lexer.nextToken()
    if currentToken.kind == tkLParen:
      currentToken = lexer.nextToken()
      let arg = expr(lexer)
      if currentToken.kind != tkRParen:
        raise newException(ValueError, "Expected )")
      currentToken = lexer.nextToken()
      result = Expr(kind: ekFunc, fname: name, arg: arg)
    else:
      result = Expr(kind: ekVar, name: name)
  elif currentToken.kind == tkLParen:
    currentToken = lexer.nextToken()
    result = expr(lexer)
    if currentToken.kind != tkRParen:
      raise newException(ValueError, "Expected )")
    currentToken = lexer.nextToken()
  else:
    raise newException(ValueError, "Unexpected token")

proc eval(e: Expr, x: float): float =
  case e.kind
  of ekNumber: e.value
  of ekVar:
    if e.name == "x": x
    else: raise newException(ValueError, "Unknown variable: " & e.name)
  of ekBinOp:
    let left = eval(e.left, x)
    let right = eval(e.right, x)
    case e.op
    of '+': left + right
    of '-': left - right
    of '*': left * right
    of '/': left / right
    of '^': pow(left, right)
    else: raise newException(ValueError, "Unknown op")
  of ekFunc:
    let arg = eval(e.arg, x)
    case e.fname
    of "sin": sin(arg)
    of "cos": cos(arg)
    of "tan": tan(arg)
    of "exp": exp(arg)
    of "log": ln(arg)
    of "sqrt": sqrt(arg)
    else: raise newException(ValueError, "Unknown function: " & e.fname)

proc showHelp() =
  echo """
ASCII Graph Plotter - Plot mathematical functions

Usage:
  math-graph -f <function> [-f <function> ...] [-r <min>:<max>] [-o <output>]

Options:
  -h, --help       Show this help
  -f, --function   Function to plot (e.g., sin(x), x^2)
  -r, --range      X range (default -10:10)
  -o, --output     Export to file

Examples:
  math-graph -f "sin(x)" -f "cos(x)"
  math-graph -f "x^2" -r -5:5 -o plot.txt
  """

proc plot(exprs: seq[Expr], xmin, xmax: float, outputFile: string) =
  const width = 80
  const height = 24
  let npoints = width
  let dx = (xmax - xmin) / float(npoints - 1)
  var ymin = Inf
  var ymax = NegInf
  for f in exprs:
    for i in 0..<npoints:
      let x = xmin + float(i) * dx
      try:
        let y = eval(f, x)
        if not y.isNaN and y != Inf and y != NegInf:
          if y < ymin: ymin = y
          if y > ymax: ymax = y
      except:
        discard
  if ymin >= ymax:
    ymin = -1
    ymax = 1
  let yrange = ymax - ymin
  if yrange == 0:
    ymin -= 1
    ymax += 1
  let dy = (ymax - ymin) / float(height - 1)
  var grid = newSeq[seq[char]](height)
  for i in 0..<height:
    grid[i] = newSeq[char](width)
    for j in 0..<width:
      grid[i][j] = ' '
  let symbols = ['*', '+', 'x', 'o', '■', '□']
  for fi, f in exprs:
    let symbol = symbols[fi mod symbols.len]
    for i in 0..<npoints:
      let x = xmin + float(i) * dx
      try:
        let y = eval(f, x)
        if y.isNaN or y == Inf or y == NegInf: continue
        let row = int(round((ymax - y) / dy))
        if row >= 0 and row < height:
          grid[row][i] = symbol
      except:
        discard
  # draw axis
  let xaxis = int(round((ymax - 0) / dy))
  if xaxis >= 0 and xaxis < height:
    for j in 0..<width:
      if grid[xaxis][j] == ' ':
        grid[xaxis][j] = '-'
  let yaxis = int(round((0 - xmin) / dx))
  if yaxis >= 0 and yaxis < width:
    for i in 0..<height:
      if grid[i][yaxis] == ' ':
        grid[i][yaxis] = '|'
  # output
  var output = ""
  for row in grid:
    for c in row:
      output.add c
    output.add '\n'
  if outputFile != "":
    writeFile(outputFile, output)
  else:
    output = output.replace("*", "\e[31m*\e[0m")
    output = output.replace("+", "\e[32m+\e[0m")
    output = output.replace("x", "\e[33mx\e[0m")
    output = output.replace("o", "\e[34mo\e[0m")
    output = output.replace("■", "\e[35m■\e[0m")
    output = output.replace("□", "\e[36m□\e[0m")
    echo output

proc main() =
  try:
    var functions: seq[string]
    var xmin = -10.0
    var xmax = 10.0
    var outputFile = ""
    var p = initOptParser()
    for kind, key, val in p.getopt():
      case kind
      of cmdEnd: break
      of cmdShortOption, cmdLongOption:
        case key
        of "h", "help":
          showHelp()
          quit(0)
        of "f", "function":
          functions.add val
        of "r", "range":
          let parts = val.split(':')
          if parts.len == 2:
            xmin = parseFloat(parts[0])
            xmax = parseFloat(parts[1])
        of "o", "output":
          outputFile = val
      of cmdArgument:
        discard
    if functions.len == 0:
      echo "No functions specified. Use -h for help."
      quit(1)
    var exprs: seq[Expr]
    for f in functions:
      exprs.add parse(f)
    plot(exprs, xmin, xmax, outputFile)
  except Exception as e:
    echo "Error: " & e.msg
    quit(1)

when isMainModule:
  main()