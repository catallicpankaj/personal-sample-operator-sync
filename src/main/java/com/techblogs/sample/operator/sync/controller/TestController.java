package com.techblogs.sample.operator.sync.controller;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.cloud.context.config.annotation.RefreshScope;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

import com.techblogs.sample.operator.sync.service.TestService;

import lombok.extern.slf4j.Slf4j;

@RestController
@Slf4j
@RefreshScope
public class TestController {

	@Autowired
	TestService testService;

	@GetMapping("/sync/values")
	public ResponseEntity<String> syncValues() {
		String currentValue = testService.testSync();
		log.info("Current value is: {}",currentValue);
		return new ResponseEntity<>(currentValue, HttpStatus.OK);
	}
}
