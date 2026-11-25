.PHONY: admin-build build check format lint project test

build:
	swift build

test:
	swift test

admin-build:
	xcodebuild -project DedicationsManagement.xcodeproj \
		-scheme DedicationsAdmin \
		-destination 'generic/platform=iOS Simulator' \
		CODE_SIGNING_ALLOWED=NO \
		build

lint:
	xcrun swift-format lint --recursive Sources Tests Apps

format:
	xcrun swift-format format --in-place --recursive Sources Tests Apps

project:
	xcodegen generate

check: lint test admin-build
