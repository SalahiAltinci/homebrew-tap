class Terminaltor < Formula
  desc "Drop-down terminal with tabs, splits and configurable shortcuts"
  homepage "https://github.com/SalahiAltinci/terminaltor"
  url "https://github.com/SalahiAltinci/terminaltor/archive/refs/tags/v0.5.3.tar.gz"
  sha256 "c005ed7dca9fd39ff50261c91e8be8d50dcd1b9bcccb7d9fb55ca89154d89f79"
  license "MIT"
  head "https://github.com/SalahiAltinci/terminaltor.git", branch: "main"

  bottle do
    root_url "https://ghcr.io/v2/salahialtinci/tap"
    manifest_sha256 "114f1dc6817e548c42e625d30dee8658b0f9067f2b61393e5e247f4ab0916f2b"
    sha256 cellar: :any_skip_relocation, arm64_tahoe: "3899a398891f70592f5a714f71d4606e60a698662ae12c7f88f1e90ec5a3612a"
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
