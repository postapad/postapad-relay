# Postapad relay

Run a relay so your Postapad devices can find each other and send notes over the internet. This kit sets one up in about 15 minutes, either on Cloudflare's free plan or in Docker on a server you control. [한국어](README.ko.md)

> **Not yet tested on a real deployment.** Relay 0.1.0 passes the automated tests, but nobody has yet run this kit end to end on a real Cloudflare account or a real server. The steps below may have gaps. If something does not work, please [open an issue](https://github.com/postapad/postapad/issues).

## What a relay is

Postapad sends notes directly between your devices when it can. When two devices cannot reach each other directly (they are on different networks, or behind routers that block connections), they need a relay. The relay is a small server that lets the two devices find each other and set up a connection. If the relay operator turns on the forwarder, it can also pass the encrypted data along when a direct connection is impossible.

Notes are encrypted on the sending device before they leave it, and only the receiving device can decrypt them. The relay carries encrypted bytes. It never has the keys.

## What the relay can and cannot see

The relay is run by whoever deploys it. That may be you, or the Cloudflare account you use. Here is what it sees.

**It can see:**

- The network address of each connected device, held in memory for rate limits. The relay does not write it to its logs.
- Room identifiers. While a pairing code is open, the room is the short slot number from the code (for example `42`). For devices that are already paired, the room is a random-looking key that changes every day, so the relay cannot link the same pair across days.
- When messages are sent, roughly how big they are, and how many devices are in a room.

**It cannot see:**

- Note text, titles, attachments, or anything else inside a shared note. Everything after the pairing step is encrypted end to end.
- The six digits of a pairing code. Only the slot number reaches the relay.
- Passphrases, keys, or the contents of messages.

Anyone who gets access to the relay's logs or memory gets the same list above and nothing more. The relay does not log note content, room identifiers, pairing codes, tokens or client addresses.

Cloudflare keeps its own platform logs under its own terms, and that is separate from what the relay itself does.

## Choose a path

- **Cloudflare Workers (free, no server to run).** Good if you want the least work. It needs a free Cloudflare account and Node.js.
- **Docker on your own server.** Good if you already have a server and a domain name. It needs Docker, a domain pointing at the server, and ports 80 and 443 open.

Both give you a `wss://` address. You paste that address into Postapad and you are done.

## Path 1: Cloudflare Workers

You need Node.js (the LTS version from [nodejs.org](https://nodejs.org)) and a free [Cloudflare](https://dash.cloudflare.com/sign-up) account.

1. Get the kit.

   ```sh
   git clone https://github.com/postapad/postapad-relay.git
   cd postapad-relay
   ```

2. Log in to Cloudflare. This opens your browser; approve the request.

   ```sh
   npx wrangler login
   ```

3. Deploy. On Windows, run `.\deploy.ps1` instead.

   ```sh
   ./deploy.sh
   ```

   The script downloads the relay bundle from the release, checks its SHA-256 against the digest pinned in this kit's `checksums.txt` (not one fetched from the release), and deploys it with a pinned version of wrangler. The first run creates `wrangler.toml` next to the script. It is your settings file, and later runs keep it.

4. Copy the `wss://` address that the script prints at the end. It looks like `wss://postapad-relay.<your-subdomain>.workers.dev/`.

5. In Postapad, open **Settings > Sharing > Relays**, choose **Add**, paste the address, and press **Test**.

To check the relay yourself, open the `https://` version of the address in a browser. It should say `WebSocket expected`. That means the relay is running.

### Cloudflare options

- **Your own domain:** add a route to `wrangler.toml` (the example is in the file), then run `./deploy.sh` again. Use that address in Postapad.
- **Token mode:** by default anyone who knows the address can use the relay (rate limits still apply). To allow only your devices, set `RELAY_CONFIG = '{"auth":"token"}'` in `wrangler.toml`, then store the SHA-256 of each token as a secret:

  ```sh
  printf '%s' 'your-token' | sha256sum    # prints the hash (macOS: shasum -a 256)
  ./deploy.sh wrangler secret put RELAY_TOKEN_HASHES
  ./deploy.sh
  ```

  Paste the token itself (not its hash) into the access token field next to the relay in **Settings > Sharing**. Postapad keeps it on that device only and sends it in the first message on the connection, never in the address.
- **Only your own web app:** set `RELAY_ALLOWED_ORIGINS = "https://your-postapad.example"` (several origins separated by commas) in `wrangler.toml` so other websites cannot make their visitors use your quota. Programs that send no `Origin` header, such as the desktop app, are not affected. It is not a password; use token mode for that.

## Path 2: Docker

You need a Linux server (or any machine) with Docker and Docker Compose, a domain name whose address points at that machine, and ports 80 and 443 open to the internet.

1. Get the kit and set your domain.

   ```sh
   git clone https://github.com/postapad/postapad-relay.git
   cd postapad-relay
   cp .env.example .env
   cp relay.example.toml relay.toml
   ```

   Edit `.env` and set `POSTAPAD_DOMAIN` to your domain, for example `relay.example.com`. The defaults in `relay.toml` are fine for most people. Open it if you want to change limits or turn on token mode.

2. Start the relay.

   ```sh
   docker compose up -d
   ```

   Caddy gets and renews the TLS certificate by itself. The relay is not published to the internet directly; only Caddy is.

3. Check it. This should print `ok`.

   ```sh
   curl https://relay.example.com/healthz
   ```

4. In Postapad, open **Settings > Sharing > Relays**, add `wss://relay.example.com/`, and press **Test**.

## Updating

**Cloudflare:** pull the newest kit with `git pull`, then run `./deploy.sh`. To pick a specific release, set the version first: `POSTAPAD_RELAY_VERSION=0.1.0 ./deploy.sh` (on Windows, `$env:POSTAPAD_RELAY_VERSION = "0.1.0"` first).

**Docker:** pull the newest kit with `git pull`, then:

```sh
docker compose pull
docker compose up -d
```

The compose file pins the relay image by digest, so a kit and its image always match. Updating the kit is what updates the relay. Restarting the relay drops open pairings, and devices reconnect on their own. The relay keeps no data on disk, so there is nothing to back up.

## Logs

The relay writes only startup messages and warnings about its settings. It never logs note content, room identifiers, pairing codes, tokens or client addresses.

- **Docker:** `docker compose logs -f relay`. Caddy's logs are `docker compose logs -f caddy`.
- **Cloudflare:** `./deploy.sh wrangler tail` streams the Worker's logs. Cloudflare's dashboard also shows requests, under Cloudflare's own terms.

## Limits

These are the protocol defaults. You can change them in `relay.toml` (Docker) or in the `RELAY_CONFIG` setting (Cloudflare).

- 8 connections per address, and 10 pairing codes and 30 joins per minute per address.
- 20 messages per second per connection, with a burst of 60.
- A room or pairing code lasts 10 minutes when nobody uses it.
- Up to 10,000 session rooms and 2,000 pairing rooms at once. One connection may sit in 32 rooms (2 of them pairing rooms), and one address may hold 128 seats (16 of them pairing seats), counting IPv6 addresses by their /64 network.
- One connection may have 4 pairing codes open at once, and one address 8. A code that nobody joined is released when its owner leaves. When a limit is reached, Postapad says the relay is busy and to try again in a minute.
- The forwarder is off by default. When it is on, it allows 64 MiB per room per day.

The Cloudflare free plan has its own request and Durable Object limits. The relay saves only what must survive a restart (who holds which seat, and the code table), a few seconds after a change and only when it changed, so everyday use stays far below the plan's daily write allowance. A very busy relay can still reach the limits, and then it may stop answering until the limit resets.

## Troubleshooting

- **"not logged in" from deploy:** run `npx wrangler login`, then run `./deploy.sh` again.
- **"download failed" from deploy:** the release for your relay version is not published yet, or the version is wrong. Check the Releases page of [postapad/postapad](https://github.com/postapad/postapad/releases).
- **"checksum mismatch":** the download is not the bundle this kit pins. Nothing was deployed. Run the script again; if it still fails, do not use the bundle and ask in the project's issues.
- **Postapad says it cannot connect:** check that the address starts with `wss://`, that it ends with `/`, and that `https://` version of it opens in a browser (Cloudflare) or `/healthz` answers `ok` (Docker).
- **Docker: certificate error or no answer:** the domain must point at this machine, ports 80 and 443 must be open, and `docker compose logs caddy` should show no errors. Caddy needs a few minutes the first time.
- **Docker: "invalid reference format" when starting:** the kit's compose file has no image digest yet. Get the kit from a published relay release instead of a development branch.
- **Docker: a change to `relay.toml` has no effect:** run `docker compose restart relay`.
- **"rate-limited" in Postapad:** too many requests from one address. Wait a minute and try again.
- **A pairing code says it expired or is unknown:** create a new code in Postapad. Codes last 10 minutes.
- **Cloudflare: changed `wrangler.toml` or the token secret:** run `./deploy.sh` again so the change is deployed.
