# PocketBase Server
The server source witten in Go is in "server/", its data is in "dist/". Server performance is very important. The server must able to serve as many concurrent users as possible. To run the server:
cd dist
go run ../server serve --http=localhost:{port}
