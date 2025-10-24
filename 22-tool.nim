# Port Scanner
# Scan TCP ports on hosts
#
# Usage:
#   nim c -d:release net-port-scan.nim
#   ./net-port-scan [options]

import parseopt, os, strutils, strformat, net, times, threadpool, channels, terminal

const knownServices = {21: "FTP", 22: "SSH", 23: "Telnet", 25: "SMTP", 53: "DNS", 80: "HTTP", 110: "POP3", 143: "IMAP", 443: "HTTPS", 993: "IMAPS", 995: "POP3S"}.toTable

type ScanResult = tuple[port: int, open: bool, service: string]

proc showHelp() =
  echo """
Port Scanner - Scan TCP ports on hosts

Usage:
  net-port-scan [options] <host>

Options:
  -h, --help          Show this help
  -p, --ports         Port range or list (e.g., 1-1000 or 22,80,443) [default: 1-1000]
  -t, --timeout       Timeout in seconds [default: 1]
  --threads           Number of threads for parallel scanning [default: 10]
  -o, --output        Output file (optional)

Examples:
  net-port-scan --help
  net-port-scan 192.168.1.1
  net-port-scan -p 22,80,443 -t 2 --threads 5 example.com
  net-port-scan -p 1-100 -o results.txt 10.0.0.1
  """

proc parsePorts(portsStr: string): seq[int] =
  var ports: seq[int] = @[]
  if portsStr.contains('-'):
    let parts = portsStr.split('-')
    if parts.len == 2:
      try:
        let start = parseInt(parts[0])
        let end = parseInt(parts[1])
        for i in start..end:
          ports.add(i)
      except:
        echo "Invalid port range: ", portsStr
        quit(1)
  else:
    let parts = portsStr.split(',')
    for part in parts:
      try:
        ports.add(parseInt(part))
      except:
        echo "Invalid port: ", part
        quit(1)
  return ports

proc scanPort(host: string, port: int, timeout: float, chan: ptr Channel[ScanResult]) {.thread.} =
  var open = false
  var service = ""
  try:
    var socket = newSocket()
    socket.setSockOpt(OptReuseAddr, true)
    socket.setSockOpt(OptReusePort, true)
    let startTime = cpuTime()
    socket.connect(host, Port(port), timeout.int * 1000)
    open = true
    if port in knownServices:
      service = knownServices[port]
    socket.close()
  except:
    open = false
  chan[].send((port, open, service))

proc main() =
  var host = ""
  var portsStr = "1-1000"
  var timeout = 1.0
  var threads = 10
  var outputFile = ""

  var p = initOptParser()

  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "p", "ports":
        portsStr = val
      of "t", "timeout":
        try:
          timeout = parseFloat(val)
        except:
          echo "Invalid timeout: ", val
          quit(1)
      of "threads":
        try:
          threads = parseInt(val)
        except:
          echo "Invalid threads: ", val
          quit(1)
      of "o", "output":
        outputFile = val
    of cmdArgument:
      if host == "":
        host = key
      else:
        echo "Multiple hosts not supported. Use one host."
        quit(1)

  if host == "":
    echo "Host required."
    showHelp()
    quit(1)

  let ports = parsePorts(portsStr)
  if ports.len == 0:
    echo "No ports to scan."
    quit(1)

  var chan: Channel[ScanResult]
  chan.open()

  var futures: seq[FlowVar[void]] = @[]

  for port in ports:
    futures.add(spawn scanPort(host, port, timeout, addr(chan)))

  var results: seq[ScanResult] = @[]
  for i in 0..<ports.len:
    results.add(chan.recv())

  for f in futures:
    sync(f)

  chan.close()

  results.sort(proc(a, b: ScanResult): int = cmp(a.port, b.port))

  var output = ""
  for res in results:
    if res.open:
      output &= fmt"Port {res.port}: OPEN"
      if res.service != "":
        output &= fmt" ({res.service})"
      output &= "\n"
    else:
      output &= fmt"Port {res.port}: CLOSED\n"

  if outputFile != "":
    try:
      writeFile(outputFile, output)
      echo fmt"Results written to {outputFile}"
    except:
      echo "Error writing to file: ", outputFile
      quit(1)
  else:
    stdout.write(output)

when isMainModule:
  main()