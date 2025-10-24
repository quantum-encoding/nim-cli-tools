# DNS Resolver
# Query DNS records
#
# Usage:
#   nim c -d:release net-dns.nim
#   ./net-dns [options]

import parseopt, os, strutils, strformat, json, tables, times, term, net, random

proc showHelp() =
  echo """
DNS Resolver - Query DNS records

Usage:
  net-dns [options] <domain>

Options:
  -h, --help                Show this help
  -d, --domain DOMAIN       Domain to query (required unless --reverse)
  -t, --type TYPE           Record type (A, AAAA, CNAME, MX, TXT, PTR, NS) (default: A)
  -s, --server SERVER       DNS server (can be repeated for multiple, default: 8.8.8.8)
  -r, --reverse             Perform reverse lookup (domain is IP)
  -c, --cache BOOL          Use cache (default: true)
  -j, --json                Output in JSON format
  -v, --verbose             Verbose output

Examples:
  net-dns --help
  net-dns -d example.com
  net-dns -d example.com -t MX
  net-dns -r -d 8.8.8.8
  net-dns -d example.com -s 1.1.1.1 -j
  """

type RecordType = enum
  rtA = 1, rtAAAA = 28, rtCNAME = 5, rtMX = 15, rtTXT = 16, rtPTR = 12, rtNS = 2

proc toInt(rt: RecordType): int = ord(rt)

proc encodeDomain(domain: string): string =
  var parts = domain.split('.')
  for p in parts:
    result.add(char(len(p)))
    result.add(p)
  result.add(char(0))

proc decodeDomain(data: string, start: int): (string, int) =
  var pos = start
  var labels: seq[string]
  while data[pos] != char(0):
    let length = int(data[pos])
    pos += 1
    labels.add(data[pos..pos+length-1])
    pos += length
  pos += 1
  (labels.join("."), pos)

proc buildQuery(domain: string, qtype: int): string =
  randomize()
  let id = rand(65535)
  var header = newString(12)
  header[0] = char(id shr 8)
  header[1] = char(id and 255)
  header[2] = char(1) # Recursion desired
  header[3] = char(0)
  header[4] = char(0)
  header[5] = char(1) # QDCOUNT
  header[6] = char(0)
  header[7] = char(0)
  header[8] = char(0)
  header[9] = char(0)
  header[10] = char(0)
  header[11] = char(0)
  let qname = encodeDomain(domain)
  var qtypeBytes = newString(2)
  qtypeBytes[0] = char(qtype shr 8)
  qtypeBytes[1] = char(qtype and 255)
  let qclass = "\0\1"
  result = header & qname & qtypeBytes & qclass

proc queryDNS(server: string, query: string): string =
  var sock = newSocket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
  defer: sock.close()
  let addr = (server, Port(53))
  sock.sendTo(addr, query)
  var resp = newString(4096)
  let n = sock.recv(resp, 4096)
  if n <= 0:
    raise newException(ValueError, "No response")
  resp[0..n-1]

