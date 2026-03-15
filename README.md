# Dockerized mlflow

## Introduction

This is dockerized mlflow server. It uses nginx reverse proxy server to authenticate mlflow server which itself is not protected by design.

## How to use
Create certs with 
```bash
cd certs
sudo ./create.sh
```

Add certs to your browser.

Start services
```bash
docker compose up [-d]
```

Go to [mlflow server](https://proxy-server/mlflow)


## Backup and restore mlflow database


1. Create backup

```bash
docker run --rm -v mlflow_out:/out -v $(pwd):/backup alpine sh -c "cd /out && tar -czf /backup/out-backup.tar.gz ."
```

2. Rebuild docker images (optional)
```bash
docker compose build --no-cache
```

3. delete old containers and volumes (optional)
```bash
docker compose down -v
```

4. Start docker
```bash
docker compose up
```
5. Stop it when service is booted. Press ctrl-c.


6. copy backup to new host
```bash
docker run --rm -v mlflow_out:/out -v $(pwd):/backup alpine sh -c "cd /out && tar -xzf /backup/out-backup.tar.gz"

```

`mlflow_out` is the named `out`volume in `compose.yaml` file. The backup uses alpine image to create the backup.