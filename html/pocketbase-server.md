# PocketBase Server
The server source written in Go is in "server/", its data is in "dist/". Server performance is very important. Maximize the number of concurrent users the server can handle.
To run the server:
cd dist
go run ../server serve --http=localhost:{port}
