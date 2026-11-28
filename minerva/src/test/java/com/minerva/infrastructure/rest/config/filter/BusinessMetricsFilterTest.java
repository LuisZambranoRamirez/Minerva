package com.minerva.infrastructure.rest.config.filter;

import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockFilterChain;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;

class BusinessMetricsFilterTest {
    @Test
    void recordsLowCardinalityBusinessOperationAndOutcome() throws Exception {
        SimpleMeterRegistry registry = new SimpleMeterRegistry();
        BusinessMetricsFilter filter = new BusinessMetricsFilter(registry);
        MockHttpServletRequest request = new MockHttpServletRequest("POST", "/api/v1/orders/123/confirm");
        MockHttpServletResponse response = new MockHttpServletResponse();
        response.setStatus(409);

        filter.doFilter(request, response, new MockFilterChain());

        assertEquals(1.0, registry.get("minerva.business.operations")
                .tag("operation", "order_confirm").tag("outcome", "rejected").counter().count());
        assertEquals(1L, registry.get("minerva.business.operation.duration")
                .tag("operation", "order_confirm").tag("outcome", "rejected").timer().count());
    }

    @Test
    void ignoresUnrelatedRoutesToAvoidHighCardinalityMetrics() {
        assertNull(BusinessMetricsFilter.operation("GET", "/api/v1/products/123"));
    }

    @Test
    void mapsEverySupportedOrderTransitionToAStableOperationName() {
        assertEquals("customer_order_cancel", BusinessMetricsFilter.operation(
                "POST", "/api/v1/customer/orders/123/cancel"));
        assertEquals("order_prepare", BusinessMetricsFilter.operation("POST", "/api/v1/orders/123/prepare"));
        assertEquals("order_dispatch", BusinessMetricsFilter.operation("POST", "/api/v1/orders/123/dispatch"));
    }
}
