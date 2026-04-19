.PHONY: run debug logs telemetry verify test coverage coverage-reuse clean clean-all

run:
	bash ./Scripts/reposes run

debug:
	bash ./Scripts/reposes debug

logs:
	bash ./Scripts/reposes logs

telemetry:
	bash ./Scripts/reposes telemetry

verify:
	bash ./Scripts/reposes verify

test:
	bash ./Scripts/reposes test

coverage:
	bash ./Scripts/coverage.sh

coverage-reuse:
	bash ./Scripts/coverage.sh --reuse-existing

clean:
	bash ./Scripts/reposes clean

clean-all:
	bash ./Scripts/reposes clean all
