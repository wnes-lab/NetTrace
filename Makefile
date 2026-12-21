app = NetTrace.app/Contents
release_dir = .build/release-artifacts
version = $(shell /usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Info.plist)
arm_build = swift build -c release --scratch-path .build/release-arm64 --triple arm64-apple-macosx14.0
intel_build = swift build -c release --scratch-path .build/release-x86_64 --triple x86_64-apple-macosx14.0

.PHONY: build release test
build:
	swift build -c release
	mkdir -p $(app)/MacOS $(app)/Resources
	xcrun actool Assets/NetTrace.icon --compile $(app)/Resources --platform macosx --minimum-deployment-target 14.0 --app-icon NetTrace --output-partial-info-plist .build/icon-info.plist --output-format human-readable-text
	cp Assets/NetTrace.icon/Assets/Trace.svg $(app)/Resources/
	cp Info.plist $(app)/
	cp "$$(swift build -c release --show-bin-path)/NetTrace" $(app)/MacOS/
	codesign --force --sign - NetTrace.app
	codesign --verify --strict NetTrace.app

release: build
	$(arm_build)
	$(intel_build)
	mkdir -p "$(release_dir)"
	@set -eu; \
	stage=$$(mktemp -d "$(release_dir)/stage.XXXXXX"); \
	trap 'rm -rf "$$stage"' EXIT; \
	ditto NetTrace.app "$$stage/NetTrace.app"; \
	binary="$$stage/NetTrace.app/Contents/MacOS/NetTrace"; \
	lipo -create -output "$$binary" \
		"$$($(arm_build) --show-bin-path)/NetTrace" \
		"$$($(intel_build) --show-bin-path)/NetTrace"; \
	archs=$$(lipo -archs "$$binary"); \
	case "$$archs" in \
		"arm64 x86_64"|"x86_64 arm64") ;; \
		*) echo "Expected arm64 and x86_64, got: $$archs" >&2; exit 1 ;; \
	esac; \
	codesign --force --sign - "$$stage/NetTrace.app"; \
	codesign --verify --strict --all-architectures "$$stage/NetTrace.app"; \
	ln -s /Applications "$$stage/Applications"; \
	hdiutil create -ov -format UDZO -volname NetTrace -srcfolder "$$stage" \
		"$(release_dir)/NetTrace-$(version)-universal.dmg"

test:
	swift test
