SSH_SRC := ./src/ssh-server
SSH_TARGET := /etc/ssh

ifeq ($(GITHUB_ACTIONS),)
SSHD_CONFIG := sshd_config
else
SSHD_CONFIG := sshd_config_github_actions
endif

ifneq ($(filter debian ubuntu raspbian,$(DISTRIBUTION)),)
SSH_SERVICE := ssh
else
SSH_SERVICE := sshd
endif

$(SSH_TARGET)/TrustedUserCAKeys : $(SSH_SRC)/TrustedUserCAKeys
	sudo install -m 0600 -v $< $@

# sshd -t also fails without host keys or, on Debian, without /run/sshd. Both
# can be missing until sshd has started once
$(SSH_TARGET)/sshd_config : $(SSH_SRC)/$(SSHD_CONFIG) $(SSH_TARGET)/TrustedUserCAKeys
	sudo ssh-keygen -A
ifeq (${OS},Linux)
	sudo install -d -m 0755 /run/sshd
endif
	sudo /usr/sbin/sshd -t -f $<
	sudo install -m 0600 -v $< $@
ifeq (${OS},Linux)
	sudo systemctl enable $(SSH_SERVICE)
	sudo systemctl restart $(SSH_SERVICE)
endif
ifeq (${OS},FreeBSD)
	sysrc sshd_enable="YES"
	service sshd restart
endif

.PHONY : ssh-server
ssh-server : $(SSH_TARGET)/sshd_config

SERVER_TARGETS += ssh-server
