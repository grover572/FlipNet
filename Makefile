.PHONY: build app dmg run clean

build:
	swift build

app:
	./scripts/build-app.sh release

dmg:
	./scripts/build-dmg.sh

run:
	swift run FlipNet

clean:
	swift package clean
	rm -rf .build-app
