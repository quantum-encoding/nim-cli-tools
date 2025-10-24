```nim
# TCP Client/Server
# TCP socket tool
#
# Usage:
#   nim c -d:release net-tcp.nim
#   ./net-tcp [options]

import parseopt, os, strutils, strformat, net, terminal, sequtils

proc showHelp() =
  echo """
TCP Client/Server - TCP socket tool

Usage:
  net-tcp [options]

Options:
  -h, --help                Show this help
  -l, --listen PORT         Listen on specified port (server mode)
  -c, --connect HOST:PORT   Connect to host:port (client mode)
  -s, --send FILE           Send data from file (use - for stdin)
  -r, --receive FILE        Receive data to file (use - for stdout)
  -b, --binary              Treat data as binary
  -t, --timeout SEC         Timeout in seconds (not implemented yet)

Examples:
  net-tcp --help
  net-tcp --listen 8080 --receive -
  net-tcp --connect localhost:8080 --send data.txt
  """

proc readBinaryFile(path: string): seq[byte] =
  let f = open(path, fmRead)
  defer: f.close()
  result = newSeq[byte]()
  while not f.endOfFile():
    result.add(f.readByte())

proc writeBinaryFile(path: string, data: seq[byte]) =
  let f = open(path, fmWrite)
  defer: f.close()
  for b in data:
    f.writeByte(b)

proc main() =
  # Parse command line arguments
  var listenPort = 0
  var connectHost = ""
  var connectPort = 0
  var sendFile = ""
  var receiveFile = ""
  var binary = false
  var timeout = 10.0

  var p = initOptParser()

  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "l", "listen":
        try:
          listenPort = parseInt(val)
        except:
          echo fgRed, "Invalid port for listen: ", val
          quit(1)
      of "c", "connect":
        try:
          let parts = val.split(':')
          if parts.len != 2:
            raise newException(ValueError, "Invalid host:port")
          connectHost = parts[0]
          connectPort = parseInt(parts[1])
        except:
          echo fgRed, "Invalid host:port for connect: ", val
          quit(1)
      of "s", "send":
        sendFile = val
      of "r", "receive":
        receiveFile = val
      of "b", "binary":
        binary = true
      of "t", "timeout":
        try:
          timeout = parseFloat(val)
        except:
          echo fgRed, "Invalid timeout: ", val
          quit(1)
    of cmdArgument:
      discard

  if listenPort != 0 and connectHost != "":
    echo fgRed, "Cannot specify both --listen and --connect"
    quit(1)
  elif listenPort == 0 and connectHost == "":
    echo fgRed, "Must specify either --listen or --connect"
    quit(1)

  if listenPort != 0:
    # Server mode
    try:
      var server = newSocket()
      server.bindAddr(Port(listenPort))
      server.listen()
      echo fgGreen, "Listening on port ", listenPort
      var client = newSocket()
      server.accept(client)
      echo fgGreen, "Accepted connection"

      # Send
      if sendFile != "":
        var data: seq[byte]
        if sendFile == "-":
          data = stdin.readAll().mapIt(it.byte)
        else:
          data = readBinaryFile(sendFile)
        client.send(data)
        echo fgBlue, "Sent data"

      # Receive
      var data: seq[byte] = @[]
      while true:
        let chunk = client.recv(1024)
        if chunk.len == 0: break
        data.add(chunk.mapIt(it.byte))
      if receiveFile != "":
        writeBinaryFile(receiveFile, data)
      else:
        if binary:
          stdout.write(data)
        else:
          stdout.write(data.mapIt(it.char).join(""))
        echo fgBlue, "Received data"

      client.close()
      server.close()
    except:
      echo fgRed, "Error: ", getCurrentExceptionMsg()
      quit(1)
  else:
    # Client mode
    try:
      var client = newSocket()
      client.connect(connectHost, Port(connectPort))
      echo fgGreen, "Connected to ", connectHost, ":", connectPort

      # Send
      if sendFile != "":
        var data: seq[byte]
        if sendFile == "-":
          data = stdin.readAll().mapIt(it.byte)
        else:
          data = readBinaryFile(sendFile)
        client.send(data)
        echo fgBlue, "Sent data"

      # Receive
      var data: seq[byte] = @[]
      while true:
        let chunk = client.recv(1024)
        if chunk.len == 0: break
        data.add(chunk.mapIt(it.byte))
      if receiveFile != "":
        writeBinaryFile(receiveFile, data)
      else:
        if binary:
          stdout.write(data)
        else:
          stdout.write(data.mapIt(it.char).join(""))
        echo fgBlue, "Received data"

      client.close()
    except:
      echo fgRed, "Error: ", getCurrentExceptionMsg()
      quit(1)

when isMainModule:
  main()
```