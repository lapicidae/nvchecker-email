[![nvchecker-email](nvchecker-email-logo.svg)](https://github.com/lapicidae/nvchecker-email)

new version checker (nvchecker) checks whether a new version of a software has been released and then notifies you by e-mail.

# [lapicidae/nvchecker-email](https://github.com/lapicidae/nvchecker-email)

[![GitHub Repo stars](https://img.shields.io/github/stars/lapicidae/nvchecker-email?color=3c0e7b&logo=github&logoColor=fff&style=for-the-badge)](https://github.com/lapicidae/nvchecker-email)
[![Docker Pulls](https://img.shields.io/docker/pulls/lapicidae/nvchecker-email?color=3c0e7b&label=pulls&logo=docker&logoColor=fff&style=for-the-badge)](https://hub.docker.com/r/lapicidae/nvchecker-email)
[![Docker Stars](https://img.shields.io/docker/stars/lapicidae/nvchecker-email?color=3c0e7b&label=stars&logo=docker&logoColor=fff&style=for-the-badge)](https://hub.docker.com/r/lapicidae/nvchecker-email)
[![GitHub Workflow Status](https://img.shields.io/github/actions/workflow/status/lapicidae/nvchecker-email/docker.yml?logo=github&logoColor=ffffff&style=for-the-badge)](https://github.com/lapicidae/nvchecker-email/actions/workflows/docker.yml)

The nvchecker e-mail Docker image is based on [Alpine Linux](https://alpinelinux.org/), [cron](https://en.wikipedia.org/wiki/Cron) and [nvchecker](https://github.com/lilydjwg/nvchecker).

## Features

- regular and timely application updates
- [BusyBox](https://www.busybox.net/) provides a subset of over two hundred utilities
- schedule via cronjob
- simple configuration

### _Note_

The image is automatically rebuilt when the [alpine (latest)](https://hub.docker.com/_/alpine) Official Docker Image or the [nvchecker](https://pkgs.alpinelinux.org/packages?name=nvchecker) Alpine package receives an update.

## Version Tags

This image is published to both [GitHub Container Registry](https://github.com/lapicidae/nvchecker-email/pkgs/container/nvchecker-email) (`ghcr.io/lapicidae/nvchecker-email`) and [Docker Hub](https://hub.docker.com/r/lapicidae/nvchecker-email) (`lapicidae/nvchecker-email`) with SemVer tags derived from the bundled `nvchecker` version:

| Tag                       | Description                                      |
| ------------------------- | ------------------------------------------------ |
| `latest`                  | Latest stable release                            |
| `<major>`                 | Latest release in the major series (e.g. `1`)    |
| `<major>.<minor>`         | Latest release in the minor series (e.g. `1.23`) |
| `<major>.<minor>.<patch>` | Exact `nvchecker` version (e.g. `1.23.4`)        |

### Supported Architectures

Multi-arch images are published for `linux/amd64`, `linux/arm64`, `linux/arm/v7`, `linux/arm/v6`, and `linux/386`.

## Getting Started

### Usage

Here are some example snippets to help you get started creating a container.

#### _docker-compose (recommended)_

```yaml
services:
  nvchecker-email:
    image: ghcr.io/lapicidae/nvchecker-email:latest
    container_name: nvchecker-email
    environment:
      - TZ=Europe/London
    volumes:
      - /path/to/config:/nvchecker
    restart: unless-stopped
```

#### _docker cli_

```bash
docker run -d \
  --name=nvchecker-email \
  -e TZ=Europe/London \
  -v /path/to/config:/nvchecker \
  --restart unless-stopped \
  ghcr.io/lapicidae/nvchecker-email:latest
```

### Parameters

Container images are configured using parameters passed at runtime.

| Parameter                       | Default        | Function                                                                                                            |
| ------------------------------- | -------------- | ------------------------------------------------------------------------------------------------------------------- |
| `-e PUID=1000`                  | 1000           | for UserID - see below for explanation                                                                              |
| `-e PGID=1000`                  | 1000           | for GroupID - see below for explanation                                                                             |
| `-e TZ=Europe/London`           | UTC            | Specify a [timezone](https://en.wikipedia.org/wiki/List_of_tz_database_time_zones#List) to use (e.g. Europe/London) |
| `-e NVCHECKER_UPDATE=false`     | true           | Mark all versions as updated after successfully sending the e-mail (nvtake --all)                                   |
| `-e CRON_SCHEDULE='0 6 * * *'`  | '0 1 \* \* \*' | crontab schedule ([examples](https://crontab.guru/))                                                                |
| `-e APK_ADD='7zip,curl,httpie'` | ---            | **Comma-separated** list of additional [packages](https://pkgs.alpinelinux.org/) to be installed                    |
| `-e CRON_HUMAN=false`           | true           | De/activate the human-readable output of the crontab schedule at the beginning of the log                           |
| `-e DEBUG=true`                 | false          | Verbose debug logging for troubleshooting                                                                           |
| `-v /nvchecker`                 |                | Configuration files directory                                                                                       |

### User / Group Identifiers

When using volumes (`-v` flags) permissions issues can arise between the host OS and the container, we avoid this issue by allowing you to specify the user `PUID` and group `PGID`.

Ensure any volume directories on the host are owned by the same user you specify and any permissions issues will vanish like magic.

In this instance `PUID=1234` and `PGID=4321`, to find yours use `id user` as below:

```bash
  $ id username
    uid=1234(dockeruser) gid=4321(dockergroup) groups=4321(dockergroup)
```

## Configuration

### nvchecker

The software version source file **_/nvchecker/nvchecker.toml_** is in toml format. The key name is the name of the software. Following fields are used to tell nvchecker how to determine the current version of that software.  
See [sample_source.toml](https://github.com/lilydjwg/nvchecker/blob/master/sample_config.toml) for an example.  
For more information, please read the [documentation](https://nvchecker.readthedocs.io/en/latest/usage.html#configuration-files).

### e-mail

The e-mail functionality is realised by the Python module [smtplib](https://docs.python.org/3/library/smtplib.html). The e-mail settings are configured centrally in the file **_/nvchecker/email.toml_**.

#### _Options_

| Value      | Default | Description                               |
| ---------- | ------- | ----------------------------------------- |
| **[SMTP]** |         |                                           |
| host       |         | Domain name of SMTP service               |
| port       | 25      | If port is zero, the default port is used |
| ssl        | false   | Secured by SSL or TLS (default port 465)  |
| starttls   | false   | Opportunistic TLS (default port 25)       |
| timeout    | 15      | Timeout in seconds                        |
| **[AUTH]** |         |                                           |
| user       |         | User name                                 |
| password   |         | Password                                  |
| **[ADDR]** |         |                                           |
| from       |         | E-mail address of the sender              |
| to         |         | E-mail address of the recipient           |

#### _Gmail Example (STARTTLS)_

```toml
[SMTP]
host = 'smtp.gmail.com'
port = 587
starttls = true

[AUTH]
user = 'firstname.lastname@gmail.com'
password = 'pAsSwOrD'                           # use a Google App Password (https://myaccount.google.com/apppasswords)

[ADDR]
from = 'firstname.lastname@gmail.com'
to = 'firstname.lastname+nvchecker@gmail.com'   # for Gmail recipient addresses, you can add a plus sign ('+') after the username and any combination of words or numbers
```

#### _Configuration test_

Send an e-mail to test your configuration.

```bash
## already running container
# docker exec -it -u nvchk [container-name] nvchecker-email --testmail
docker exec -it -u nvchk nvchecker-email nvchecker-email --testmail

# start new container
docker run -it --rm -v "/path/to/config:/nvchecker" ghcr.io/lapicidae/nvchecker-email:latest /bin/bash -c 'nvchecker-email --testmail'
```

## Standalone Usage (without Docker)

The [`nvchecker-email`](root/usr/local/bin/nvchecker-email) script can also be used standalone on any POSIX host (Linux/macOS/WSL) with Python 3.11+, `nvchecker`, and `platformdirs` installed.

Outside the container, it looks for `nvchecker.toml` and `email.toml` in `NVCHECKER_CONF_DIR` (if set) or falls back to the standard user config directory (`~/.config/nvchecker/`). Paths can also be passed explicitly via `-c`/`--file` and `-m`/`--emailfile`:

```bash
# Test email configuration
./nvchecker-email --testmail

# Run check, send email on updates, and mark versions as updated
./nvchecker-email --update
```

## Note

Take a look at [crontab guru](https://crontab.guru/) for help with cron schedule expressions.
