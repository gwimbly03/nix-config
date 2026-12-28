"""Single-purpose stdio MCP adapter for llama.cpp's web chat."""

import base64
import json
import sys
from http.client import HTTPConnection, HTTPException

TOOL = {
    "name": "generate_image",
    "description": (
        "Create one 1024x1024 PNG with local Qwen Image. Only call when the user "
        "explicitly asks to generate an image. The result is displayed in chat. "
        "Do not call again unless requested."
    ),
    "inputSchema": {
        "type": "object",
        "properties": {"prompt": {"type": "string", "minLength": 1, "maxLength": 2000}},
        "required": ["prompt"],
        "additionalProperties": False,
    },
}


def generate(prompt):
    conn = HTTPConnection("127.0.0.1", 5031, timeout=665)
    try:
        conn.request(
            "POST",
            "/generate",
            json.dumps({"prompt": prompt}),
            {"Content-Type": "application/json"},
        )
        response = conn.getresponse()
        if response.status != 200:
            return error(response.read(300).decode(errors="replace"))
        image = response.read()
        if not image.startswith(b"\x89PNG\r\n\x1a\n"):
            return error("Invalid image response.")
        return {
            "content": [
                {
                    "type": "image",
                    "mimeType": "image/png",
                    "data": base64.b64encode(image).decode(),
                }
            ]
        }
    except (OSError, HTTPException):
        return error("Image service unavailable. Check qwen-image.service.")
    finally:
        conn.close()


def error(message):
    return {"isError": True, "content": [{"type": "text", "text": message}]}


def handle(request):
    method = request.get("method")
    params = request.get("params", {})
    reply = {"jsonrpc": "2.0", "id": request["id"]}
    if method == "initialize":
        reply["result"] = {
            "protocolVersion": params["protocolVersion"],
            "serverInfo": {"name": "qwen-image", "version": "1.0.0"},
            "capabilities": {"tools": {}},
        }
    elif method == "tools/list":
        reply["result"] = {"tools": [TOOL]}
    elif method == "tools/call" and params.get("name") == TOOL["name"]:
        prompt = params.get("arguments", {}).get("prompt")
        if isinstance(prompt, str) and prompt.strip() and len(prompt) <= 2000:
            reply["result"] = generate(prompt)
        else:
            reply["result"] = error("Provide a prompt of up to 2000 characters.")
    elif method == "ping":
        reply["result"] = {}
    else:
        reply["error"] = {"code": -32601, "message": "Unknown method or tool"}
    return reply


if __name__ == "__main__":
    for line in sys.stdin:
        request = json.loads(line)
        if "id" in request:
            print(json.dumps(handle(request)), flush=True)
