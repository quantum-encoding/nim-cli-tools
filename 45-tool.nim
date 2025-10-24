# Matrix Calculator
# Matrix operations
#
# Usage:
#   nim c -d:release math-matrix.nim
#   ./math-matrix [options]

import parseopt, os, strutils, strformat, terminal, math

type Matrix = seq[seq[float]]

proc parseMatrix(s: string): Matrix =
  let rows = s.split(';')
  result = @[]
  for row in rows:
    let elems = row.strip.splitWhitespace
    if elems.len == 0: continue
    result.add(elems.mapIt(parseFloat(it)))
  if result.len == 0 or result.anyIt(it.len != result[0].len):
    raise newException(ValueError, "Invalid matrix format")

proc matrixToString(m: Matrix): string =
  result = ""
  for row in m:
    result &= row.mapIt(fmt"{it:.6f}").join(" ") & "\n"

proc add(a, b: Matrix): Matrix =
  if a.len != b.len or a[0].len != b[0].len:
    raise newException(ValueError, "Matrices must have the same dimensions")
  result = @[]
  for i in 0..<a.len:
    result.add(@[])
    for j in 0..<a[0].len:
      result[i].add(a[i][j] + b[i][j])

proc multiply(a, b: Matrix): Matrix =
  if a[0].len != b.len:
    raise newException(ValueError, "Incompatible dimensions for multiplication")
  let m = a.len
  let n = b[0].len
  let p = a[0].len
  result = newSeqWith(m, newSeq[float](n))
  for i in 0..<m:
    for j in 0..<n:
      for k in 0..<p:
        result[i][j] += a[i][k] * b[k][j]

proc transpose(m: Matrix): Matrix =
  let rows = m[0].len
  let cols = m.len
  result = newSeqWith(rows, newSeq[float](cols))
  for i in 0..<rows:
    for j in 0..<cols:
      result[i][j] = m[j][i]

proc det(m: Matrix): float =
  let n = m.len
  if n != m[0].len:
    raise newException(ValueError, "Matrix must be square")
  if n == 1:
    return m[0][0]
  if n == 2:
    return m[0][0] * m[1][1] - m[0][1] * m[1][0]
  result = 0.0
  for i in 0..<n:
    var sub = newSeq[seq[float]](n-1)
    for j in 1..<n:
      sub[j-1] = m[j][0..<i] & m[j][i+1..<n]
    let sign = if i mod 2 == 0: 1.0 else: -1.0
    result += sign * m[0][i] * det(sub)

proc inverse(m: Matrix): Matrix =
  let n = m.len
  if n != m[0].len:
    raise newException(ValueError, "Matrix must be square")
  var aug = newSeq[seq[float]](n)
  for i in 0..<n:
    aug[i] = m[i] & newSeqWith(n, 0.0)
    aug[i][n + i] = 1.0
  # Gaussian elimination
  for p in 0..<n:
    # Find pivot
    var maxRow = p
    for i in p+1..<n:
      if abs(aug[i][p]) > abs(aug[maxRow][p]):
        maxRow = i
    swap(aug[p], aug[maxRow])
    if abs(aug[p][p]) < 1e-10:
      raise newException(ValueError, "Matrix is singular")
    # Eliminate
    for i in 0..<n:
      if i != p:
        let alpha = aug[i][p] / aug[p][p]
        for j in 0..<2*n:
          aug[i][j] -= alpha * aug[p][j]
    # Normalize pivot row
    let pivot = aug[p][p]
    for j in 0..<2*n:
      aug[p][j] /= pivot
  # Extract inverse
  result = newSeqWith(n, newSeq[float](n))
  for i in 0..<n:
    for j in 0..<n:
      result[i][j] = aug[i][n + j]

proc eigenvalues(m: Matrix): seq[float] =
  let n = m.len
  if n != m[0].len:
    raise newException(ValueError, "Matrix must be square")
  if n == 2:
    let trace = m[0][0] + m[1][1]
    let d = det(m)
    let disc = trace*trace - 4*d
    if disc < 0:
      raise newException(ValueError, "Complex eigenvalues not supported")
    let sqrtD = sqrt(disc)
    result = @[(trace + sqrtD)/2, (trace - sqrtD)/2]
  else:
    raise newException(ValueError, "Eigenvalues only implemented for 2x2 matrices")

proc showHelp() =
  echo fgGreen & """
Matrix Calculator - Matrix operations

Usage:
  math-matrix <operation> <matrix1> [matrix2]

Operations:
  add       Add two matrices
  multiply  Multiply two matrices
  transpose Transpose a matrix
  det       Determinant of a matrix
  inverse   Inverse of a matrix
  eigen     Eigenvalues of a matrix

Matrix format: "1 2; 3 4" (semicolon separates rows, spaces separate elements)

Options:
  -h, --help  Show this help

Examples:
  math-matrix add "1 2; 3 4" "5 6; 7 8"
  math-matrix transpose "1 2 3; 4 5 6"
  math-matrix det "1 2; 3 4"
  """ & fgDefault

proc main() =
  try:
    var operation = ""
    var matrices: seq[string] = @[]
    var p = initOptParser()
    for kind, key, val in p.getopt():
      case kind
      of cmdEnd: break
      of cmdShortOption, cmdLongOption:
        case key
        of "h", "help":
          showHelp()
          quit(0)
      of cmdArgument:
        if operation == "":
          operation = key
        else:
          matrices.add(key)
    if operation == "":
      showHelp()
      quit(1)
    case operation
    of "add", "multiply":
      if matrices.len != 2:
        echo fgRed & "Operation requires exactly two matrices" & fgDefault
        quit(1)
      let a = parseMatrix(matrices[0])
      let b = parseMatrix(matrices[1])
      let res = if operation == "add": add(a, b) else: multiply(a, b)
      echo fgGreen & "Result:" & fgDefault
      echo matrixToString(res)
    of "transpose":
      if matrices.len != 1:
        echo fgRed & "Operation requires exactly one matrix" & fgDefault
        quit(1)
      let m = parseMatrix(matrices[0])
      let res = transpose(m)
      echo fgGreen & "Result:" & fgDefault
      echo matrixToString(res)
    of "det":
      if matrices.len != 1:
        echo fgRed & "Operation requires exactly one matrix" & fgDefault
        quit(1)
      let m = parseMatrix(matrices[0])
      let res = det(m)
      echo fgGreen & fmt"Determinant: {res:.6f}" & fgDefault
    of "inverse":
      if matrices.len != 1:
        echo fgRed & "Operation requires exactly one matrix" & fgDefault
        quit(1)
      let m = parseMatrix(matrices[0])
      let res = inverse(m)
      echo fgGreen & "Inverse:" & fgDefault
      echo matrixToString(res)
    of "eigen":
      if matrices.len != 1:
        echo fgRed & "Operation requires exactly one matrix" & fgDefault
        quit(1)
      let m = parseMatrix(matrices[0])
      let res = eigenvalues(m)
      echo fgGreen & "Eigenvalues:" & fgDefault
      for e in res:
        echo fmt"{e:.6f}"
    else:
      echo fgRed & "Unknown operation: " & operation & fgDefault
      showHelp()
      quit(1)
  except:
    echo fgRed & "Error: " & getCurrentExceptionMsg() & fgDefault
    quit(1)

when isMainModule:
  main()