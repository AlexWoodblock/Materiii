# MusicPlayerApp

## Prerequisites

Install the required tools via Homebrew:

```bash
brew install xcodegen swiftlint swiftformat lefthook
```

## Setup

```bash
# Generate the Xcode project
xcodegen generate

# Install pre-commit hooks (formatting + linting)
lefthook install
```

Open `MusicPlayerApp.xcodeproj` and run on an iOS 17+ device or simulator.

## How to prepare the project for running on an iOS device

1. Run `xcodegen generate`