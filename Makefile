# One-word commands for Kit config, the allow list and CI.
XCB = xcodebuild -project Slashie.xcodeproj -scheme Slashie \
	-destination 'platform=macOS' -derivedDataPath .build/DerivedData -quiet
SOURCES = Slashie SlashieTests scripts

.PHONY: install build test fmt lint run screenshots

install:
	xcodegen generate --quiet

# QA=<issue> gives the Debug app its own bundle ID, and so its own user defaults.
build: install
	$(XCB) build $(if $(QA),QA_BUNDLE_SUFFIX=.$(QA))

test: install
	$(XCB) test

fmt:
	swift format --in-place --recursive $(SOURCES)

lint:
	swift format lint --strict --recursive $(SOURCES)

run: build
	open .build/DerivedData/Build/Products/Debug/Slashie.app

# Release screenshots, from this checkout's build on sample data (docs/releasing.md).
screenshots:
	$(if $(VERSION),,$(error Usage: make screenshots VERSION=<x.y.z>))
	$(MAKE) build QA=shots
	swift -O scripts/screenshots.swift $(VERSION)
