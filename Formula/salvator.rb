class Salvator < Formula
  desc "Small, native torrent client"
  homepage "https://github.com/SalahiAltinci/salvator"
  url "https://github.com/SalahiAltinci/salvator/archive/refs/tags/v0.3.0.tar.gz"
  sha256 "eef7374ff32c1f740799c596e0b7832a18c1cef7cf2cec68fd4fac93a5b11b29"
  license "MIT"
  head "https://github.com/SalahiAltinci/salvator.git", branch: "main"

  bottle do
    root_url "https://ghcr.io/v2/salahialtinci/tap"
    manifest_sha256 "5b366518930748cb5ca0eac59d60b465336bc079d0fe321d9a3d00c612a66899"
    sha256 cellar: :any_skip_relocation, arm64_tahoe: "1a89c0fc50b8267ee8fd61818c0b9163d7b339ae7c542b160fe5f941cc37e9c3"
  end

  depends_on "rust" => :build
  depends_on macos: :ventura

  # No separate `fetch` step: the build script of GPUI runs `cargo metadata`, which wants
  # to look up packages that the build itself does not use.
  def install
    ENV["CARGO_BUILD_JOBS"] = ENV.make_jobs.to_s
    system "./scripts/bundle.sh"
    prefix.install "dist/Salvator.app"

    # Through `open`, so the app does not belong to the terminal that started it.
    (bin/"salvator").write <<~SH
      #!/bin/bash
      exec /usr/bin/open "#{opt_prefix}/Salvator.app"
    SH
  end

  def caveats
    <<~EOS
      Start Salvator with:
        salvator

      To see it in the Applications folder:
        ln -s #{opt_prefix}/Salvator.app /Applications/
    EOS
  end

  test do
    app = prefix/"Salvator.app"
    system "/usr/bin/codesign", "--verify", "--strict", app
    plist = app/"Contents/Info.plist"
    assert_equal version.to_s,
                 shell_output("/usr/bin/plutil -extract CFBundleShortVersionString raw #{plist}").chomp
  end
end
