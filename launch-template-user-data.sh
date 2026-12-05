#!/bin/bash
#This is the launch template "user_data" for Containerization Assignment 4
#It runs once as root at first boot. Output is logged to "/var/log/cloud-init-output.log"
set -x

#System updates and packages
yum update -y
yum install -y docker git amazon-cloudwatch-agent

#System limits
cat > /etc/security/limits.d/custom.conf <<'EOL'
*          soft    nproc     2048
*          hard    nproc     4096
*          soft    nofile    4096
*          hard    nofile    8192
EOL

#Docker daemon configuration: "log driver", "userns remap" and "no-new-privileges"
mkdir -p /etc/docker
cat > /etc/docker/daemon.json <<'EOL'
{
    "log-driver": "awslogs",
    "log-opts": {
        "awslogs-region": "us-east-1",
        "awslogs-group": "docker-logs",
        "awslogs-stream": "docker-daemon"
    },
    "userns-remap": "default",
    "no-new-privileges": true,
    "selinux-enabled": true
}
EOL

#The "awslogs" driver needs the log group to exist before containers start
aws logs create-log-group --log-group-name docker-logs --region us-east-1 || true

systemctl enable --now docker

#Docker Compose: v2 binary and lowercase OS name in the release asset
curl -fSL "https://github.com/docker/compose/releases/download/v2.18.1/docker-compose-linux-$(uname -m)" -o /usr/local/bin/docker-compose
chmod +x /usr/local/bin/docker-compose

#Application
git clone https://github.com/mrdrisk/Containerization_Assignment4.git /opt/application
cd /opt/application
cp .env.example .env

#Build and pull the images now outside the sandboxed "systemd" unit
docker-compose build
docker-compose pull db nginx

#CloudWatch agent
cat > /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json <<'EOL'
{
  "agent": { "run_as_user": "root" },
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [
          { "file_path": "/var/log/docker/*", "log_group_name": "docker-logs", "log_stream_name": "{instance_id}-docker" },
          { "file_path": "/var/log/cloud-init-output.log", "log_group_name": "docker-logs", "log_stream_name": "{instance_id}-cloud-init" }
        ]
      }
    }
  },
  "metrics": {
    "metrics_collected": {
      "cpu": { "measurement": ["cpu_usage_idle", "cpu_usage_user", "cpu_usage_system"] },
      "mem": { "measurement": ["mem_used_percent"] },
      "disk": { "measurement": ["disk_used_percent"], "resources": ["/"] }
    }
  }
}
EOL
/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl -a fetch-config -m ec2 -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json -s

#"systemd" service for the Compose app
cat > /etc/systemd/system/docker-compose-app.service <<'EOL'
[Unit]
Description=Docker Compose Application Service
Requires=docker.service
After=docker.service

[Service]
Type=oneshot
RemainAfterExit=yes
WorkingDirectory=/opt/application
ExecStart=/usr/local/bin/docker-compose up -d
ExecStop=/usr/local/bin/docker-compose down
TimeoutStartSec=0
Restart=on-failure
RestartSec=5s

#Security Options
NoNewPrivileges=yes
ProtectSystem=full
ProtectHome=read-only
PrivateTmp=yes

[Install]
WantedBy=multi-user.target
EOL

systemctl daemon-reload
systemctl enable --now docker-compose-app