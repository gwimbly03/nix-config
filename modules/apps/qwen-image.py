"""One short-lived CUDA worker per image. No prompt or image history."""

import json
import os
import secrets
import subprocess
import tempfile
import threading
import time
from http.client import HTTPConnection, HTTPException
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlencode

BUSY = threading.Lock()
STEAM = Path("/run/qwen-image/steam")
SIGMAS = "1.0,0.978453,0.95418,0.926626,0.89508,0.845148,0.704534,0.414568,0.0"
HOSTS = {
    "127.0.0.1:8080",
    "localhost:8080",
    "127.0.0.1:5031",
    "localhost:5031",
    "megatronus.tail408cbd.ts.net",
}
PAGE = rb"""<!doctype html><html lang=en><meta charset=utf-8>
<meta name=viewport content="width=device-width,initial-scale=1">
<title>Qwen Image</title>
<style>
body{margin:6vh auto;padding:0 5vw;max-width:760px;background:#111416;color:#f5f3ee;font:16px system-ui}
small,a{color:#8fe1c3}h1{font-size:clamp(2rem,6vw,3rem);letter-spacing:-.04em;margin:.25em 0 .7em}
textarea,button{border:1px solid #414947;border-radius:12px;padding:16px;font:inherit}
textarea{background:#1d2225;color:inherit;width:100%;box-sizing:border-box;resize:vertical}
button{cursor:pointer;background:#9aeacb;color:#121a17;font-weight:650;margin:14px 12px 0 0}
button:disabled{opacity:.55}img{width:100%;border-radius:16px;margin:1em 0}
</style><small>QWEN IMAGE 2.1 TURBO &nbsp; / &nbsp; 1024 &times; 1024</small>
<h1>Create an image</h1><form><textarea aria-label="Image description" rows=5 required maxlength=2000
placeholder="A glass greenhouse on a cliff above the Pacific at sunrise..."></textarea>
<button>Generate</button><span role=status></span></form>
<img hidden alt="Generated image"><a hidden download="qwen.png">Download PNG</a>
<script>
const $=s=>document.querySelector(s);
$('form').onsubmit=async e=>{
 e.preventDefault();
 $('button').disabled=true;
 $('span').textContent='Generating...';
 try{
  const res=await fetch(location.pathname.replace(/\/$/, "") + "/generate",{method:'POST',headers:{'Content-Type':'application/json'},
   body:JSON.stringify({prompt:$('textarea').value})});
  if(!res.ok)throw Error(await res.text());
  if($('img').src)URL.revokeObjectURL($('img').src);
  $('a').href=$('img').src=URL.createObjectURL(await res.blob());
  $('a').hidden=$('img').hidden=false;
  $('span').textContent='Ready';
 }catch(err){$('span').textContent=err.message}
 finally{$('button').disabled=false}
};
</script></html>"""


def router(model=None, *, slots=False):
    conn = HTTPConnection("127.0.0.1", 5030, timeout=30)
    try:
        if slots:
            conn.request("GET", "/slots?" + urlencode({"model": model}))
        elif model is None:
            conn.request("GET", "/models")
        else:
            conn.request(
                "POST",
                "/models/unload",
                json.dumps({"model": model}),
                {"Content-Type": "application/json"},
            )
        response = conn.getresponse()
        if response.status != 200:
            raise RuntimeError("Could not release the chat model. Try again shortly.")
        if slots:
            return json.load(response)
        if model is None:
            return json.load(response)["data"]
    finally:
        conn.close()


def wait_for_vram():
    # The three weight files total 9.47 GiB. Leave room for work buffers.
    deadline = time.monotonic() + 10
    while True:
        try:
            free = int(
                subprocess.check_output(
                    [
                        "/run/current-system/sw/bin/nvidia-smi",
                        "-i",
                        "0",
                        "--query-gpu=memory.free",
                        "--format=csv,noheader,nounits",
                    ],
                    timeout=5,
                )
            )
        except (OSError, ValueError, subprocess.SubprocessError) as exc:
            raise RuntimeError("Could not verify free GPU memory.") from exc
        if free >= 12 * 1024:
            return
        if time.monotonic() >= deadline:
            raise RuntimeError(
                "Under 12 GiB of VRAM free. Close GPU-heavy apps and retry."
            )
        time.sleep(1)


