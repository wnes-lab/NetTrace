app = NetTrace.app/Contents
.PHONY: build test
build:
	swift build -c release
	mkdir -p $(app)/MacOS $(app)/Resources
	xcrun actool Assets/NetTrace.icon --compile $(app)/Resources --platform macosx --minimum-deployment-target 14.0 --app-icon NetTrace --output-partial-info-plist .build/icon-info.plist --output-format human-readable-text
	cp Assets/NetTrace.icon/Assets/Trace.svg $(app)/Resources/
	cp Info.plist $(app)/
	cp "$$(swift build -c release --show-bin-path)/NetTrace" $(app)/MacOS/
	codesign --force --sign - NetTrace.app
	codesign --verify --strict NetTrace.app
test:
	swift test
