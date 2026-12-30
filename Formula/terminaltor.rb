class Terminaltor < Formula
  desc "Drop-down terminal with tabs, splits and configurable shortcuts"
  homepage "https://github.com/SalahiAltinci/terminaltor"
  url "https://github.com/SalahiAltinci/terminaltor/archive/refs/tags/v0.5.0.tar.gz"
  sha256 "9536a9bd0db5e81cb8294e60dc4adb65a280db32eea7481db5ebc2d209dc2b37"
  license "MIT"
  head "https://github.com/SalahiAltinci/terminaltor.git", branch: "main"

  bottle do
    root_url "https://ghcr.io/v2/salahialtinci/tap"
    manifest_sha256 "c9949c225343e629cc76b422134b9d2aedaba4dabb1852f5233383aaa2ff1e7e"
    sha256 cellar: :any_skip_relocation, arm64_tahoe: "697e3af34b8ec7d70a10761434fca6b4e54d891415935dc3993b6675f0fd5845"
  end

  depends_on "rust" => :build
  depends_on macos: :ventura

  # No separate `fetch` step: the build script of GPUI runs `cargo metadata`, which wants
  # to look up packages that the build itself does not use.
  def install
    ENV["CARGO_BUILD_JOBS"] = ENV.make_jobs.to_s
    system "./scripts/bundle.sh"
    prefix.install "dist/Terminaltor.app"

    # Through `open`, so the app does not belong to the terminal that started it.
    (bin/"terminaltor").write <<~SH
      #!/bin/bash
      exec /usr/bin/open "#{opt_prefix}/Terminaltor.app"
    SH
  end

  def caveats
    <<~EOS
      Start Terminaltor with:
        terminaltor
      Then press Ctrl+F12 to open and close it. On Mac keyboards that is fn+Ctrl+F12.

      To see it in the Applications folder:
        ln -s #{opt_prefix}/Terminaltor.app /Applications/
    EOS
  end

  service do
    run [opt_prefix/"Terminaltor.app/Contents/MacOS/terminaltor"]
    process_type :interactive
  end

  test do
    app = prefix/"Terminaltor.app"
    system "/usr/bin/codesign", "--verify", "--strict", app
    plist = app/"Contents/Info.plist"
    assert_equal version.to_s,
                 shell_output("/usr/bin/plutil -extract CFBundleShortVersionString raw #{plist}").chomp
  end
end
