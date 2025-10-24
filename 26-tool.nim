# UUID Generator
# Generate UUIDs in various formats
#
# Usage:
#   nim c -d:release gen-uuid.nim
#   ./gen-uuid [options]

import parseopt, os, strutils, strformat, times, uuids, terminal, random

proc showHelp() =
  echo """
UUID Generator - Generate UUIDs in various formats

Usage:
  gen-uuid [options]

Options:
  -h, --help       Show this help
  -v, --version 1|4|5  UUID version (default 4)
  -n, --number <int>   Number of UUIDs to generate (default 1)
  -b, --benchmark <int> Benchmark: generate <int> UUIDs and show time
  -V, --validate <uuid> Validate the given UUID
  -d, --decode <uuid>   Decode info from UUID
  -ns, --namespace dns|url|oid|x500  Namespace for v5 (default dns)
  -na, --name <string>  Name for v5 (default empty)
  --node <string>       Node for v1 (default random)

Examples:
  gen-uuid
  gen-uuid -v 1 -n 5
  gen-uuid -b 1000
  gen-uuid -V "550e8400-e29b-41d4-a716-446655440000"
  """

proc randomNode(): string =
  randomize()
  var s = ""
  for i in 0..5:
    if i > 0: s.add(':')
    s.add(fmt"{rand(255):02x}")
  s

proc main() =
  var
    version = 4
    number = 1
    benchmark = 0
    validate = ""
    decode = ""
    ns = "dns"
    name = ""
    node = ""

  var p = initOptParser()

  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "v", "version":
        try:
          version = parseInt(val)
          if version notin [1,4,5]:
            raise newException(ValueError, "")
        except:
          echo "Invalid version: " & val
          quit(1)
      of "n", "number":
        try:
          number = parseInt(val)
        except:
          echo "Invalid number: " & val
          quit(1)
      of "b", "benchmark":
        try:
          benchmark = parseInt(val)
        except:
          echo "Invalid benchmark number: " & val
          quit(1)
      of "V", "validate":
        validate = val
      of "d", "decode":
        decode = val
      of "ns", "namespace":
        ns = val
        if ns notin ["dns","url","oid","x500"]:
          echo "Invalid namespace: " & ns
          quit(1)
      of "na", "name":
        name = val
      of "node":
        node = val
    of cmdArgument:
      discard

  if benchmark > 0:
    let start = cpuTime()
    for i in 1..benchmark:
      discard generateUUIDv4()
    let elapsed = cpuTime() - start
    setForegroundColor(fgGreen)
    echo fmt"Benchmark: Generated {benchmark} UUIDs in {elapsed:.3f}s"
    resetAttributes()
  elif validate != "":
    try:
      discard parseUUID(validate)
      setForegroundColor(fgGreen)
      echo "Valid UUID"
    except:
      setForegroundColor(fgRed)
      echo "Invalid UUID"
    resetAttributes()
  elif decode != "":
    try:
      let u = parseUUID(decode)
      setForegroundColor(fgBlue)
      echo fmt"UUID: {u}"
      echo fmt"Version: {u.version}"
      echo fmt"Variant: {u.variant}"
    except:
      setForegroundColor(fgRed)
      echo "Invalid UUID"
    resetAttributes()
  else:
    let nsUUID = case ns
      of "dns": uuidNamespaceDns
      of "url": uuidNamespaceUrl
      of "oid": uuidNamespaceOid
      of "x500": uuidNamespaceX500
      else: uuidNamespaceDns
    for i in 1..number:
      let uuid = case version
        of 1:
          let n = if node == "": randomNode() else: node
          generateUUIDv1(n)
        of 4:
          generateUUIDv4()
        of 5:
          generateUUIDv5(nsUUID, name)
        else:
          generateUUIDv4()
      setForegroundColor(fgYellow)
      echo uuid
      resetAttributes()

when isMainModule:
  main()