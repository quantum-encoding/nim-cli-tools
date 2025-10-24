# Network Ping Tool
# ICMP ping with statistics
#
# Usage:
#   nim c -d:release net-ping.nim
#   ./net-ping [options]

import parseopt, os, strutils, strformat, posix, net, times, math

const
  green = "\e[32m"
  red = "\e[31m"
  yellow = "\e[33m"
  reset = "\e[0m"

type
  Options = object
    count: int
    timeout: float
    flood: bool
    timestamp: bool
    host: string

  IcmpHeader = object
    typ: uint8
    code: uint8
    checksum: uint16
    id: uint16
    seq: uint16

proc checksum(data: string): uint16 =
  var sum: uint32 = 0
  let length = data.len
  var i = 0
  while i < length - 1:
    sum += (data[i].uint16 shl 8) + data[i+1].uint16
    i += 2
  if i < length:
    sum += data[i].uint16 shl 8
  while (sum shr 16) != 0:
    sum = (sum and 0xffff) + (sum shr 16)
  result = not sum.uint16

proc showHelp() =
  echo """
Network Ping Tool - ICMP ping with statistics

Usage:
  net-ping [options] <host>

Options:
  -c, --count <num>    Number of packets to send (default: infinite until Ctrl+C)
  -t, --timeout <sec>  Timeout in seconds for each packet (default: 1.0)
  -f, --flood          Flood mode (send packets as fast as possible)
  -T, --timestamp      Show timestamps for each ping
  -h, --help           Show this help

Examples:
  net-ping google.com
  net-ping -c 4 -t 2 google.com
  net-ping --flood --timestamp google.com
  """

proc main() =
  var opts: Options
  opts.count = -1
  opts.timeout = 1.0
  opts.flood = false
  opts.timestamp = false
  opts.host = ""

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
          opts.count = parseInt(val)
        except ValueError:
          echo "Error: invalid count value"
          quit(1)
      of "t", "timeout":
        try:
          opts.timeout = parseFloat(val)
        except ValueError:
          echo "Error: invalid timeout value"
          quit(1)
      of "f", "flood":
        opts.flood = true
      of "T", "timestamp":
        opts.timestamp = true
    of cmdArgument:
      if opts.host == "":
        opts.host = key
      else:
        echo "Error: too many arguments"
        quit(1)

  if opts.host == "":
    showHelp()
    quit(1)

  # Resolve host
  var ip: string
  try:
    ip = getHostByName(opts.host)
  except:
    echo fmt"Error: cannot resolve host '{opts.host}'"
    quit(1)

  echo fmt"PING {opts.host} ({ip}) 56 data bytes"

  # Create raw socket
  var sock: SocketHandle
  sock = socket(AF_INET, SOCK_RAW, IPPROTO_ICMP)
  if sock == -1:
    echo "Error: cannot create socket (requires root privileges)"
    quit(1)

  var id = posix.getpid().uint16
  var seq = 0
  var sent = 0
  var received = 0
  var times: seq[float]
  var min_rtt = Inf
  var max_rtt = -Inf
  var total_rtt = 0.0

  while true:
    if opts.count > 0 and sent >= opts.count:
      break

    # Build ICMP packet
    var header = IcmpHeader(typ: 8, code: 0, checksum: 0, id: id, seq: seq.uint16)
    var packet = ""
    packet.add(header.typ.char)
    packet.add(header.code.char)
    packet.add((header.checksum shr 8).char)
    packet.add(header.checksum.char)
    packet.add((header.id shr 8).char)
    packet.add(header.id.char)
    packet.add((header.seq shr 8).char)
    packet.add(header.seq.char)
    # Add 56 bytes of data
    packet.add("abcdefghijklmnopqrstuvwxyz0123456789".repeat(2))

    # Calculate checksum
    header.checksum = checksum(packet)
    packet[2] = (header.checksum shr 8).char
    packet[3] = header.checksum.char

    # Send packet
    var dest: SockAddr_in
    dest.sin_family = AF_INET
    dest.sin_port = 0
    dest.sin_addr.s_addr = inet_addr(ip.cstring)
    var start_time = getMonoTimeNs()
    var sent_bytes = sendto(sock, packet.cstring, packet.len, 0, cast[ptr SockAddr](addr dest), sizeof(SockAddr_in).SockLen)
    if sent_bytes == -1:
      echo fmt"{red}Error sending packet{reset}"
      continue
    sent += 1

    # Receive with timeout
    var fds: TFdSet
    FD_ZERO(fds)
    FD_SET(sock, fds)
    var tv: Timeval
    tv.tv_sec = opts.timeout.int32
    tv.tv_usec = ((opts.timeout - opts.timeout.int.float) * 1e6).int32
    var ret = select(sock + 1, addr fds, nil, nil, addr tv)
    if ret > 0:
      var buffer = newString(1024)
      var src: SockAddr_in
      var src_len = sizeof(SockAddr_in).SockLen
      var recv_bytes = recvfrom(sock, buffer.cstring, buffer.len, 0, cast[ptr SockAddr](addr src), addr src_len)
      var end_time = getMonoTimeNs()
      if recv_bytes > 0 and buffer[20] == '\0' and buffer[21] == '\0':  # ICMP echo reply
        var reply_id = (buffer[24].uint16 shl 8) + buffer[25].uint16
        if reply_id == id:
          var ttl = buffer[8].uint8
          var rtt = (end_time - start_time).float / 1e9
          received += 1
          times.add(rtt)
          total_rtt += rtt
          min_rtt = min(min_rtt, rtt)
          max_rtt = max(max_rtt, rtt)
          var ts = ""
          if opts.timestamp:
            ts = fmt"[{times.now()}] "
          echo fmt"{green}{ts}{recv_bytes - 20} bytes from {ip}: icmp_seq={seq} ttl={ttl} time={rtt:.3f} ms{reset}"
        else:
          echo fmt"{yellow}Received packet with wrong ID{reset}"
      else:
        echo fmt"{red}Received invalid packet{reset}"
    else:
      echo fmt"{red}Request timeout for icmp_seq={seq}{reset}"

    seq += 1
    if not opts.flood:
      sleep(1000)

  # Statistics
  var loss = if sent > 0: (sent - received).float / sent * 100 else: 0.0
  echo fmt"\n--- {opts.host} ping statistics ---"
  echo fmt"{sent} packets transmitted, {received} received, {loss:.1f}% packet loss"
  if received > 0:
    var avg = total_rtt / received.float
    echo fmt"rtt min/avg/max = {min_rtt:.3f}/{avg:.3f}/{max_rtt:.3f} ms"

  discard close(sock)

when isMainModule:
  main()