proc parseResponse(resp: string): seq[string] =
  if len(resp) < 12:
    return @[]
  let ancount = (int(resp[6]) shl 8) or int(resp[7])
  var pos = 12
  # Skip question
  let (_, pos2) = decodeDomain(resp, pos)
  pos = pos2 + 4 # qtype qclass
  for i in 0..<ancount:
    if pos + 12 > len(resp):
      break
    let (name, p) = decodeDomain(resp, pos)
    pos = p
    let rtype = (int(resp[pos]) shl 8) or int(resp[pos+1])
    pos += 2
    let rclass = (int(resp[pos]) shl 8) or int(resp[pos+1])
    pos += 2
    pos += 4 # TTL
    let rdlength = (int(resp[pos]) shl 8) or int(resp[pos+1])
    pos += 2
    if pos + rdlength > len(resp):
      break
    let rdata = resp[pos..pos+rdlength-1]
    pos += rdlength
    var record: string
    if rtype == 1: # A
      if len(rdata) >= 4:
        record = fmt"{int(rdata[0])}.{int(rdata[1])}.{int(rdata[2])}.{int(rdata[3])}"
    elif rtype == 28: # AAAA
      if len(rdata) >= 16:
        for j in 0..<8:
          let hi = int(rdata[j*2])
          let lo = int(rdata[j*2+1])
          record.add(fmt"{hi:02x}{lo:02x}")
          if j < 7: record.add(":")
    elif rtype == 5: # CNAME
      let (cname, _) = decodeDomain(rdata, 0)
      record = cname
    elif rtype == 15: # MX
      if len(rdata) >= 2:
        let pref = (int(rdata[0]) shl 8) or int(rdata[1])
        let (mx, _) = decodeDomain(rdata, 2)
        record = fmt"{pref} {mx}"
    elif rtype == 16: # TXT
      if len(rdata) > 0:
        record = rdata[1..^1]
    elif rtype == 12: # PTR
      let (ptr, _) = decodeDomain(rdata, 0)
      record = ptr
    elif rtype == 2: # NS
      let (ns, _) = decodeDomain(rdata, 0)
      record = ns
    if record != "":
      result.add(record)

proc toArpa(ip: string): string =
  if ip.contains('.'):
    let parts = ip.split('.')
    for p in parts.reversed:
      result.add(p & ".")
    result.add("in-addr.arpa")
  else:
    var ip6 = ip.replace(":", "").replace("::", "")
    while len(ip6) < 32:
      ip6.add('0')
    for i in countdown(len(ip6)-1, 0):
      result.add(ip6[i] & ".")
    result.add("ip6.arpa")

var cache: Table[string, (seq[string], Time)]

proc getCached(key: string): seq[string] =
  if cache.hasKey(key):
    let (rec, t) = cache[key]
    if getTime() - t < 300.seconds:
      return rec
    else:
      cache.del(key)
  @[]

proc setCache(key: string, rec: seq[string]) =
  cache[key] = (rec, getTime())

proc main() =
  var domain = ""
  var rtype = rtA
  var servers: seq[string] = @["8.8.8.8"]
  var reverse = false
  var useCache = true
  var jsonOutput = false
  var verbose = false

  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "d", "domain":
        domain = val
      of "t", "type":
        try:
          rtype = parseEnum[RecordType](val)
        except:
          echo termRed("Invalid record type: " & val)
          quit(1)
      of "s", "server":
        servers.add(val)
      of "r", "reverse":
        reverse = true
      of "c", "cache":
        useCache = parseBool(val)
      of "j", "json":
        jsonOutput = true
      of "v", "verbose":
        verbose = true
    of cmdArgument:
      if domain == "":
        domain = key

  if domain == "" and not reverse:
    echo termRed("Domain required unless --reverse")
    quit(1)

  if reverse:
    domain = toArpa(domain)
    rtype = rtPTR

  let cacheKey = domain & $rtype
  var records = if useCache: getCached(cacheKey) else: @[]

  if records.len == 0:
    for server in servers:
      if verbose:
        echo termYellow("Querying " & server & " for " & domain & " (" & $rtype & ")")
      try:
        let query = buildQuery(domain, toInt(rtype))
        let resp = queryDNS(server, query)
        records = parseResponse(resp)
        if records.len > 0:
          break
      except Exception as e:
        if verbose:
          echo termRed("Error with server " & server & ": " & e.msg)
        continue
    if records.len > 0 and useCache:
      setCache(cacheKey, records)

  if records.len == 0:
    echo termRed("No records found")
    quit(1)

  if jsonOutput:
    let j = %* {"domain": domain, "type": $rtype, "records": records}
    echo $j
  else:
    echo termGreen("Domain: ") & domain
    echo termGreen("Type: ") & $rtype
    for r in records:
      echo r

when isMainModule:
  try:
    main()
  except Exception as e:
    echo termRed("Error: " & e.msg)
    quit(1)