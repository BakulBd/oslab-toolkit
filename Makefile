run:
	bash oslab.sh

test:
	bash tests/run_tests.sh

clean:
	rm -rf logs

.PHONY: run test clean
