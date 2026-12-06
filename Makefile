PROFILE ?= personal
REGIONS ?= ap-southeast-2 us-east-1

.PHONY: help audit audit-all
.DEFAULT_GOAL := help

help:
	@echo "AWS Audit & Cost Check (PROFILE=$(PROFILE), REGIONS=$(REGIONS))"
	@echo ""
	@echo "Cac lenh co san:"
	@echo '  make audit           Quet nhanh cac region hay dung (mien phi $$0)'
	@echo '  make audit-all       Quet toan bo region tren AWS (mien phi $$0)'
	@echo ""
	@echo "Tuy bien:"
	@echo "  make audit PROFILE=<profile_name> REGIONS=\"ap-southeast-1 us-east-1\""

audit:
	python3 aws_audit.py --profile $(PROFILE) --regions $(REGIONS) --cost

audit-all:
	python3 aws_audit.py --profile $(PROFILE) --cost