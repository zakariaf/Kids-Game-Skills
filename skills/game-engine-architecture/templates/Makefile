# Template Makefile for a kids' game built from an empty folder. Copy to the project root.
# Layout assumed: App/ (the iOS shell), Packages/Game/ (the engine package), Tools/ (a separate package with
# the bake tools and the review tool), scripts/check_layers.sh (copied from this skill).
#
# Pass SCRATCH=<folder> to keep build products out of the tree (useful when several agents share a machine).
SCRATCH_PACKAGE = $(if $(SCRATCH),--scratch-path $(SCRATCH)/package)
SCRATCH_TOOLS = $(if $(SCRATCH),--scratch-path $(SCRATCH)/tools)
SCRATCH_APP = $(if $(SCRATCH),-derivedDataPath $(SCRATCH)/app)
SHOTS ?= close opening scene_a scene_b
OUT ?= .build/frames
SOAK_MINUTES ?= 10

.PHONY: gen assets build check test soak frames all

# The Xcode project is generated from project.yml.
gen:
	xcodegen

# Every image and sound comes from code, deterministically: same inputs, same bytes.
assets:
	cd Tools && swift run $(SCRATCH_TOOLS) -c release ArtBake all ../App/Resources
	cd Tools && swift run $(SCRATCH_TOOLS) -c release SoundBake ../App/Resources/Audio

build: gen
	xcodebuild -project MyGame.xcodeproj -scheme MyGame -destination 'generic/platform=iOS Simulator' $(SCRATCH_APP) build

# Layering, pure modules and single owners, by grep: seconds, no build.
check:
	scripts/check_layers.sh Packages/Game/Sources App

# Release, because debug is too slow to simulate a busy scene at 60 fps. -enable-testing so @testable works in release.
# --no-parallel: world tests run on the main actor in simulated time while art and bodies load in real time;
# side by side they starve each other's background work and fail at random.
test: check
	cd Packages/Game && swift test $(SCRATCH_PACKAGE) -c release -Xswiftc -enable-testing --no-parallel

# Headless soak: minutes of simulated play with churn; counts must stay flat (see references/soak-and-lifetimes.md).
soak:
	cd Packages/Game && SOAK_MINUTES=$(SOAK_MINUTES) swift test $(SCRATCH_PACKAGE) -c release -Xswiftc -enable-testing --no-parallel --filter Soak

# Named review shots at the canonical device sizes, with checks.txt and timing.txt (render-judge-fix-loop).
frames:
	mkdir -p $(OUT)
	cd Tools && swift run $(SCRATCH_TOOLS) -c release Frames $(SHOTS) $(abspath $(OUT))

all: assets gen test frames
