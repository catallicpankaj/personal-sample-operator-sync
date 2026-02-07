package com.techblogs.sample.operator.sync.service;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.cloud.context.config.annotation.RefreshScope;
import org.springframework.stereotype.Service;

@Service
@RefreshScope
public class TestService {

	@Value("${password:}")
	String password;

	@Value("${username:}")
	String username;

	@Value("${ldap.password:}")
	String ldapPassword;

	@Value("${ldap.user:}")
	String ldapUser;


	public String testSync() {
		return username + ":" + password +" || "+ ldapUser + ":" + ldapPassword;
	}

}
