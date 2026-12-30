SWIFT_SOURCES := App Packages/EclipseCore/Sources Packages/EclipseCore/Tests Packages/EclipseCore/Package.swift
CORE := Packages/EclipseCore
# 用 .noindex 避免 Spotlight 同时列出构建产物和已安装的 Eclipse。
DERIVED := build/DerivedData.noindex
APP := $(DERIVED)/Build/Products/Debug/Eclipse.app
RELEASE_APP := $(DERIVED)/Build/Products/Release/Eclipse.app
APP_ID := app.eclipse.Eclipse
DMG := build/Eclipse.dmg
DMGBUILD_VERSION := 2.0.0
# 进程退出后要等 LaunchServices 注销旧实例，否则 open 仍会尝试激活它并报 -600。
QUIT_ECLIPSE = pkill -x Eclipse && while pgrep -qx Eclipse; do sleep 0.2; done; \
	for i in $$(seq 1 50); do [ -z "$$(lsappinfo find bundleid=$(APP_ID))" ] && break; sleep 0.2; done; true

.PHONY: help generate build test lint format check run package dmg install clean

help:
	@echo "generate  create Eclipse.xcodeproj from project.yml"
	@echo "build     build the Debug app"
	@echo "test      run EclipseCore unit tests"
	@echo "lint      check formatting and lint rules, fails on any finding"
	@echo "format    rewrite sources in place"
	@echo "check     lint, test, and build before committing"
	@echo "run       build, quit the running app, launch the new one"
	@echo "package   build the Release app"
	@echo "dmg       build the Release app and pack it into build/Eclipse.dmg"
	@echo "install   replace /Applications/Eclipse.app with a fresh Release build and launch it"
	@echo "clean     move build outputs and the generated project to the Trash"

generate:
	xcodegen generate --quiet

build: generate
	xcodebuild -project Eclipse.xcodeproj -scheme Eclipse -configuration Debug \
		-destination 'platform=macOS,arch=arm64' -derivedDataPath $(DERIVED) -quiet build

test:
	swift test --package-path $(CORE)

lint:
	swift format lint --strict --recursive --parallel $(SWIFT_SOURCES)

format:
	swift format format --in-place --recursive --parallel $(SWIFT_SOURCES)

check: lint test build

run: build
	@$(QUIT_ECLIPSE)
	open $(APP)

package: generate
	xcodebuild -project Eclipse.xcodeproj -scheme Eclipse -configuration Release \
		-destination 'platform=macOS,arch=arm64' -derivedDataPath $(DERIVED) -quiet build
	@echo "built $(RELEASE_APP)"

dmg: package
	@if [ -e $(DMG) ]; then trash $(DMG); fi
	uvx dmgbuild==$(DMGBUILD_VERSION) -s Config/DMG/settings.py -D app=$(RELEASE_APP) \
		-D background=Config/DMG/background.png Eclipse $(DMG)
	@echo "built $(DMG)"

install: package
	@$(QUIT_ECLIPSE)
	@if [ -e /Applications/Eclipse.app ]; then trash /Applications/Eclipse.app; fi
	ditto $(RELEASE_APP) /Applications/Eclipse.app
	open /Applications/Eclipse.app

clean:
	trash build Eclipse.xcodeproj $(CORE)/.build 2>/dev/null || true
