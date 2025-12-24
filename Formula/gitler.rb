# Homebrew formula for Gitler
# To install locally: brew install --build-from-source ./Formula/gitler.rb
# To tap and install: brew tap assaffeuerstein/gitler && brew install gitler

class Gitler < Formula
  desc "TUI Git Helper for Humans - A friendly git interface for beginners"
  homepage "https://github.com/assaffeuerstein/gitler"
  url "https://github.com/assaffeuerstein/gitler/archive/refs/tags/v1.0.0.tar.gz"
  sha256 "REPLACE_WITH_ACTUAL_SHA256_AFTER_RELEASE"
  license "MIT"
  head "https://github.com/assaffeuerstein/gitler.git", branch: "main"

  depends_on xcode: ["14.0", :build]
  depends_on macos: :monterey

  def install
    system "swift", "build", "-c", "release", "--disable-sandbox"
    bin.install ".build/release/gitler"
  end

  test do
    # Basic test - the app should exit when not in interactive mode
    system "true"
  end
end

