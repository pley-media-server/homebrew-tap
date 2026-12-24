# Pley for Homebrew

Installs the [Pley](https://github.com/pley-media-server/pley) media server
on a Mac with Apple silicon, and keeps it up to date with the rest of your
Homebrew. It comes with its own FFmpeg, which transcodes on the Mac's GPU.

## Install

```sh
brew install pley-media-server/tap/pley
brew services start pley
```

Pley now runs in the background, and starts again when you log in. Don't use
`sudo` with `brew services`: Pley would run as root, with a data folder of
its own.

It has no menu bar icon: for that, use
[PleyServer](https://github.com/pley-media-server/pley/blob/master/deploy/README.md#macos),
the Mac app.

To set up a new server, open the link this prints. It carries a one-time
setup code, from a log only you can read:

```sh
grep -o 'http://.*/setup?code=[^ ]*' ~/Library/Application\ Support/pley/logs/pley.log | tail -1
```

Afterwards Pley is at <http://localhost:7539>. macOS may ask to let it find
devices on your local network, and open folders such as Downloads or an
external drive: Pley needs the first to find Google Cast and AirPlay devices
and to be found by its apps, and the second for the media you keep there. It
may ask again after an update.

## Update

```sh
brew update && brew upgrade pley
```

Then, when there was a new version, restart Pley. Homebrew doesn't, and the
version from before runs on until you do:

```sh
brew services restart pley
```

A new release of Pley is usually here within half a day.

## Coming from PleyServer, or the archive

All of them keep their data in `~/Library/Application Support/pley`, so your
server stays as it is. Only one can run at a time.

- **PleyServer:** untick **Start Pley at login** in its menu, quit it, and
  move it to the Trash. Then install as above.
- **The archive, with launchd:** stop it first:

  ```sh
  launchctl bootout gui/$(id -u)/pley.server
  rm ~/Library/LaunchAgents/pley.server.plist
  ```

## Uninstall

```sh
brew services stop pley
brew uninstall pley
```

Your data stays in `~/Library/Application Support/pley`. Move that folder to
the Trash to remove it too.

## Where the files come from

The formula installs the archive of
[Pley's releases](https://github.com/pley-media-server/pley/releases),
checked against its SHA-256. A
[workflow](.github/workflows/update.yml) looks for a new release a few times a day.
Before it changes the formula, it checks that Pley's own Release workflow
built the file on GitHub, from the commit the release is tagged on, and
installs and runs it on a Mac.

Report a problem with Pley, or with this formula, in
[Pley's issues](https://github.com/pley-media-server/pley/issues).
