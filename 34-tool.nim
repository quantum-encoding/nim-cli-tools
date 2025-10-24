# Digital Signature Tool
# Sign and verify files
#
# Usage:
#   nim c -d:release crypto-sign.nim
#   ./crypto-sign [options]

import parseopt, os, strutils, strformat, openssl, base64

type
  Algorithm = enum
    RSA, DSA

proc showHelp() =
  echo """
Digital Signature Tool - Sign and verify files

Usage:
  crypto-sign [options] [files...]

Options:
  -h, --help                    Show this help
  -g, --generate-key <file>     Generate key pair (private and public keys saved as <file>.priv and <file>.pub)
  -a, --algorithm <alg>         Algorithm: rsa (default) or dsa
  -s, --sign <keyfile>          Sign files with private key from <keyfile>
  -v, --verify <keyfile>        Verify signatures for files with public key from <keyfile>
  -o, --output <dir>            Output directory for signatures (default: current dir)
  -b, --batch                   Batch mode: sign/verify all provided files

Examples:
  crypto-sign --help
  crypto-sign --generate-key mykey
  crypto-sign --sign mykey.priv --algorithm rsa file.txt
  crypto-sign --verify mykey.pub --algorithm rsa file.txt
  crypto-sign --sign mykey.priv --batch file1.txt file2.txt
  """

proc generateKeyPair(alg: Algorithm, baseFile: string) =
  try:
    var pkey: EVP_PKEY
    case alg
    of RSA:
      pkey = EVP_PKEY_new()
      let rsa = RSA_new()
      discard RSA_generate_key_ex(rsa, 2048, nil, nil)
      discard EVP_PKEY_assign_RSA(pkey, rsa)
    of DSA:
      pkey = EVP_PKEY_new()
      let dsa = DSA_new()
      discard DSA_generate_parameters_ex(dsa, 1024, nil, 0, nil, nil, nil)
      discard DSA_generate_key(dsa)
      discard EVP_PKEY_assign_DSA(pkey, dsa)

    # Save private key
    let privFile = baseFile & ".priv"
    let privBio = BIO_new_file(privFile.cstring, "w")
    discard PEM_write_bio_PrivateKey(privBio, pkey, nil, nil, 0, nil, nil)
    discard BIO_free(privBio)

    # Save public key
    let pubFile = baseFile & ".pub"
    let pubBio = BIO_new_file(pubFile.cstring, "w")
    discard PEM_write_bio_PUBKEY(pubBio, pkey)
    discard BIO_free(pubBio)

    echo fmt"Key pair generated: {privFile}, {pubFile}"
    EVP_PKEY_free(pkey)
  except:
    echo "Error generating key pair: ", getCurrentExceptionMsg()
    quit(1)

proc signFile(file: string, keyFile: string, alg: Algorithm, outDir: string) =
  try:
    # Load private key
    let bio = BIO_new_file(keyFile.cstring, "r")
    let pkey = PEM_read_bio_PrivateKey(bio, nil, nil, nil)
    discard BIO_free(bio)
    if pkey.isNil:
      raise newException(ValueError, "Invalid private key")

    # Read file content
    let content = readFile(file)
    let hash = SHA256(content)

    # Sign
    let sigLen = EVP_PKEY_size(pkey)
    var sig = newSeq[byte](sigLen)
    var sigLenOut: cuint
    let mdCtx = EVP_MD_CTX_new()
    discard EVP_DigestSignInit(mdCtx, nil, EVP_sha256(), nil, pkey)
    discard EVP_DigestSignUpdate(mdCtx, content.cstring, content.len)
    discard EVP_DigestSignFinal(mdCtx, addr sig[0], addr sigLenOut)
    EVP_MD_CTX_free(mdCtx)
    sig.setLen(sigLenOut.int)

    # Save signature
    let sigFile = outDir / file & ".sig"
    writeFile(sigFile, encode(sig))

    echo fmt"Signed {file} -> {sigFile}"
    EVP_PKEY_free(pkey)
  except:
    echo fmt"Error signing {file}: ", getCurrentExceptionMsg()
    quit(1)

proc verifyFile(file: string, keyFile: string, alg: Algorithm, outDir: string) =
  try:
    # Load public key
    let bio = BIO_new_file(keyFile.cstring, "r")
    let pkey = PEM_read_bio_PUBKEY(bio, nil, nil, nil)
    discard BIO_free(bio)
    if pkey.isNil:
      raise newException(ValueError, "Invalid public key")

    # Read file content
    let content = readFile(file)
    let hash = SHA256(content)

    # Read signature
    let sigFile = outDir / file & ".sig"
    if not fileExists(sigFile):
      echo fmt"Signature file {sigFile} not found"
      return
    let sigEncoded = readFile(sigFile)
    let sig = decode(sigEncoded)

    # Verify
    let mdCtx = EVP_MD_CTX_new()
    discard EVP_DigestVerifyInit(mdCtx, nil, EVP_sha256(), nil, pkey)
    discard EVP_DigestVerifyUpdate(mdCtx, content.cstring, content.len)
    let res = EVP_DigestVerifyFinal(mdCtx, addr sig[0], sig.len.cuint)
    EVP_MD_CTX_free(mdCtx)

    if res == 1:
      echo fmt"Verified {file}"
    else:
      echo fmt"Verification failed for {file}"

    EVP_PKEY_free(pkey)
  except:
    echo fmt"Error verifying {file}: ", getCurrentExceptionMsg()
    quit(1)

proc main() =
  var
    alg = RSA
    mode = ""
    keyFile = ""
    outDir = "."
    batch = false
    files: seq[string]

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
      of "g", "generate-key":
        mode = "generate"
        keyFile = val
      of "a", "algorithm":
        case val.toLower
        of "rsa": alg = RSA
        of "dsa": alg = DSA
        else:
          echo "Invalid algorithm: ", val
          quit(1)
      of "s", "sign":
        mode = "sign"
        keyFile = val
      of "v", "verify":
        mode = "verify"
        keyFile = val
      of "o", "output":
        outDir = val
      of "b", "batch":
        batch = true
    of cmdArgument:
      files.add(key)

  if mode == "":
    echo "No mode specified. Use --help for usage."
    quit(1)

  if mode == "generate":
    if keyFile == "":
      echo "Key file base name required for --generate-key"
      quit(1)
    generateKeyPair(alg, keyFile)
  elif mode in ["sign", "verify"]:
    if keyFile == "" or files.len == 0:
      echo "Key file and files required"
      quit(1)
    if not dirExists(outDir):
      createDir(outDir)
    for file in files:
      if mode == "sign":
        signFile(file, keyFile, alg, outDir)
      elif mode == "verify":
        verifyFile(file, keyFile, alg, outDir)

when isMainModule:
  main()