# HTTP GET Client
# Simple HTTP client for GET requests
#
# Usage:
#   nim c -d:release net-http-get.nim
#   ./net-http-get [options]

import parseopt, os, strutils, strformat, httpclient, terminal, times

proc showHelp() =
  echo """
HTTP GET Client - Simple HTTP client for GET requests

Usage:
  net-http-get [options] <url>

Options:
  -h, --help             Show this help
  -H, --header <header> Add header (can be used multiple times)
  -L, --location         Follow redirects
  -t, --timeout <secs>   Timeout in seconds (default: 10)
  -o, --output <file>    Save response body to file
  -v, --verbose          Verbose output

Examples:
  net-http-get --help
  net-http-get http://example.com
  net-http-get -H "User-Agent: MyApp" -o response.txt http://example.com
  """

proc main() =
  var headers: seq[string]
  var followRedirects = false
  var timeout = 10
  var outputFile = ""
  var verbose = false
  var url = ""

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
      of "H", "header":
        if val == "":
          styledWriteLine(stderr, fgRed, "Error: Header requires a value")
          quit(1)
        headers.add(val)
      of "L", "location":
        followRedirects = true
      of "t", "timeout":
        try:
          timeout = parseInt(val)
          if timeout <= 0:
            raise newException(ValueError, "")
        except:
          styledWriteLine(stderr, fgRed, fmt"Error: Invalid timeout value: {val}")
          quit(1)
      of "o", "output":
        if val == "":
          styledWriteLine(stderr, fgRed, "Error: Output requires a filename")
          quit(1)
        outputFile = val
      of "v", "verbose":
        verbose = true
    of cmdArgument:
      if url == "":
        url = key
      else:
        styledWriteLine(stderr, fgRed, fmt"Error: Unexpected argument: {key}")
        quit(1)

  if url == "":
    styledWriteLine(stderr, fgRed, "Error: URL is required")
    showHelp()
    quit(1)

  # Main logic
  try:
    let client = newHttpClient(timeout = initDuration(seconds = timeout))
    if followRedirects:
      client.redirects = true
    else:
      client.redirects = false

    for header in headers:
      let parts = header.split(": ", 1)
      if parts.len != 2:
        styledWriteLine(stderr, fgRed, fmt"Error: Invalid header format: {header}")
        quit(1)
      client.headers.add(parts[0], parts[1])

    if verbose:
      echo fmt"GET {url}"
      echo "Headers:"
      for key, val in client.headers.table:
        echo fmt"  {key}: {val}"
      echo ""

    let response = client.get(url)

    if verbose:
      echo fmt"Status: {response.status}"
      echo "Response Headers:"
      for key, val in response.headers.table:
        echo fmt"  {key}: {val}"
      echo ""

    if outputFile != "":
      writeFile(outputFile, response.body)
      if verbose:
        echo fmt"Response saved to {outputFile}"
    else:
      echo response.body

  except HttpRequestError as e:
    styledWriteLine(stderr, fgRed, fmt"HTTP Error: {e.msg}")
    quit(1)
  except OSError as e:
    styledWriteLine(stderr, fgRed, fmt"OS Error: {e.msg}")
    quit(1)
  except Exception as e:
    styledWriteLine(stderr, fgRed, fmt"Error: {e.msg}")
    quit(1)

when isMainModule:
  main()