```nim
# WHOIS Lookup
# Query WHOIS information for domains
#
# Usage:
#   nim c -d:release net-whois.nim
#   ./net-whois [options]

import parseopt, os, strutils, strformat, net, json, terminal

const
  DEFAULT_DOMAIN_SERVER = "whois.iana.org"
  DEFAULT_IP_SERVER = "whois.arin.net"
  CACHE_FILE = "whois_cache.json"
  WHOIS_PORT = 43
  BUFFER_SIZE = 4096

type
  WhoisError = object of CatchableError

var cache: JsonNode

proc loadCache() =
  if fileExists(CACHE_FILE):
    try:
      cache = parseJson(readFile(CACHE_FILE))
    except JsonParsingError:
      cache = %*{}
  else:
    cache = %*{}

proc saveCache() =
  try:
    writeFile(CACHE_FILE, $cache)
  except IOError:
    discard  # silently fail on save

proc queryWhois(query: string, server: string, port: int = WHOIS_PORT): string =
  var sock: Socket
  try:
    sock = newSocket()
    sock.connect(server, Port(port))
    sock.send(query & "\r\n")
    var response = ""
    var buffer = newString(BUFFER_SIZE)
    var received = sock.recv(buffer, BUFFER_SIZE)
    while received > 0:
      response &= buffer[0..<received]
      received = sock.recv(buffer, BUFFER_SIZE)
    sock.close()
    result = response
  except:
    if sock != nil:
      sock.close()
    raise newException(WhoisError, fmt"Failed to query {server}: {getCurrentExceptionMsg()}")

proc queryWhoisCached(query: string, server: string): string =
  loadCache()
  if query in cache:
    return cache[query].getStr()
  else:
    let response = queryWhois(query, server)
    cache[query] = %response
    saveCache()
    return response

proc getWhoisServer(domain: string): string =
  try:
    let response = queryWhois(domain, DEFAULT_DOMAIN_SERVER)
    for line in response.splitLines():
      if line.toLower().startsWith("whois:"):
        let parts = line.split(":", 1)
        if parts.len == 2:
          return parts[1].strip()
    return DEFAULT_DOMAIN_SERVER
  except WhoisError:
    return DEFAULT_DOMAIN_SERVER

proc isIpAddress(s: string): bool =
  try:
    discard parseIpv4Address(s)
    return true
  except ValueError:
    try:
      discard parseIpv6Address(s)
      return true
    except ValueError:
      return false

proc parseWhois(response: string): seq[(string, string)] =
  var fields: seq[(string, string)]
  for line in response.splitLines():
    let parts = line.split(":", 1)
    if parts.len == 2 and parts[0].strip() != "":
      fields.add((parts[0].strip(), parts[1].strip()))
  return fields

proc showHelp() =
  echo """
WHOIS Lookup - Query WHOIS information for domains or IPs

Usage:
  net-whois [options]

Options:
  -d, --domain <domain>    Lookup domain (e.g., example.com)
  -i, --ip <ip>            Lookup IP address (e.g., 192.0.2.1)
  -s, --server <server>    Specify WHOIS server (optional)
  -c, --no-cache           Disable caching of results
  -p, --parse              Parse and format output (default)
  -r, --raw                Show raw WHOIS output
  -h, --help               Show this help

Examples:
  net-whois -d example.com
  net-whois -i 192.0.2.1
  net-whois -d example.com -s whois.verisign-grs.com
  net-whois -d example.com -r
  net-whois --help
"""

proc main() =
  var
    domain = ""
    ip = ""
    server = ""
    useCache = true
    parseOutput = true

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
      of "i", "ip":
        ip = val
      of "s", "server":
        server = val
      of "c", "no-cache":
        useCache = false
      of "p", "parse":
        parseOutput = true
      of "r", "raw":
        parseOutput = false
    of cmdArgument:
      discard

  if domain == "" and ip == "":
    styledWrite(stderr, fgRed, "Error: Must specify -d domain or -i ip\n")
    showHelp()
    quit(1)

  if domain != "" and ip != "":
    styledWrite(stderr, fgRed, "Error: Cannot specify both -d and -i\n")
    quit(1)

  var query: string
  var whoisServer: string

  if ip != "":
    query = ip
    whoisServer = if server == "": DEFAULT_IP_SERVER else: server
  else:
    query = domain
    whoisServer = if server == "": getWhoisServer(domain) else: server

  try:
    var response: string
    if useCache:
      response = queryWhoisCached(query, whoisServer)
    else:
      response = queryWhois(query, whoisServer)

    if parseOutput:
      let fields = parseWhois(response)
      if fields.len == 0:
        styledWrite(stdout, fgYellow, "No parsable fields found.\n")
      else:
        for (key, value) in fields:
          styledWrite(stdout, fgGreen, key, fgWhite, ": ", value, "\n")
    else:
      echo response
  except WhoisError as e:
    styledWrite(stderr, fgRed, "Error: ", e.msg, "\n")
    quit(1)

when isMainModule:
  main()
```