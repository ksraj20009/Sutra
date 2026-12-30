.PHONY: build self-host test clean

build:
	mkdir -p build
	./sutra < src/sutra.sutra > build/sutra2
	chmod +x build/sutra2
	cp build/sutra2 sutra

self-host:
	./sutractl self-host

test:
	bash tests/run_tests.sh

clean:
	rm -rf build
