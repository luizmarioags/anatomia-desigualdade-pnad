param([string]$ZipPath,[string]$Member,[string]$Destination)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive=[IO.Compression.ZipFile]::OpenRead($ZipPath)
try {
 $entry=$archive.GetEntry($Member)
 if($null -eq $entry) { throw 'Membro ZIP ausente' }
 $inputStream=$entry.Open()
 try {
  $outputStream=New-Object IO.FileStream($Destination,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None,16777216)
  try {
   $buffer=New-Object byte[] 16777216
   [long]$done=0
   [long]$last=0
   while(($count=$inputStream.Read($buffer,0,$buffer.Length)) -gt 0) {
    $outputStream.Write($buffer,0,$count)
    $done+=$count
    if(($done-$last) -ge 134217728) { Write-Output ("BYTES | "+$done+" / "+$entry.Length);$last=$done }
   }
   $outputStream.Flush()
   if($done -ne $entry.Length) {throw 'Tamanho extraido divergente'}
   Write-Output ("BYTES | "+$done+" / "+$entry.Length+" | validado")
  } finally { $outputStream.Dispose() }
 } finally {$inputStream.Dispose()}
} finally {$archive.Dispose()}
