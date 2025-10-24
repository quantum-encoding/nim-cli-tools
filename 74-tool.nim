```nim
# UDP Tool
# UDP packet sender/receiver
#
# Usage:
#   nim c -d:release net-udp.nim
#   ./net-udp [options]

import parseopt, os, strutils, strformat, net, term

proc showHelp() =
  echo fgCyan & """
UDP Tool - UDP packet sender/receiver

Usage:
  net-udp [mode] [options] [args]

Modes:
  -s, --send <host> <port> <message>    Send unicast packet
  -l, --listen <port>                  Listen for unicast packets
  -b, --broadcast <port> <message>     Send broadcast packet
  -m, --multicast <group> <port> <message>  Send multicast packet
  -r, --mcrecv <group> <port>           Listen for multicast packets

Options:
  -c, --count <num>                    Number of packets to send/receive (default 1 for send, infinite for listen)
  -t, --timeout <sec>                  Timeout for listen in seconds (default 0, no timeout)
  -h, --help                           Show this help

Examples:
  net-udp --send 127.0.0.1 1234 "Hello World"
  net-udp --listen 1234
  net-udp --broadcast 1234 "Hello all"
  net-udp --multicast 224.0.0.1 1234 "Hello group"
  net-udp --mcrecv 224.0.0.1 1234
  net-udp --send 192.168.1.1 9999 "Test" --count 5
  """

proc sendUnicast(host: string, port: int, message: string, count: int = 1) =
  try:
    var sock = newSocket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
    for i in 1..count:
      sock.sendTo(host, Port(port), message)
    echo fgGreen & fmt"Sent {count} packets to {host}:{port}"
  except:
    echo fgRed & "Error sending unicast: " & getCurrentExceptionMsg()
    quit(1)

proc listenUnicast(port: int, count: int = 0, timeout: float = 0) =
  try:
    var sock = newSocket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
    sock.bindAddr(Port(port))
    sock.setSockOpt(OptReuseAddr, true)
    var received = 0
    if timeout > 0:
      sock.setSockOpt(OptRcvTimeout, int(timeout * 1000))
    while count == 0 or received < count:
      var data = ""
      var address = ""
      try:
        sock.recvFrom(data, 1024, address)
        echo fgYellow & fmt"Received from {address}: {data}"
        received += 1
      except:
        if timeout > 0:
          break
        else:
          echo fgRed & "Error receiving: " & getCurrentExceptionMsg()
          break
    echo fgGreen & fmt"Received {received} packets"
  except:
    echo fgRed & "Error listening unicast: " & getCurrentExceptionMsg()
    quit(1)

proc sendBroadcast(port: int, message: string, count: int = 1) =
  try:
    var sock = newSocket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
    sock.setSockOpt(OptBroadcast, true)
    for i in 1..count:
      sock.sendTo("255.255.255.255", Port(port), message)
    echo fgGreen & fmt"Sent {count} broadcast packets on port {port}"
  except:
    echo fgRed & "Error sending broadcast: " & getCurrentExceptionMsg()
    quit(1)

proc sendMulticast(group: string, port: int, message: string, count: int = 1) =
  try:
    var sock = newSocket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
    sock.setSockOpt(OptReuseAddr, true)
    sock.setSockOpt(OptMulticastTtl, 1)
    for i in 1..count:
      sock.sendTo(group, Port(port), message)
    echo fgGreen & fmt"Sent {count} multicast packets to {group}:{port}"
  except:
    echo fgRed & "Error sending multicast: " & getCurrentExceptionMsg()
    quit(1)

proc listenMulticast(group: string, port: int, count: int = 0, timeout: float = 0) =
  try:
    var sock = newSocket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
    sock.setSockOpt(OptReuseAddr, true)
    sock.bindAddr(Port(port))
    sock.setSockOpt(OptMulticastJoin, group)
    var received = 0
    if timeout > 0:
      sock.setSockOpt(OptRcvTimeout, int(timeout * 1000))
    while count == 0 or received < count:
      var data = ""
      var address = ""
      try:
        sock.recvFrom(data, 1024, address)
        echo fgYellow & fmt"Received from {address}: {data}"
        received += 1
      except:
        if timeout > 0:
          break
        else:
          echo fgRed & "Error receiving: " & getCurrentExceptionMsg()
          break
    echo fgGreen & fmt"Received {received} packets"
  except:
    echo fgRed & "Error listening multicast: " & getCurrentExceptionMsg()
    quit(1)

proc main() =
  var mode = ""
  var count = 0
  var timeout = 0.0
  var args: seq[string] = @[]
  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "c", "count":
        try:
          count = parseInt(val)
        except:
          echo fgRed & "Invalid count value"
          quit(1)
      of "t", "timeout":
        try:
          timeout = parseFloat(val)
        except:
          echo fgRed & "Invalid timeout value"
          quit(1)
      else:
        mode = key
        if val != "":
          args.add(val)
    of cmdArgument:
      args.add(val)
  case mode
  of "s", "send":
    if args.len < 3:
      echo fgRed & "Insufficient arguments for send"
      showHelp()
      quit(1)
    var host = args[0]
    var port = 0
    try:
      port = parseInt(args[1])
    except:
      echo fgRed & "Invalid port"
      quit(1)
    var message = args[2..^1].join(" ")
    sendUnicast(host, port, message, if count > 0: count else: 1)
  of "l", "listen":
    if args.len < 1:
      echo fgRed & "Insufficient arguments for listen"
      showHelp()
      quit(1)
    var port = 0
    try:
      port = parseInt(args[0])
    except:
      echo fgRed & "Invalid port"
      quit(1)
    listenUnicast(port, count, timeout)
  of "b", "broadcast":
    if args.len < 2:
      echo fgRed & "Insufficient arguments for broadcast"
      showHelp()
      quit(1)
    var port = 0
    try:
      port = parseInt(args[0])
    except:
      echo fgRed & "Invalid port"
      quit(1)
    var message = args[1..^1].join(" ")
    sendBroadcast(port, message, if count > 0: count else: 1)
  of "m", "multicast":
    if args.len < 2:
      echo fgRed & "Insufficient arguments for multicast"
      showHelp()
      quit(1)
    var group = ""
    if args.len >= 1:
      group = args[0]
    var port = 0
    try:
      port = parseInt(args[1])
    except:
      echo fgRed & "Invalid port"
      quit(1)
    var message = args[2..^1].join(" ")
    sendMulticast(group, port, message, if count > 0: count else: 1)
  of "r", "mcrecv":
    if args.len < 2:
      echo fgRed & "Insufficient arguments for mcrecv"
      showHelp()
      quit(1)
    var group = args[0]
    var port = 0
    try:
      port = parseInt(args[1])
    except:
      echo fgRed & "Invalid port"
      quit(1)
    listenMulticast(group, port, count, timeout)
  else:
    showHelp()
    quit(1)

when isMainModule:
  main()
```