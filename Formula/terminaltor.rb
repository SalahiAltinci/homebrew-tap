class Terminaltor < Formula
  desc "Drop-down terminal with tabs, splits and configurable shortcuts"
  homepage "https://github.com/SalahiAltinci/terminaltor"
  url "https://github.com/SalahiAltinci/terminaltor/archive/refs/tags/v0.5.1.tar.gz"
  sha256 "88be8712d7fc345032f5a7461648cbfbaaf4084168c9f0346719f8b62b1d1088"
  license "MIT"
  head "https://github.com/SalahiAltinci/terminaltor.git", branch: "main"

  bottle do
    root_url "https://ghcr.io/v2/salahialtinci/tap"
    manifest_sha256 "5d3fa8ef5cc5dfada29e3aa9686a86c7309f006de09ce98080ded83c7b95166a"
    sha256 cellar: :any_skip_relocation, arm64_tahoe: "6f9e36e84dab2dbd46eb851eb644cceb29b19aacee945547eaecd1ba2236863a"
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
