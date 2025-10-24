# JWT Tool
# Create and verify JWT tokens
#
# Usage:
#   nim c -d:release crypto-jwt.nim
#   ./crypto-jwt [options]

import parseopt, os, strutils, strformat, json, base64, sha, terminal

proc base64urlEncode(s: string): string =
  encode(s).replace('+', '-').replace('/', '_').replace("=", "")

proc base64urlDecode(s: string): string =
  var s = s.replace('-', '+').replace('_', '/')
  while len(s) mod 4 != 0:
    s &= '='
  decode(s)

proc xor(a, b: string): string =
  var res = ""
  for i in 0..<len(a):
    res &= chr(ord(a[i]) xor ord(b[i]))
  res

proc hmacSha256(key, message: string): string =
  let blockSize = 64
  var key = key
  if len(key) > blockSize:
    key = sha256(key)
  key = key & repeat('\0', blockSize - len(key))
  let ipad = repeat('\x36', blockSize)
  let opad = repeat('\x5c', blockSize)
  let inner = xor(key, ipad)
  let outer = xor(key, opad)
  sha256(outer & sha256(inner & message))

proc createToken(alg, secret, payloadJson: string): string =
  if alg != "HS256":
    raise newException(ValueError, "Unsupported algorithm: " & alg)
  let header = %*{"alg": alg, "typ": "JWT"}
  let headerB64 = base64urlEncode($header)
  let payloadB64 = base64urlEncode(payloadJson)
  let message = headerB64 & "." & payloadB64
  let sig = hmacSha256(secret, message)
  let sigB64 = base64urlEncode(sig)
  message & "." & sigB64

proc verifyToken(token, secret: string): bool =
  let parts = token.split('.')
  if len(parts) != 3:
    return false
  let headerB64 = parts[0]
  let payloadB64 = parts[1]
  let sigB64 = parts[2]
  let message = headerB64 & "." & payloadB64
  let computedSig = base64urlEncode(hmacSha256(secret, message))
  computedSig == sigB64

proc decodeToken(token: string): (string, string) =
  let parts = token.split('.')
  if len(parts) < 2:
    raise newException(ValueError, "Invalid token")
  let header = base64urlDecode(parts[0])
  let payload = base64urlDecode(parts[1])
  (header, payload)

proc toJsonValue(v: string): JsonNode =
  try:
    %parseInt(v)
  except:
    %v

proc showHelp() =
  echo """
JWT Tool - Create and verify JWT tokens

Usage:
  crypto-jwt [options]

Options:
  -h, --help             Show this help
  -a, --action <action>  Action: create, verify, decode
  -g, --alg <alg>        Algorithm (default: HS256)
  -s, --secret <secret>  Secret key
  -t, --token <token>    JWT token
  -c, --claim <key=value> Claim (can be used multiple times)

Examples:
  crypto-jwt --action create --secret mysecret --claim sub=123 --claim exp=123456
  crypto-jwt --action verify --token eyJ... --secret mysecret
  crypto-jwt --action decode --token eyJ...
  """

proc main() =
  var action = ""
  var alg = "HS256"
  var secret = ""
  var token = ""
  var claims = newSeq[(string, string)]()

  var p = initOptParser()

  for kind, key, val in p.getopt():
    case kind
    of cmdEnd: break
    of cmdShortOption, cmdLongOption:
      case key
      of "h", "help":
        showHelp()
        quit(0)
      of "a", "action":
        action = val
      of "g", "alg":
        alg = val
      of "s", "secret":
        secret = val
      of "t", "token":
        token = val
      of "c", "claim":
        let kv = val.split('=', 1)
        if len(kv) == 2:
          claims.add((kv[0], kv[1]))
    of cmdArgument:
      discard

  try:
    case action
    of "create":
      if secret == "" or claims.len == 0:
        echo "Error: secret and at least one claim required for create"
        quit(1)
      var payload = %* {}
      for (k, v) in claims:
        payload[k] = toJsonValue(v)
      let jwtToken = createToken(alg, secret, $payload)
      styledEcho fgGreen, "Created token: ", jwtToken
    of "verify":
      if token == "" or secret == "":
        echo "Error: token and secret required for verify"
        quit(1)
      let valid = verifyToken(token, secret)
      if valid:
        styledEcho fgGreen, "Token is valid"
      else:
        styledEcho fgRed, "Token is invalid"
    of "decode":
      if token == "":
        echo "Error: token required for decode"
        quit(1)
      let (header, payload) = decodeToken(token)
      echo "Header: ", header
      echo "Payload: ", payload
    else:
      echo "Error: Invalid action. Use --help for usage."
      quit(1)
  except Exception as e:
    styledEcho fgRed, "Error: ", e.msg
    quit(1)

when isMainModule:
  main()