package com.techblogs.sample.operator.sync;

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.TestPropertySource;

@SpringBootTest
@TestPropertySource(properties = {
	    "username=testusername",
	    "password=testpassword"
	})
class PersonalSampleOperatorSyncApplicationTests {

	@Test
	void contextLoads() {
	}

}
