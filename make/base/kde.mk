${XDG_CONFIG_HOME}/plasma-workspace/env/ssh-agent.sh : ${SRCDIR}/kde/ssh-agent.sh
	mkdir -p $(shell dirname $@) || true
	install -m 0600 $< $@


kde : ${XDG_CONFIG_HOME}/plasma-workspace/env/ssh-agent.sh

DESKTOP_TARGETS += kde
