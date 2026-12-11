# One-word commands for Kit config, the allow list and CI.
XCB = xcodebuild -project Switchboard.xcodeproj -scheme Switchboard \
	-destination 'platform=macOS' -derivedDataPath .build/DerivedData -quiet
SOURCES = Switchboard SwitchboardTests

.PHONY: install build test fmt lint run

install:
	xcodegen generate --quiet

build: install
	$(XCB) build

test: install
	$(XCB) test

fmt:
	swift format --in-place --recursive $(SOURCES)

lint:
	swift format lint --strict --recursive $(SOURCES)

run: build
	open .build/DerivedData/Build/Products/Debug/Switchboard.app
