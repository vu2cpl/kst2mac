# KST2Mac

Native macOS SwiftUI client for the [ON4KST](https://www.on4kst.info/) VHF /
UHF / microwave / EME chat — the DX-liaison chat VHF operators keep open
next to the radio during a lift or a contest.

Named after and modelled on [KST2Me](https://www.rudius.net/oz2m/software/kst2me)
by Bo **OZ2M**, the long-standing Windows client. The protocol work here is
original — written from packet captures of the live service, see
[docs/PROTOCOL.md](docs/PROTOCOL.md) — but the interaction design follows
OZ2M's, and the highlight conventions it implements (`/CQ`, preamble,
watches, and their precedence and colours) are taken directly from the
KST2Me manual so that operators who know one can read the other. The spot
and name filter lists are OZ2M's own data files, shipped with KST2Me and
used here with credit — see **Filtering junk** below. The alert sounds are
his too, and are not bundled: point Settings ▸ Sounds at them by copying
`cq.wav`, `preamble.wav` and `watch.wav` out of a KST2Me install into
`~/Library/Sounds`.

## Status

**v1.1.3 — in daily use.** Connects, logs in, joins a room, shows the
traffic, sends messages and `/CQ` directed messages, and builds a station
table with distance and beam heading from your own square.

| Piece | State |
|---|---|
| Telnet codec (IAC stripping, option refusal) | done, unit-tested |
| Prompt-driven login state machine | done — CRLF-terminated prompts, 6 regression tests |
| Chat room list | done — all 13 rooms, transcribed from a live menu |
| Maidenhead distance / bearing | done, unit-tested |
| Password in Keychain | done |
| Station table | done — populated from the server roster, refreshed every 60s |
| User-list / roster parser | done — `/SHow USer`, prompt-delimited, unit-tested |
| Scrollback backfill on join | done — `/SHOW MSG` |
| Live room switching | done — `/CHAT`, no reconnect |
| Auto-reconnect | done — TCP keepalive spots a dead link; logs back in with backoff, at once when the network or Mac wakes |
| DX-cluster relay | done — serves spots on port 7373; verified feeding dxca |
| Alert sounds | done — per event, plays even when frontmost, burst-suppressed |
| Mention notifications | done — banner when not frontmost, plus Dock badge |
| Multiple windows | done — concurrent logins verified |
| Stacked / floating panes | done — add, close, or tear a pane into its own window with its connection intact |
| Watched callsigns | done — right-click a station to watch; their traffic is tinted |
| Highlight tiers | done — /CQ, preamble, watch, own; hues and precedence per the KST2Me manual |
| Preamble convention | done — incoming highlight, and optional for outgoing replies |
| Callsign colour identity | done — stable per-callsign colour in log and table |
| Banner collapsing | done — repeated join banners become one room divider |
| Command rate limiting | done — server allows ~1/min; app never spends your budget unasked |
| Chat message parser | done — verified against captured EU traffic (`HHMMZ CALL Name> …`) |
| Away / present status | done — the roster brackets away operators |
| HTML-escaped names | done — `Heinz 2 &amp; 4m` → `Heinz 2 & 4m` |
| Spot / name filtering | done — seeded from KST2Me's own lists, tiered, unit-tested |
| Update check | done — asks GitHub for the latest release once a day; since v1.1.1 |
| Map view | not planned |

## Install

**[Download the latest release](https://github.com/vu2cpl/kst2mac/releases/latest)**,
unzip, and drag `KST2Mac.app` to Applications.

Requires macOS 13 or later. Universal — Apple Silicon and Intel. Signed
with a Developer ID and notarised by Apple, so it opens normally with no
right-click-Open dance.

You need an ON4KST account (register at [on4kst.info](https://www.on4kst.info/)).
**Use a password you use nowhere else** — the chat runs on plain TCP with
no TLS, so it crosses the network in clear. That is a property of the
service, not of this client.

### Updates

About 10 seconds after launch, and then once a day for as long as it keeps
running, KST2Mac asks GitHub whether a newer release exists. If one does, it
shows the new version and its release notes: **Download** opens the release
page in your browser (nothing is downloaded or installed automatically),
**Skip This Version** keeps the automatic check quiet about that release,
**Remind Me Later** asks again at the next daily check. Only a successful
check counts towards the day: one that fails (offline, timeout, rate limit,
any other error) stays silent and is tried again about an hour later, or at
the next launch. Development builds (a version containing "dev") never check on their
own. Turn it off with **Settings ▸ Updates ▸ Check for
updates automatically**; **KST2Mac ▸ Check for Updates…** checks right away.
The only request is an anonymous
`GET https://api.github.com/repos/vu2cpl/kst2mac/releases/latest` — no
account or token, nothing sent beyond the app's name and version in the
User-Agent, and nothing to do with the ON4KST connection. (Since
v1.1.1.)

Since v1.1.2, when the update window
appears on its own (the automatic check) it no longer takes the keyboard
or brings KST2Mac forward — a chat line you are typing keeps the
keyboard — and none of its buttons is the default, so Return can never
open the browser: **Download** needs a click, Esc is **Remind Me Later**.
**Check for Updates…** still brings the window forward, also with no
default button.

## Build and run

```bash
swift build && swift run KST2Mac
```

For a drag-to-Applications bundle:

```bash
./build_app.sh
```

Then `cp -R "build/KST2Mac.app" /Applications/`. That build is ad-hoc
signed and arm64-only — fine locally, fast to iterate on.

For a distributable build — universal, Developer ID signed, hardened
runtime, notarised and stapled:

```bash
./notarize.sh
```

Tests:

```bash
swift test
```

## Setup

1. You need an ON4KST account — register at <https://www.on4kst.info/>.
2. **Use a password you use nowhere else.** The chat runs on plain TCP with
   no TLS, so it crosses the network in clear. This is a property of the
   service, not of this client.
3. Launch, open Settings (⌘,), and set your callsign, your locator
   (e.g. `MK83`), and save the password to the Keychain.
4. Press Connect. The room picker defaults to **144 / 432 MHz** — the busy
   European room. It stays live while connected, so switching room is one
   click and no reconnect.

   Note the region-3 rooms (**144 / 432 MHz IARU R3**, **50 MHz IARU R3**)
   are usually empty — an empty station table there is the room, not a
   fault.

## Safety note about sending

Once you are in a room, **anything written to the connection is broadcast
immediately** — the chat has no draft state or confirmation step. The client
is built around that:

- the composer is disabled until the login handshake is fully complete;
- `KSTConnection.send(_:)` refuses to write before that point;
- nothing is ever sent automatically.

## Source layout

```
Sources/KSTCore/       protocol layer — no UI, unit-testable
  Telnet.swift         IAC stripping + option refusal
  KSTConnection.swift  NWConnection client + login state machine
  LineParser.swift     chat-line classification
  Maidenhead.swift     locator → lat/lon, distance, bearing
  Keychain.swift       password storage
  Models.swift         ChatRoom, KSTLine, Station, KSTEvent
  Blocklist.swift      spot + name suppression rules
  BlocklistSeed.swift  generated — KST2Me's curated lists
Sources/KST2MacApp/     SwiftUI app
  UpdateChecker.swift   GitHub release check — identical in all VU2CPL apps
tools/KSTCapture/      transcript recorder for protocol work
tools/import-kst2me-lists.py
                       regenerates BlocklistSeed.swift from KST2Me
docs/PROTOCOL.md       what's verified vs inferred about the protocol
```

## Next step

The protocol layer is now verified against live traffic rather than
written from documentation — see [docs/PROTOCOL.md](docs/PROTOCOL.md) for
what is captured versus what is still inferred. The remaining unknowns are
join/leave notices and the `/SHow DX` spot format.

To capture more, record a transcript —

```bash
swift run KSTCapture --call VU2CPL --room 2 --probe
```

— and the roster parser can be written against real bytes. `--probe` runs
`/SHOW USER`, `/SHOW MSG 15`, `/SHOW CONFIG` and `/HELP` after joining; all
four reply privately to your own terminal and none post to the room. The
recorder mirrors traffic live and ticks a countdown, so a quiet room looks
different from a hung client.

See [docs/PROTOCOL.md](docs/PROTOCOL.md) for the full captured command set.

It prompts for the password with echo off and never writes it to the file.
Transcripts are git-ignored — they contain whatever the room said while you
were recording, and the login banner echoes your public IP.

## Rooms

Settings ▸ **Rooms** pins the rooms you use to the top of every pane's
picker, in an order you choose; the rest follow in the server's own order.
Defaults to Low Band and 50/70 MHz.

## Chat and commands

The message box does both. Plain text goes to the room; text beginning
`/` is a command to the server — `/SHOW CONFIG`, `/SHOW USER`, `/HELP`,
`/UNSET DX`. Command replies are private and appear in **Server output**,
which opens itself when you send one.

Settings are **per chat**, not per account — `/SET` in one room does not
carry to another. The app handles the one that matters: while the relay is
on, every room you enter gets `/SET DXCLX` automatically.

Each chat also carries only its own bands' spots, so a Low Band pane will
never show a 144 MHz spot. Open a pane per room to feed the relay widely;
spots are deduplicated across panes.

## Layout

Each pane shows chat on the left, with **DX spots** above **stations** on
the right — the arrangement KST2Me uses. Raw server output (banners,
`/HELP`, command replies) is behind the terminal button in the pane
header, off by default.

## Windows and panes

**+** in the toolbar adds a chat pane below, with its own room, roster and
connection. Each pane can be closed, or floated into its own window with
the window button in its header — floating keeps the connection, so you do
not re-login or lose the scrollback. **File ▸ New chat window** opens an
empty one.

## Multiple windows

**File ▸ New chat window** opens another window with its own connection,
so you can watch two rooms at once. Each window has its own room picker
and its own station table; settings (callsign, locator, server) stay
global.

The server allows several simultaneous logins on one callsign — three
windows in three rooms have been run with no session dropped — so no SSID
suffix is needed.

## Filtering junk

Two kinds of noise arrive with the traffic, and Settings ▸ **Filtering**
handles both using lists that ship with KST2Me itself — Bo OZ2M's
curation, built up over years of running these rooms.

**Bogus spotters.** 67 callsigns that produce busted spots. A spot from
one of them is dropped before it reaches the table *and* before it reaches
the relay, so nothing junk is forwarded to dxca under your login.

**The name field.** Operators park announcements, locators, antenna
descriptions and mode names in it, so the station table ends up showing
`Heinz InnovAntennas` instead of `Heinz`. 741 substring patterns strip
that back out, in three settings:

| Setting | What it uses | Effect |
|---|---|---|
| Off | nothing | names exactly as the server sends them |
| Longer fragments only (default) | patterns of 6+ characters | over a real 91-station roster capture this changed exactly one name |
| Everything KST2Me strips | all 741 | thorough, and known to overreach |

The full list's short end is ordinary English — `only`, `with`, `test` —
which is why it is not the default: on that same capture it turned
`TESTING` into `ING`. Try it, and drop back a step if a name looks wrong.

Your own additions, under **Your own additions**, always apply whatever
the setting above. One per line; `#` comments are ignored. For name
patterns the leading and trailing spaces are part of the pattern, so
`@ home` and `@home` are different rules.

The lists are baked into the binary rather than read from disk. To refresh
them from a newer KST2Me:

```bash
./tools/import-kst2me-lists.py ~/path/to/kst2me
```

## Feeding spots to a DX cluster client

Settings ▸ **DX spot relay** turns KST2Mac into a DX-cluster telnet node
that forwards ON4KST spots. Nothing is translated: with `/SET DXCLX` the
chat already emits standard fixed-column `DX de …` lines, so they are
passed through verbatim.

In [dxca](https://github.com/vu2cpl/dxca), add it as one more node:

```toml
[[cluster_nodes]]
name = "KST2Mac"
host = "127.0.0.1"
port = 7373
login_call = "VU2CPL"
```

Two things to know:

- Spots arrive **disabled** on the ON4KST side, but you do not have to
  remember that: while the relay is on, each pane sends `/SET DXCLX` when
  it joins, and switching the relay on mid-session asks every connected
  pane straight away.
- The feed is **unauthenticated** — anyone who connects gets the spots —
  so it binds `127.0.0.1` only. "Allow connections from the network"
  opens it to the LAN; leave it off unless something on another machine
  needs it.

## Capturing the spot format

Chat ▸ **Record spot-format transcript** runs `/SET DXCLX`, `/SHOW DX 10`,
`/SET DX`, `/SHOW DX 10` on the connected session — a minute apart, since
the server allows about one command a minute — and writes the raw replies
to `~/Desktop/kst2mac-spot-probe.txt`. Chat ▸ **Finish spot transcript**
closes the file after about four minutes.

Those two `/SET` commands change your own spot preferences on the server;
`/UNSET DX` puts them back. The transcript contains whatever the room said
while recording, and the login banner carries your public IP, so read it
before sharing.

## Text size

View ▸ Bigger text / Smaller text / Actual size (⌘+, ⌘-, ⌘0) scales every
font in the app. It defaults larger than the macOS norm because this is
read from across a shack.

## Conventions

Shack-wide rules apply (see `~/.claude/CLAUDE.md`): CDP (Commit, Document,
Push together), private GitHub repos unless explicitly published, credit
upstream authors where due. See `HANDOVER.md` for working notes.
