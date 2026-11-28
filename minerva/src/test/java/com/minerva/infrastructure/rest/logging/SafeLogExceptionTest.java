package com.minerva.infrastructure.rest.logging;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.*;

class SafeLogExceptionTest {
    @Test
    void preservesDiagnosticFramesAndCauseTypesWithoutSecretMessages() {
        IllegalStateException cause = new IllegalStateException("password=do-not-log");
        RuntimeException original = new RuntimeException("Bearer secret-token", cause);

        Throwable safe = SafeLogException.from(original);

        assertEquals(RuntimeException.class.getName(), safe.getMessage());
        assertTrue(safe.getStackTrace().length > 0);
        assertNotNull(safe.getCause());
        assertEquals(IllegalStateException.class.getName(), safe.getCause().getMessage());
        assertFalse(safe.toString().contains("secret-token"));
        assertFalse(safe.getCause().toString().contains("do-not-log"));
    }
}
