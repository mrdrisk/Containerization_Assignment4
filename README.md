# Containerization Assignment 4
This is a Docker runtime management and production configuration for the library app from Assignment 2. It is running on AWS EC2 through AWS Academy in the regions "us-east-1". A launch template I created starts an Amazon Linux 2023 instance and the user data does the whole setup. Docker logs go to CloudWatch through the "awslogs" driver, the CloudWatch agent collects CPU, memory and disk info and the compose stack starts at boot through a "systemd" service.
 
## Files
 
- `config/daemon.json`: The Docker daemon settings. "awslogs log driver", "user namespace remap", "no-new-privileges" and "selinux-enabled".
- `config/amazon-cloudwatch-agent.json`: The agent config for the Docker and "cloud-init" logs plus cpu, mem and disk metrics.
- `docker-compose.yml`: The Assignment 2 stack with "awslogs" logging and CPU and memory limits on every service.
- `launch-template-user-data.sh`: A shell script that installs everything, builds the images and enables `docker-compose-app.service`.
 
The services are "books-api", "staff-api", 'readers-api", the database through mysql:8.0 and nginx.
 
## Running it
 
Paste `launch-template-user-data.sh` into the user data of a launch template with the `LabInstanceProfile` attached. Once "cloud-init" finishes check it with:
 
```
sudo systemctl status docker-compose-app
sudo docker-compose -f /opt/application/docker-compose.yml ps
curl -i localhost/api/books
```
 
The service shows `active (exited)` because it is a oneshot unit. The containers keep running under Docker.
 
## Notes
 
- The `.env` file is not in the repo so the user data copies my `.env.example` to `.env`. Change the passwords before using this for anything real.
- The `docker-logs` log group is created in user data because the "awslogs" driver will not start a container if the group does not exist.
- The repo is public so the instance can clone it without credentials.
 