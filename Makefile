.PHONY: test matrix verify example
test:
	python3 tools/regresion.py
matrix:
	python3 tools/regresion.py --matrix
verify: test matrix example
example:
	$(MAKE) -C ejemplos/v1 test
