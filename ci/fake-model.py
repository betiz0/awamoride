#!/usr/bin/env python3
"""A stand-in for the model that speaks HTTP, for comide under nautra (ci/check.sh).

    fake-model.py PORT DIR

An OpenAI-shaped endpoint on 127.0.0.1:PORT: both `/chat/completions` and `/responses`.
Call N writes what it was sent to DIR/request-N.json (with the path and the headers it
came with, including "authorization") and answers with DIR/reply-N.json as a stream, a
chunk at a time. A reply with "status" other than 200 answers with that status, and its
"body" (by default an error quoting the Authorization header it received, or the text in
"error"). One with "stream_error" is an error of that text inside a stream begun with a
200; one with "delay" is sent that many seconds late, and one with "chunk_delay" waits that
many seconds before each chunk. On `/chat/completions`, "finish" is why the reply ended (by
default "stop", or "tool_calls"), and "usage" is laid over the usage reported: "prompt_tokens"
is the size of the conversation, "cost" what the call cost in USD.
"""
import http.server
import json
import sys
import time

port, directory = int(sys.argv[1]), sys.argv[2]
count = 0


class Handler(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        global count
        count += 1
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        body["path"] = self.path
        body["headers"] = dict(self.headers)
        body["authorization"] = self.headers.get("Authorization")
        json.dump(body, open(f"{directory}/request-{count}.json", "w"))
        try:
            reply = json.load(open(f"{directory}/reply-{count}.json"))
        except OSError:
            self.send_response(500)
            self.end_headers()
            self.wfile.write(b'{"error": "the stand-in has no such reply"}')
            return
        delay = reply.get("delay", 0)
        if delay:
            time.sleep(delay)
        status = reply.get("status", 200)
        if status != 200:
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.end_headers()
            said = reply.get("body", json.dumps({"error": {"message": reply.get("error", "invalid key " + str(body["authorization"]))}}))
            self.wfile.write(said.encode())
            return
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream")
        self.end_headers()

        chunk_delay = reply.get("chunk_delay", 0)

        def send(chunk):
            if chunk_delay:
                time.sleep(chunk_delay)
            self.wfile.write(("data: " + json.dumps(chunk) + "\n\n").encode())
            self.wfile.flush()

        if "stream_error" in reply:
            send({"error": {"message": reply["stream_error"]}})
            return
        content = reply.get("content", "")
        calls = reply.get("tool_calls") or []
        if self.path.endswith("/responses"):
            if reply.get("reasoning"):
                send({"type": "response.reasoning_text.delta", "delta": reply["reasoning"], "output_index": 0})
            for i in range(0, len(content), 40):
                send({"type": "response.output_text.delta", "delta": content[i:i + 40], "output_index": 0})
            for i, call in enumerate(calls):
                args = json.dumps(call.get("arguments", {}))
                item = {"type": "function_call", "call_id": f"call-{count}-{i}",
                        "name": call["name"], "arguments": args}
                send({"type": "response.output_item.added", "output_index": i, "item": dict(item, arguments="")})
                send({"type": "response.function_call_arguments.done", "output_index": i, "arguments": args})
                send({"type": "response.output_item.done", "output_index": i, "item": item})
            send({"type": "response.completed", "response": {"status": "completed",
                "usage": {"input_tokens": 1000, "output_tokens": 100}}})
        else:
            if reply.get("reasoning"):
                send({"choices": [{"delta": {"reasoning_content": reply["reasoning"]}}]})
            for i in range(0, len(content), 40):
                send({"choices": [{"delta": {"content": content[i:i + 40]}}]})
            for i, call in enumerate(calls):
                send({"choices": [{"delta": {"tool_calls": [{"index": i, "id": f"call-{count}-{i}", "type": "function",
                                                            "function": {"name": call["name"], "arguments": json.dumps(call.get("arguments", {}))}}]}}]})
            send({"choices": [{"delta": {}, "finish_reason": reply.get("finish", "tool_calls" if calls else "stop")}],
                  "usage": dict({"prompt_tokens": 1000, "completion_tokens": 100}, **reply.get("usage", {}))})
        self.wfile.write(b"data: [DONE]\n\n")

    def log_message(self, *args):
        pass


http.server.HTTPServer(("127.0.0.1", port), Handler).serve_forever()
