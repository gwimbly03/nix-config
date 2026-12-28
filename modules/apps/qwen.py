import argparse
import http.client
import json
import sys

MODEL = "Qwen4-35B-A3B-Uncensored"


def reply(messages):
    body = json.dumps(dict(model=MODEL, messages=messages, stream=True))
    connection = http.client.HTTPConnection("127.0.0.1", 5030)
    parts = []
    try:
        connection.request("POST", "/v1/chat/completions", body,
                           {"Content-Type": "application/json"})
        response = connection.getresponse()
        if response.status != 200:
            raise RuntimeError(f"HTTP {response.status}: {response.read().decode(errors='replace')}")
        for line in response:
            if not line.startswith(b"data:"):
                continue
            data = line[5:].strip()
            if data == b"[DONE]":
                if not parts:
                    raise RuntimeError("No answer returned.")
                print()
                return "".join(parts)
            event = json.loads(data)
            if "error" in event:
                raise RuntimeError(event["error"])
            for choice in event.get("choices", []):
                text = choice.get("delta", {}).get("content")
                if text:
                    print(text, end="", flush=True)
                    parts.append(text)
        raise RuntimeError("Response stream ended early.")
    finally:
        connection.close()


def main():
    parser = argparse.ArgumentParser(description="Chat with local Qwen. Use /clear or /exit in chat.")
    parser.add_argument("prompt", nargs="*", help="Question, optionally followed by piped input")
    prompt = " ".join(parser.parse_args().prompt)
    if not sys.stdin.isatty():
        prompt = "\n\n".join(filter(None, (prompt, sys.stdin.read())))
        if not prompt.strip():
            parser.error("Provide a prompt or pipe text into qwen.")
    if prompt:
        reply([dict(role="user", content=prompt)])
        return

    import readline  # Enable line editing and history in this process only.
    messages = []
    while True:
        prompt = input("You> ").strip()
        if prompt in ("/exit", "/quit"):
            break
        if prompt == "/clear":
            messages.clear()
            readline.clear_history()
            continue
        if prompt:
            print("Qwen> ", end="", flush=True)
            messages.append(dict(role="user", content=prompt))
            answer = reply(messages)
            messages.append(dict(role="assistant", content=answer))


if __name__ == "__main__":
    try:
        main()
    except (EOFError, KeyboardInterrupt):
        print(file=sys.stderr)
    except (OSError, http.client.HTTPException, ValueError, RuntimeError) as error:
        sys.exit(f"qwen: local llama.cpp on port 5030: {error}")
