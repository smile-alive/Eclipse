# 用 .noindex 避免 Spotlight 同时列出构建产物和已安装的 Eclipse。
DERIVED := build/DerivedData.noindex
CORE := Packages/EclipseCore
# 本机的签名信息只从环境变量读，不写进仓库。
APP_BUNDLE_PREFIX ?= app
BUNDLE_ID := $(APP_BUNDLE_PREFIX).eclipse.Eclipse
# Team ID 写成 $$VAR，由 shell 展开，make 打印命令时不会带出它的值。
# 没有 Team ID 时用临时签名，只用来确认能编译。
XCODEBUILD := xcodebuild -project Eclipse.xcodeproj -scheme Eclipse -derivedDataPath $(DERIVED) -quiet \
	-destination 'platform=macOS,arch=arm64' \
	APP_TEAM_ID="$$APP_TEAM_ID" APP_BUNDLE_PREFIX=$(APP_BUNDLE_PREFIX) \
	$(if $(APP_TEAM_ID),,CODE_SIGN_IDENTITY=-)
APP := $(DERIVED)/Build/Products/Debug/Eclipse.app
RELEASE_APP := $(DERIVED)/Build/Products/Release/Eclipse.app
DMGBUILD_VERSION := 2.0.0
DMGBUILD_ENV := build/dmgbuild-$(DMGBUILD_VERSION)
DMGBUILD := $(DMGBUILD_ENV)/bin/dmgbuild
# 请 Eclipse 自己退出，它会先等正在进行的移动做完，再把已经退出的 App 藏好。15 秒内没退出就停下，不强杀。
# 用 lsappinfo 判断是否退出：要等 LaunchServices 注销旧实例，否则 open 仍会尝试激活它并报 -600。
QUIT = osascript -l JavaScript -e 'ObjC.import("AppKit"); var apps = $$.NSRunningApplication.runningApplicationsWithBundleIdentifier("$(BUNDLE_ID)"); for (var i = 0; i < apps.count; i++) apps.objectAtIndex(i).terminate' >/dev/null; \
	for i in $$(seq 1 75); do [ -z "$$(lsappinfo find bundleid=$(BUNDLE_ID))" ] && break; sleep 0.2; done; \
	if [ -n "$$(lsappinfo find bundleid=$(BUNDLE_ID))" ]; then echo "error: Eclipse is still running, quit it and run again"; exit 1; fi

.PHONY: help generate build test lint format check hooks run release install dmg clean

help:
	@awk -F ':.*## ' '/^[a-z-]+:.*## / { printf "%-15s %s\n", $$1, $$2 }' Makefile

need-%:
	@test -n "$${$*}" || { echo "error: $* is not set, see Install in README.md"; exit 1; }

generate: ## create Eclipse.xcodeproj from project.yml
	xcodegen generate --quiet

build: generate ## build the app (Debug)
	$(XCODEBUILD) -configuration Debug build

test: ## run the EclipseCore unit tests
	swift test --package-path $(CORE)

# 单独检查 git ls-files 的退出状态，避免获取文件列表失败时 lint 误报通过。
SWIFT_FILES = git ls-files -z -co --exclude-standard '*.swift' > build/swift-files || exit 1

lint: ## check formatting and lint rules, fails on any finding
	@mkdir -p build && $(SWIFT_FILES) && xargs -0 swift format lint --strict --parallel < build/swift-files

format: ## rewrite sources in place
	@mkdir -p build && $(SWIFT_FILES) && xargs -0 swift format format --in-place --parallel < build/swift-files

check: lint test build ## lint, test and build, the gate before committing

hooks: ## run make lint before every git commit
	git config core.hooksPath .githooks

run: need-APP_TEAM_ID build ## build, quit the running Eclipse, launch the new one
	@$(QUIT)
	open $(APP)

release: need-APP_TEAM_ID generate
	$(XCODEBUILD) -configuration Release build

install: release ## replace /Applications/Eclipse.app with a fresh Release build and launch it
	@$(QUIT)
	@if [ -e /Applications/Eclipse.app ]; then trash /Applications/Eclipse.app; fi
	ditto $(RELEASE_APP) /Applications/Eclipse.app
	open /Applications/Eclipse.app

# 用 dmgbuild，因为它直接写 .DS_Store，不像 create-dmg 那样要打开访达窗口。
$(DMGBUILD):
	python3 -m venv $(DMGBUILD_ENV)
	$(DMGBUILD_ENV)/bin/pip install --quiet --disable-pip-version-check dmgbuild==$(DMGBUILD_VERSION)

dmg: release $(DMGBUILD) ## pack the Release app into build/Eclipse-<version>.dmg
	@version=$$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' $(RELEASE_APP)/Contents/Info.plist) && \
		$(DMGBUILD) -s DMG/settings.py -D app=$(RELEASE_APP) -D background=DMG/background.png \
			Eclipse build/Eclipse-$$version.dmg && \
		echo "built build/Eclipse-$$version.dmg"

clean: ## move build outputs and the generated project to the Trash
	trash build Eclipse.xcodeproj $(CORE)/.build 2>/dev/null || true
