class Terminaltor < Formula
  desc "Drop-down terminal with tabs, splits and configurable shortcuts"
  homepage "https://github.com/SalahiAltinci/terminaltor"
  url "https://github.com/SalahiAltinci/terminaltor/archive/refs/tags/v0.3.1.tar.gz"
  sha256 "b072e4efa6fa0e0839952be1e55465091a5e25c3698cd4203654d96b802d1896"
  license "MIT"
  head "https://github.com/SalahiAltinci/terminaltor.git", branch: "main"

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
