# Library Containers: Assignment 2
 
This is a multi-container version of the Library Management API for the class INFO59987 Containerization. The application from Assignment 1 is split into three services ("books", "staff" and "readers") that run behind an Nginx reverse proxy. A MySQL container and a named volume are included so the infrastructure is ready for database integration in a future assignment.
 
## Architecture
 
The project runs as five containers in one Docker Compose project.
 
| Container | Image | Network(s) | Published port |
|---|---|---|---|
| nginx | nginx:alpine | app_frontend | 80 |
| books-api | built from services/books_api | app_frontend, app_backend | none |
| staff-api | built from services/staff_api | app_frontend, app_backend | none |
| readers-api | built from services/readers_api | app_frontend, app_backend | none |
| db | mysql:8.0 | app_backend | none |
 
Nginx is the only container that publishes a port to the host. It forwards requests to the APIs based on the URL path. The APIs are on both networks, and the database is only on app_backend, so Nginx and the host cannot reach it directly. Database files are stored in the named volume app_db_data.
 
The full diagram and network explanation are in the Word document submitted with this assignment.
 
## Project Structure
 
```
library-containers-a2/
├── docker-compose.yml
├── .env.example
├── .gitignore
├── nginx/
│   └── nginx.conf
└── services/
    ├── books_api/     (app.py, Dockerfile, requirements.txt, books.txt)
    ├── staff_api/     (app.py, Dockerfile, requirements.txt, staff.txt)
    └── readers_api/   (app.py, Dockerfile, requirements.txt, readers.txt)
```
 
## Prerequisites
 
Docker Desktop and Git. Port 80 on the host must be free. The commands below are written for PowerShell on Windows. On Linux or macOS use `curl` in place of `curl.exe`.
 
## Setup
 
1. Clone the repository and move into it.
```powershell
git clone https://github.com/mrdrisk/library-containers-a2.git
cd library-containers-a2
```
 
2. Create the environment file from the example. The `.env` file is excluded from Git, so it has to be created on every new machine.
```powershell
Copy-Item .env.example .env
```
 
3. Open `.env` and change the placeholder passwords. The file needs these four variables:
```
DB_USER=appuser
DB_PASSWORD=change_me_app
DB_NAME=library
DB_ROOT_PASSWORD=change_me_root
```
 
4. Build and start everything.
```powershell
docker compose up -d --build
```
 
5. Wait about 40 seconds. MySQL takes the longest to start and Nginx does not start until all three APIs report healthy. Then check the status.
```powershell
docker compose ps
```
 
All five containers should show `(healthy)`.
 
## Endpoints
 
All requests go through Nginx on port 80.
 
| URL | Returns |
|---|---|
| `GET /health` | `healthy` |
| `GET /api/books` | List of books |
| `GET /api/staff` | List of staff |
| `GET /api/readers` | List of readers |
| `GET /api/books/health` | `{"status":"healthy"}` from books-api |
| `GET /api/staff/health` | `{"status":"healthy"}` from staff-api |
| `GET /api/readers/health` | `{"status":"healthy"}` from readers-api |
 
Each API reads its data from a text file inside its own folder. The database connection settings are already passed to each API as environment variables but the APIs do not query the database yet.
 
## Testing
 
```powershell
curl.exe -i http://localhost/health
curl.exe http://localhost/api/books
curl.exe http://localhost/api/staff
curl.exe http://localhost/api/readers
curl.exe http://localhost/api/books/health
```
 
To confirm the network setup:
 
```powershell
# Nginx cannot resolve the database. This is expected to fail.
docker compose exec nginx ping -c1 db
 
# An API can reach the database on port 3306. This is expected to succeed.
docker compose exec books-api python -c "import socket; print(socket.create_connection(('db',3306),3).getpeername())"
```
 
To confirm the data persists:
 
```powershell
docker compose exec db sh -c "mysql -uroot -p`$MYSQL_ROOT_PASSWORD -e 'CREATE DATABASE persist_test; SHOW DATABASES;'"
docker compose down
docker compose up -d
```
 
After the containers are healthy again run `SHOW DATABASES;` the same way. The `persist_test` database should still be listed.
 
## Stopping
 
```powershell
docker compose down
```
 
This removes the containers and networks and keeps the database volume. Adding `-v` also deletes the volume and all database data, so only use it when a clean start is wanted.
 
## Configuration Notes
 
The Dockerfiles use a multi-stage build on `python:3.14-slim`. The final image runs as a non-root user with UID 10001. In Compose each API also drops all of the Linux capabilities, sets `no-new-privileges` and has limits of 0.5 CPU and 256 MB of memory.
 
The API health checks use a short Python command and not `curl` because the slim Python image does not include curl. Installing it would only increase the size of the image. The database health check uses `mysqladmin ping`.
 
The Nginx container uses `depends_on` with `condition: service_healthy` for all three APIs. Nginx will look up its upstream hostnames at statrup and will exit if one of them can't be found.
 
## Troubleshooting
 
**If port 80 is already in use.** Find the process with `netstat -ano | findstr ":80 "` and stop it then run `docker compose up -d` again.
 
**Warnings about blank variables, or "MySQL will not start".** The `.env` file is missing. Create it with the setup steps above.
 
**Nginx stays in the Created state.** It is waiting for the APIs to become healthy. Run `docker compose ps` and check which API isn't healthy.
 
**An API shows unhealthy.** Read what the health check reported:
 
```powershell
docker inspect library-app-books-api-1 --format '{{range .State.Health.Log}}exit={{.ExitCode}} {{.Output}}{{println}}{{end}}'
```
 
**Changing the database password in `.env` has no effect.** MySQL only creates its user and password the first time the volume is empty. To apply new values you will need to run `docker compose down -v` and start again. Please be warned though that thuis deletes all the data.
 
**502 Bad Gateway from Nginx.** The API behind that path is either stopped or not ready. Check `docker compose ps` and `docker compose logs <service>`.
 
## Problems Encountered
 
While I was building this project I ran into four problems. The compose file had `books_api` as the service name with an underscore but I had not realized that Nginx and `depends_on` used `books-api` so Compose rejected the project as invalid. After that was fixed the API containers would not start with the error "unable to find user app" because the Dockerfile set the `USER app` without evre creating that user. I added a `groupadd` and `useradd` step with a fixed UID. After that, all three APIs showed unhealthy because the `/health` route was missing from the app files and the health check was getting a 404. Adding the route fixed that. Lastly, one of the Dockerfile edits was not saved before the build so Docker kept using a cached image of the old file. Checking the file size in the build output made me realize I had not saved my changes yet and saving the file fixed that.