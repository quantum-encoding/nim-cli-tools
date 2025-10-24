```nim
# JSON Diff
# Compare JSON structures
#
# Usage:
#   nim c -d:release json-diff.nim
#   ./json-diff [options]

import parseopt, os, strutils, strformat, json, terminal, sequtils

type
  DiffKind = enum dkAdd, dkRemove, dkChange
  Diff = object
    path: string
    kind: DiffKind
    oldVal: JsonNode
    newVal: JsonNode

proc pathToJsonPatch(path: string): string =
  if path == "": return "/"
  var parts: seq[string]
  var i = 0
  while i < path.len:
    if path[i] == '.':
      i += 1
    elif path[i] == '[':
      let start = i
      i = path.find(']', start) + 1
      parts.add path[start+1 .. i-2]
    else:
      let start = i
      while i < path.len and path[i] notin {'.', '['}:
        i += 1
      parts.add path[start ..< i]
  return "/" & parts.join("/")

proc deepDiff(a, b: JsonNode, path: string): seq[Diff] =
  if a.kind != b.kind:
    return @[Diff(path: path, kind: dkChange, oldVal: a, newVal: b)]
  case a.kind
  of JObject:
    var diffs: seq[Diff]
    for key in a.fields.keys:
      let p = if path == "": key else: path & "." & key
      if not b.fields.hasKey(key):
        diffs.add Diff(path: p, kind: dkRemove, oldVal: a[key], newVal: nil)
      else:
        diffs.add deepDiff(a[key], b[key], p)
    for key in b.fields.keys:
      let p = if path == "": key else: path & "." & key
      if not a.fields.hasKey(key):
        diffs.add Diff(path: p, kind: dkAdd, oldVal: nil, newVal: b[key])
    return diffs
  of JArray:
    var diffs: seq[Diff]
    for i in 0..<max(a.elems.len, b.elems.len):
      let p = if path == "": $i else: path & "[" & $i & "]"
      if i >= a.elems.len:
        diffs.add Diff(path: p, kind: dkAdd, oldVal: nil, newVal: b[i])
      elif i >= b.elems.len:
        diffs.add Diff(path: p, kind: dkRemove, oldVal: a[i], newVal: nil)
      else:
        diffs.add deepDiff(a[i], b[i], p)
    return diffs
  else:
    if a != b:
      return @[Diff(path: path, kind: dkChange, oldVal: a, newVal: b)]
    return @[]

proc showHelp() =
  echo """
JSON Diff - Compare JSON structures

Usage:
  json-diff [options] <file1.json> <file2.json>

Options:
  -h, --help       Show this help
  -p, --patch      Output JSON patch
  --no-color       Disable colors

Examples:
  json-diff file1.json file2.json
  json-diff -p file1.json file2.json
  """

proc main() =
  var useColor = isatty(stdout)
  var patchMode = false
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
      of "p", "patch":
        patchMode = true
      of "no-color":
        useColor = false
    of cmdArgument:
      files.add key
  if files.len != 2:
    echo "Error: need exactly two JSON files"
    quit(1)
  var j1, j2: JsonNode
  try:
    j1 = parseJson(readFile(files[0]))
    j2 = parseJson(readFile(files[1]))
  except:
    echo "Error parsing JSON files"
    quit(1)
  let diffs = deepDiff(j1, j2)
  var adds, rems, chgs = 0
  for d in diffs:
    case d.kind
    of dkAdd: inc adds
    of dkRemove: inc rems
    of dkChange: inc chgs
  if patchMode:
    var patch = newJArray()
    for d in diffs:
      var op: JsonNode
      case d.kind
      of dkAdd:
        op = %*{"op": "add", "path": pathToJsonPatch(d.path), "value": d.newVal}
      of dkRemove:
        op = %*{"op": "remove", "path": pathToJsonPatch(d.path)}
      of dkChange:
        op = %*{"op": "replace", "path": pathToJsonPatch(d.path), "value": d.newVal}
      patch.add op
    echo patch.pretty
  else:
    echo fmt"Stats: {adds} additions, {rems} removals, {chgs} changes"
    for d in diffs:
      let pathStr = if d.path == "": "root" else: d.path
      case d.kind
      of dkAdd:
        echo (if useColor: ansiForegroundColorCode(fgGreen) else: "") & fmt"Added at {pathStr}: {d.newVal.pretty}" & (if useColor: ansiResetCode else: "")
      of dkRemove:
        echo (if useColor: ansiForegroundColorCode(fgRed) else: "") & fmt"Removed at {pathStr}: {d.oldVal.pretty}" & (if useColor: ansiResetCode else: "")
      of dkChange:
        echo (if useColor: ansiForegroundColorCode(fgYellow) else: "") & fmt"Changed at {pathStr}:" & (if useColor: ansiResetCode else: "")
        echo fmt"  Old: {d.oldVal.pretty}"
        echo fmt"  New: {d.newVal.pretty}"

when isMainModule:
  main()
```