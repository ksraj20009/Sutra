VERSION ?= v10.0.0
DIST_NAME := sutra-$(VERSION)-linux-x86_64
STAGE_DIR := dist/$(DIST_NAME)

.PHONY: build self-host test dist clean

build:
	mkdir -p build
	./sutra < src/sutra.sutra > build/sutra2
	chmod +x build/sutra2
	cp build/sutra2 sutra

self-host:
	./sutractl self-host

test:
	bash tests/run_tests.sh

dist:
	rm -rf dist
	mkdir -p $(STAGE_DIR)/studio/ui $(STAGE_DIR)/wasm
	cp sutra sutractl README.md LICENSE $(STAGE_DIR)/
	cp studio/sutra-studio studio/desktop_launcher.py $(STAGE_DIR)/studio/
	cp studio/ui/index.html $(STAGE_DIR)/studio/ui/
	cp site/sutra.wasm site/playground.html $(STAGE_DIR)/wasm/
	cp -R stdlib examples apps experimental docs install assets scripts $(STAGE_DIR)/
	find $(STAGE_DIR) \( -name '__pycache__' -o -name '*.pyc' \) -exec rm -rf {} +
	chmod +x $(STAGE_DIR)/sutra $(STAGE_DIR)/sutractl $(STAGE_DIR)/studio/sutra-studio $(STAGE_DIR)/studio/desktop_launcher.py
	chmod +x $(STAGE_DIR)/install/linux/install.sh $(STAGE_DIR)/install/macos/install_macos.sh $(STAGE_DIR)/scripts/bench_sandbox.sh
	tar -C dist -czf dist/$(DIST_NAME).tar.gz $(DIST_NAME)
	cd dist && zip -qr $(DIST_NAME).zip $(DIST_NAME)
	cp studio/ui/index.html dist/sutra-studio-offline.html
	cp site/sutra.wasm dist/sutra.wasm
	rm -rf $(STAGE_DIR)
	cd dist && sha256sum $(DIST_NAME).tar.gz $(DIST_NAME).zip sutra-studio-offline.html sutra.wasm > SHA256SUMS.txt
	@echo "Built release artifacts in dist/:"
	@ls -lh dist/

clean:
	rm -rf build dist
