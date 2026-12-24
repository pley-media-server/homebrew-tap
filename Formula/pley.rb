class Pley < Formula
  desc "Self-hosted media server for movies, shows, music and Live TV"
  homepage "https://github.com/pley-media-server/pley"
  # .github/update.sh sets these three at each release of the server.
  url "https://github.com/pley-media-server/pley/releases/download/release-2026-12-23/pley-server-0.1.34-macos-arm64.tar.gz"
  version "0.1.34"
  sha256 "da4da4c7e8b58542cdc75a7d00f21309878e4b0a400b1feac001b9c19c109885"
  # Pley's own, and that of the FFmpeg it comes with.
  license all_of: ["AGPL-3.0-only", "GPL-2.0-or-later"]

  livecheck do
    skip "updated by this tap's workflow"
  end

  depends_on arch: :arm64
  depends_on macos: :monterey

  def install
    prefix.install "LICENSE.txt", "LICENSING.md"
    # pley runs the transcoder beside it, and gives it the FFmpeg in
    # ffmpeg/bin. It looks for both by opt_libexec, where it is started from,
    # so a server that runs on after an upgrade, which removes the version it
    # was, still finds them.
    (libexec/"ffmpeg/bin").install "ffmpeg", "ffprobe"
    # All the rest, with what a later release may add; pley-ffmpeg has
    # FFmpeg's license and sources.
    libexec.install Dir["*"]
    # A script, not a link: pley doesn't follow links to itself.
    bin.write_exec_script opt_libexec/"pley"
  end

  def caveats
    <<~EOS
      To set up a new server, start it, then open the link this prints:
        grep -o 'http://.*/setup?code=[^ ]*' ~/Library/Application\\ Support/pley/logs/pley.log | tail -1

      Pley keeps its data in ~/Library/Application Support/pley, as PleyServer.app
      does: quit the app, and turn off its Start Pley at login, before you start
      this one.
    EOS
  end

  service do
    run [opt_libexec/"pley", "--no-tray"]
    # Not after it stopped by itself, without an error.
    keep_alive successful_exit: false
    stop_timeout 45
    # As the Mac app runs: else launchd limits FFmpeg's CPU and disk use too.
    process_type :interactive
    # No log_path: Pley keeps a log of its own, which only its user can read.
    # The log has the setup code, and Homebrew's logs are open to every user.
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/pley --version")
    assert_match "-pley", shell_output("#{libexec}/ffmpeg/bin/ffmpeg -version")

    port = free_port
    pid = spawn bin/"pley", "--no-tray", "--no-discovery", "--data-dir", testpath/"data",
                "--bind", "127.0.0.1:#{port}", "--plex-bind", "off", "--jellyfin-bind", "off"
    begin
      health = shell_output("curl --silent --fail --retry 20 --retry-delay 1 --retry-connrefused " \
                            "http://127.0.0.1:#{port}/api/health")
      assert_match "ok", health
    ensure
      Process.kill "TERM", pid
      Process.wait pid
    end
  end
end
