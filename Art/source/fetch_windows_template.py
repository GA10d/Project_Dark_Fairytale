"""Fetch the Windows release binary from the official 4.8 template ZIP by range."""
import io
import struct
import urllib.request
import zipfile
import zlib
from pathlib import Path

url = "https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_export_templates.tpz"
def span(first, last):
    request = urllib.request.Request(url,headers={"Range": f"bytes={first}-{last}"})
    with urllib.request.urlopen(request, timeout=120) as response:
        if response.status != 206 or not response.headers.get("Content-Range","").startswith(f"bytes {first}-{last}/"):
            raise RuntimeError("Server returned an unexpected range")
        return response.read()

with urllib.request.urlopen(urllib.request.Request(url,method="HEAD"),timeout=40) as result:
    size = int(result.headers["Content-Length"])
tail = span(size-65557,size-1)
end = tail.rindex(b"PK\x05\x06")
_,_,_,_,count,cd_length,offset,_ = struct.unpack_from("<4s4H2IH",tail,end)
cd = span(offset,offset+cd_length-1)
footer = struct.pack("<4s4H2IH",b"PK\x05\x06",0,0,count,count,cd_length,0,0)
entries = zipfile.ZipFile(io.BytesIO(cd+footer))
entry = entries.getinfo("templates/windows_release_x86_64.exe")
header = span(entry.header_offset,entry.header_offset+29)
namesize, extrasize = struct.unpack_from("<HH",header,26)
start = entry.header_offset+30+namesize+extrasize
data = span(start,start+entry.compress_size-1)
binary = zlib.decompress(data,-15) if entry.compress_type==zipfile.ZIP_DEFLATED else data
if len(binary)!=entry.file_size or zlib.crc32(binary)!=entry.CRC or binary[:2]!=b"MZ":
    raise ValueError("Invalid template")
target=Path(__file__).resolve().parents[1]/"cache"/"windows_release_x86_64.exe"
target.write_bytes(binary)
print("Official template", len(binary), "bytes, verified archive CRC", hex(entry.CRC))

