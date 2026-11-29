include build.env

# Everything except build and run goes through the builder image, so the only
# host requirement is Docker.
IN_CONTAINER := scripts/in-container.sh

.PHONY: build run run-uefi test verify screenshots diff assets clean

build:
	scripts/build.sh

run:
	scripts/run-vm.sh

run-uefi:
	scripts/run-vm.sh --uefi

test:
	$(IN_CONTAINER) scripts/smoke-test.sh

verify:
	$(IN_CONTAINER) scripts/verify-iso.sh

screenshots:
	$(IN_CONTAINER) scripts/screenshots.sh

diff:
	$(IN_CONTAINER) scripts/diff-upstream.sh

assets:
	$(IN_CONTAINER) assets/render.sh

clean:
	rm -rf out work
