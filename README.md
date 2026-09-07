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


## Storage layout

The data does not live on the root SSD. It is split across two disks by access pattern:

| What | Volume | Host path | Disk |
|---|---|---|---|
| `mlflow.db` (~3 GB) | `mlflow_db_data` → `/db` | `/media/otto/Samsung980Pro1T/docker-volumes/mlflow_db` | NVMe |
| `mlartifacts` (~245 GB) | `mlflow_new_data` → `/out` | `/media/otto/WD4T/docker-volumes/mlflow_new` | 4T HDD |

### Why it is split

The 4T disk (`/dev/sda`) is a WDC WD40EFPX, a 5400 RPM spinning disk. Artifacts are large
sequential files and are perfectly happy there, but the sqlite backend store does small random
reads and is not. With the whole volume on the HDD, `runs/search` saturated the disk at 99%
utilisation with a 4 KB average request size, and a `max_results=1000` search took **64 s** —
past nginx's 60 s `proxy_read_timeout`, so the UI returned 504. Moving only `mlflow.db` back to
NVMe took that same query to **2.5 s**.

So: keep the database on an SSD. Artifacts can go on anything.

This is why `compose.yaml` passes `--backend-store-uri` and `--artifacts-destination`
explicitly. Note that `working_dir` is still `/out`: if `--backend-store-uri` is ever dropped,
mlflow silently falls back to a database in the working directory instead of failing, and you
get an out-of-date experiment list with no error.

### Bind-backed volumes

Both volumes are declared with `type: none, o: bind` rather than as plain bind mounts. A plain
bind mount would let Docker create an empty directory and start mlflow with no data if a disk
failed to mount; with `restart: always` that fails silently. The bind-backed volume refuses to
start instead.

The disks are in `/etc/fstab`, so they mount at boot:

```bash
UUID=18098f27-225a-47bd-a7a4-79e34a74bac2  /media/otto/Samsung980Pro1T  ext4  defaults  0  0
UUID=7c2e9de2-60a5-41f3-93bd-8048c00b7ec1  /media/otto/WD4T             ext4  defaults  0  0
```

### Moving the data to another disk

Stop mlflow first — `mlflow.db` is sqlite and must be quiescent to copy consistently.

```bash
docker compose stop mlflow
mkdir -p /new/disk/path
docker run --rm -v mlflow_new_data:/from:ro -v /new/disk/path:/to alpine sh -c \
  "apk add --no-cache rsync && rsync -aHAX --numeric-ids --info=progress2 /from/ /to/ && chown 999:999 /to"
```

`--numeric-ids` matters: the files are owned by uid/gid 999, which is `mlflow` inside the
container but shows up as some unrelated host user in `ls`. Verify before switching over — an
`rsync -aHAXn --itemize-changes` dry-run should print nothing at all:

```bash
docker run --rm -v mlflow_new_data:/from:ro -v /new/disk/path:/to:ro alpine sh -c \
  "apk add --no-cache rsync && rsync -aHAXn --numeric-ids --itemize-changes /from/ /to/"
```

Then update `device:` in `compose.yaml` and `docker compose up -d mlflow`.

Note that `du -sb` totals can differ by a few hundred KB between source and destination. That is
directory inode sizing, not missing data — freshly written directories are more compact than
fragmented ones. Trust the rsync dry-run and a `sha256sum` of `mlflow.db`.

## Backup and restore mlflow database


1. Create backup

```bash
docker compose stop mlflow   # sqlite must be quiescent
docker run --rm -v mlflow_db_data:/db -v $(pwd):/backup alpine sh -c "cd /db && tar -czf /backup/db-backup.tar.gz ."
docker run --rm -v mlflow_new_data:/out -v $(pwd):/backup alpine sh -c "cd /out && tar -czf /backup/out-backup.tar.gz ."
```

The database backup is small and quick. The artifact backup is ~245 GB and will take a while —
if you only need the experiment metadata, the first command is enough.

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
docker run --rm -v mlflow_db_data:/db -v $(pwd):/backup alpine sh -c "cd /db && tar -xzf /backup/db-backup.tar.gz"
docker run --rm -v mlflow_new_data:/out -v $(pwd):/backup alpine sh -c "cd /out && tar -xzf /backup/out-backup.tar.gz"
```

7. Fix ownership. mlflow runs as uid/gid 999 and will not start if it cannot write its files.

```bash
docker run --rm -v mlflow_db_data:/db -v mlflow_new_data:/out alpine chown -R 999:999 /db /out
```

The volumes are `mlflow_db_data` and `mlflow_new_data`, declared as `mlflow_db` and `mlflow_new`
in `compose.yaml` (the explicit `name:` is what stops Compose prefixing them with the project
name). The backup uses the alpine image to create the backup.

Because both volumes are bind-backed, `docker compose down -v` removes only Docker's volume
metadata — the data on the underlying disks survives. That is the opposite of how a normal
named volume behaves, where `-v` destroys the data. Convenient, but do not rely on it as your
backup.

The older `out`, `mlflow_out` and `mlflow_asdf` volumes are leftovers from previous layouts and
are not used by any service.