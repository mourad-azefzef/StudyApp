# Genere un certificat auto-signe (reseau local). Usage : .\gen-cert.ps1 192.168.1.50
param([Parameter(Mandatory=$true)][string]$Host)
$dir = Join-Path $PSScriptRoot "..\nginx\certs"
New-Item -ItemType Directory -Force $dir | Out-Null
docker run --rm -v "${dir}:/certs" alpine/openssl req -x509 -nodes -days 825 -newkey rsa:2048 `
  -keyout /certs/server.key -out /certs/server.crt -subj "/CN=$Host" -addext "subjectAltName=IP:$Host,DNS:$Host"
Write-Host "Certificat genere dans $dir. Installez server.crt sur les telephones."
