# HTTP Client
# Full-featured HTTP client
#
# Usage:
#   nim c -d:release net-curl.nim
#   ./net-curl [options]

import parseopt, os, strutils, strformat, httpclient, base64, json, terminal, uri

proc showHelp() =
  echo """
HTTP Client - Full-featured HTTP client

Usage:
  net-curl [options] <url>

Options:
  -h, --help             Show this help
  -X, --method METHOD    HTTP method (default: GET)
  -H, --header HEADER    Add header (e.g., "Content-Type: application/json")
  -u, --auth AUTH        Basic auth (username:password)
  -d, --data DATA        Request body data
  --json DATA            JSON request body (sets Content-Type)
  -f, --file FILE        Send file as body
  -o, --output FILE      Save response to file
  -i, --include          Include response headers in output
  -v, --verbose          Verbose output

Examples:
  net-curl https://httpbin.org/get
  net-curl -X POST -d "key=value" https://httpbin.org/post
  net-curl --json '{"key": "value"}' -X POST https://httpbin.org/post
  net-curl -o response.json https://httpbin.org/json
  """

proc main() =
  # Parse command line arguments
  var p = initOptParser()
  var url = ""
  var method = "GET"
  var headers: seq[string]
  var auth = ""
  var data = ""
  var file = ""
  var isJson = false
  var output = ""
  var includeHeaders = false
  var verbose = false

  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "X", "method":
        method = val
      of "H", "header":
        headers.add(val)
      of "u", "auth":
        auth = val
      of "d", "data":
        data = val
      of "json":
        data = val
        isJson = true
      of "f", "file":
        file = val
      of "o", "output":
        output = val
      of "i", "include":
        includeHeaders = true
      of "v", "verbose":
        verbose = true
    of cmdArgument:
      url = key

  if url == "":
    stderr.styledWrite(fgRed, "Error: URL is required\n")
    showHelp()
    quit(1)

  let client = newHttpClient()

  if auth != "":
    let enc = encode(auth)
    client.headers.add("Authorization", "Basic " & enc)

  for h in headers:
    let parts = h.split(": ", 1)
    if parts.len == 2:
      client.headers.add(parts[0], parts[1])

  var body = ""
  if file != "":
    if data != "" or isJson:
      stderr.styledWrite(fgRed, "Error: Cannot specify both data/file and json\n")
      quit(1)
    try:
      body = readFile(file)
    except Exception as e:
      stderr.styledWrite(fgRed, "Error reading file: ", e.msg, "\n")
      quit(1)
  elif data != "":
    body = data
    if isJson:
      client.headers.add("Content-Type", "application/json")

  if verbose:
    echo fmt"Request: {method} {url}"
    if body != "":
      echo fmt"Body: {body}"

  try:
    var resp: Response
    if body != "":
      resp = client.request(url, method, body)
    else:
      resp = client.request(url, method)

    if includeHeaders or verbose:
      stdout.styledWrite(fgGreen, "Status: ", $resp.status, "\n")
      for h in resp.headers:
        stdout.styledWrite(fgBlue, h[0], ": ", h[1], "\n")

    if output != "":
      writeFile(output, resp.body)
      if not includeHeaders and not verbose:
        echo fmt"Response saved to {output}"
    else:
      if not includeHeaders and not verbose:
        echo resp.body

  except Exception as e:
    stderr.styledWrite(fgRed, "Error: ", e.msg, "\n")
    quit(1)

when isMainModule:
  main()