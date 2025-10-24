# Network Speed Test
# Test network bandwidth
#
# Usage:
#   nim c -d:release net-speed.nim
#   ./net-speed [options]

import parseopt, os, strutils, strformat, net, httpclient, times, terminal

proc showHelp() =
  echo """
Network Speed Test - Test network bandwidth

Usage:
  net-speed [options]

Options:
  -h, --help       Show this help
  -s, --server SERVER  Specify base server URL (default: httpbin.org)

Examples:
  net-speed --help
  net-speed -s httpbin.org
  """

proc measureLatency(url: string): float =
  try:
    let client = newHttpClient(timeout=5000)
    let start = cpuTime()
    discard client.get(url)
    let endt = cpuTime()
    return endt - start
  except:
    return -1.0

proc measureDownload(url: string): tuple[speed: float, size: int] =
  try:
    let client = newHttpClient(timeout=30000)
    let start = cpuTime()
    let response = client.get(url)
    let data = response.body
    let endt = cpuTime()
    let size = data.len
    let time = endt - start
    if time > 0:
      let speed = float(size) / time / 1024 / 1024 * 8  # Mbps
      return (speed, size)
    else:
      return (-1.0, 0)
  except:
    return (-1.0, 0)

proc measureUpload(url: string, data: string): tuple[speed: float, size: int] =
  try:
    let client = newHttpClient(timeout=30000)
    let start = cpuTime()
    discard client.post(url, body=data)
    let endt = cpuTime()
    let size = data.len
    let time = endt - start
    if time > 0:
      let speed = float(size) / time / 1024 / 1024 * 8  # Mbps
      return (speed, size)
    else:
      return (-1.0, 0)
  except:
    return (-1.0, 0)

proc measurePacketLoss(url: string, count: int = 10): float =
  var failed = 0
  for i in 1..count:
    try:
      let client = newHttpClient(timeout=1000)
      discard client.get(url)
    except:
      inc failed
  return float(failed) / float(count) * 100

proc main() =
  var server = "httpbin.org"
  var p = initOptParser()
  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "s", "server":
        server = val
    of cmdArgument:
      discard

  # Multiple servers: add variations or list
  let servers = [fmt"http://{server}", fmt"https://{server}"]
  let uploadData = "x".repeat(1000000)  # 1MB data for upload
  for srv in servers:
    styledEcho fgCyan, fmt"Testing server: {srv}"
    try:
      let latency = measureLatency(srv & "/get")
      if latency > 0:
        styledEcho fgGreen, fmt"Latency: {latency:.2f} seconds"
      else:
        styledEcho fgRed, "Latency: failed"

      let (downSpeed, downSize) = measureDownload(srv & "/bytes/1000000")
      if downSpeed > 0:
        styledEcho fgGreen, fmt"Download: {downSpeed:.2f} Mbps ({downSize} bytes)"
      else:
        styledEcho fgRed, "Download: failed"

      let (upSpeed, upSize) = measureUpload(srv & "/post", uploadData)
      if upSpeed > 0:
        styledEcho fgGreen, fmt"Upload: {upSpeed:.2f} Mbps ({upSize} bytes)"
      else:
        styledEcho fgRed, "Upload: failed"

      let loss = measurePacketLoss(srv & "/get")
      styledEcho fgGreen, fmt"Packet loss: {loss:.2f}%"
    except:
      styledEcho fgRed, "Error testing server"
    echo ""

when isMainModule:
  main()