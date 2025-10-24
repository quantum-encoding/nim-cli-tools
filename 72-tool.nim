# Static HTTP Server
# Simple HTTP file server
#
# Usage:
#   nim c -d:release net-server.nim
#   ./net-server [options]

import asynchttpserver, asyncdispatch, parseopt, os, strutils, strformat, times, uri, ssl

proc getMimeType(ext: string): string =
  case ext.toLower()
  of ".html": "text/html"
  of ".css": "text/css"
  of ".js": "application/javascript"
  of ".json": "application/json"
  of ".png": "image/png"
  of ".jpg", ".jpeg": "image/jpeg"
  of ".gif": "image/gif"
  of ".txt": "text/plain"
  else: "application/octet-stream"

proc listDirHtml(dir: string): string =
  var html = "<html><body><h1>Directory Listing</h1><ul>"
  try:
    for kind, path in walkDir(dir):
      let name = path.extractFilename()
      if kind == pcFile:
        html.add fmt"<li><a href='{name}'>{name}</a></li>"
      elif kind == pcDir:
        html.add fmt"<li><a href='{name}/'>{name}/</a></li>"
  except:
    html.add "<li>Error reading directory</li>"
  html.add "</ul></body></html>"
  return html

proc showHelp() =
  echo """
Static HTTP Server - Simple HTTP file server

Usage:
  net-server [options]

Options:
  -h, --help       Show this help
  -p, --port <n>   Port to listen on (default: 8080)
  -d, --dir <path> Directory to serve (default: .)
  --cert <file>    SSL certificate file (enables HTTPS)
  --key <file>     SSL private key file (enables HTTPS)
  --cors           Enable CORS headers
  --log            Enable request logging

Examples:
  net-server --help
  net-server --port 3000 --dir /tmp
  net-server --cert cert.pem --key key.pem --cors --log
  """

proc main() =
  var port = 8080
  var dir = "."
  var cert = ""
  var key = ""
  var enableCors = false
  var enableLog = false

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
      of "p", "port":
        try:
          port = val.parseInt()
        except:
          echo "Invalid port number"
          quit(1)
      of "d", "dir":
        dir = val
      of "cert":
        cert = val
      of "key":
        key = val
      of "cors":
        enableCors = true
      of "log":
        enableLog = true
    of cmdArgument:
      discard

  # Normalize directory
  dir = dir.normalizedPath()
  if not dir.dirExists():
    echo fmt"Directory '{dir}' does not exist"
    quit(1)

  # Check cert and key
  if cert != "" and key == "":
    echo "Key file required when cert is specified"
    quit(1)
  if cert == "" and key != "":
    echo "Cert file required when key is specified"
    quit(1)
  if cert != "" and not cert.fileExists():
    echo fmt"Cert file '{cert}' does not exist"
    quit(1)
  if key != "" and not key.fileExists():
    echo fmt"Key file '{key}' does not exist"
    quit(1)

  # Create server
  var server: AsyncHttpServer
  var ctx: SslContext
  if cert != "":
    ctx = newContext(certFile = cert, keyFile = key)
    server = newAsyncHttpServer(true, ctx)
  else:
    server = newAsyncHttpServer()

  # Handler
  proc handler(req: Request) {.async.} =
    let decodedPath = req.url.path.decodeUrl()
    let safePath = decodedPath.replace("../", "").replace("..\\", "")
    let fullPath = dir / safePath

    if enableLog:
      echo fmt"{now()} {req.reqMethod} {req.url}"

    var headers = newHttpHeaders()
    if enableCors:
      headers["Access-Control-Allow-Origin"] = "*"

    try:
      if fullPath.dirExists():
        let html = listDirHtml(fullPath)
        headers["Content-Type"] = "text/html"
        await req.respond(Http200, html, headers)
      elif fullPath.fileExists():
        let content = readFile(fullPath)
        let ext = fullPath.splitFile().ext
        let mime = getMimeType(ext)
        headers["Content-Type"] = mime
        await req.respond(Http200, content, headers)
      else:
        await req.respond(Http404, "Not found", headers)
    except:
      await req.respond(Http500, "Internal server error", headers)

  # Start server
  let proto = if cert != "": "https" else "http"
  echo fmt"Starting {proto} server on port {port}, serving directory '{dir}'"
  try:
    waitFor server.serve(Port(port), handler)
  except:
    echo "Error starting server"
    quit(1)

when isMainModule:
  main()