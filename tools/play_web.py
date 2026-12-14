"""Builds the browser version and serves it, so anyone in your Live Share can play it.

Run from the project folder:   python tools/play_web.py
Then open http://localhost:8060 to play. In Live Share, share the server on port 8060
(Live Share panel > Shared Servers > Share server > 8060) and your friend opens the same
address on his computer: the game runs on his machine, nothing is streamed.
Stop it with Ctrl+C. Add --no-build to serve the last build without rebuilding.
"""
import functools
import http.server
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import build_web  # noqa: E402

PORT = 8060


def main():
    if "--no-build" not in sys.argv:
        build_web.main()
    handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=build_web.OUT_DIR)
    print("Playing at http://localhost:%d  (Ctrl+C to stop)" % PORT)
    http.server.ThreadingHTTPServer(("127.0.0.1", PORT), handler).serve_forever()


if __name__ == "__main__":
    main()
