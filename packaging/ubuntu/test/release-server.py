#!/usr/bin/env python3
"""Stand in for GitHub so installs and updates can be tested before publishing.

release-server.py PORT BARE_REPO ASSET_DIR
Serves one repository at /omarchy-ubuntu: git over HTTP, releases/latest (the
highest vX.Y.Z tag) and releases/download/TAG/FILE from ASSET_DIR.
"""
import os, pathlib, re, shutil, socket, subprocess, sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

port, repo, assets = int(sys.argv[1]), pathlib.Path(sys.argv[2]).resolve(), pathlib.Path(sys.argv[3]).resolve()
BASE = "/omarchy-ubuntu"


class Handler(BaseHTTPRequestHandler):
    def handle_request(self):
        path, _, query = self.path.partition("?")
        if not path.startswith(BASE + "/"):
            return self.send_error(404)
        rest = path[len(BASE):]
        if rest == "/releases/latest":
            tags = subprocess.check_output(["git", "-C", repo, "tag", "--sort=-v:refname", "-l", "v0.*"], text=True).split()
            self.send_response(302)
            self.send_header("Location", f"{BASE}/releases/tag/{tags[0]}")
            self.end_headers()
        elif rest.startswith("/releases/tag/"):
            self.send_response(200)
            self.end_headers()
        elif match := re.fullmatch(r"/releases/download/[^/]+/([\w.~-]+)", rest):
            file = assets / match[1]
            if not file.is_file():
                return self.send_error(404)
            self.send_response(200)
            self.send_header("Content-Length", str(file.stat().st_size))
            self.end_headers()
            if self.command == "GET":
                with file.open("rb") as source:
                    shutil.copyfileobj(source, self.wfile)
        elif match := re.fullmatch(r"/raw/([\w./-]+)", rest):
            self.send_response(200)
            self.end_headers()
            self.wfile.write(subprocess.check_output(["git", "-C", repo, "show", f"ubuntu:{match[1]}"]))
        else:
            self.git(rest, query)

    def git(self, rest, query):
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        env = dict(os.environ, GIT_PROJECT_ROOT=str(repo), GIT_HTTP_EXPORT_ALL="1", PATH_INFO=rest, QUERY_STRING=query,
                   REQUEST_METHOD=self.command, CONTENT_TYPE=self.headers.get("Content-Type", ""), CONTENT_LENGTH=str(len(body)),
                   HTTP_CONTENT_ENCODING=self.headers.get("Content-Encoding", ""), GIT_PROTOCOL=self.headers.get("Git-Protocol", ""))
        out = subprocess.run(["git", "http-backend"], input=body, env=env, capture_output=True).stdout
        head, _, content = out.partition(b"\r\n\r\n")
        headers = dict(line.split(": ", 1) for line in head.decode().split("\r\n") if ": " in line)
        self.send_response(int(headers.pop("Status", "200").split()[0]))
        for name, value in headers.items():
            self.send_header(name, value)
        self.end_headers()
        self.wfile.write(content)

    do_GET = do_POST = do_HEAD = handle_request

    def log_message(self, *args):
        pass


class Server(ThreadingHTTPServer):
    def shutdown_request(self, request):
        # Close only once the client has read everything: a host firewall that
        # matches on the owning user drops what a closed socket still has queued.
        try:
            request.shutdown(socket.SHUT_WR)
            request.settimeout(60)
            while request.recv(65536):
                pass
        except OSError:
            pass
        self.close_request(request)


Server(("127.0.0.1", port), Handler).serve_forever()
