#! /bin/bash

rm -rf *.crt
rm -rf *.csr
rm -rf *.key
rm -rf *.pem

openssl genrsa -out rootCA.key 2048

openssl req -x509 -sha256 -new -key rootCA.key -days 365 -out rootCA.crt -subj "/C=FI/ST=Pirkanmaa/L=Tampere/O=Nyyrikintie/CN=nyyrikintie.com" -addext "keyUsage = cRLSign, keyCertSign"

openssl genrsa -out server.key 2048

openssl req -new -key server.key -sha256 -subj "/C=FI/ST=Pirkanmaa/L=Tampere/O=Nyyrikintie/CN=proxy-server" -addext "subjectAltName=DNS:proxy-server" -addext "certificatePolicies = 1.2.3.4" -out server.csr

openssl x509 -req -sha256 -in server.csr -CA rootCA.crt -CAkey rootCA.key -CAcreateserial -out server.crt -days 365 -copy_extensions copy

sudo cp rootCA.crt /etc/ssl/certs/rootCA.crt