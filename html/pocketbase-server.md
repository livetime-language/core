# PocketBase Server
The server source written in Go is in "server/", its data is in "dist/". Server performance is very important. Maximize the number of concurrent users the server can handle.
The tool build_and_test starts the server. Only if you don't have this tool, start it yourself:
cd dist
go run ../server serve --http=localhost:{port}
