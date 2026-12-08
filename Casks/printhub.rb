cask "printhub" do
  version "0.2.2"
  sha256 "2dd56dc8b83107ecd8b02096c8f427fbb6edb410d2c7f1e8f95407383c7ced5d"

  url "https://github.com/frankt2012/PrintHub/releases/download/v#{version}/PrintHub-#{version}.dmg"
  name "PrintHub"
  desc "Native macOS control room for Creality 3D printers"
  homepage "https://github.com/frankt2012/PrintHub"

  depends_on macos: :sonoma

  app "PrintHub.app"

  zap trash: [
    "~/Library/Application Support/PrintHub",
    "~/Library/Preferences/com.franktriolo.printhub.plist",
  ]
end
