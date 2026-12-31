class Salvator < Formula
  desc "Small, native torrent client"
  homepage "https://github.com/SalahiAltinci/salvator"
  url "https://github.com/SalahiAltinci/salvator/archive/refs/tags/v0.2.0.tar.gz"
  sha256 "7fa63598c10d7a6833d695aaec4e9de3a56e82160f2bfbf2dffd6e670def7d78"
  license "MIT"
  head "https://github.com/SalahiAltinci/salvator.git", branch: "main"

  bottle do
    root_url "https://ghcr.io/v2/salahialtinci/tap"
    manifest_sha256 "859c430fe4acb8cb5f6fb14f32f9bc01813069f6407d471c98ffdc6d8bf62414"
    sha256 cellar: :any_skip_relocation, arm64_tahoe: "1134e0d608793b65864b5853bd610f10d889d346d7dbab4673958348db125d3d"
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
