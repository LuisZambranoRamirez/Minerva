package com.minerva.infrastructure.rest.config.filter;

import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockFilterChain;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;

import static org.junit.jupiter.api.Assertions.*;

class CorrelationIdFilterTest {
    private final CorrelationIdFilter filter = new CorrelationIdFilter();

    @Test
    void propagatesSafeRequestIdToResponse() throws Exception {
        MockHttpServletRequest request = new MockHttpServletRequest("GET", "/livez");
        request.addHeader(CorrelationIdFilter.HEADER_NAME, "request-12345678");
        MockHttpServletResponse response = new MockHttpServletResponse();

        filter.doFilter(request, response, new MockFilterChain());

        assertEquals("request-12345678", response.getHeader(CorrelationIdFilter.HEADER_NAME));
    }

    @Test
    void replacesUnsafeOrInjectedRequestId() throws Exception {
        MockHttpServletRequest request = new MockHttpServletRequest("GET", "/livez");
        request.addHeader(CorrelationIdFilter.HEADER_NAME, "bad\r\nforged: value");
        MockHttpServletResponse response = new MockHttpServletResponse();

        filter.doFilter(request, response, new MockFilterChain());

        String generated = response.getHeader(CorrelationIdFilter.HEADER_NAME);
        assertNotNull(generated);
        assertTrue(generated.matches("[0-9a-f-]{36}"));
        assertFalse(generated.contains("\r"));
        assertFalse(generated.contains("\n"));
    }
}
