# Postapad 릴레이

Postapad 기기들이 인터넷을 통해 서로 찾고 노트를 주고받을 수 있도록 릴레이를 직접 띄워 보세요. 이 키트는 Cloudflare 무료 플랜이나 직접 관리하는 서버의 Docker 중 하나로 약 15분 안에 릴레이를 설치합니다. [English](README.md)

> **아직 실제 배포 환경에서 확인하지 않았습니다.** 릴레이 0.1.0은 자동 테스트를 통과했지만, 이 키트를 실제 Cloudflare 계정이나 실제 서버에서 처음부터 끝까지 돌려 본 사람은 아직 없습니다. 아래 단계에 빠진 부분이 있을 수 있습니다. 잘 안 되면 [이슈로 알려 주세요](https://github.com/postapad/postapad/issues).

## 릴레이가 무엇인가요

Postapad는 가능하면 기기끼리 바로 노트를 주고받습니다. 두 기기가 서로 직접 닿을 수 없을 때, 예를 들어 다른 네트워크에 있거나 연결을 막는 공유기 뒤에 있을 때 릴레이가 필요합니다. 릴레이는 두 기기가 서로를 찾고 연결을 맺도록 도와주는 작은 서버입니다. 릴레이 운영자가 중계 기능(포워더)을 켰다면, 직접 연결이 안 될 때 암호화된 데이터를 대신 전달하기도 합니다.

노트는 보내는 기기에서 먼저 암호화되고, 받는 기기에서만 풀립니다. 릴레이는 암호화된 바이트를 옮길 뿐이고, 열쇠는 갖고 있지 않습니다.

## 릴레이가 볼 수 있는 것과 볼 수 없는 것

릴레이는 배포한 사람이 운영합니다. 본인일 수도 있고, 사용하는 Cloudflare 계정일 수도 있습니다. 릴레이가 무엇을 보는지 정리하면 다음과 같습니다.

**볼 수 있는 것:**

- 접속한 기기의 네트워크 주소. 요청 횟수를 제한하기 위해 메모리에만 잠깐 보관하며, 로그에는 남기지 않습니다.
- 방(room) 식별자. 페어링 코드가 열려 있는 동안에는 코드의 짧은 번호(예: `42`)가 방이 됩니다. 이미 페어링된 기기끼리는 날마다 바뀌는 임의의 키가 방이 되어, 같은 두 기기를 날짜를 넘어서 연결해 볼 수 없습니다.
- 메시지가 오간 시점, 대략적인 크기, 방에 몇 대의 기기가 있는지.

**볼 수 없는 것:**

- 노트의 본문, 제목, 첨부 파일 등 공유한 노트 안의 모든 내용. 페어링 이후의 통신은 처음부터 끝까지 암호화됩니다.
- 페어링 코드의 여섯 자리 숫자. 릴레이에는 짧은 번호만 전달됩니다.
- 암호, 열쇠, 메시지 내용.

릴레이의 로그나 메모리에 접근할 수 있는 사람도 위 목록 이상은 알 수 없습니다. 릴레이는 노트 내용, 방 식별자, 페어링 코드, 토큰, 클라이언트 주소를 로그에 남기지 않습니다.

Cloudflare는 자체 플랫폼 로그를 Cloudflare의 정책에 따라 따로 보관합니다. 이는 릴레이 자체가 하는 일과 별개입니다.

## 어떤 방법을 고를까요

- **Cloudflare Workers (무료, 직접 띄울 서버 없음).** 손이 가장 적게 갑니다. 무료 Cloudflare 계정과 Node.js가 필요합니다.
- **내 서버에 Docker.** 이미 서버와 도메인 이름이 있다면 좋습니다. Docker, 서버를 가리키는 도메인, 열린 80·443 포트가 필요합니다.

두 방법 모두 `wss://` 주소가 생기고, 그 주소를 Postapad에 붙여 넣으면 끝납니다.

## 방법 1: Cloudflare Workers

Node.js(LTS 버전, [nodejs.org](https://nodejs.org))와 무료 [Cloudflare](https://dash.cloudflare.com/sign-up) 계정이 필요합니다.

1. 키트를 받습니다.

   ```sh
   git clone https://github.com/postapad/postapad-relay.git
   cd postapad-relay
   ```

2. Cloudflare에 로그인합니다. 브라우저가 열리면 승인하세요.

   ```sh
   npx wrangler login
   ```

3. 배포합니다. Windows라면 `./deploy.sh` 대신 `.\deploy.ps1`을 실행하세요.

   ```sh
   ./deploy.sh
   ```

   스크립트는 릴리스에서 릴레이 묶음 파일을 내려받고, 이 키트의 `checksums.txt`에 고정된 SHA-256(릴리스에서 받은 값이 아님)과 맞는지 확인한 뒤, 고정된 버전의 wrangler로 배포합니다. 처음 실행하면 스크립트 옆에 `wrangler.toml`이 만들어집니다. 이 파일이 여러분의 설정 파일이며, 다음 실행부터는 그대로 유지됩니다.

4. 스크립트가 마지막에 출력하는 `wss://` 주소를 복사합니다. `wss://postapad-relay.<나의-서브도메인>.workers.dev/` 같은 모양입니다.

5. Postapad에서 **설정 > 공유 > 릴레이**를 열고, **추가**를 누른 뒤 주소를 붙여 넣고 **테스트**를 누릅니다.

직접 확인하고 싶다면 주소의 `https://` 버전을 브라우저로 열어 보세요. `WebSocket expected`라고 나오면 릴레이가 돌고 있는 것입니다.

### Cloudflare 설정 옵션

- **내 도메인 사용:** `wrangler.toml`에 route를 추가한 뒤(파일 안에 예시가 있습니다) `./deploy.sh`를 다시 실행하세요. 그 주소를 Postapad에 넣으면 됩니다.
- **토큰 모드:** 기본값에서는 주소를 아는 누구나 릴레이를 쓸 수 있습니다(요청 횟수 제한은 계속 적용됩니다). 내 기기만 쓰게 하려면 `wrangler.toml`에 `RELAY_CONFIG = '{"auth":"token"}'`을 넣고, 토큰마다 SHA-256 해시를 비밀 값으로 등록하세요.

  ```sh
  printf '%s' '내-토큰' | sha256sum    # 해시가 출력됩니다 (macOS: shasum -a 256)
  ./deploy.sh wrangler secret put RELAY_TOKEN_HASHES
  ./deploy.sh
  ```

  Postapad의 **설정 > 공유**에서 릴레이 옆 접근 토큰 칸에는 해시가 아니라 토큰 원문을 넣으세요. 토큰은 그 기기에만 저장되고, 연결의 첫 메시지로만 보내며 주소에는 절대 넣지 않습니다.
- **내 웹 앱에서만 쓰기:** `wrangler.toml`에 `RELAY_ALLOWED_ORIGINS = "https://내-postapad.example"`을 넣으면(여러 개는 쉼표로 구분) 다른 웹사이트가 방문자를 통해 내 한도를 쓰지 못합니다. 데스크톱 앱처럼 `Origin` 헤더를 보내지 않는 프로그램에는 영향이 없습니다. 비밀번호 역할은 하지 않으니, 접근 제한은 토큰 모드를 쓰세요.

## 방법 2: Docker

Docker와 Docker Compose가 있는 리눅스 서버(또는 다른 컴퓨터), 그 컴퓨터를 가리키는 도메인 이름, 인터넷에서 접근 가능한 80·443 포트가 필요합니다.

1. 키트를 받고 도메인을 설정합니다.

   ```sh
   git clone https://github.com/postapad/postapad-relay.git
   cd postapad-relay
   cp .env.example .env
   cp relay.example.toml relay.toml
   ```

   `.env`를 열어 `POSTAPAD_DOMAIN`을 도메인으로 고치세요. 예를 들면 `relay.example.com`입니다. 대부분은 `relay.toml`의 기본값 그대로 쓰면 됩니다. 제한 값을 바꾸거나 토큰 모드를 켜고 싶을 때만 열어 보세요.

2. 릴레이를 실행합니다.

   ```sh
   docker compose up -d
   ```

   Caddy가 TLS 인증서를 알아서 받고 갱신합니다. 릴레이는 인터넷에 직접 열리지 않고, 앞단의 Caddy만 접근할 수 있습니다.

3. 확인합니다. `ok`가 나와야 합니다.

   ```sh
   curl https://relay.example.com/healthz
   ```

4. Postapad에서 **설정 > 공유 > 릴레이**를 열고 `wss://relay.example.com/`을 추가한 뒤 **테스트**를 누르세요.

## 업데이트

**Cloudflare:** `git pull`로 키트를 최신으로 받은 뒤 `./deploy.sh`를 실행합니다. 특정 버전을 쓰고 싶다면 먼저 버전을 지정하세요. `POSTAPAD_RELAY_VERSION=0.1.0 ./deploy.sh` (Windows에서는 먼저 `$env:POSTAPAD_RELAY_VERSION = "0.1.0"`을 실행합니다).

**Docker:** `git pull`로 키트를 최신으로 받은 뒤 다음을 실행합니다.

```sh
docker compose pull
docker compose up -d
```

Compose 파일은 릴레이 이미지를 다이제스트로 고정해 두므로, 키트와 이미지는 항상 짝이 맞습니다. 키트를 업데이트하는 것이 곧 릴레이를 업데이트하는 것입니다. 릴레이를 재시작하면 진행 중인 페어링은 끊기지만, 기기들이 알아서 다시 연결합니다. 릴레이는 디스크에 데이터를 저장하지 않으므로 따로 백업할 것도 없습니다.

## 로그

릴레이는 시작할 때의 메시지와 설정에 대한 경고만 기록합니다. 노트 내용, 방 식별자, 페어링 코드, 토큰, 클라이언트 주소는 어떤 경우에도 로그에 남지 않습니다.

- **Docker:** `docker compose logs -f relay`로 보고, Caddy 로그는 `docker compose logs -f caddy`로 봅니다.
- **Cloudflare:** `./deploy.sh wrangler tail`로 Worker의 로그를 실시간으로 볼 수 있습니다. 요청 기록은 Cloudflare 대시보드에서도 보이며, 이는 Cloudflare의 정책을 따릅니다.

## 제한

아래 값은 프로토콜의 기본값입니다. Docker에서는 `relay.toml`, Cloudflare에서는 `RELAY_CONFIG` 설정으로 바꿀 수 있습니다.

- 주소 하나당 동시 연결 8개, 페어링 코드 발급 분당 10회, 참여 분당 30회.
- 연결 하나당 초당 메시지 20개, 순간 허용량 60개.
- 아무도 쓰지 않는 방이나 페어링 코드는 10분 뒤 사라집니다.
- 동시에 최대 세션 방 10,000개와 페어링 방 2,000개. 연결 하나는 방 32개(그중 페어링 방 2개)에, 주소 하나는 자리 128개(그중 페어링 자리 16개)까지 쓸 수 있으며, IPv6 주소는 /64 네트워크 단위로 셉니다.
- 연결 하나는 페어링 코드를 동시에 4개, 주소 하나는 8개까지 열어 둘 수 있습니다. 아무도 참여하지 않은 코드는 만든 쪽이 떠나면 바로 풀립니다. 한도에 닿으면 Postapad가 릴레이가 바쁘다고 알려 주고 잠시 뒤에 다시 하라고 안내합니다.
- 중계 기능(포워더)은 기본적으로 꺼져 있습니다. 켜면 방 하나당 하루 64 MiB까지 전달합니다.

Cloudflare 무료 플랜에는 자체 요청 수와 Durable Object 한도가 있습니다. 릴레이는 재시작 뒤에도 남아야 하는 것(누가 어느 자리에 있는지, 코드 표)만 바뀐 뒤 몇 초 있다가, 바뀌었을 때만 저장하므로 평소 사용으로는 무료 플랜의 하루 쓰기 한도에 한참 못 미칩니다. 사용량이 아주 많으면 한도에 닿을 수 있고, 그러면 한도가 초기화될 때까지 릴레이가 응답하지 않을 수 있습니다.

## 문제 해결

- **배포 중 "not logged in"이 나옴:** `npx wrangler login`을 실행한 뒤 `./deploy.sh`를 다시 실행하세요.
- **배포 중 "download failed"가 나옴:** 해당 버전의 릴리스가 아직 공개되지 않았거나 버전이 잘못되었습니다. [postapad/postapad](https://github.com/postapad/postapad/releases)의 Releases 페이지를 확인하세요.
- **"checksum mismatch"가 나옴:** 내려받은 파일이 이 키트에 고정된 묶음 파일과 다릅니다. 아무것도 배포되지 않았습니다. 스크립트를 다시 실행하고, 계속 실패하면 그 파일은 쓰지 말고 프로젝트 이슈에 알려 주세요.
- **Postapad가 연결하지 못한다고 말함:** 주소가 `wss://`로 시작하고 `/`로 끝나는지 확인하세요. 브라우저에서 `https://` 버전이 열리는지(Cloudflare), 또는 `/healthz`가 `ok`를 주는지(Docker) 보세요.
- **Docker: 인증서 오류 또는 응답 없음:** 도메인이 이 컴퓨터를 가리키는지, 80·443 포트가 열려 있는지 확인하고, `docker compose logs caddy`에 오류가 없는지 보세요. 처음에는 Caddy가 인증서를 받는 데 몇 분 걸릴 수 있습니다.
- **Docker: 실행할 때 "invalid reference format"이 나옴:** 키트에 아직 이미지 다이제스트가 없습니다. 개발 브랜치 말고 공개된 릴레이 릴리스에서 키트를 받으세요.
- **Docker: `relay.toml`을 고쳤는데 반영되지 않음:** `docker compose restart relay`를 실행하세요.
- **Postapad에 "rate-limited"가 나옴:** 한 주소에서 요청이 너무 많습니다. 1분쯤 기다렸다가 다시 시도하세요.
- **페어링 코드가 만료되었거나 알 수 없다고 나옴:** Postapad에서 새 코드를 만드세요. 코드는 10분간 유효합니다.
- **Cloudflare: `wrangler.toml`이나 토큰 비밀 값을 바꿈:** 변경 사항을 배포하려면 `./deploy.sh`를 다시 실행하세요.