def generate(prompt):
    launch = STEAM.stat().st_mtime_ns if STEAM.exists() else None
    for model in router():
        state = model["status"]["value"]
        if state == "loading" or (
            state == "loaded"
            and any(slot["is_processing"] for slot in router(model["id"], slots=True))
        ):
            raise RuntimeError("Chat is busy. Try again after the reply finishes.")
        if state == "loaded":
            router(model["id"])
    wait_for_vram()
    with tempfile.TemporaryDirectory() as tmp:
        Path(tmp, "prompt.txt").write_text(prompt)
        cmd = [
            os.environ["SD_CLI"],
            "--diffusion-model",
            os.environ["DENOISER"],
            "--llm",
            os.environ["ENCODER"],
            "--vae",
            os.environ["VAE"],
            "--prompt-file",
            "prompt.txt",
            "-W",
            "1024",
            "-H",
            "1024",
            "--steps",
            "8",
            "--cfg-scale",
            "1",
            "--sampling-method",
            "euler",
            "--sigmas",
            SIGMAS,
            "--offload-to-cpu",
            "--vae-tiling",
            "--flash-attn",
            "on",
            "-s",
            str(secrets.randbelow(2**31)),
            "-o",
            "image.png",
        ]
        deadline = time.monotonic() + 600
        with subprocess.Popen(cmd, cwd=tmp, stdout=subprocess.DEVNULL) as worker:
            try:
                while worker.poll() is None:
                    if STEAM.exists() and STEAM.stat().st_mtime_ns != launch:
                        raise RuntimeError("Cancelled for Steam.")
                    if time.monotonic() > deadline:
                        raise RuntimeError("Generation timed out.")
                    time.sleep(0.25)
            finally:
                if worker.poll() is None:
                    worker.kill()
            if worker.returncode:
                raise RuntimeError(
                    "Generation failed. Check the qwen-image service log."
                )
        return Path(tmp, "image.png").read_bytes()


class Handler(BaseHTTPRequestHandler):
    def setup(self):
        super().setup()
        self.connection.settimeout(15)

    def send(self, status, data, mime="text/plain"):
        self.send_response(status)
        self.send_header("Content-Type", mime)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Frame-Options", "DENY")
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if (
            self.path not in ("/", "/images", "/images/")
            or self.headers.get("Host") not in HOSTS
        ):
            return self.send(404, b"Not found")
        self.send(200, PAGE, "text/html; charset=utf-8")

    def do_POST(self):
        host = self.headers.get("Host")
        if (
            host not in HOSTS
            or self.path not in ("/generate", "/images/generate")
            or self.headers.get("Content-Type") != "application/json"
            or self.headers.get("Origin")
            not in (None, "http://" + host, "https://" + host)
        ):
            return self.send(403, b"Request denied")
        try:
            size = int(self.headers.get("Content-Length", 0))
            if not 0 < size <= 16384:
                raise ValueError
            prompt = json.loads(self.rfile.read(size))["prompt"]
            if not isinstance(prompt, str) or not prompt.strip() or len(prompt) > 2000:
                raise ValueError
        except (ValueError, TypeError, KeyError):
            return self.send(400, b"Enter a prompt of up to 2000 characters.")
        if not BUSY.acquire(blocking=False):
            return self.send(409, b"Another image is being generated.")
        try:
            image = generate(prompt)
        except RuntimeError as exc:
            return self.send(503, str(exc).encode())
        except (OSError, HTTPException, KeyError, ValueError):
            return self.send(503, b"Check llama.cpp and qwen-image services.")
        finally:
            BUSY.release()
        self.send(200, image, "image/png")


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", 5031), Handler).serve_forever()
