package com.minerva.infrastructure.rest.logging;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.*;

class LogSanitizerTest {
    @Test
    void redactsCommonSecretsAndRemovesLineBreaks() {
        String sanitized = LogSanitizer.sanitize(
                "Authorization=Bearer abc.def password=hunter2 " +
                        "postgresql://user:database-password@host/db\r\nforged=true"
        );

        assertFalse(sanitized.contains("abc.def"));
        assertFalse(sanitized.contains("hunter2"));
        assertFalse(sanitized.contains("database-password"));
        assertFalse(sanitized.contains("\r"));
        assertFalse(sanitized.contains("\n"));
        assertTrue(sanitized.contains("[REDACTED]"));
    }
}
