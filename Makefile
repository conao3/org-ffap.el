EMACS ?= emacs
KEG ?= keg

.PHONY: check build lint test clean
check: lint test

build:
	$(KEG) build

lint:
	$(KEG) lint

test: build
	$(EMACS) -Q --batch -L . -l test/org-ffap-tests.el -f ert-run-tests-batch-and-exit

clean:
	$(KEG) clean
